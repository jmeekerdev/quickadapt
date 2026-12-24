pragma Singleton
// User preferences other than layouts (those live in ShellLayout / layouts.json).
// Stored in ~/.config/quickadapt/settings.json and edited from the settings
// window (Mod+Ctrl+S); hand edits are picked up live. Every key is optional:
//   { "hold": ["video", "claude"],            // activities that hold notifications
//     "replayMax": 3,                          // popups replayed when holding ends
//     "dndSchedule": { "enabled": true, "from": "22:00", "to": "07:00" },
//     "accents": { "claude": ["#d97757", "#f0a35e"] },    // per-activity colour pair
//     "appTheme": "auto",                      // apps' light/dark: system | dark | light | auto
//     "darkSchedule": { "from": "19:00", "to": "07:00" },   // when "auto" is dark
//     "clock24": false,                        // 12-hour clock (default: 24-hour)
//     "niriColors": true,                      // niri's focus ring follows the activity
//     "termColors": true,                      // kitty/Alacritty windows in their activity's colours
//     "termOpacity": 0.92,                     // their background opacity
//     "motion": "battery",                     // looping animations: full | battery (paused on battery) | calm
//     "autoProfile": true }                    // power profile follows the charger (Power.qml)
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property string dir: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/quickadapt"

    // Activities, in the order the settings window lists them.
    readonly property var kinds: ["claude", "coding", "terminal", "browsing", "video",
                                  "email", "chat", "meeting", "generic", "idle"]
    readonly property var kindLabels: ({
        claude: "Claude", coding: "Coding", terminal: "Terminal", browsing: "Browsing",
        video: "Video", email: "Email", chat: "Chat", meeting: "Calls",
        generic: "Other apps", idle: "Desktop"
    })
    function kindLabel(k) { return kindLabels[k] || k; }

    readonly property var defaultHold: ["video", "claude"]
    readonly property var defaultSchedule: ({ enabled: false, from: "22:00", to: "07:00" })

    property var cfg: ({})
    readonly property var hold: Array.isArray(cfg.hold) ? cfg.hold : defaultHold
    readonly property int replayMax: typeof cfg.replayMax === "number" ? cfg.replayMax : 3
    readonly property var dndSchedule: Object.assign({}, defaultSchedule, cfg.dndSchedule || {})
    readonly property var accents: cfg.accents || ({})
    readonly property string appTheme: ["dark", "light", "auto"].indexOf(cfg.appTheme) !== -1 ? cfg.appTheme : "system"
    readonly property var darkSchedule: Object.assign({ from: "19:00", to: "07:00" }, cfg.darkSchedule || {})
    readonly property bool clock24: cfg.clock24 !== false
    readonly property bool niriColors: cfg.niriColors === true
    readonly property bool termColors: cfg.termColors === true
    readonly property real termOpacity: typeof cfg.termOpacity === "number" ? Math.max(0.3, Math.min(1, cfg.termOpacity)) : 0.92
    readonly property string motion: ["full", "calm"].indexOf(cfg.motion) !== -1 ? cfg.motion : "battery"
    readonly property bool autoProfile: cfg.autoProfile === true
    // The Qt time format for the chosen clock.
    readonly property string timeFormat: clock24 ? "HH:mm" : "h:mm AP"
    // The time without AM/PM, for big clocks. ("h" alone would be 24-hour:
    // Qt only counts 1..12 when the format has AP.)
    function timeShort(d) {
        return clock24 ? Qt.formatTime(d, "HH:mm") : Qt.formatTime(d, "h:mm AP").replace(/\s*\D+$/, "");
    }
    // A stored "HH:MM" (schedules) shown in the chosen clock.
    function showTime(s) {
        const m = minutes(s);
        if (m < 0 || clock24) return s;
        const h = Math.floor(m / 60);
        return (h % 12 || 12) + ":" + String(m % 60).padStart(2, "0") + (h < 12 ? " AM" : " PM");
    }

    function set(key, value) {
        const d = Object.assign({}, cfg);
        if (value === undefined) delete d[key]; else d[key] = value;
        cfg = d;
        Quickshell.execDetached(["mkdir", "-p", dir]);
        file.setText(JSON.stringify(d, null, 2) + "\n");
    }
    function toggleHold(kind) {
        const h = hold.slice();
        const i = h.indexOf(kind);
        if (i === -1) h.push(kind); else h.splice(i, 1);
        set("hold", h);
    }
    function setSchedule(patch) { set("dndSchedule", Object.assign({}, dndSchedule, patch)); }
    function setAccent(kind, pair) {
        const a = Object.assign({}, accents);
        if (pair) a[kind] = pair; else delete a[kind];
        set("accents", Object.keys(a).length ? a : undefined);
    }

    // "HH:MM" -> minutes since midnight, or -1.
    function minutes(s) {
        const m = /^(\d{1,2}):(\d{2})$/.exec(String(s).trim());
        if (!m || +m[1] > 23 || +m[2] > 59) return -1;
        return +m[1] * 60 + +m[2];
    }
    function setDarkSchedule(patch) { set("darkSchedule", Object.assign({}, darkSchedule, patch)); }
    // "HH:MM" moved by n minutes on the half hour, wrapping around midnight.
    function shiftTime(s, n) {
        let m = minutes(s);
        if (m < 0) m = 0;
        m = ((Math.round(m / 30) * 30 + n) % 1440 + 1440) % 1440;
        return String(Math.floor(m / 60)).padStart(2, "0") + ":" + String(m % 60).padStart(2, "0");
    }
    // Is `now` inside the DND schedule window?
    function inSchedule(now) { return dndSchedule.enabled && inWindow(now, dndSchedule); }
    // Is `now` inside s.from..s.to (which may wrap past midnight)?
    function inWindow(now, s) {
        const a = minutes(s.from), b = minutes(s.to);
        if (a < 0 || b < 0 || a === b) return false;
        const t = now.getHours() * 60 + now.getMinutes();
        return a < b ? (t >= a && t < b) : (t >= a || t < b);
    }

    // The settings window.
    property bool open: false
    property string page: "layouts"     // layouts | rules | notifications | appearance
    onOpenChanged: if (!open) ShellLayout.previewKind = ""

    IpcHandler {
        target: "settings"
        function toggle(): void { root.open = !root.open; }
        // Open on a page: layouts, rules, notifications or appearance.
        function openPage(page: string): void { if (page) root.page = page; root.open = true; }
        function get(): string { return JSON.stringify(root.cfg); }
        // Set one key to a JSON value (or "null" to reset it), e.g. set hold '["video"]'.
        function set(key: string, json: string): string {
            try { const v = JSON.parse(json); root.set(key, v === null ? undefined : v); return JSON.stringify(root.cfg); }
            catch (e) { return "bad JSON: " + e; }
        }
    }

    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", dir])

    FileView {
        id: file
        path: root.dir + "/settings.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { root.cfg = JSON.parse(text()) || {}; }
            catch (e) { console.warn("settings.json:", e); }
        }
        onLoadFailed: root.cfg = {}
    }
}
