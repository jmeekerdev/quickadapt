pragma Singleton
// App launcher state: open/closed, search, usage-ranked apps, and actions
// suggested by the current activity.
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property bool open: false
    property string initialQuery: ""    // pre-filled search on open (IPC)
    // "apps" (apps and actions) or "clip" (clipboard history).
    property string mode: "apps"
    function toggle() { open = !open; }
    function openClipboard() { mode = "clip"; open = true; }
    onOpenChanged: if (!open) mode = "apps"

    // ── Usage counts (persisted) ────────────────────────────────────
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/quickadapt"
    property var usage: ({})     // key -> { n, last }
    FileView {
        id: usageFile
        path: root.stateDir + "/launcher.json"
        printErrors: false
        onLoaded: { try { root.usage = JSON.parse(text()) || {}; } catch (e) { root.usage = {}; } }
    }
    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", stateDir])
    // With systemd, start an app in a scope of its own. Started straight from
    // here it would sit in the shell's unit, and restarting the shell (or a
    // crash) would take it down too. Elsewhere it is on its own anyway.
    readonly property string spawnScript: `
        unit=$1; shift
        [ -d /run/systemd/system ] || exec "$@"
        exec systemd-run --user --scope --collect --quiet "--unit=$unit" -- "$@"`
    function spawn(command, cwd) {
        const name = String(command[0]).split("/").pop().replace(/[^A-Za-z0-9_.-]/g, "_");
        const argv = ["sh", "-c", spawnScript, "sh", `app-quickadapt-${name}-${Date.now()}`].concat(command);
        Quickshell.execDetached(cwd ? { command: argv, workingDirectory: cwd } : argv);
    }
    function bump(key) {
        const u = Object.assign({}, usage);
        const e = u[key] || { n: 0, last: 0 };
        u[key] = { n: e.n + 1, last: Date.now() };
        usage = u;
        usageFile.setText(JSON.stringify(u));
    }
    // Frequency with a recency boost, in 0..~3.
    function frecency(key) {
        const e = usage[key];
        if (!e) return 0;
        const days = (Date.now() - e.last) / 86400000;
        return Math.log2(1 + e.n) * (days < 1 ? 1.5 : days < 7 ? 1.0 : 0.6);
    }

    // ── Matching ────────────────────────────────────────────────────
    // Prefix > word start > substring > in-order letters; 0 = no match.
    function score(q, s) {
        if (!s) return 0;
        s = s.toLowerCase();
        if (s.startsWith(q)) return 100 - Math.min(20, s.length - q.length) * 0.5;
        if (s.split(/[\s\-_.]+/).some(w => w.startsWith(q))) return 70;
        if (s.includes(q)) return 50;
        if (q.length < 3) return 0;
        let i = 0;
        for (const c of s) if (c === q[i]) i++;
        return i === q.length ? 20 : 0;
    }

    // Results: { key, kind: "app"|"action", title, subtitle, icon (theme), glyph (material), tint, run() }
    function results(query) {
        if (mode === "clip") return clipResults(query);
        const q = query.trim().toLowerCase();
        const out = [];
        const actions = suggestions();
        for (const a of actions) {
            if (!q && a.hidden) continue;
            // Actions need a real match (no letter-skipping) to show for a query.
            const s = q ? Math.max(score(q, a.title), score(q, a.match || "") * 0.9) : 1000;
            if (s >= 50) out.push(Object.assign({ rank: s + (q ? 10 : 0) + (a.boost || 0) }, a));
        }
        for (const app of DesktopEntries.applications.values) {
            if (app.noDisplay) continue;
            const key = "app:" + app.id;
            let s;
            if (!q) s = frecency(key) * 10;
            else {
                s = Math.max(score(q, app.name), score(q, app.genericName) * 0.7,
                             (app.keywords || []).reduce((m, k) => Math.max(m, score(q, k) * 0.6), 0),
                             score(q, app.id) * 0.5);
                if (s <= 0) continue;
                s += frecency(key) * 8;
            }
            out.push({ key, kind: "app", rank: s, title: app.name,
                       subtitle: app.genericName || app.comment || "", icon: app.icon, glyph: "apps",
                       run: () => root.spawn(app.command, app.workingDirectory) });
        }
        out.sort((a, b) => b.rank - a.rank || a.title.localeCompare(b.title));
        return out.slice(0, q ? 9 : 8);
    }

    function run(item) {
        if (!item) return;
        if (item.stay) { item.run(); return; }   // e.g. switching mode: stay open
        if (item.kind !== "clip") bump(item.key);
        open = false;
        item.run();
    }

    // ── Clipboard history ───────────────────────────────────────────
    // Every word of the query must appear; pinned entries first, then newest.
    function clipResults(query) {
        const words = query.trim().toLowerCase().split(/\s+/).filter(w => w);
        const out = [];
        for (const e of ClipHistory.entries)
            if (words.every(w => e.text.toLowerCase().includes(w))) out.push(clipItem(e));
        out.sort((a, b) => (b.entry.pinned - a.entry.pinned) || (b.entry.t - a.entry.t));
        return out.slice(0, 10);
    }
    function clipItem(e) {
        const first = e.kind === "text" ? (e.text.split("\n").find(l => l.trim()) || "").trim() : e.text;
        const size = e.kind === "image" ? (e.mime || "").replace("image/", "").toUpperCase()
                   : e.lines > 1 ? `${e.lines} lines` : `${e.bytes} characters`;
        return { key: "clip:" + e.id, kind: "clip", entry: e,
                 glyph: e.kind === "image" ? "image" : e.lines > 1 ? "notes" : "content_paste",
                 image: e.kind === "image" ? "file://" + ClipHistory.path(e) : "",
                 title: first, subtitle: `${size} · ${ClipHistory.ago(e.t)}`,
                 run: () => ClipHistory.copy(e) };
    }

    // ── Activity-aware actions ──────────────────────────────────────
    function suggestions() {
        const out = [];
        const acc = Theme.accent(Activity.kind);
        // Claude sessions: the one that needs you first, then the rest.
        for (const s of Activity.claude) {
            const name = s.project || "Claude Code";
            const looking = Activity.focused && s.window_id === Activity.focused.id;
            if (s.window_id !== null && !looking)
                out.push({ key: "claude-go", kind: "action", glyph: s.state === "waiting" ? "front_hand" : "auto_awesome",
                           tint: s.state === "waiting" ? Theme.danger : Theme.accent("claude"),
                           title: s.state === "waiting" ? `${name} needs you` : `Go to ${name}`,
                           subtitle: s.state === "waiting" ? (s.message || "Claude is waiting") : s.state === "working" ? "Claude is working" : "Claude is ready",
                           match: "claude " + name, boost: s.state === "waiting" ? 200 : 0,
                           run: () => Activity.focusWindow(s.window_id) });
        }
        // Working in a project: a terminal or a new Claude session there.
        const fc = Activity.focusedClaude;
        if (fc && fc.cwd) {
            const name = fc.project || fc.cwd;
            out.push({ key: "term-here", kind: "action", glyph: "terminal", tint: Theme.accent("terminal"),
                       title: `Terminal in ${name}`, subtitle: fc.cwd, match: "terminal shell kitty",
                       run: () => root.spawn(["kitty", "--directory", fc.cwd]) });
            out.push({ key: "claude-here", kind: "action", glyph: "auto_awesome", tint: Theme.accent("claude"),
                       title: `New Claude session in ${name}`, subtitle: fc.cwd, match: "claude code",
                       run: () => root.spawn(["kitty", "--directory", fc.cwd, "claude"]) });
        }
        // Something playing: control it.
        if (Privacy.inMeeting || Privacy.micLive) {
            out.push({ key: "mic-toggle", kind: "action", glyph: Privacy.micMuted ? "mic" : "mic_off",
                       tint: Theme.accent("meeting"), title: Privacy.micMuted ? "Unmute microphone" : "Mute microphone",
                       subtitle: Privacy.inMeeting ? Privacy.label : "", match: "mic microphone mute call meeting",
                       boost: Privacy.inMeeting ? 150 : 0, run: () => Privacy.toggleMic() });
        }
        if (Media.active) {
            out.push({ key: "media-toggle", kind: "action", glyph: Media.playing ? "pause" : "play_arrow",
                       tint: Theme.accent("video"), title: Media.playing ? "Pause" : "Play",
                       subtitle: Media.title, match: "media music play pause",
                       boost: Activity.kind === "video" ? 40 : 0, run: () => Media.toggle() });
            if (Media.player && Media.player.canGoNext)
                out.push({ key: "media-next", kind: "action", glyph: "skip_next", tint: Theme.accent("video"),
                           title: "Next track", subtitle: Media.identity, match: "media music skip",
                           run: () => Media.next() });
        }
        // Always available, but only shown when searched for.
        const sys = [
            { key: "clip", glyph: "content_paste", title: "Clipboard history", stay: true,
              match: "clipboard history paste copy", run: () => { root.mode = "clip"; } },
            { key: "clip-pause", glyph: ClipHistory.paused ? "play_arrow" : "pause",
              title: ClipHistory.paused ? "Resume clipboard history" : "Pause clipboard history",
              match: "clipboard history private", run: () => { ClipHistory.paused = !ClipHistory.paused; } },
            { key: "clip-clear", glyph: "delete_sweep", title: "Clear clipboard history",
              match: "clipboard history forget", run: () => ClipHistory.clear() },
            { key: "lock", glyph: "lock", title: "Lock screen", match: "lock", run: () => Session.lock() },
            { key: "suspend", glyph: "bedtime", title: "Suspend", match: "sleep suspend",
              run: () => Activity.suspend() },
            { key: "dnd", glyph: Notifs.dnd ? "notifications" : "notifications_off",
              title: Notifs.dnd ? "Turn off Do Not Disturb" : "Do Not Disturb", match: "dnd silence notifications",
              run: () => { Notifs.dnd = !Notifs.dnd; } },
            { key: "awake", glyph: "coffee", title: Session.keepAwake ? "Let the screen sleep" : "Keep awake",
              match: "caffeine awake idle inhibit", run: () => { Session.keepAwake = !Session.keepAwake; } },
            { key: "qs", glyph: "tune", title: "Quick settings", match: "settings wifi volume brightness",
              run: () => { Sys.panelOpen = true; } }
        ];
        for (const a of sys)
            out.push(Object.assign({ kind: "action", subtitle: "System", tint: Theme.accent("generic"), hidden: true }, a));
        return out;
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.toggle(); }
        function open(): void { root.open = true; }
        function search(q: string): void { root.initialQuery = q; root.open = true; }
        function clipboard(): void { root.openClipboard(); }
    }
}
