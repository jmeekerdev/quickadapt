//! User activity rules: `~/.config/quickadapt/rules.json`, edited from the
//! shell's settings window (or by hand). Checked in order before the built-in
//! classification, first match wins:
//!
//! ```json
//! [ { "match": "app",   "pattern": "obsidian",          "kind": "coding", "label": "Notes" },
//!   { "match": "site",  "pattern": "linear.app",        "kind": "coding" },
//!   { "match": "site",  "pattern": "example.com/watch", "kind": "video" },
//!   { "match": "title", "pattern": "jira",              "kind": "coding" } ]
//! ```
//!
//! - `app`: the window's app_id, ignoring case; a trailing `*` matches a prefix.
//! - `site`: the browser tab's host (or a subdomain of it), optionally followed
//!   by a path prefix. Only applies to browser windows.
//! - `title`: text anywhere in the window title, ignoring case.
//!
//! The file is re-read when it changes; a bad file is reported and ignored.

use crate::model::{Activity, Kind};
use serde::Deserialize;
use std::path::PathBuf;
use std::time::SystemTime;

#[derive(Debug, Clone, Copy, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "kebab-case")]
pub enum On {
    App,
    Site,
    Title,
}

#[derive(Debug, Clone, Deserialize, PartialEq)]
pub struct Rule {
    #[serde(rename = "match")]
    pub on: On,
    pub pattern: String,
    pub kind: Kind,
    #[serde(default)]
    pub label: Option<String>,
}

/// What a rule looks at: the focused window, and the tab if it's a browser.
pub struct Subject<'a> {
    pub app: &'a str, // lowercased app_id
    pub title: Option<&'a str>,
    /// (host without "www.", path) of the browser tab, when the window is a browser.
    pub site: Option<(&'a str, &'a str)>,
    pub tab_title: Option<&'a str>,
}

impl Rule {
    fn matches(&self, s: &Subject) -> bool {
        let p = self.pattern.trim().to_ascii_lowercase();
        if p.is_empty() {
            return false;
        }
        match self.on {
            On::App => match p.strip_suffix('*') {
                Some(prefix) => s.app.starts_with(prefix),
                None => s.app == p,
            },
            On::Title => s.title.is_some_and(|t| t.to_ascii_lowercase().contains(&p)),
            On::Site => {
                let Some((host, path)) = s.site else { return false };
                let p = p.split_once("://").map_or(p.as_str(), |(_, r)| r);
                let (domain, prefix) = p.split_once('/').map_or((p, ""), |(d, r)| (d, r));
                let domain = domain.strip_prefix("www.").unwrap_or(domain);
                let on_host = host == domain || host.ends_with(&format!(".{domain}"));
                on_host && path.trim_start_matches('/').starts_with(prefix.trim_end_matches('*'))
            }
        }
    }

    fn activity(&self, s: &Subject) -> Activity {
        let label = self.label.clone().filter(|l| !l.trim().is_empty()).unwrap_or_else(|| match self.on {
            On::Site => s.site.map_or_else(|| self.pattern.clone(), |(h, _)| h.to_string()),
            On::App | On::Title => self.pattern.trim_end_matches('*').to_string(),
        });
        let detail = if s.site.is_some() { s.tab_title.or(s.title) } else { s.title };
        Activity::new(self.kind, label, detail.map(str::to_string))
    }
}

#[derive(Default)]
pub struct Rules {
    pub list: Vec<Rule>,
    stamp: Option<SystemTime>,
    path: Option<PathBuf>,
}

impl Rules {
    #[cfg(test)]
    pub fn parse(json: &str) -> Self {
        Rules { list: serde_json::from_str(json).unwrap(), ..Default::default() }
    }

    pub fn load(path: PathBuf) -> Self {
        let mut r = Rules { path: Some(path), ..Default::default() };
        r.refresh();
        r
    }

