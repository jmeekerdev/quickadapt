//! Claude Code session tracking via hooks.
//!
//! Claude Code runs `quickadaptd claude-hook` for lifecycle events, passing the
//! hook payload on stdin. We forward a trimmed copy plus our ancestor pids
//! (claude → shell → terminal) so the daemon can match the session to a window.

use crate::model::{ClaudePrompt, ClaudeSession, ClaudeState, ClaudeTool, Window};
use crate::{paths, procs};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::path::PathBuf;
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
    // Keep a one-line gist of the prompt and tool call; drop the bulky rest.
    if let Some(p) = obj.get("prompt").and_then(Value::as_str).and_then(|p| gist(p, 160)) {
        obj.insert("prompt_gist".into(), json!(p));
    }
    if let (Some(tool), Some(input)) = (obj.get("tool_name").and_then(Value::as_str), obj.get("tool_input")) {
        let target = tool_target(tool, input);
        obj.insert("tool_target".into(), json!(target));
    }
    for k in ["tool_input", "tool_response", "prompt", "transcript_path"] {
        obj.remove(k);
    }
    let pids = procs::ancestors(std::process::id() as i32);
    let claude_pid = pids.iter().copied().find(|&p| procs::is_claude_pid(p));
    obj.insert("type".into(), json!("claude-hook"));
    obj.insert("pids".into(), json!(pids));
    obj.insert("claude_pid".into(), json!(claude_pid));

    let _ = tokio::time::timeout(Duration::from_millis(500), async {
        // In isolation, only the second one can be reached.
        let mut s = match UnixStream::connect(paths::shell_socket()).await {
            Ok(s) => s,
            Err(_) => UnixStream::connect(paths::claude_socket()).await?,
        };
        s.write_all(format!("{v}\n").as_bytes()).await?;
        s.shutdown().await
    })
    .await;
}

/// Rebuilds an event from an isolated program, which could say anything. Only the texts
/// are its own. The rest comes from `peer`, the process that passes its connections on
/// and runs in the terminal, so it has a single session and cannot touch others.
pub fn isolated(v: &Value, peer: i32) -> Value {
    let mut out = json!({
        "session_id": format!("isolated-{peer}"),
        "claude_pid": peer,
        "pids": std::iter::once(peer).chain(procs::ancestors(peer)).collect::<Vec<_>>(),
        "cwd": procs::cwd(peer),
    });
    for k in ["hook_event_name", "notification_type", "message", "prompt_gist", "tool_name", "tool_target"] {
        if let Some(s) = v[k].as_str() {
            out[k] = json!(plain(s, 200));
        }
    }
    out
}

/// `s` without control characters, cut to `max` chars.
fn plain(s: &str, max: usize) -> String {
    s.chars().filter(|c| !c.is_control()).take(max).collect()
}

/// First non-empty line of `s`, trimmed and cut to `max` chars.
fn gist(s: &str, max: usize) -> Option<String> {
    let line = s.lines().map(str::trim).find(|l| !l.is_empty())?;
    let mut out: String = line.chars().take(max).collect();
    if line.chars().nth(max).is_some() || s.trim().lines().nth(1).is_some() {
        out.push('…');
    }
    Some(out)
}

/// What a tool call acted on, in a few words: a file name, a command, a pattern.
fn tool_target(tool: &str, input: &Value) -> Option<String> {
    let s = |k: &str| input[k].as_str();
    let base = |p: &str| p.rsplit('/').find(|x| !x.is_empty()).unwrap_or(p).to_owned();
    let t = match tool {
        "Bash" => s("description").or(s("command")).and_then(|c| gist(c, 80)),
        "Read" | "Edit" | "Write" | "MultiEdit" => s("file_path").map(base),
        "NotebookEdit" => s("notebook_path").map(base),
        "Grep" | "Glob" => s("pattern").and_then(|p| gist(p, 60)),
        "WebFetch" => s("url").map(|u| u.split("://").nth(1).unwrap_or(u).split('/').next().unwrap_or(u).to_owned()),
        "WebSearch" => s("query").and_then(|q| gist(q, 60)),
        "Skill" => s("skill").map(String::from),
        _ => s("description").and_then(|d| gist(d, 60)),
    };
    t.filter(|t| !t.is_empty())
}

