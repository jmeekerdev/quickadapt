mod claude;
mod classify;
mod rules;
mod core;
mod login1;
mod model;
mod native_host;
mod niri;
mod paths;
mod procs;
mod server;
mod side;
mod termcolors;

use anyhow::{bail, Context, Result};
use std::path::Path;
use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader};
use tokio::net::UnixStream;

const USAGE: &str = "usage: quickadaptd [daemon | state | send <json> | claude-hook | native-host]";

fn main() -> Result<()> {
    let args: Vec<String> = std::env::args().collect();
    let argv0 = args
        .first()
        .and_then(|a| Path::new(a).file_name())
        .and_then(|n| n.to_str())
        .unwrap_or_default()
        .to_owned();
    let sub = args.get(1).map(String::as_str);

    let rt = tokio::runtime::Builder::new_current_thread()
        .enable_all()
        .build()?;

    // Firefox launches native hosts as `<path> <manifest.json> <extension-id>`.
    let is_native_host = argv0 == "quickadapt-native-host"
        || sub == Some("native-host")
        || sub.is_some_and(|s| s.ends_with(".json"));
    if is_native_host {
        rt.block_on(native_host::run())?;
        std::process::exit(0);
    }

    match sub {
        None | Some("daemon") => rt.block_on(core::run_daemon()),
        Some("claude-hook") => {
            rt.block_on(claude::hook());
            Ok(())
        }
        Some("state") => rt.block_on(cli_state()),
        Some("send") => {
            let msg = args.get(2).context(USAGE)?;
            rt.block_on(cli_send(msg))
        }
        Some("-h" | "--help" | "help") => {
            println!("{USAGE}");
            Ok(())
        }
        Some(other) => bail!("unknown command {other:?}\n{USAGE}"),
    }
}

async fn cli_state() -> Result<()> {
    let stream = UnixStream::connect(paths::shell_socket())
        .await
        .context("is quickadaptd running?")?;
    let mut lines = BufReader::new(stream).lines();
    if let Some(line) = lines.next_line().await? {
        println!("{line}");
    }
    Ok(())
}

async fn cli_send(msg: &str) -> Result<()> {
    let v: serde_json::Value = serde_json::from_str(msg).context("message must be JSON")?;
    let mut stream = UnixStream::connect(paths::shell_socket())
        .await
        .context("is quickadaptd running?")?;
    stream.write_all(format!("{v}\n").as_bytes()).await?;
    stream.shutdown().await?;
    Ok(())
}
