pragma Singleton
// niri's focus ring in the activity's colours. When Prefs.niriColors is on,
// writes ~/.config/niri/quickadapt-colors.kdl, a two-colour gradient from the
// activity's accent pair (the danger colour while Claude waits for you). niri
// reloads its config when an included file changes, so add at the end of
// config.kdl:
//     include "quickadapt-colors.kdl"
// Each write reloads niri's whole config, so it only writes when the colours
// change, after a short pause. Turned off, the file is left as a comment so
// the include still resolves and config.kdl's own colours apply.
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property bool enabled: Prefs.niriColors
    readonly property string path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config")
                                   + "/niri/quickadapt-colors.kdl"
    readonly property bool waiting: Activity.claude.some(s => s.state === "waiting")

    function hex(c) { return String(c).slice(0, 7); }   // niri wants #rrggbb

    readonly property string header: "// Written by quickAdapt (Settings › Appearance › Window focus ring).\n"
                                   + "// Edits here are overwritten; include it at the end of config.kdl.\n"
    readonly property string wanted: {
        if (!enabled) return header + "// Off: config.kdl's own colours apply.\n";
        const kind = Activity.online ? Activity.kind : "generic";
        const from = waiting ? Theme.danger : Theme.accent(kind);
        const to = waiting ? Theme.accent("claude") : Theme.accent2(kind);
        return header
            + "layout {\n"
            + "    focus-ring {\n"
            + "        on\n"
            + "        active-color \"" + hex(from) + "\"\n"
            + "        active-gradient from=\"" + hex(from) + "\" to=\"" + hex(to) + "\" angle=45\n"
            + "    }\n"
            + "}\n"
            // Otherwise niri fills the ring in behind windows, showing through translucent terminals.
            + "window-rule {\n"
            + "    draw-border-with-background false\n"
            + "}\n";
    }

    property bool ready: false          // the existing file has been read
    property string current: ""         // what the file holds now
    property bool exists: false
    property bool included: false     // config.kdl names the file
    onIncludedChanged: if (ready) write()

    onWantedChanged: if (ready) settle.restart()
    Timer { id: settle; interval: 400; onTriggered: root.write() }

    function write() {
        if (!ready || wanted === current) return;
        // Off and never written: stay out of the niri folder, unless config.kdl
        // already includes the file (a missing include is a niri config error).
        if (!enabled && !exists && !included) return;
        current = wanted;
        exists = true;
        file.setText(wanted);
    }

    FileView {
        id: file
        path: root.path
        printErrors: false
        atomicWrites: true
        onLoaded: { root.current = text(); root.exists = true; root.ready = true; root.write(); }
        onLoadFailed: { root.current = ""; root.exists = false; root.ready = true; root.write(); }
    }
    FileView {
        path: root.path.replace(/[^/]*$/, "config.kdl")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.included = text().indexOf("quickadapt-colors.kdl") !== -1
    }
}
