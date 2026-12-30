//! Central state: owns the model, applies events, publishes snapshots.

use crate::classify::classify;
use crate::claude;
use crate::rules::Rules;
use crate::model::{BrowserCtx, ClaudeState, Snapshot, Window, Workspace};
use crate::niri::{self, NiriEvent};
use crate::{login1, paths, server, side, termcolors};
use anyhow::{Context, Result};
use std::collections::HashMap;
use std::time::Duration;
use tokio::signal::unix::{signal, SignalKind};
use tokio::sync::{broadcast, mpsc, watch};

#[derive(Debug)]
pub enum Event {
    Niri(NiriEvent),
    Browser { conn: u64, ctx: BrowserCtx },
    BrowserGone { conn: u64 },
    /// A command from the shell, forwarded verbatim to the browser extension.
    BrowserCommand(serde_json::Value),
    /// A Claude Code hook event (see claude.rs).
    ClaudeHook(serde_json::Value),
    /// The terminal palette from the shell (see termcolors.rs).
    TermColors(serde_json::Value),
    /// Periodic re-check for things without events (e.g. Claude started in a terminal).
    Tick,
    /// Every 5 s: send kitty windows their colours again (see termcolors.rs).
    TermResend,
}

#[derive(Default)]
struct Model {
    windows: HashMap<u64, Window>,
    focused: Option<u64>,
    workspaces: Vec<Workspace>,
    browser: Option<(u64, BrowserCtx)>,
    claude: claude::Tracker,
    rules: Rules,
    outputs: HashMap<String, f64>,
    sides: side::Tracker,
    focus_side: Option<&'static str>,
    terms: termcolors::Tracker,
}

impl Model {
    fn apply(&mut self, ev: NiriEvent) {
        match ev {
            NiriEvent::Windows(ws) => {
                self.focused = ws.iter().find(|w| w.is_focused).map(|w| w.id);
                self.windows = ws.into_iter().map(|w| (w.id, w)).collect();
            }
            NiriEvent::WindowChanged(w) => {
                if w.is_focused {
                    self.focused = Some(w.id);
                }
                self.windows.insert(w.id, w);
            }
            NiriEvent::Layouts(changes) => {
                for (id, layout) in changes {
                    if let Some(w) = self.windows.get_mut(&id) {
                        w.layout = Some(layout);
                    }
                }
            }
            NiriEvent::Outputs(o) => self.outputs = o,
            NiriEvent::WindowClosed(id) => {
                self.windows.remove(&id);
                if self.focused == Some(id) {
                    self.focused = None;
                }
            }
            // niri reports no focused window when a layer surface (the dock,
            // launcher, lock screen) takes the keyboard. Keep the window under
            // it so the activity doesn't flip to idle; switching to an empty
            // workspace still clears it (here or in WorkspaceActivated).
            NiriEvent::Focus(None) if self.focused_on_active_workspace() => {}
            NiriEvent::Focus(id) => self.focused = id,
            NiriEvent::Workspaces(ws) => self.workspaces = ws,
            NiriEvent::WorkspaceActivated { id, focused } => {
                let output = self
                    .workspaces
                    .iter()
                    .find(|w| w.id == id)
                    .and_then(|w| w.output.clone());
                for w in &mut self.workspaces {
                    if w.output == output {
                        w.is_active = w.id == id;
                    }
                    if focused {
                        w.is_focused = w.id == id;
                    }
                }
                if focused && !self.focused_on_active_workspace() {
                    self.focused = None;
                }
            }
            NiriEvent::WorkspaceActiveWindow { workspace_id, window_id } => {
                if let Some(w) = self.workspaces.iter_mut().find(|w| w.id == workspace_id) {
                    w.active_window_id = window_id;
                }
            }
        }
        self.update_side();
    }

