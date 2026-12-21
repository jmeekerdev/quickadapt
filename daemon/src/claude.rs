//! Claude Code session tracking via hooks.
//!
//! Claude Code runs `quickadaptd claude-hook` for lifecycle events, passing the
//! hook payload on stdin. We forward a trimmed copy plus our ancestor pids
//! (claude → shell → terminal) so the daemon can match the session to a window.

use crate::model::{ClaudeSession, ClaudeState, Window};
use crate::{paths, procs};
use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::time::{Duration, SystemTime, UNIX_EPOCH};
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::UnixStream;

/// The hook subcommand. Never fails and never blocks Claude for long.
pub async fn hook() {
    let mut input = String::new();
    if tokio::io::stdin().read_to_string(&mut input).await.is_err() {
        return;
    }
    let Ok(mut v) = serde_json::from_str::<Value>(&input) else { return };
    let Some(obj) = v.as_object_mut() else { return };
    // Large or private payload fields are not needed.
    for k in ["tool_input", "tool_response", "prompt", "transcript_path"] {
        obj.remove(k);
    }
    let pids = procs::ancestors(std::process::id() as i32);
    let claude_pid = pids.iter().copied().find(|&p| procs::is_claude_pid(p));
    obj.insert("type".into(), json!("claude-hook"));
    obj.insert("pids".into(), json!(pids));
    obj.insert("claude_pid".into(), json!(claude_pid));

    let _ = tokio::time::timeout(Duration::from_millis(500), async {
        let mut s = UnixStream::connect(paths::shell_socket()).await?;
        s.write_all(format!("{v}\n").as_bytes()).await?;
        s.shutdown().await
    })
    .await;
}

fn now() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |d| d.as_secs())
}

#[derive(Default)]
pub struct Tracker {
    sessions: BTreeMap<String, ClaudeSession>,
}

impl Tracker {
    pub fn apply(&mut self, v: &Value) {
        let Some(id) = v["session_id"].as_str() else { return };
        let event = v["hook_event_name"].as_str().unwrap_or_default();
        if event == "SessionEnd" {
            self.sessions.remove(id);
            return;
        }
        let s = self.sessions.entry(id.to_owned()).or_insert_with(|| ClaudeSession {
            session_id: id.to_owned(),
            state: ClaudeState::Idle,
            cwd: None,
            project: None,
            message: None,
            window_id: None,
            since: now(),
            claude_pid: None,
            ancestors: Vec::new(),
        });
        if let Some(cwd) = v["cwd"].as_str() {
            s.project = cwd.rsplit('/').find(|p| !p.is_empty()).map(String::from);
            s.cwd = Some(cwd.to_owned());
        }
        if let Some(pids) = v["pids"].as_array() {
            s.ancestors = pids.iter().filter_map(|p| p.as_i64()).map(|p| p as i32).collect();
        }
        if let Some(p) = v["claude_pid"].as_i64() {
            s.claude_pid = Some(p as i32);
        }

        let message = v["message"].as_str();
        let next = match event {
            "SessionStart" | "Stop" => Some(ClaudeState::Idle),
            "UserPromptSubmit" | "PostToolUse" => Some(ClaudeState::Working),
            "Notification" => match v["notification_type"].as_str() {
                Some("permission_prompt" | "elicitation_dialog") => Some(ClaudeState::Waiting),
                Some(_) => None,
                // Older Claude Code versions don't send notification_type.
                None if message.is_some_and(|m| m.contains("permission")) => Some(ClaudeState::Waiting),
                None => None,
            },
            _ => None,
        };
        if let Some(state) = next {
            s.message = (state == ClaudeState::Waiting).then(|| message.unwrap_or_default().to_owned());
            if s.state != state {
                s.state = state;
                s.since = now();
            }
        }
    }

    /// Drop sessions whose claude process has gone (crash, kill, no SessionEnd).
    pub fn prune(&mut self) {
        self.sessions.retain(|_, s| s.claude_pid.is_none_or(procs::alive));
    }

    /// Sessions with `window_id` resolved against current niri windows.
    pub fn sessions(&self, windows: &[&Window]) -> Vec<ClaudeSession> {
        self.sessions
            .values()
            .cloned()
            .map(|mut s| {
                // Nearest ancestor that is a window's pid wins.
                s.window_id = s.ancestors.iter().find_map(|pid| {
                    windows.iter().find(|w| w.pid == Some(*pid)).map(|w| w.id)
                });
                s
            })
            .collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn ev(name: &str, extra: Value) -> Value {
        let mut v = json!({"session_id": "s1", "hook_event_name": name, "cwd": "/home/u/devel/proj",
                           "pids": [100, 50, 7]});
        v.as_object_mut().unwrap().extend(extra.as_object().unwrap().clone());
        v
    }

    #[test]
    fn lifecycle() {
        let mut t = Tracker::default();
        t.apply(&ev("UserPromptSubmit", json!({})));
        let w = Window { id: 9, pid: Some(50), ..Default::default() };
        let s = &t.sessions(&[&w])[0];
        assert_eq!((s.state, s.window_id, s.project.as_deref()), (ClaudeState::Working, Some(9), Some("proj")));

        t.apply(&ev("Notification", json!({"notification_type": "permission_prompt",
                                           "message": "Claude needs your permission to use Bash"})));
        assert_eq!(t.sessions(&[])[0].state, ClaudeState::Waiting);
        t.apply(&ev("Notification", json!({"notification_type": "idle_prompt", "message": "waiting"})));
        assert_eq!(t.sessions(&[])[0].state, ClaudeState::Waiting);
        t.apply(&ev("PostToolUse", json!({})));
        assert_eq!(t.sessions(&[])[0].message, None);
        t.apply(&ev("Stop", json!({})));
        assert_eq!(t.sessions(&[])[0].state, ClaudeState::Idle);
        t.apply(&ev("SessionEnd", json!({})));
        assert!(t.sessions(&[]).is_empty());
    }
}
