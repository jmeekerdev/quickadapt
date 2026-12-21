//! Firefox native-messaging host: bridges the extension's stdio
//! (u32 native-endian length + JSON) to the daemon's browser socket (JSON lines).

use crate::paths;
use anyhow::Result;
use serde_json::Value;
use std::time::Duration;
use tokio::io::{AsyncBufReadExt, AsyncReadExt, AsyncWriteExt, BufReader};
use tokio::net::UnixStream;
use tokio::sync::mpsc;

pub async fn run() -> Result<()> {
    // extension <- host
    let (to_ext, mut to_ext_rx) = mpsc::channel::<String>(64);
    tokio::spawn(async move {
        let mut out = tokio::io::stdout();
        while let Some(msg) = to_ext_rx.recv().await {
            let ok = out.write_all(&(msg.len() as u32).to_ne_bytes()).await.is_ok()
                && out.write_all(msg.as_bytes()).await.is_ok()
                && out.flush().await.is_ok();
            if !ok {
                break;
            }
        }
    });

    // extension -> host (normalised to single-line JSON)
    let (from_ext_tx, mut from_ext) = mpsc::channel::<String>(64);
    tokio::spawn(async move {
        let mut inp = tokio::io::stdin();
        loop {
            let mut len = [0u8; 4];
            if inp.read_exact(&mut len).await.is_err() {
                break;
            }
            let mut buf = vec![0u8; u32::from_ne_bytes(len) as usize];
            if inp.read_exact(&mut buf).await.is_err() {
                break;
            }
            let Ok(v) = serde_json::from_slice::<Value>(&buf) else { continue };
            if from_ext_tx.send(v.to_string()).await.is_err() {
                break;
            }
        }
    });

    loop {
        let Ok(stream) = UnixStream::connect(paths::browser_socket()).await else {
            // Daemon not up yet: discard extension messages until it is; we ask
            // for a resync once connected.
            tokio::select! {
                msg = from_ext.recv() => if msg.is_none() { return Ok(()) },
                _ = tokio::time::sleep(Duration::from_secs(1)) => {}
            }
            continue;
        };
        let (r, mut w) = stream.into_split();
        let mut lines = BufReader::new(r).lines();
        let _ = to_ext.send(r#"{"type":"resync"}"#.to_owned()).await;
        loop {
            tokio::select! {
                msg = from_ext.recv() => match msg {
                    None => return Ok(()),
                    Some(m) => if w.write_all(format!("{m}\n").as_bytes()).await.is_err() { break },
                },
                line = lines.next_line() => match line {
                    Ok(Some(l)) => { let _ = to_ext.send(l).await; }
                    _ => break,
                }
            }
        }
    }
}
