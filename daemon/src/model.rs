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
    #[serde(default)]
    pub is_floating: bool,
    /// Where niri placed it; used to tell which side of the screen it is on.
    #[serde(default, skip_serializing)]
    pub layout: Option<WindowLayout>,
}

/// niri's `WindowLayout`: a tiled window's column and size, or a floating
/// window's position in the workspace view.
#[derive(Debug, Clone, Default, Serialize, Deserialize, PartialEq)]
pub struct WindowLayout {
    #[serde(default)]
    pub pos_in_scrolling_layout: Option<(usize, usize)>,
    #[serde(default)]
    pub tile_size: (f64, f64),
    #[serde(default)]
    pub tile_pos_in_workspace_view: Option<(f64, f64)>,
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

#[derive(Debug, Clone, Copy, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "kebab-case")]
pub enum Kind {
    Idle,
    Claude,
    Coding,
    Terminal,
    Video,
    Email,
    Chat,
    Meeting,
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
    /// Index of the user rule (rules.json) that matched, if one did.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub rule: Option<usize>,
}

impl Activity {
    pub fn new(kind: Kind, label: impl Into<String>, detail: Option<String>) -> Self {
        Self { kind, label: label.into(), detail, rule: None }
    }
}

#[derive(Debug, Clone, Copy, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "kebab-case")]
pub enum ClaudeState {
    Idle,
    Working,
    /// Blocked on the user: permission prompt or question.
    Waiting,
}

/// A Claude Code session, tracked via its hooks.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct ClaudeSession {
    pub session_id: String,
    pub state: ClaudeState,
    pub cwd: Option<String>,
    /// Basename of cwd, for display.
    pub project: Option<String>,
    /// Notification text while waiting.
    pub message: Option<String>,
    /// niri window hosting the session, if one could be matched.
    pub window_id: Option<u64>,
    /// Unix seconds when `state` last changed.
    pub since: u64,
    /// Recent prompts, newest first.
    pub prompts: Vec<ClaudePrompt>,
    /// Recent tool calls, newest first.
    pub tools: Vec<ClaudeTool>,
    /// When the current (or last) turn began, and how many tools it has run.
    pub turn_start: Option<u64>,
    pub turn_tools: u32,
    /// Seconds spent blocked on the user in finished waits (add `now - since`
    /// while `state` is waiting).
    pub waited: u64,
    #[serde(skip)]
    pub claude_pid: Option<i32>,
    #[serde(skip)]
    pub ancestors: Vec<i32>,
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
    pub claude: Vec<ClaudeSession>,
    /// Which half of its screen the focused window is in: "left" or "right".
    pub focus_side: Option<&'static str>,
}

/// A prompt the user sent, trimmed to its first line.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct ClaudePrompt {
    pub text: String,
    pub at: u64,
}

/// A finished tool call: its name and a short target (file, command, pattern).
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct ClaudeTool {
    pub tool: String,
    pub target: Option<String>,
    pub at: u64,
}
