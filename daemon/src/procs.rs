//! /proc process-tree inspection, used to spot Claude Code inside a terminal.

use std::collections::HashMap;
use std::fs;

struct Proc {
    ppid: i32,
    comm: String,
    argv0: String,
}

fn snapshot() -> HashMap<i32, Proc> {
    let mut out = HashMap::new();
    let Ok(dir) = fs::read_dir("/proc") else { return out };
    for entry in dir.flatten() {
        let Some(pid) = entry.file_name().to_str().and_then(|s| s.parse::<i32>().ok()) else {
            continue;
        };
        let Ok(stat) = fs::read_to_string(format!("/proc/{pid}/stat")) else { continue };
        // "pid (comm) state ppid ..." — comm may contain spaces/parens, so split on the last ')'.
        let (Some(open), Some(close)) = (stat.find('('), stat.rfind(')')) else { continue };
        let comm = stat[open + 1..close].to_owned();
        let Some(ppid) = stat[close + 1..]
            .split_whitespace()
            .nth(1)
            .and_then(|s| s.parse().ok())
        else {
            continue;
        };
        let argv0 = fs::read(format!("/proc/{pid}/cmdline"))
            .ok()
            .and_then(|b| b.split(|&c| c == 0).next().map(|s| String::from_utf8_lossy(s).into_owned()))
            .unwrap_or_default();
        out.insert(pid, Proc { ppid, comm, argv0 });
    }
    out
}

/// Normalise a program name: basename, and undo NixOS `.foo-wrapped` wrapping.
fn program_name(s: &str) -> &str {
    let base = s.rsplit('/').next().unwrap_or(s);
    let base = base.strip_prefix('.').unwrap_or(base);
    base.strip_suffix("-wrapped").unwrap_or(base)
}

fn is_claude(p: &Proc) -> bool {
    program_name(&p.comm) == "claude" || program_name(&p.argv0) == "claude"
}

/// Terminal helper processes that are not user sessions.
fn is_helper(p: &Proc) -> bool {
    matches!(program_name(&p.comm), "kitten" | "foot-server")
}

#[derive(Debug, PartialEq, Eq)]
pub enum ClaudeInTerminal {
    Yes,
    No,
    /// Claude runs under this terminal process, but the terminal hosts several
    /// sessions (e.g. single-instance kitty), so we can't tell which window.
    Ambiguous,
}

pub fn claude_under(root: i32) -> ClaudeInTerminal {
    let procs = snapshot();
    let mut children: HashMap<i32, Vec<i32>> = HashMap::new();
    for (&pid, p) in &procs {
        children.entry(p.ppid).or_default().push(pid);
    }
    let sessions: Vec<i32> = children
        .get(&root)
        .map(|c| c.iter().copied().filter(|pid| !is_helper(&procs[pid])).collect())
        .unwrap_or_default();

    let mut stack = sessions.clone();
    let mut found = false;
    while let Some(pid) = stack.pop() {
        if procs.get(&pid).is_some_and(is_claude) {
            found = true;
            break;
        }
        if let Some(c) = children.get(&pid) {
            stack.extend(c);
        }
    }
    match (found, sessions.len()) {
        (false, _) => ClaudeInTerminal::No,
        (true, 0 | 1) => ClaudeInTerminal::Yes,
        (true, _) => ClaudeInTerminal::Ambiguous,
    }
}

#[cfg(test)]
mod tests {
    use super::program_name;

    #[test]
    fn unwraps_nix_names() {
        assert_eq!(program_name(".claude-wrapped"), "claude");
        assert_eq!(program_name("/etc/profiles/per-user/x/bin/claude"), "claude");
        assert_eq!(program_name("fish"), "fish");
    }
}
