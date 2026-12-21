pragma Singleton
// Clipboard history. `wl-paste --watch` runs clipwatch.sh on every change,
// which saves the selection under $XDG_STATE_HOME/quickadapt/clipboard and
// tells us its hash; we keep a small index (newest first) next to it. Picking
// an entry copies it back with wl-copy. Secrets marked by password managers
// are skipped, and recording can be paused.
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property string dir: Launcher.stateDir + "/clipboard"
    readonly property int max: 150          // unpinned entries kept
    readonly property int previewChars: 4000
    property bool paused: false
    // { id, kind: "text"|"image", mime, text, lines, bytes, t, pinned }
    property var entries: []

    function path(e) { return dir + "/" + e.id; }

    // ── Persistence ─────────────────────────────────────────────────
    FileView {
        id: indexFile
        path: root.dir + "/index.json"
        blockLoading: true
        printErrors: false
    }
    function save() { indexFile.setText(JSON.stringify(entries)); }

    // Reads a saved text entry (synchronously; entries are small).
    FileView { id: reader; blockAllReads: true; printErrors: false }

    // ── Watcher ─────────────────────────────────────────────────────
    Process {
        id: mkdir
        command: ["mkdir", "-p", root.dir]
        onExited: {
            try { root.entries = JSON.parse(indexFile.text()) || []; } catch (e) { root.entries = []; }
            watcher.running = true;
        }
    }
    Component.onCompleted: mkdir.running = true

    Process {
        id: watcher
        command: ["wl-paste", "--watch", "sh",
                  Qt.resolvedUrl("clipwatch.sh").toString().replace(/^file:\/\//, ""), root.dir]
        stdout: SplitParser { onRead: line => root.ingest(line) }
        onExited: (code) => { console.warn("clipboard watcher exited", code); restart.start(); }
    }
    Timer { id: restart; interval: 3000; onTriggered: watcher.running = true }

    function ingest(line) {
        const [kind, id, mime] = line.split("\t");
        if (!id) return;
        const old = entries.find(e => e.id === id);
        if (paused && !old) { Quickshell.execDetached(["rm", "-f", dir + "/" + id]); return; }
        const e = { id, kind, mime, t: Date.now(), pinned: old ? old.pinned : false, text: "", lines: 0, bytes: 0 };
        if (old && old.kind === kind) Object.assign(e, { text: old.text, lines: old.lines, bytes: old.bytes });
        else if (kind === "text") {
            reader.path = dir + "/" + id;
            reader.reload();
            const s = reader.text();
            e.bytes = s.length;
            e.lines = s.replace(/\n$/, "").split("\n").length;
            e.text = s.slice(0, previewChars);
        } else {
            e.text = (mime || "image").replace("image/", "").toUpperCase() + " image";
        }
        let list = [e].concat(entries.filter(x => x.id !== id));
        // Drop the oldest unpinned entries past the limit.
        let unpinned = 0;
        const keep = [];
        for (const x of list) {
            if (x.pinned || ++unpinned <= max) keep.push(x);
            else Quickshell.execDetached(["rm", "-f", dir + "/" + x.id]);
        }
        entries = keep;
        save();
    }

    // ── Actions ─────────────────────────────────────────────────────
    function copy(e) {
        if (e.kind === "text") Quickshell.execDetached(["sh", "-c", 'exec wl-copy <"$1"', "sh", path(e)]);
        else Quickshell.execDetached(["sh", "-c", 'exec wl-copy -t "$1" <"$2"', "sh", e.mime, path(e)]);
    }
    function remove(id) {
        entries = entries.filter(x => x.id !== id);
        Quickshell.execDetached(["rm", "-f", dir + "/" + id]);
        save();
    }
    function togglePin(id) {
        entries = entries.map(x => x.id === id ? Object.assign({}, x, { pinned: !x.pinned }) : x);
        save();
    }
    // Forget everything except pinned entries.
    function clear() {
        for (const x of entries) if (!x.pinned) Quickshell.execDetached(["rm", "-f", dir + "/" + x.id]);
        entries = entries.filter(x => x.pinned);
        save();
    }

    // "now", "5m", "3h", "2d"
    function ago(t) {
        const s = (Date.now() - t) / 1000;
        return s < 60 ? "just now" : s < 3600 ? `${Math.floor(s / 60)}m ago`
             : s < 86400 ? `${Math.floor(s / 3600)}h ago` : `${Math.floor(s / 86400)}d ago`;
    }

    IpcHandler {
        target: "clipboard"
        function open(): void { Launcher.openClipboard(); }
        function clear(): void { root.clear(); }
        function pause(): void { root.paused = true; }
        function resume(): void { root.paused = false; }
        function count(): int { return root.entries.length; }
    }
}
