//! Terminal colours per window. Each kitty or Alacritty window gets its own
//! activity's background tint, cursor and selection colours (and a background
//! opacity), sent over the terminal's control socket:
//!   kitty      remote control, `allow_remote_control socket-only` with
//!              `listen_on unix:@kitty` (kitty adds -<pid>); the socket is
//!              found as @kitty-<pid> or from KITTY_LISTEN_ON in its children.
//!              The opacity needs `dynamic_background_opacity yes`.
//!   Alacritty  its IPC socket, $XDG_RUNTIME_DIR/Alacritty-<display>-<pid>.sock
//!              (on by default).
//! The shell sends the palette, {"type":"term-colors", ...}, from its theme; the
//! daemon picks a style per window and only talks to a terminal when that
//! window's style changes. Writes happen on a worker thread, in order.

use crate::model::Kind;
use serde::Deserialize;
use serde_json::json;
use std::collections::HashMap;
use std::io::Write;
use std::os::unix::net::UnixStream;
use std::path::PathBuf;
use std::sync::{mpsc, Arc, Mutex};
use std::time::Duration;

#[derive(Debug, Clone, Deserialize, PartialEq, Default)]
pub struct Style {
    pub background: String,
    pub cursor: String,
    pub selection: String,
}

#[derive(Debug, Clone, Deserialize, Default)]
pub struct Palette {
    #[serde(default)]
    pub enabled: bool,
    #[serde(default = "full")]
    pub opacity: f64,
    /// Activity kind ("claude", "coding", ...) -> style.
    #[serde(default)]
    pub kinds: HashMap<String, Style>,
    /// Cursor colour while Claude waits for the user in that window.
    #[serde(default)]
    pub waiting_cursor: Option<String>,
}
fn full() -> f64 {
    1.0
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Term {
    Kitty,
    Alacritty,
}

pub fn term_of(app_id: Option<&str>) -> Option<Term> {
    match app_id?.to_ascii_lowercase().as_str() {
        "kitty" => Some(Term::Kitty),
        "alacritty" => Some(Term::Alacritty),
        _ => None,
    }
}

/// What a window should look like.
#[derive(Debug, Clone, PartialEq)]
pub enum Want {
    Style { style: Style, opacity: f64 },
    /// Back to the terminal's own colours.
    Reset,
}

#[derive(Debug, Clone, PartialEq)]
pub struct Job {
    pub window: u64,
    pub pid: i32,
    pub term: Term,
    pub want: Want,
}

/// A terminal window as the tracker sees it.
pub struct TermWindow {
    pub id: u64,
    pub pid: i32,
    pub term: Term,
    pub kind: Kind,
    pub waiting: bool,
}

const RETRIES: u32 = 5;

#[derive(Default)]
pub struct Tracker {
    palette: Palette,
    /// The last style sent to each window.
    applied: HashMap<u64, Job>,
    jobs: Option<mpsc::Sender<Job>>,
    /// Styles the worker couldn't deliver: (window, pid, error).
    failed: Arc<Mutex<Vec<(u64, i32, String)>>>,
    /// Delivery attempts per window, for retries.
    attempts: HashMap<u64, u32>,
}

impl Tracker {
    /// Start the worker that talks to terminals (not in tests).
    pub fn spawn_worker(&mut self) {
        let (tx, rx) = mpsc::channel::<Job>();
        let failed = self.failed.clone();
        std::thread::spawn(move || {
            for job in rx {
                if let Err(e) = apply(&job) {
                    if job.want != Want::Reset {
                        failed.lock().unwrap().push((job.window, job.pid, e.to_string()));
                    }
                }
            }
        });
        self.jobs = Some(tx);
    }

    pub fn configure(&mut self, p: Palette) {
        self.palette = p;
    }

    /// Whether `update` has anything to do: on, or windows left to reset.
    pub fn active(&self) -> bool {
        self.palette.enabled || !self.applied.is_empty()
    }

    /// Bring every terminal window to its wanted style; returns what changed.
    pub fn update(&mut self, wins: &[TermWindow]) -> Vec<Job> {
        // A terminal may not be listening yet when its window appears (kitty
        // opens its socket after mapping): try again on later updates, a few
        // times, then give up on that window and say why.
        for (id, pid, err) in std::mem::take(&mut *self.failed.lock().unwrap()) {
            let n = self.attempts.entry(id).or_insert(0);
            *n += 1;
            if *n < RETRIES {
                self.applied.remove(&id);
            } else if *n == RETRIES {
                eprintln!("quickadaptd: terminal colours for pid {pid}: {err}");
            }
        }
        let mut jobs = Vec::new();
        for w in wins {
            let want = self.want(w);
            let Some(want) = want else { continue };
            if self.applied.get(&w.id).is_some_and(|j| j.want == want) {
                continue;
            }
            // Never touched and nothing to set: leave it alone.
            if want == Want::Reset && !self.applied.contains_key(&w.id) {
                continue;
            }
            let job = Job { window: w.id, pid: w.pid, term: w.term, want };
            if job.want == Want::Reset {
                self.applied.remove(&w.id);
            } else {
                self.applied.insert(w.id, job.clone());
            }
            jobs.push(job);
        }
        self.applied.retain(|id, _| wins.iter().any(|w| w.id == *id));
        self.attempts.retain(|id, _| wins.iter().any(|w| w.id == *id));
        self.send(&jobs);
        jobs
    }

    /// Send each kitty window its style again. kitty puts every window back to
    /// its config's colours when the config is reloaded, and says nothing, so
    /// the daemon calls this every few seconds. Windows given up on are skipped.
    pub fn resend(&mut self) -> Vec<Job> {
        let jobs: Vec<Job> = self
            .applied
            .values()
            .filter(|j| j.term == Term::Kitty)
            .filter(|j| self.attempts.get(&j.window).is_none_or(|n| *n < RETRIES))
            .cloned()
            .collect();
        self.send(&jobs);
        jobs
    }

    fn send(&self, jobs: &[Job]) {
        if let Some(tx) = &self.jobs {
            for j in jobs {
                let _ = tx.send(j.clone());
            }
        }
    }

    fn want(&self, w: &TermWindow) -> Option<Want> {
        if !self.palette.enabled {
            return Some(Want::Reset);
        }
        let name = serde_json::to_value(w.kind).ok()?.as_str()?.to_owned();
        let mut style = self.palette.kinds.get(&name).or_else(|| self.palette.kinds.get("terminal"))?.clone();
        if w.waiting {
            if let Some(c) = &self.palette.waiting_cursor {
                style.cursor = c.clone();
            }
        }
        Some(Want::Style { style, opacity: self.palette.opacity.clamp(0.1, 1.0) })
    }
}

fn rgb(hex: &str) -> Option<u32> {
    let h = hex.strip_prefix('#')?;
    if h.len() < 6 {
        return None;
    }
    u32::from_str_radix(&h[..6], 16).ok()
}

/// Send one job to its terminal.
pub fn apply(job: &Job) -> std::io::Result<()> {
    match job.term {
        Term::Kitty => {
            for msg in kitty_messages(&job.want) {
                let mut s = kitty_socket(job.pid)?;
                s.write_all(&msg)?;
            }
            Ok(())
        }
        Term::Alacritty => {
            let mut s = alacritty_socket(job.pid)?;
            s.write_all(alacritty_message(&job.want).as_bytes())?;
            s.shutdown(std::net::Shutdown::Write)
        }
    }
}

fn kitty_messages(want: &Want) -> Vec<Vec<u8>> {
    let cmd = |name: &str, payload: serde_json::Value| {
        let body = json!({ "cmd": name, "version": [0, 26, 0], "no_response": true, "payload": payload });
        format!("\x1bP@kitty-cmd{body}\x1b\\").into_bytes()
    };
    match want {
        Want::Reset => vec![
            cmd("set-colors", json!({ "reset": true, "all": true, "configured": true })),
            cmd("set-background-opacity", json!({ "opacity": 1.0, "all": true })),
        ],
        Want::Style { style, opacity } => {
            let mut colors = serde_json::Map::new();
            for (k, v) in [
                ("background", &style.background),
                ("cursor", &style.cursor),
                ("selection_background", &style.selection),
                ("active_border_color", &style.cursor),
            ] {
                if let Some(c) = rgb(v) {
                    colors.insert(k.into(), c.into());
                }
            }
            vec![
                cmd("set-colors", json!({ "colors": colors, "all": true })),
                cmd("set-background-opacity", json!({ "opacity": opacity, "all": true })),
            ]
        }
    }
}

fn alacritty_message(want: &Want) -> String {
    let msg = match want {
        Want::Reset => json!({ "Config": { "options": [], "window_id": -1, "reset": true } }),
        Want::Style { style, opacity } => {
            let opts = vec![
                format!("colors.primary.background=\"{}\"", style.background),
                format!("colors.cursor.cursor=\"{}\"", style.cursor),
                format!("colors.selection.background=\"{}\"", style.selection),
                format!("window.opacity={opacity}"),
            ];
            json!({ "Config": { "options": opts, "window_id": -1, "reset": false } })
        }
    };
    msg.to_string()
}

fn connect_timeout(s: UnixStream) -> std::io::Result<UnixStream> {
    s.set_write_timeout(Some(Duration::from_millis(500)))?;
    Ok(s)
}

fn kitty_socket(pid: i32) -> std::io::Result<UnixStream> {
    use std::os::linux::net::SocketAddrExt;
    use std::os::unix::net::SocketAddr;
    let abs = SocketAddr::from_abstract_name(format!("kitty-{pid}"))?;
    if let Ok(s) = UnixStream::connect_addr(&abs) {
        return connect_timeout(s);
    }
    // Some other listen_on: read it from a child's environment.
    let addr = kitty_listen_on(pid).ok_or_else(|| {
        std::io::Error::new(std::io::ErrorKind::NotFound, "no remote control socket (see listen_on in kitty.conf)")
    })?;
    let s = match addr.strip_prefix("unix:") {
        Some(p) if p.starts_with('@') => UnixStream::connect_addr(&SocketAddr::from_abstract_name(&p[1..])?)?,
        Some(p) => UnixStream::connect(p)?,
        None => return Err(std::io::Error::new(std::io::ErrorKind::Unsupported, addr)),
    };
    connect_timeout(s)
}

/// KITTY_LISTEN_ON from the environment of one of kitty's child processes.
fn kitty_listen_on(pid: i32) -> Option<String> {
    let children = std::fs::read_to_string(format!("/proc/{pid}/task/{pid}/children")).ok()?;
    children.split_whitespace().find_map(|c| {
        let env = std::fs::read(format!("/proc/{c}/environ")).ok()?;
        env.split(|b| *b == 0)
            .find_map(|kv| kv.strip_prefix(b"KITTY_LISTEN_ON="))
            .map(|v| String::from_utf8_lossy(v).into_owned())
    })
}

fn alacritty_socket(pid: i32) -> std::io::Result<UnixStream> {
    let dir = std::env::var_os("XDG_RUNTIME_DIR").map(PathBuf::from).unwrap_or_else(std::env::temp_dir);
    let suffix = format!("-{pid}.sock");
    let path = std::fs::read_dir(&dir)?
        .filter_map(|e| e.ok())
        .map(|e| e.path())
        .find(|p| {
            p.file_name()
                .and_then(|n| n.to_str())
                .is_some_and(|n| n.starts_with("Alacritty-") && n.ends_with(&suffix))
        })
        .ok_or_else(|| std::io::Error::new(std::io::ErrorKind::NotFound, "no Alacritty IPC socket"))?;
    connect_timeout(UnixStream::connect(path)?)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn palette() -> Palette {
        let s = |bg: &str| Style { background: bg.into(), cursor: "#d97757".into(), selection: "#553322".into() };
        Palette {
            enabled: true,
            opacity: 0.92,
            kinds: [("claude".to_string(), s("#1d1715")), ("terminal".to_string(), s("#151a15"))].into(),
            waiting_cursor: Some("#f7768e".into()),
        }
    }
    fn win(id: u64, kind: Kind, waiting: bool) -> TermWindow {
        TermWindow { id, pid: id as i32, term: Term::Kitty, kind, waiting }
    }

    #[test]
    fn only_changes_are_sent() {
        let mut t = Tracker::default();
        t.configure(palette());
        assert_eq!(t.update(&[win(1, Kind::Claude, false), win(2, Kind::Terminal, false)]).len(), 2);
        assert!(t.update(&[win(1, Kind::Claude, false), win(2, Kind::Terminal, false)]).is_empty());
        let j = t.update(&[win(1, Kind::Claude, true), win(2, Kind::Terminal, false)]);
        assert_eq!(j.len(), 1);
        let Want::Style { style, .. } = &j[0].want else { panic!() };
        assert_eq!(style.cursor, "#f7768e");
    }

    #[test]
    fn unknown_kind_uses_terminal_style() {
        let mut t = Tracker::default();
        t.configure(palette());
        let j = t.update(&[win(1, Kind::Video, false)]);
        let Want::Style { style, .. } = &j[0].want else { panic!() };
        assert_eq!(style.background, "#151a15");
    }

    #[test]
    fn off_resets_only_touched_windows() {
        let mut t = Tracker::default();
        t.configure(palette());
        t.update(&[win(1, Kind::Claude, false)]);
        t.configure(Palette::default());
        let j = t.update(&[win(1, Kind::Claude, false), win(2, Kind::Terminal, false)]);
        assert_eq!(j, vec![Job { window: 1, pid: 1, term: Term::Kitty, want: Want::Reset }]);
        assert!(!t.active());
    }

    #[test]
    fn failed_styles_are_retried_then_dropped() {
        let mut t = Tracker::default();
        t.configure(palette());
        let w = [win(1, Kind::Claude, false)];
        assert_eq!(t.update(&w).len(), 1);
        for _ in 1..RETRIES {
            t.failed.lock().unwrap().push((1, 1, "not yet".into()));
            assert_eq!(t.update(&w).len(), 1, "retried");
        }
        t.failed.lock().unwrap().push((1, 1, "never".into()));
        assert!(t.update(&w).is_empty(), "gave up");
    }

    #[test]
    fn resend_is_kitty_only_and_skips_given_up() {
        let mut t = Tracker::default();
        t.configure(palette());
        let mut a = win(2, Kind::Terminal, false);
        a.term = Term::Alacritty;
        let w = [win(1, Kind::Claude, false), a, win(3, Kind::Claude, false)];
        t.update(&w);
        let mut sent: Vec<u64> = t.resend().iter().map(|j| j.window).collect();
        sent.sort();
        assert_eq!(sent, vec![1, 3]);
        for _ in 0..RETRIES {
            t.failed.lock().unwrap().push((3, 3, "no socket".into()));
            t.update(&w);
        }
        assert_eq!(t.resend().iter().map(|j| j.window).collect::<Vec<_>>(), vec![1]);
        // Off: nothing left to resend.
        t.configure(Palette::default());
        t.update(&w);
        assert!(t.resend().is_empty());
    }

    #[test]
    fn messages() {
        let want = Want::Style {
            style: Style { background: "#102030".into(), cursor: "#ffffff".into(), selection: "#000000".into() },
            opacity: 0.9,
        };
        let k = String::from_utf8(kitty_messages(&want)[0].clone()).unwrap();
        assert!(k.starts_with("\x1bP@kitty-cmd{") && k.ends_with("\x1b\\"));
        assert!(k.contains("\"background\":1056816"));
        let a = alacritty_message(&want);
        assert!(a.contains(r##"colors.primary.background=\"#102030\""##) && a.contains("window.opacity=0.9"));
    }
}
