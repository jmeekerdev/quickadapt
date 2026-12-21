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
    property var focused: null
    property var browser: null
    property var workspaces: []
    // Claude Code sessions: { session_id, state: idle|working|waiting, project, message, window_id, since }
    property var claude: []
    readonly property var focusedClaude: focused ? claude.find(s => s.window_id === focused.id) || null : null
    readonly property bool online: sock.connected

    function send(obj) {
        if (!sock.connected) return;
        sock.write(JSON.stringify(obj) + "\n");
        sock.flush();
    }
    function focusWindow(id) {
        Quickshell.execDetached(["niri", "msg", "action", "focus-window", "--id", String(id)]);
    }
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
        root.focused = msg.focused;
        root.browser = msg.browser;
    }

    function handle(line) {
        let msg;
        try { msg = JSON.parse(line); } catch (e) { return; }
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
