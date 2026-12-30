use std::path::PathBuf;

pub fn runtime_dir() -> PathBuf {
    std::env::var_os("XDG_RUNTIME_DIR")
        .map(PathBuf::from)
        .unwrap_or_else(std::env::temp_dir)
        .join("quickadapt")
}

/// Socket the Quickshell shell (and CLI) connects to: receives state, sends commands.
pub fn shell_socket() -> PathBuf {
    runtime_dir().join("daemon.sock")
}

/// Socket the browser native-messaging host connects to.
pub fn browser_socket() -> PathBuf {
    runtime_dir().join("browser.sock")
}

/// Socket for hooks of isolated Claude Code sessions. It only takes hook events, and tells nothing.
pub fn claude_socket() -> PathBuf {
    runtime_dir().join("claude.sock")
}

/// User config: `$XDG_CONFIG_HOME/quickadapt`, shared with the shell.
pub fn config_dir() -> PathBuf {
    std::env::var_os("XDG_CONFIG_HOME")
        .map(PathBuf::from)
        .or_else(|| std::env::var_os("HOME").map(|h| PathBuf::from(h).join(".config")))
        .unwrap_or_else(std::env::temp_dir)
        .join("quickadapt")
}