    fn update_side(&mut self) {
        let win = self.focused.and_then(|id| self.windows.get(&id));
        let width = win
            .and_then(|w| self.workspaces.iter().find(|ws| Some(ws.id) == w.workspace_id))
            .and_then(|ws| ws.output.as_ref())
            .and_then(|o| self.outputs.get(o).copied())
            .unwrap_or(1920.0);
        self.focus_side = self.sides.update(win, &self.windows, width);
    }

    /// The focused window is still open, on the focused workspace.
    fn focused_on_active_workspace(&self) -> bool {
        let Some(win) = self.focused.and_then(|id| self.windows.get(&id)) else { return false };
        self.workspaces.iter().any(|w| w.is_focused && Some(w.id) == win.workspace_id)
    }

    /// Give each kitty/Alacritty window its activity's colours.
    fn update_terms(&mut self) {
        if !self.terms.active() {
            return;
        }
        let windows: Vec<&Window> = self.windows.values().collect();
        let sessions = self.claude.sessions(&windows);
        let wins: Vec<termcolors::TermWindow> = windows
            .iter()
            .filter_map(|w| {
                let term = termcolors::term_of(w.app_id.as_deref())?;
                let pid = w.pid?;
                let here: Vec<_> = sessions.iter().filter(|s| s.window_id == Some(w.id)).collect();
                let kind = classify(Some(w), None, !here.is_empty(), &self.rules).kind;
                let waiting = here.iter().any(|s| s.state == ClaudeState::Waiting);
                Some(termcolors::TermWindow { id: w.id, pid, term, kind, waiting })
            })
            .collect();
        self.terms.update(&wins);
    }

    fn snapshot(&self) -> Snapshot {
        let focused = self.focused.and_then(|id| self.windows.get(&id)).cloned().map(|mut w| {
            w.is_focused = true;
            w
        });
        let browser = self.browser.as_ref().map(|(_, b)| b.clone());
        let mut workspaces = self.workspaces.clone();
        workspaces.sort_by(|a, b| (&a.output, a.idx).cmp(&(&b.output, b.idx)));
        let windows: Vec<&Window> = self.windows.values().collect();
        let claude = self.claude.sessions(&windows);
        let focused_claude = focused.as_ref().is_some_and(|f| claude.iter().any(|s| s.window_id == Some(f.id)));
        Snapshot {
            ty: "state",
            activity: classify(focused.as_ref(), browser.as_ref(), focused_claude, &self.rules),
            focused,
            browser,
            workspaces,
            claude,
            focus_side: self.focus_side,
        }
    }
}

