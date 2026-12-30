//! Unix-socket servers. Protocol: newline-delimited JSON both ways.
//!
//! shell socket:   daemon -> client  {"type":"state", ...} on every change (first one on connect)
//!                 daemon -> client  {"type":"login","event":"lock|unlock|sleep|wake"}
//!                 client -> daemon  {"type":"browser-command","command":"toggle-media"} etc.
//!                 client -> daemon  {"type":"locked"} (the screen is), {"type":"suspend"}
//! browser socket: host -> daemon    {"type":"tab","url":..,"title":..,"audible":..,"muted":..}
//!                 daemon -> host    browser-command messages from the shell
//! claude socket:  hook -> daemon    {"type":"claude-hook", ...} from isolated programs, and never anything back

use crate::claude;
use crate::core::Event;
use crate::login1::Request;
use crate::model::BrowserCtx;
use anyhow::{bail, Result};
use serde_json::Value;
use std::path::Path;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::Arc;
use std::time::Duration;
use tokio::io::{AsyncBufReadExt, AsyncReadExt, AsyncWriteExt, BufReader};
use tokio::net::{UnixListener, UnixStream};
use tokio::sync::{broadcast, mpsc, watch, Semaphore};

pub fn bind(path: &Path) -> Result<UnixListener> {
    if path.exists() {
        if std::os::unix::net::UnixStream::connect(path).is_ok() {
            bail!("{} is in use: is quickadaptd already running?", path.display());
        }
        std::fs::remove_file(path)?;
    }
    Ok(UnixListener::bind(path)?)
}

pub async fn serve_shell(
    listener: UnixListener,
    state: watch::Sender<String>,
    login: broadcast::Sender<String>,
    requests: mpsc::Sender<Request>,
    tx: mpsc::Sender<Event>,
) {
    loop {
        let stream = match listener.accept().await {
            Ok((s, _)) => s,
            Err(e) => {
                eprintln!("quickadaptd: accept: {e}");
                tokio::time::sleep(Duration::from_millis(500)).await;
                continue;
            }
        };
        let mut login_rx = login.subscribe();
        let requests = requests.clone();
        let mut rx = state.subscribe();
        let tx = tx.clone();
        tokio::spawn(async move {
            let (r, mut w) = stream.into_split();
            let mut lines = BufReader::new(r).lines();
            rx.mark_changed();
            // Fire-and-forget clients (claude-hook, `send`) close before reading;
            // a failed write must not stop us reading what they sent.
            let mut writable = true;
            loop {
                tokio::select! {
                    ch = rx.changed(), if writable => {
                        if ch.is_err() { writable = false; continue }
                        let s = rx.borrow_and_update().clone();
                        if s.is_empty() { continue }
                        if w.write_all(format!("{s}\n").as_bytes()).await.is_err() { writable = false }
                    }
                    ev = login_rx.recv(), if writable => match ev {
                        Ok(e) => if w.write_all(format!("{e}\n").as_bytes()).await.is_err() { writable = false },
                        Err(broadcast::error::RecvError::Lagged(_)) => continue,
                        Err(_) => writable = false,
                    },
                    line = lines.next_line() => match line {
                        Ok(Some(l)) => {
                            let Ok(v) = serde_json::from_str::<Value>(&l) else { continue };
                            if v["type"] == "browser-command" {
                                let _ = tx.send(Event::BrowserCommand(v)).await;
                            } else if v["type"] == "claude-hook" {
                                let _ = tx.send(Event::ClaudeHook(v)).await;
                            } else if v["type"] == "term-colors" {
                                let _ = tx.send(Event::TermColors(v)).await;
                            } else if v["type"] == "locked" {
                                let _ = requests.send(Request::Locked).await;
                            } else if v["type"] == "suspend" {
                                let _ = requests.send(Request::Suspend).await;
                            }
                        }
                        _ => break,
                    }
                }
            }
        });
    }
}

