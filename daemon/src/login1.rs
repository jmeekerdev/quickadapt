//! The login manager: systemd-logind, or any service with the same interface.
//!
//! Passes lock and unlock requests on to the shell, suspends the machine, and
//! holds sleep back until the shell has locked the screen.

use anyhow::{Context, Result};
use futures_util::StreamExt;
use std::time::Duration;
use tokio::sync::{broadcast, mpsc};
use zbus::zvariant::{OwnedFd, OwnedObjectPath};
use zbus::{proxy, Connection};

const RETRY: Duration = Duration::from_secs(5);

/// What the shell asks for.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Request {
    Suspend,
    /// The compositor has confirmed the lock, so the machine may sleep.
    Locked,
}

#[proxy(
    interface = "org.freedesktop.login1.Manager",
    default_service = "org.freedesktop.login1",
    default_path = "/org/freedesktop/login1",
    gen_blocking = false
)]
trait Manager {
    fn get_session(&self, id: &str) -> zbus::Result<OwnedObjectPath>;
    fn suspend(&self, interactive: bool) -> zbus::Result<()>;
    fn inhibit(&self, what: &str, who: &str, why: &str, mode: &str) -> zbus::Result<OwnedFd>;
    #[zbus(signal)]
    fn prepare_for_sleep(&self, start: bool) -> zbus::Result<()>;
}

#[proxy(
    interface = "org.freedesktop.login1.Session",
    default_service = "org.freedesktop.login1",
    gen_blocking = false
)]
trait Session {
    #[zbus(signal)]
    fn lock(&self) -> zbus::Result<()>;
    #[zbus(signal)]
    fn unlock(&self) -> zbus::Result<()>;
}

/// Runs for as long as the daemon does, and connects again if the login manager goes away.
pub async fn run(events: broadcast::Sender<String>, mut requests: mpsc::Receiver<Request>) {
    loop {
        if let Err(e) = follow(&events, &mut requests).await {
            eprintln!("quickadaptd: login manager: {e:#}");
        }
        tokio::time::sleep(RETRY).await;
    }
}

async fn follow(events: &broadcast::Sender<String>, requests: &mut mpsc::Receiver<Request>) -> Result<()> {
    let bus = Connection::system().await.context("system bus")?;
    let manager = ManagerProxy::new(&bus).await?;
    // The daemon may run outside of the session; "auto" then means the user's graphical one.
    let path = manager.get_session("auto").await.context("find the session")?;
    let session = SessionProxy::new(&bus, path).await?;
    let mut lock = session.receive_lock().await?;
    let mut unlock = session.receive_unlock().await?;
    let mut sleep = manager.receive_prepare_for_sleep().await?;
    let mut hold = hold_sleep(&manager).await;
    loop {
        tokio::select! {
            s = lock.next() => { s.context("disconnected")?; tell(events, "lock"); }
            s = unlock.next() => { s.context("disconnected")?; tell(events, "unlock"); }
            s = sleep.next() => {
                if s.context("disconnected")?.args()?.start {
                    // Without a shell, nobody could lock the screen.
                    if !tell(events, "sleep") { hold = None; }
                } else {
                    hold = hold_sleep(&manager).await;
                    tell(events, "wake");
                }
            }
            r = requests.recv() => match r.context("the daemon is ending")? {
                Request::Locked => hold = None,
                Request::Suspend => {
                    if hold.is_none() { hold = hold_sleep(&manager).await; }
                    if let Err(e) = manager.suspend(false).await { eprintln!("quickadaptd: suspend: {e}"); }
                }
            }
        }
    }
}

/// Delays sleep until the returned file is closed, or the login manager's own limit is reached.
async fn hold_sleep(manager: &ManagerProxy<'_>) -> Option<OwnedFd> {
    match manager.inhibit("sleep", "quickAdapt", "Lock the screen before sleep", "delay").await {
        Ok(fd) => Some(fd),
        Err(e) => {
            eprintln!("quickadaptd: cannot delay sleep: {e}");
            None
        }
    }
}

/// Returns whether anyone listens.
fn tell(events: &broadcast::Sender<String>, event: &str) -> bool {
    events.send(serde_json::json!({ "type": "login", "event": event }).to_string()).is_ok()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn shell_gets_events_as_messages() {
        let (tx, mut rx) = broadcast::channel(4);
        assert!(tell(&tx, "sleep"));
        let v: serde_json::Value = serde_json::from_str(&rx.try_recv().unwrap()).unwrap();
        assert_eq!((v["type"].as_str(), v["event"].as_str()), (Some("login"), Some("sleep")));
        drop(rx);
        assert!(!tell(&tx, "sleep"));
    }
}