fn now() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |d| d.as_secs())
}

const MAX_PROMPTS: usize = 3;
const MAX_TOOLS: usize = 6;

#[derive(Default)]
pub struct Tracker {
    sessions: BTreeMap<String, ClaudeSession>,
    /// Where the sessions are saved, so a restarted daemon still knows them
    /// (hooks only fire when Claude does something). None in tests.
    path: Option<PathBuf>,
    /// What was last written there.
    written: String,
}

/// A session as saved: with the pids that the shell never sees.
#[derive(Serialize, Deserialize)]
struct Saved {
    #[serde(flatten)]
    session: ClaudeSession,
    claude_pid: Option<i32>,
    ancestors: Vec<i32>,
}

impl Tracker {
    /// The sessions an earlier daemon saved at `path`, minus those whose
    /// claude has exited since (or that never had a known pid).
    pub fn load(path: PathBuf) -> Self {
        let saved: Vec<Saved> = std::fs::read(&path)
            .ok()
            .and_then(|b| serde_json::from_slice(&b).ok())
            .unwrap_or_default();
        let sessions = saved
            .into_iter()
            .filter(|s| s.claude_pid.is_some())
            .map(|s| {
                let session = ClaudeSession { claude_pid: s.claude_pid, ancestors: s.ancestors, ..s.session };
                (session.session_id.clone(), session)
            })
            .collect();
        let mut t = Self { sessions, path: Some(path), written: String::new() };
        t.prune();
        t.save();
        t
    }

