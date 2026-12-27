pragma Singleton
// Live connection to quickadaptd. Exposes the current activity, focused
// window, browser tab and niri workspaces; sends commands back.
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    // idle | claude | coding | terminal | video | email | chat | meeting | browsing | generic
    property string kind: "idle"
    property string label: "Desktop"
    property string detail: ""
    property int rule: -1           // index of the user rule that matched (Rules.list), or -1
    property var focused: null
    // Which half of its screen the focused window is in ("left"/"right").
    property string focusSide: ""
    property var browser: null
    property var workspaces: []
    // Claude Code sessions: { session_id, state: idle|working|waiting, project, message, window_id, since }
    property var claude: []
    readonly property var focusedClaude: focused ? claude.find(s => s.window_id === focused.id) || null : null
    readonly property bool online: sock.connected

    // The output niri has focused (its focused workspace's), and that screen.
    // Single-screen windows (launcher, popups, OSD, panels) open there.
    readonly property string focusedOutput: {
        const w = workspaces.find(w => w.is_focused);
        return w && w.output ? w.output : "";
    }
    readonly property var focusedScreen: screenNamed(focusedOutput)
    // The screen called `name`, or the first one if there's none by that name.
    function screenNamed(name) {
        const ss = Quickshell.screens;
        for (let i = 0; i < ss.length; i++) if (ss[i].name === name) return ss[i];
        return ss.length ? ss[0] : null;
    }
    // Whether `scr` is the focused screen (always, with one screen).
    function isFocusedScreen(scr) {
        return !!scr && (Quickshell.screens.length < 2 || scr === focusedScreen);
    }

    function send(obj) {
        if (!sock.connected) return;
        sock.write(JSON.stringify(obj) + "\n");
        sock.flush();
    }
    function focusWindow(id) {
        Quickshell.execDetached(["niri", "msg", "action", "focus-window", "--id", String(id)]);
    }
    // "lock", "unlock", "sleep" or "wake" from the login manager.
    signal loginEvent(string event)
    // The screen is locked before the machine sleeps (see Session.qml).
    function suspend() { send({ type: "suspend" }); }
    function browserCommand(command, extra) {
        send(Object.assign({ type: "browser-command", command: command }, extra || {}));
    }

    // Opening a shell panel (notifications, quick settings, launcher) takes keyboard
    // focus, so niri reports nothing focused. Hold the focus-derived state while
    // one is open, and catch up when it closes.
    readonly property bool frozen: Notifs.centerOpen || Sys.panelOpen || Launcher.open || Tray.open
    property var pending: null
    onFrozenChanged: if (!frozen && pending) { applyFocus(pending); pending = null; }
    function applyFocus(msg) {
        root.kind = msg.activity.kind;
        root.label = msg.activity.label;
        root.detail = msg.activity.detail || "";
        root.rule = msg.activity.rule ?? -1;
        root.focused = msg.focused;
        if (msg.focus_side) root.focusSide = msg.focus_side;
        root.browser = msg.browser;
    }

    function handle(line) {
        let msg;
        try { msg = JSON.parse(line); } catch (e) { return; }
        if (msg.type === "login") { root.loginEvent(msg.event); return; }
        if (msg.type !== "state") return;
        if (frozen) pending = msg; else applyFocus(msg);
        root.workspaces = msg.workspaces;
        root.claude = msg.claude || [];
    }

    IpcHandler {
        target: "activity"
        function status(): string {
            return JSON.stringify({ online: root.online, kind: root.kind, claude: root.claude.length });
        }
    }

    Socket {
        id: sock
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/quickadapt/daemon.sock"
        connected: true
        parser: SplitParser { onRead: data => root.handle(data) }
        onConnectedChanged: if (!connected) retry.restart()
        onError: retry.restart()
    }

    // Reconnect until the daemon is up.
    Timer {
        id: retry
        interval: 2000
        onTriggered: if (!sock.connected) sock.connected = true
    }
}
