use serde::{Deserialize, Serialize};

/// A niri toplevel window (subset of niri's IPC `Window`).
#[derive(Debug, Clone, Default, Serialize, Deserialize, PartialEq)]
pub struct Window {
    pub id: u64,
    #[serde(default)]
    pub title: Option<String>,
    #[serde(default)]
    pub app_id: Option<String>,
    #[serde(default)]
    pub pid: Option<i32>,
    #[serde(default)]
    pub workspace_id: Option<u64>,
    #[serde(default)]
    pub is_focused: bool,
}

/// A niri workspace (subset of niri's IPC `Workspace`).
#[derive(Debug, Clone, Default, Serialize, Deserialize, PartialEq)]
pub struct Workspace {
    pub id: u64,
    #[serde(default)]
    pub idx: u32,
    #[serde(default)]
    pub name: Option<String>,
    #[serde(default)]
    pub output: Option<String>,
    #[serde(default)]
    pub is_active: bool,
    #[serde(default)]
    pub is_focused: bool,
    #[serde(default)]
    pub is_urgent: bool,
    #[serde(default)]
    pub active_window_id: Option<u64>,
}

/// What the browser extension reports about the active tab.
#[derive(Debug, Clone, Default, Serialize, Deserialize, PartialEq)]
pub struct BrowserCtx {
    #[serde(default)]
    pub url: Option<String>,
    #[serde(default)]
    pub title: Option<String>,
    #[serde(default)]
    pub audible: bool,
    #[serde(default)]
    pub muted: bool,
}

#[derive(Debug, Clone, Copy, Serialize, PartialEq, Eq)]
#[serde(rename_all = "kebab-case")]
pub enum Kind {
    Idle,
    Claude,
    Coding,
    Terminal,
    Video,
    Email,
    Chat,
    Browsing,
    Generic,
}

#[derive(Debug, Clone, Serialize, PartialEq)]
pub struct Activity {
    pub kind: Kind,
    /// Short human label, e.g. "YouTube", "Claude Code".
    pub label: String,
    /// Longer context, e.g. the video or window title.
    pub detail: Option<String>,
}

impl Activity {
    pub fn new(kind: Kind, label: impl Into<String>, detail: Option<String>) -> Self {
        Self { kind, label: label.into(), detail }
    }
}

/// The full state pushed to shell clients, one JSON object per line.
#[derive(Debug, Clone, Serialize, PartialEq)]
pub struct Snapshot {
    #[serde(rename = "type")]
    pub ty: &'static str,
    pub activity: Activity,
    pub focused: Option<Window>,
    pub browser: Option<BrowserCtx>,
    pub workspaces: Vec<Workspace>,
}