pub async fn serve_browser(listener: UnixListener, cmds: broadcast::Sender<String>, tx: mpsc::Sender<Event>) {
    static NEXT: AtomicU64 = AtomicU64::new(1);
    loop {
        let stream = match listener.accept().await {
            Ok((s, _)) => s,
            Err(e) => {
                eprintln!("quickadaptd: accept: {e}");
                tokio::time::sleep(Duration::from_millis(500)).await;
                continue;
            }
        };
        let conn = NEXT.fetch_add(1, Ordering::Relaxed);
        let mut cmd_rx = cmds.subscribe();
        let tx = tx.clone();
        tokio::spawn(async move {
            let (r, mut w) = stream.into_split();
            let mut lines = BufReader::new(r).lines();
            loop {
                tokio::select! {
                    cmd = cmd_rx.recv() => match cmd {
                        Ok(c) => if w.write_all(format!("{c}\n").as_bytes()).await.is_err() { break },
                        Err(broadcast::error::RecvError::Lagged(_)) => continue,
                        Err(_) => break,
                    },
                    line = lines.next_line() => match line {
                        Ok(Some(l)) => {
                            let Ok(v) = serde_json::from_str::<Value>(&l) else { continue };
                            if v["type"] == "tab" {
                                if let Ok(ctx) = serde_json::from_value::<BrowserCtx>(v) {
                                    let _ = tx.send(Event::Browser { conn, ctx }).await;
                                }
                            }
                        }
                        _ => break,
                    }
                }
            }
            let _ = tx.send(Event::BrowserGone { conn }).await;
        });
    }
}

const MAX_HOOKS: usize = 16;
const MAX_HOOK_BYTES: u64 = 64 * 1024;

/// Takes hook events of isolated programs, one per connection. Nobody there is trusted, so
/// they learn nothing, and `claude::isolated` decides what counts.
pub async fn serve_hooks(listener: UnixListener, tx: mpsc::Sender<Event>) {
    let free = Arc::new(Semaphore::new(MAX_HOOKS));
    loop {
        let Ok(permit) = free.clone().acquire_owned().await else { return };
        let stream = match listener.accept().await {
            Ok((s, _)) => s,
            Err(e) => {
                eprintln!("quickadaptd: accept: {e}");
                tokio::time::sleep(Duration::from_millis(500)).await;
                continue;
            }
        };
        let tx = tx.clone();
        tokio::spawn(async move {
            let _permit = permit;
            if let Ok(Some(v)) = tokio::time::timeout(Duration::from_secs(1), read_hook(stream)).await {
                let _ = tx.send(Event::ClaudeHook(v)).await;
            }
        });
    }
}

async fn read_hook(stream: UnixStream) -> Option<Value> {
    let peer = stream.peer_cred().ok()?.pid()?;
    let mut line = String::new();
    BufReader::new(stream.take(MAX_HOOK_BYTES)).read_line(&mut line).await.ok()?;
    let v: Value = serde_json::from_str(&line).ok()?;
    (v["type"] == "claude-hook").then(|| claude::isolated(&v, peer))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn the_hook_socket_only_takes_hooks() {
        let path = std::env::temp_dir().join(format!("qa-hook-test-{}.sock", std::process::id()));
        let (tx, mut rx) = mpsc::channel(8);
        tokio::spawn(serve_hooks(bind(&path).unwrap(), tx));
        let long = format!(r#"{{"type":"claude-hook","message":"{}"}}"#, "x".repeat(MAX_HOOK_BYTES as usize));
        for refused in [r#"{"type":"suspend"}"#, r#"{"type":"browser-command","command":"x"}"#, "nonsense", &long] {
            let mut s = UnixStream::connect(&path).await.unwrap();
            let _ = s.write_all(format!("{refused}\n").as_bytes()).await;
            let mut answer = Vec::new();
            let _ = s.read_to_end(&mut answer).await;
            assert!(answer.is_empty());
        }
        let mut s = UnixStream::connect(&path).await.unwrap();
        s.write_all(b"{\"type\":\"claude-hook\",\"session_id\":\"other\",\"hook_event_name\":\"Stop\"}\n").await.unwrap();
        let Some(Event::ClaudeHook(v)) = rx.recv().await else { panic!("no hook") };
        assert_eq!(v["session_id"], format!("isolated-{}", std::process::id()));
        assert_eq!(v["hook_event_name"], "Stop");
        assert!(rx.try_recv().is_err());
        std::fs::remove_file(&path).unwrap();
    }
}
