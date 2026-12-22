//! Follows niri's IPC event stream (`niri msg -j event-stream`).

use crate::core::Event;
use crate::model::{Window, WindowLayout, Workspace};
use std::collections::HashMap;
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
    Layouts(Vec<(u64, WindowLayout)>),
    /// Logical width of each output, by name.
    Outputs(HashMap<String, f64>),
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
    // The event stream says nothing about outputs; ask once per connection.
    if let Some(outputs) = outputs().await {
        if tx.send(Event::Niri(NiriEvent::Outputs(outputs))).await.is_err() {
            return Ok(());
        }
    }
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

async fn outputs() -> Option<HashMap<String, f64>> {
    let out = Command::new("niri").args(["msg", "-j", "outputs"]).output().await.ok()?;
    parse_outputs(&String::from_utf8_lossy(&out.stdout))
}

fn parse_outputs(json: &str) -> Option<HashMap<String, f64>> {
    let v: Value = serde_json::from_str(json).ok()?;
    Some(
        v.as_object()?
            .iter()
            .filter_map(|(name, o)| Some((name.clone(), o.get("logical")?.get("width")?.as_f64()?)))
            .collect(),
    )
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
        "WindowLayoutsChanged" => {
            NiriEvent::Layouts(serde_json::from_value(field("changes")?).ok()?)
        }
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
        let l = r#"{"WindowLayoutsChanged":{"changes":[[3,{"pos_in_scrolling_layout":[2,1],"tile_size":[937.3,1214.0],"window_size":[937,1214],"tile_pos_in_workspace_view":null,"window_offset_in_tile":[0.0,0.0]}]]}}"#;
        match parse(l) {
            Some(NiriEvent::Layouts(c)) => {
                assert_eq!(c[0].0, 3);
                assert_eq!(c[0].1.pos_in_scrolling_layout, Some((2, 1)));
            }
            other => panic!("{other:?}"),
        }
        let o = parse_outputs(r#"{"eDP-1":{"name":"eDP-1","logical":{"x":0,"y":0,"width":1920,"height":1280,"scale":1.5}}}"#).unwrap();
        assert_eq!(o["eDP-1"], 1920.0);
        assert!(parse(r#"{"OverviewOpenedOrClosed":{"is_open":false}}"#).is_none());
    }
}
