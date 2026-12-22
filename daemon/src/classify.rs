//! Turns the focused window + browser context into an `Activity`.

use crate::model::{Activity, BrowserCtx, Kind, Window};
use crate::procs::{self, ClaudeInTerminal};
use crate::rules::{Rules, Subject};

const TERMINALS: &[&str] = &[
    "kitty",
    "foot",
    "footclient",
    "alacritty",
    "com.mitchellh.ghostty",
    "org.wezfurlong.wezterm",
    "org.gnome.console",
    "org.gnome.ptyxis",
    "konsole",
];
const BROWSERS: &[&str] = &["firefox", "org.mozilla.firefox", "firefox-esr", "librewolf"];

/// `has_claude_session`: a hook-reported Claude Code session lives in this window.
/// `rules`: the user's own rules, checked before the built-in ones (but after
/// a Claude session, which always wins in its window).
pub fn classify(
    focused: Option<&Window>,
    browser: Option<&BrowserCtx>,
    has_claude_session: bool,
    rules: &Rules,
) -> Activity {
    let Some(w) = focused else {
        return Activity::new(Kind::Idle, "Desktop", None);
    };
    let app = w.app_id.as_deref().unwrap_or("").to_ascii_lowercase();
    let title = w.title.clone();

    if has_claude_session && !BROWSERS.contains(&app.as_str()) {
        return Activity::new(Kind::Claude, "Claude Code", title);
    }

    let is_browser = BROWSERS.contains(&app.as_str());
    let url = browser.filter(|_| is_browser).and_then(|b| b.url.as_deref());
    let host = url.and_then(host_of);
    let path = url.and_then(path_of);
    let subject = Subject {
        app: &app,
        title: title.as_deref(),
        site: is_browser.then(|| (host.as_deref().unwrap_or(""), path.as_deref().unwrap_or("/"))),
        tab_title: browser.filter(|_| is_browser).and_then(|b| b.title.as_deref()),
    };
    if let Some(a) = rules.classify(&subject) {
        return a;
    }

    if app == "claude" || app.starts_with("claude-") || app == "com.anthropic.claude" {
        return Activity::new(Kind::Claude, "Claude", title);
    }
    if BROWSERS.contains(&app.as_str()) {
        return classify_browser(browser, title);
    }
    if TERMINALS.contains(&app.as_str()) {
        let claude = match w.pid.map(procs::claude_under) {
            Some(ClaudeInTerminal::Yes) => true,
            Some(ClaudeInTerminal::Ambiguous) => title.as_deref().is_some_and(claude_title),
            _ => false,
        };
        return if claude {
            Activity::new(Kind::Claude, "Claude Code", title)
        } else {
            Activity::new(Kind::Terminal, "Terminal", title)
        };
    }

    let (kind, label) = match app.as_str() {
        "code" | "code-oss" | "codium" | "vscodium" | "dev.zed.zed" | "zed" | "neovide" => {
            (Kind::Coding, "Editor")
        }
        a if a.starts_with("jetbrains-") => (Kind::Coding, "IDE"),
        "thunderbird" | "org.mozilla.thunderbird" | "org.gnome.evolution" | "geary" => {
            (Kind::Email, "Mail")
        }
        "mpv" | "vlc" | "org.videolan.vlc" | "io.github.celluloid_player.celluloid" => {
            (Kind::Video, "Video")
        }
        "zoom" | "us.zoom.zoom" => (Kind::Meeting, "Zoom"),
        "teams-for-linux" | "com.github.ismaelmartinez.teams_for_linux" => (Kind::Meeting, "Teams"),
        "discord" | "vesktop" | "slack" | "signal" | "org.telegram.desktop" => (Kind::Chat, "Chat"),
        _ => return Activity::new(Kind::Generic, w.app_id.clone().unwrap_or_default(), title),
    };
    Activity::new(kind, label, title)
}

/// Claude Code sets a title like "✳ <task>"; plain fallbacks for other setups.
fn claude_title(t: &str) -> bool {
    t.starts_with('✳') || t.to_ascii_lowercase().contains("claude")
}

