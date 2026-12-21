//! Follows niri's IPC event stream (`niri msg -j event-stream`).

use crate::core::Event;
use crate::model::{Window, Workspace};
use anyhow::{bail, Context, Result};
use serde_json::Value;
use std::process::Stdio;
use std::time::Duration;
use tokio::io::{AsyncBufReadExt, BufReader};
use tokio::process::Command;
use tokio::sync::mpsc;

#[derive(Debug)]
pub enum NiriEvent {
    Windows(Vec<Window>),
    WindowChanged(Window),
    WindowClosed(u64),
    Focus(Option<u64>),
    Workspaces(Vec<Workspace>),
    WorkspaceActivated { id: u64, focused: bool },
    WorkspaceActiveWindow { workspace_id: u64, window_id: Option<u64> },
}

pub async fn run(tx: mpsc::Sender<Event>) {
    loop {
        match stream_once(&tx).await {
            Ok(()) => return, // core shut down
            Err(e) => eprintln!("quickadaptd: niri: {e:#}; retrying"),
        }
        tokio::time::sleep(Duration::from_secs(2)).await;
    }
}

async fn stream_once(tx: &mpsc::Sender<Event>) -> Result<()> {
    let mut child = Command::new("niri")
        .args(["msg", "-j", "event-stream"])
        .stdout(Stdio::piped())
        .kill_on_drop(true)
        .spawn()
        .context("spawning `niri msg event-stream`")?;
    let stdout = child.stdout.take().context("no stdout")?;
    let mut lines = BufReader::new(stdout).lines();
    while let Some(line) = lines.next_line().await? {
        if let Some(ev) = parse(&line) {
            if tx.send(Event::Niri(ev)).await.is_err() {
                return Ok(());
            }
        }
    }
    bail!("event stream ended")
}

fn parse(line: &str) -> Option<NiriEvent> {
    let v: Value = serde_json::from_str(line).ok()?;
    let (name, body) = v.as_object()?.iter().next()?;
    let field = |k: &str| body.get(k).cloned();
    Some(match name.as_str() {
        "WindowsChanged" => NiriEvent::Windows(serde_json::from_value(field("windows")?).ok()?),
        "WindowOpenedOrChanged" => {
            NiriEvent::WindowChanged(serde_json::from_value(field("window")?).ok()?)
        }
        "WindowClosed" => NiriEvent::WindowClosed(body.get("id")?.as_u64()?),
        "WindowFocusChanged" => NiriEvent::Focus(body.get("id").and_then(Value::as_u64)),
        "WorkspacesChanged" => {
            NiriEvent::Workspaces(serde_json::from_value(field("workspaces")?).ok()?)
        }
        "WorkspaceActivated" => NiriEvent::WorkspaceActivated {
            id: body.get("id")?.as_u64()?,
            focused: body.get("focused").and_then(Value::as_bool).unwrap_or(false),
        },
        "WorkspaceActiveWindowChanged" => NiriEvent::WorkspaceActiveWindow {
            workspace_id: body.get("workspace_id")?.as_u64()?,
            window_id: body.get("active_window_id").and_then(Value::as_u64),
        },
        _ => return None,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_focus_and_windows() {
        assert!(matches!(
            parse(r#"{"WindowFocusChanged":{"id":3}}"#),
            Some(NiriEvent::Focus(Some(3)))
        ));
        assert!(matches!(
            parse(r#"{"WindowFocusChanged":{"id":null}}"#),
            Some(NiriEvent::Focus(None))
        ));
        let w = r#"{"WindowOpenedOrChanged":{"window":{"id":2,"title":"t","app_id":"kitty","pid":1709,"workspace_id":1,"is_focused":false,"is_floating":false}}}"#;
        match parse(w) {
            Some(NiriEvent::WindowChanged(w)) => assert_eq!(w.app_id.as_deref(), Some("kitty")),
            other => panic!("{other:?}"),
        }
        assert!(parse(r#"{"OverviewOpenedOrClosed":{"is_open":false}}"#).is_none());
    }
}
