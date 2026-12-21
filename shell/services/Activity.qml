pragma Singleton
// Live connection to quickadaptd. Exposes the current activity, focused
// window, browser tab and niri workspaces; sends commands back.
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    // idle | claude | coding | terminal | video | email | chat | browsing | generic
    property string kind: "idle"
    property string label: "Desktop"
    property string detail: ""
    property var focused: null
    property var browser: null
    property var workspaces: []
    readonly property bool online: sock.connected

    function send(obj) {
        if (!sock.connected) return;
        sock.write(JSON.stringify(obj) + "\n");
        sock.flush();
    }
    function browserCommand(command, extra) {
        send(Object.assign({ type: "browser-command", command: command }, extra || {}));
    }

    function handle(line) {
        let msg;
        try { msg = JSON.parse(line); } catch (e) { return; }
        if (msg.type !== "state") return;
        root.kind = msg.activity.kind;
        root.label = msg.activity.label;
        root.detail = msg.activity.detail || "";
        root.focused = msg.focused;
        root.browser = msg.browser;
        root.workspaces = msg.workspaces;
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
