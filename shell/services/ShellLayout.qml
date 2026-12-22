pragma Singleton
// Per-activity screen layout: how the bar behaves and which side dock (if any)
// sits on a screen edge. Defaults below; override any activity in
// ~/.config/quickadapt/layouts.json, e.g.
//   { "coding": { "dock": { "edge": "left", "panel": "dev", "rest": "rail" } },
//     "video":  { "bar": "full", "dock": null } }
//
//   bar:  "full" | "autohide"
//   dock: null | { edge: "auto" (beside the focused window) | "left" | "right", panel: "claude"|"dev"|"inbox"|"media"|"meeting"|"browse",
//                  rest: "peek" (thin strip in the gap) | "rail" (icon column over windows); neither reserves space }
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property var defaults: ({
        claude:   { bar: "full", dock: { edge: "auto", panel: "claude", rest: "peek" } },
        coding:   { bar: "full", dock: { edge: "auto", panel: "dev", rest: "peek" } },
        terminal: { bar: "full", dock: { edge: "auto", panel: "dev", rest: "peek" } },
        email:    { bar: "full", dock: { edge: "auto", panel: "inbox", rest: "peek" } },
        chat:     { bar: "full", dock: { edge: "auto", panel: "inbox", rest: "peek" } },
        video:    { bar: "full", dock: { edge: "auto", panel: "media", rest: "peek" } },
        meeting:  { bar: "full", dock: { edge: "auto", panel: "meeting", rest: "rail" } },
        browsing: { bar: "full", dock: { edge: "auto", panel: "browse", rest: "peek" } }
    })
    readonly property var plain: ({ bar: "full", dock: null })
    property var overrides: ({})

    // From the settings window: store a whole profile for one activity, or drop
    // the override to go back to the default.
    function setProfile(kind, p) {
        const o = Object.assign({}, overrides);
        if (p) o[kind] = p; else delete o[kind];
        overrides = o;
        Quickshell.execDetached(["mkdir", "-p", Prefs.dir]);
        layoutFile.setText(JSON.stringify(o, null, 2) + "\n");
    }
    readonly property var panels: ["claude", "dev", "inbox", "media", "meeting", "browse"]

    function profileFor(kind) {
        const base = Object.assign({}, plain, defaults[kind] || {});
        const o = overrides[kind];
        if (o && typeof o === "object") Object.assign(base, o);
        return base;
    }

    // The activity the layout follows. Settles after a short delay so a quick
    // alt-tab through other windows doesn't reshuffle every window on screen.
    readonly property string liveKind: !Activity.online ? "idle"
                                     : Privacy.callFocused ? "meeting" : Activity.kind
    // `qa layout preview <kind>` forces a layout until `qa layout preview ""`.
    property string previewKind: ""
    property string kind: liveKind
    onLiveKindChanged: settle.restart()
    onPreviewKindChanged: kind = previewKind || liveKind
    Timer {
        id: settle
        interval: 650
        onTriggered: root.kind = root.previewKind || root.liveKind
    }

    readonly property var profile: profileFor(kind)
    readonly property bool barAutohide: profile.bar === "autohide"
    // An "auto" dock sits on the side of the screen the focused window is on,
    // so reaching it never crosses (and focuses) another window. It settles
    // like the activity does, and stays put while the panel is open.
    property string side: "right"
    readonly property string liveSide: Activity.focusSide || side
    property bool dockOpen: false      // set by the dock
    function settleSide() { if (!pinned && !expanded && !dockOpen) side = liveSide; }
    onLiveSideChanged: sideSettle.restart()
    onDockOpenChanged: if (!dockOpen) sideSettle.restart()
    Timer { id: sideSettle; interval: 650; onTriggered: root.settleSide() }

    readonly property var dock: {
        const d = profile.dock;
        if (!d) return null;
        return d.edge === "auto" ? Object.assign({}, d, { edge: side }) : d;
    }

    // Dock state, shared by every screen.
    property bool pinned: false     // keep the panel open and reserve its width
    property bool expanded: false   // opened from the keyboard (hover opens it too)
    property bool hidden: false     // collapse rail/peek to nothing until toggled back
    onKindChanged: expanded = false

    // The output the dock sits on. It follows niri's focused output, but
    // stays put while pinned or opened from the keyboard, so focusing the
    // other monitor doesn't re-tile both or yank an open panel away.
    property string dockOutput: ""
    readonly property var dockScreen: Activity.screenNamed(dockOutput)
    function followFocus() { if (!pinned && !expanded) dockOutput = Activity.focusedOutput; }
    Connections {
        target: Activity
        function onFocusedOutputChanged() { root.followFocus(); }
    }
    onPinnedChanged: followFocus()
    onExpandedChanged: followFocus()
    Component.onCompleted: followFocus()


    FileView {
        id: layoutFile
        path: Prefs.dir + "/layouts.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { root.overrides = JSON.parse(text()) || {}; }
            catch (e) { console.warn("layouts.json:", e); root.overrides = {}; }
        }
        onLoadFailed: root.overrides = {}
    }

    IpcHandler {
        target: "layout"
        function toggle(): void { root.hidden = false; root.expanded = !root.expanded; }
        function pin(): void { root.hidden = false; root.pinned = !root.pinned; }
        function hide(): void { root.hidden = !root.hidden; if (root.hidden) { root.expanded = false; root.pinned = false; } }
        // Store a profile for an activity as JSON, or "null" to go back to the default.
        function set(kind: string, json: string): string {
            try { const p = JSON.parse(json); root.setProfile(kind, p); return JSON.stringify(root.profileFor(kind)); }
            catch (e) { return "bad JSON: " + e; }
        }
        function preview(kind: string): string { root.previewKind = kind; return root.kind; }
        function get(): string {
            return JSON.stringify({ kind: root.kind, profile: root.profile,
                                    pinned: root.pinned, expanded: root.expanded, hidden: root.hidden,
                                    output: root.dockOutput, focusedOutput: Activity.focusedOutput,
                                    side: root.side, focusSide: Activity.focusSide });
        }
    }
}