fn classify_browser(b: Option<&BrowserCtx>, win_title: Option<String>) -> Activity {
    let Some(b) = b else {
        return Activity::new(Kind::Browsing, "Web", win_title);
    };
    let detail = b.title.clone().or(win_title);
    let host = b.url.as_deref().and_then(host_of).unwrap_or_default();
    let on = |d: &str| host == d || host.ends_with(&format!(".{d}"));
    let path = b.url.as_deref().and_then(path_of).unwrap_or_default();

    let (kind, label) = if on("youtube.com") || on("youtu.be") {
        (Kind::Video, "YouTube")
    } else if on("twitch.tv") {
        (Kind::Video, "Twitch")
    } else if on("netflix.com") || on("vimeo.com") || on("primevideo.com") || on("disneyplus.com") {
        (Kind::Video, "Video")
    } else if on("meet.google.com") {
        (Kind::Meeting, "Meet")
    } else if on("zoom.us") && (path.starts_with("/wc/") || path.starts_with("/j/")) {
        (Kind::Meeting, "Zoom")
    } else if on("teams.microsoft.com") || on("teams.live.com") || on("teams.cloud.microsoft") {
        (Kind::Meeting, "Teams")
    } else if on("meet.jit.si") {
        (Kind::Meeting, "Jitsi")
    } else if on("whereby.com") {
        (Kind::Meeting, "Whereby")
    } else if on("mail.google.com") {
        (Kind::Email, "Gmail")
    } else if on("outlook.live.com") || on("outlook.office.com") {
        (Kind::Email, "Outlook")
    } else if on("mail.proton.me") || on("app.fastmail.com") {
        (Kind::Email, "Mail")
    } else if on("claude.ai") {
        (Kind::Claude, "Claude")
    } else if on("github.com") || on("gitlab.com") || on("docs.rs") || on("stackoverflow.com") {
        (Kind::Coding, "Dev web")
    } else {
        return Activity::new(Kind::Browsing, if host.is_empty() { "Web".into() } else { host }, detail);
    };
    Activity::new(kind, label, detail)
}

/// The path of a URL, without query or fragment ("/" if empty).
fn path_of(url: &str) -> Option<String> {
    let rest = url.split_once("://")?.1;
    let rest = rest.split(['?', '#']).next()?;
    Some(rest.find('/').map_or("/".into(), |i| rest[i..].to_string()))
}

fn host_of(url: &str) -> Option<String> {
    let rest = url.split_once("://")?.1;
    let authority = rest.split(['/', '?', '#']).next()?;
    let host = authority.rsplit('@').next()?.split(':').next()?;
    let host = host.strip_prefix("www.").unwrap_or(host);
    (!host.is_empty()).then(|| host.to_ascii_lowercase())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn ff(url: &str) -> Activity {
        let w = Window { id: 1, app_id: Some("firefox".into()), ..Default::default() };
        let b = BrowserCtx { url: Some(url.into()), ..Default::default() };
        classify(Some(&w), Some(&b), false, &Rules::default())
    }

    #[test]
    fn browser_sites() {
        assert_eq!(ff("https://www.youtube.com/watch?v=x").kind, Kind::Video);
        assert_eq!(ff("https://mail.google.com/mail/u/0/").kind, Kind::Email);
        assert_eq!(ff("https://claude.ai/new").kind, Kind::Claude);
        let other = ff("https://example.org:8080/a");
        assert_eq!((other.kind, other.label.as_str()), (Kind::Browsing, "example.org"));
        assert_eq!(ff("https://notyoutube.com/").kind, Kind::Browsing);
        assert_eq!(ff("https://meet.google.com/abc-defg-hij").kind, Kind::Meeting);
        assert_eq!(ff("https://us02web.zoom.us/wc/123/join?x=1").kind, Kind::Meeting);
        assert_eq!(ff("https://zoom.us/pricing").kind, Kind::Browsing);
        assert_eq!(ff("https://teams.microsoft.com/v2/").label, "Teams");
    }

    #[test]
    fn idle_and_apps() {
        assert_eq!(classify(None, None, false, &Rules::default()).kind, Kind::Idle);
        let w = Window { id: 1, app_id: Some("mpv".into()), ..Default::default() };
        assert_eq!(classify(Some(&w), None, false, &Rules::default()).kind, Kind::Video);
    }

    #[test]
    fn user_rules_first() {
        let rules = Rules::parse(
            r#"[{"match":"app","pattern":"mpv","kind":"chat"},{"match":"site","pattern":"youtube.com","kind":"coding"}]"#,
        );
        let mpv = Window { id: 1, app_id: Some("mpv".into()), ..Default::default() };
        assert_eq!(classify(Some(&mpv), None, false, &rules).kind, Kind::Chat);
        // A Claude session in the window still wins.
        assert_eq!(classify(Some(&mpv), None, true, &rules).kind, Kind::Claude);
        let w = Window { id: 2, app_id: Some("firefox".into()), ..Default::default() };
        let b = BrowserCtx { url: Some("https://www.youtube.com/watch".into()), ..Default::default() };
        assert_eq!(classify(Some(&w), Some(&b), false, &rules).kind, Kind::Coding);
    }
}
