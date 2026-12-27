//! Unix-socket servers. Protocol: newline-delimited JSON both ways.
//!
//! shell socket:   daemon -> client  {"type":"state", ...} on every change (first one on connect)
//!                 daemon -> client  {"type":"login","event":"lock|unlock|sleep|wake"}
//!                 client -> daemon  {"type":"browser-command","command":"toggle-media"} etc.
//!                 client -> daemon  {"type":"locked"} (the screen is), {"type":"suspend"}
//! browser socket: host -> daemon    {"type":"tab","url":..,"title":..,"audible":..,"muted":..}
//!                 daemon -> host    browser-command messages from the shell

use crate::core::Event;
use crate::login1::Request;
use crate::model::BrowserCtx;
use anyhow::{bail, Result};
use serde_json::Value;
use std::path::Path;
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::Duration;
use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader};
use tokio::net::UnixListener;
use tokio::sync::{broadcast, mpsc, watch};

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