    /// Write the sessions out if they changed since the last write.
    pub fn save(&mut self) {
        let Some(path) = &self.path else { return };
        let saved: Vec<Saved> = self
            .sessions
            .values()
            .map(|s| Saved { session: s.clone(), claude_pid: s.claude_pid, ancestors: s.ancestors.clone() })
            .collect();
        let Ok(json) = serde_json::to_string(&saved) else { return };
        if json == self.written {
            return;
        }
        let tmp = path.with_extension("tmp");
        if std::fs::write(&tmp, &json).and_then(|()| std::fs::rename(&tmp, path)).is_ok() {
            self.written = json;
        }
    }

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
            prompts: Vec::new(),
            tools: Vec::new(),
            turn_start: None,
            turn_tools: 0,
            waited: 0,
            claude_pid: None,
            ancestors: Vec::new(),
        });
        let t = now();
        match event {
            "UserPromptSubmit" => {
                s.turn_start = Some(t);
                s.turn_tools = 0;
                if let Some(p) = v["prompt_gist"].as_str() {
                    s.prompts.insert(0, ClaudePrompt { text: p.to_owned(), at: t });
                    s.prompts.truncate(MAX_PROMPTS);
                }
            }
            "PostToolUse" => {
                s.turn_tools += 1;
                let tool = v["tool_name"].as_str().unwrap_or("tool");
                // mcp__server__tool → tool
                let tool = tool.strip_prefix("mcp__").map_or(tool, |r| r.rsplit("__").next().unwrap_or(r));
                s.tools.insert(0, ClaudeTool {
                    tool: tool.to_owned(),
                    target: v["tool_target"].as_str().map(String::from),
                    at: t,
                });
                s.tools.truncate(MAX_TOOLS);
            }
            _ => {}
        }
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
                if s.state == ClaudeState::Waiting {
                    s.waited += t.saturating_sub(s.since);
                }
                s.state = state;
                s.since = t;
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

    #[test]
    fn sessions_survive_a_restart() {
        let dir = std::env::temp_dir().join(format!("qa-claude-test-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join("claude-sessions.json");
        let _ = std::fs::remove_file(&path);

        let mut t = Tracker::load(path.clone());
        let me = std::process::id() as i32;
        t.apply(&ev("UserPromptSubmit", json!({"claude_pid": me, "prompt_gist": "fix it"})));
        // A session whose claude has exited, and one with no known pid.
        t.apply(&json!({"session_id": "gone", "hook_event_name": "Stop", "claude_pid": i32::MAX}));
        t.apply(&json!({"session_id": "nopid", "hook_event_name": "Stop"}));
        t.save();

        let t = Tracker::load(path.clone());
        let w = Window { id: 9, pid: Some(50), ..Default::default() };
        let ss = t.sessions(&[&w]);
        assert_eq!(ss.len(), 1);
        let s = &ss[0];
        assert_eq!((s.session_id.as_str(), s.state, s.window_id), ("s1", ClaudeState::Working, Some(9)));
        assert_eq!((s.claude_pid, s.prompts[0].text.as_str()), (Some(me), "fix it"));
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn prompts_and_tools() {
        let mut t = Tracker::default();
        t.apply(&ev("UserPromptSubmit", json!({"prompt_gist": "fix the bar"})));
        for i in 0..8 {
            t.apply(&ev("PostToolUse", json!({"tool_name": "Read", "tool_target": format!("f{i}.rs")})));
        }
        t.apply(&ev("PostToolUse", json!({"tool_name": "mcp__easel__chart"})));
        let s = &t.sessions(&[])[0];
        assert_eq!(s.prompts[0].text, "fix the bar");
        assert_eq!(s.turn_tools, 9);
        assert_eq!(s.tools.len(), MAX_TOOLS);
        assert_eq!((s.tools[0].tool.as_str(), s.tools[0].target.as_deref()), ("chart", None));
        assert_eq!(s.tools[1].target.as_deref(), Some("f7.rs"));

        t.apply(&ev("UserPromptSubmit", json!({"prompt_gist": "now the dock"})));
        let s = &t.sessions(&[])[0];
        assert_eq!((s.prompts.len(), s.prompts[0].text.as_str(), s.turn_tools), (2, "now the dock", 0));
    }

    #[test]
    fn waits_accumulate() {
        let mut t = Tracker::default();
        t.apply(&ev("Notification", json!({"notification_type": "permission_prompt"})));
        t.sessions.get_mut("s1").unwrap().since -= 90;
        t.apply(&ev("PostToolUse", json!({})));
        assert_eq!(t.sessions(&[])[0].waited, 90);
    }

    #[test]
    fn isolated_events_only_bring_texts() {
        let me = std::process::id() as i32;
        let v = isolated(
            &json!({"session_id": "s1", "hook_event_name": "Notification", "notification_type": "permission_prompt",
                    "message": format!("a\u{1b}[2Jb\n{}", "x".repeat(500)), "cwd": "/etc", "pids": [1], "claude_pid": 1,
                    "tool_name": ["no text"], "type": "suspend"}),
            me,
        );
        assert_eq!(v["session_id"], format!("isolated-{me}"));
        assert_eq!((&v["claude_pid"], &v["pids"][0]), (&json!(me), &json!(me)));
        assert_eq!(v["cwd"], json!(std::env::current_dir().unwrap()));
        let message = v["message"].as_str().unwrap();
        assert!(message.starts_with("a[2Jbxx") && message.chars().count() == 200, "{message}");
        assert!(v.get("tool_name").is_none() && v.get("type").is_none());

        // It neither changes nor ends the sessions of others.
        let mut t = Tracker::default();
        t.apply(&ev("UserPromptSubmit", json!({})));
        t.apply(&v);
        assert_eq!(t.sessions(&[]).len(), 2);
        t.apply(&isolated(&json!({"session_id": "s1", "hook_event_name": "SessionEnd"}), me));
        assert_eq!(t.sessions(&[])[0].session_id, "s1");
        // Whatever is not an object has no texts.
        t.apply(&isolated(&json!([1]), me));
    }

    #[test]
    fn gists() {
        assert_eq!(gist("\n  hello  \nworld", 80).as_deref(), Some("hello…"));
        assert_eq!(gist("abcdef", 3).as_deref(), Some("abc…"));
        assert_eq!(gist("  \n ", 3), None);
        let i = json!({"file_path": "/a/b/c.rs", "command": "ls -la", "url": "https://x.org/p?q"});
        assert_eq!(tool_target("Edit", &i).as_deref(), Some("c.rs"));
        assert_eq!(tool_target("Bash", &i).as_deref(), Some("ls -la"));
        assert_eq!(tool_target("WebFetch", &i).as_deref(), Some("x.org"));
        assert_eq!(tool_target("Unknown", &i), None);
    }
}
