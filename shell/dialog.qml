//@ pragma ShellId dialog
//@ pragma AppId desktop-dialog
// A dialog that Calypso has asked for, in the look of the shell. It only shows what it is told,
// and passes on what the person does. It never decides anything.
import Quickshell
import Quickshell.Io
import QtQuick
import "services"
import "dialog"

ShellRoot {
    id: root
    property var question: null
    property bool waiting: true
    property bool shown: false
    // Whoever types something else while the window appears must not answer by accident.
    property bool settled: false
    readonly property string kind: question === null ? "" : question.kind

    function answer(object) {
        if (waiting || !settled) return;
        waiting = true;
        socket.write(JSON.stringify(object) + "\n");
        socket.flush();
    }

    // The window has the size for its question before it appears.
    function show() { shown = true; settling.start(); }
    Timer { id: settling; interval: 500; onTriggered: root.settled = true }

    Socket {
        id: socket
        path: Quickshell.env("DIALOG_SOCKET")
        connected: true
        parser: SplitParser {
            onRead: line => { root.waiting = false; root.question = JSON.parse(line); Qt.callLater(root.show); }
        }
        onConnectedChanged: if (!connected) Qt.quit()
    }

    FloatingWindow {
        id: window
        readonly property bool picking: root.kind === "files"
        title: root.question === null ? "" : root.question.title || ({ files: "Files", permission: "Permission", host: "Connection", share: "Share the screen" })[root.kind] || "Open with"
        visible: root.shown
        implicitWidth: picking ? 860 : 440
        implicitHeight: picking ? 580 : root.kind === "permission" ? 250 : root.kind === "host" ? 280 : 460
        color: Theme.bg
        onVisibleChanged: if (!visible && root.shown) Qt.quit()

        Loader {
            anchors.fill: parent
            focus: true
            sourceComponent: ({ files: files, open: applications, permission: permission, host: host, share: sources })[root.kind] || null
        }
        Component { id: files; FilePicker { dialog: root } }
        Component { id: applications; OpenWith { dialog: root } }
        Component { id: permission; Permission { dialog: root } }
        Component { id: host; Host { dialog: root } }
        Component { id: sources; Share { dialog: root } }
    }
}
