//! /proc process-tree inspection, used to spot Claude Code inside a terminal.

use std::collections::HashMap;
use std::fs;

struct Proc {
    ppid: i32,
    comm: String,
    argv0: String,
}

fn read_proc(pid: i32) -> Option<Proc> {
    let stat = fs::read_to_string(format!("/proc/{pid}/stat")).ok()?;
    // "pid (comm) state ppid ..." — comm may contain spaces/parens, so split on the last ')'.
    let (open, close) = (stat.find('(')?, stat.rfind(')')?);
    let comm = stat[open + 1..close].to_owned();
    let ppid = stat[close + 1..].split_whitespace().nth(1)?.parse().ok()?;
    let argv0 = fs::read(format!("/proc/{pid}/cmdline"))
        .ok()
        .and_then(|b| b.split(|&c| c == 0).next().map(|s| String::from_utf8_lossy(s).into_owned()))
        .unwrap_or_default();
    Some(Proc { ppid, comm, argv0 })
}

fn snapshot() -> HashMap<i32, Proc> {
    let Ok(dir) = fs::read_dir("/proc") else { return HashMap::new() };
    dir.flatten()
        .filter_map(|e| e.file_name().to_str()?.parse::<i32>().ok())
        .filter_map(|pid| Some((pid, read_proc(pid)?)))
        .collect()
}

/// Parent chain of `pid` (excluding itself), nearest first, stopping at init.
pub fn ancestors(pid: i32) -> Vec<i32> {
    let mut out = Vec::new();
    let mut cur = pid;
    while let Some(p) = read_proc(cur) {
        if p.ppid <= 1 || out.len() > 64 {
            break;
        }
        out.push(p.ppid);
        cur = p.ppid;
    }
    out
}

pub fn is_claude_pid(pid: i32) -> bool {
    read_proc(pid).is_some_and(|p| is_claude(&p))
}

/// The current folder of a process, if it can be seen.
pub fn cwd(pid: i32) -> Option<String> {
    fs::read_link(format!("/proc/{pid}/cwd")).ok()?.into_os_string().into_string().ok()
}

pub fn alive(pid: i32) -> bool {
    fs::metadata(format!("/proc/{pid}")).is_ok()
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