pub async fn run_daemon() -> Result<()> {
    let dir = paths::runtime_dir();
    std::fs::create_dir_all(&dir).with_context(|| format!("creating {}", dir.display()))?;

    let shell_listener = server::bind(&paths::shell_socket())?;
    let browser_listener = server::bind(&paths::browser_socket())?;
    let claude_listener = server::bind(&paths::claude_socket())?;

    let (tx, mut rx) = mpsc::channel::<Event>(256);
    let (state_tx, _) = watch::channel(String::new());
    let (cmd_tx, _) = broadcast::channel::<String>(32);
    let (login_tx, _) = broadcast::channel::<String>(32);
    let (request_tx, request_rx) = mpsc::channel::<login1::Request>(8);

    tokio::spawn(login1::run(login_tx.clone(), request_rx));
    tokio::spawn(niri::run(tx.clone()));
    tokio::spawn(server::serve_shell(
        shell_listener,
        state_tx.clone(),
        login_tx.clone(),
        request_tx,
        tx.clone(),
    ));
    tokio::spawn(server::serve_browser(browser_listener, cmd_tx.clone(), tx.clone()));
    tokio::spawn(server::serve_hooks(claude_listener, tx.clone()));
    tokio::spawn({
        let tx = tx.clone();
        async move {
            let mut iv = tokio::time::interval(Duration::from_secs(2));
            while tx.send(Event::Tick).await.is_ok() {
                iv.tick().await;
            }
        }
    });
    tokio::spawn({
        let tx = tx.clone();
        async move {
            let mut iv = tokio::time::interval(Duration::from_secs(5));
            iv.tick().await;
            loop {
                iv.tick().await;
                if tx.send(Event::TermResend).await.is_err() {
                    break;
                }
            }
        }
    });

    let mut sigterm = signal(SignalKind::terminate())?;
    let mut sigint = signal(SignalKind::interrupt())?;
    let mut model = Model {
        rules: Rules::load(paths::config_dir().join("rules.json")),
        claude: claude::Tracker::load(dir.join("claude-sessions.json")),
        ..Default::default()
    };
    model.terms.spawn_worker();
    eprintln!("quickadaptd: listening on {}", dir.display());

    loop {
        let ev = tokio::select! {
            ev = rx.recv() => match ev { Some(ev) => ev, None => break },
            _ = sigterm.recv() => break,
            _ = sigint.recv() => break,
        };
        // Terminal colours follow window titles, Claude sessions and the
        // palette; focus and layout changes don't need the /proc scan.
        let terms = matches!(
            ev,
            Event::Tick
                | Event::ClaudeHook(_)
                | Event::TermColors(_)
                | Event::Niri(NiriEvent::Windows(_) | NiriEvent::WindowChanged(_) | NiriEvent::WindowClosed(_))
        );
        match ev {
            Event::Niri(e) => model.apply(e),
            Event::TermColors(v) => match serde_json::from_value(v) {
                Ok(p) => model.terms.configure(p),
                Err(e) => eprintln!("quickadaptd: term-colors: {e}"),
            },
            Event::Browser { conn, ctx } => model.browser = Some((conn, ctx)),
            Event::BrowserGone { conn } => {
                if model.browser.as_ref().is_some_and(|(c, _)| *c == conn) {
                    model.browser = None;
                }
            }
            Event::BrowserCommand(v) => {
                let _ = cmd_tx.send(v.to_string());
                continue;
            }
            Event::TermResend => {
                model.terms.resend();
                continue;
            }
            Event::ClaudeHook(v) => {
                model.claude.apply(&v);
                model.claude.save();
            }
            Event::Tick => {
                model.claude.prune();
                model.claude.save();
                model.rules.refresh();
            }
        }
        if terms {
            model.update_terms();
        }
        let json = serde_json::to_string(&model.snapshot())?;
        state_tx.send_if_modified(|cur| {
            let changed = *cur != json;
            if changed {
                *cur = json;
            }
            changed
        });
    }

    let _ = std::fs::remove_file(paths::shell_socket());
    let _ = std::fs::remove_file(paths::browser_socket());
    let _ = std::fs::remove_file(paths::claude_socket());
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn model() -> Model {
        let mut m = Model::default();
        m.apply(NiriEvent::Workspaces(vec![
            Workspace { id: 1, is_focused: true, is_active: true, ..Default::default() },
            Workspace { id: 2, ..Default::default() },
        ]));
        m.apply(NiriEvent::Windows(vec![Window {
            id: 7,
            workspace_id: Some(1),
            is_focused: true,
            ..Default::default()
        }]));
        m
    }

    #[test]
    fn layer_focus_keeps_window() {
        let mut m = model();
        m.apply(NiriEvent::Focus(None));
        assert_eq!(m.focused, Some(7));
    }

    #[test]
    fn empty_workspace_clears_focus() {
        let mut m = model();
        m.apply(NiriEvent::WorkspaceActivated { id: 2, focused: true });
        m.apply(NiriEvent::Focus(None));
        assert_eq!(m.focused, None);

        let mut m = model();
        m.apply(NiriEvent::Focus(None));
        m.apply(NiriEvent::WorkspaceActivated { id: 2, focused: true });
        assert_eq!(m.focused, None);
    }

    #[test]
    fn closing_last_window_clears_focus() {
        let mut m = model();
        m.apply(NiriEvent::WindowClosed(7));
        m.apply(NiriEvent::Focus(None));
        assert_eq!(m.focused, None);
    }
}