    /// Re-read the file if it changed (or went away). Returns whether the rules changed.
    pub fn refresh(&mut self) -> bool {
        let Some(path) = &self.path else { return false };
        let stamp = std::fs::metadata(path).and_then(|m| m.modified()).ok();
        if stamp == self.stamp {
            return false;
        }
        self.stamp = stamp;
        let list = match std::fs::read_to_string(path) {
            Err(_) => Vec::new(),
            Ok(text) if text.trim().is_empty() => Vec::new(),
            Ok(text) => match serde_json::from_str::<Vec<Rule>>(&text) {
                Ok(l) => l,
                Err(e) => {
                    eprintln!("quickadaptd: ignoring {}: {e}", path.display());
                    Vec::new()
                }
            },
        };
        let changed = list != self.list;
        self.list = list;
        changed
    }

    pub fn classify(&self, s: &Subject) -> Option<Activity> {
        self.list.iter().position(|r| r.matches(s)).map(|i| Activity { rule: Some(i), ..self.list[i].activity(s) })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn rules(json: &str) -> Rules {
        Rules::parse(json)
    }
    fn app<'a>(app: &'a str, title: &'a str) -> Subject<'a> {
        Subject { app, title: Some(title), site: None, tab_title: None }
    }
    fn site<'a>(host: &'a str, path: &'a str) -> Subject<'a> {
        Subject { app: "firefox", title: Some("win"), site: Some((host, path)), tab_title: Some("tab") }
    }

    #[test]
    fn matching() {
        let r = rules(
            r#"[{"match":"app","pattern":"Obsidian","kind":"coding","label":"Notes"},
                {"match":"app","pattern":"jetbrains-*","kind":"video"},
                {"match":"site","pattern":"https://www.example.com/watch","kind":"video"},
                {"match":"site","pattern":"linear.app","kind":"coding"},
                {"match":"title","pattern":"JIRA","kind":"email"}]"#,
        );
        let a = r.classify(&app("obsidian", "vault")).unwrap();
        assert_eq!((a.kind, a.label.as_str(), a.detail.as_deref()), (Kind::Coding, "Notes", Some("vault")));
        assert_eq!(r.classify(&app("jetbrains-idea", "x")).unwrap().kind, Kind::Video);
        assert_eq!(r.classify(&app("jetbrains-idea", "x")).unwrap().rule, Some(1));
        assert_eq!(r.classify(&app("kitty", "Jira board")).unwrap().kind, Kind::Email);
        assert!(r.classify(&app("kitty", "shell")).is_none());

        let v = r.classify(&site("m.example.com", "/watch/1")).unwrap();
        assert_eq!((v.kind, v.label.as_str(), v.detail.as_deref()), (Kind::Video, "m.example.com", Some("tab")));
        assert!(r.classify(&site("example.com", "/about")).is_none());
        assert!(r.classify(&site("notexample.com", "/watch")).is_none());
        assert_eq!(r.classify(&site("linear.app", "/team/issue")).unwrap().kind, Kind::Coding);
        // Site rules don't apply outside a browser.
        assert!(r.classify(&app("linear.app", "x")).is_none());
    }

    #[test]
    fn reload() {
        let dir = std::env::temp_dir().join(format!("qa-rules-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join("rules.json");
        let _ = std::fs::remove_file(&path);
        let mut r = Rules::load(path.clone());
        assert!(r.list.is_empty());
        std::fs::write(&path, r#"[{"match":"app","pattern":"mpv","kind":"chat"}]"#).unwrap();
        assert!(r.refresh());
        assert_eq!(r.list.len(), 1);
        assert!(!r.refresh());
        std::fs::write(&path, "not json").unwrap();
        // A rewrite within the same mtime tick may not be seen; force it.
        r.stamp = None;
        assert!(r.refresh());
        assert!(r.list.is_empty());
        std::fs::remove_dir_all(&dir).unwrap();
    }
}
