import QtQuick
import QtQuick.Layouts
import "../../../services"
import "../../../widgets"
import "../.."

// Every Claude Code session, the ones that need you first.
ColumnLayout {
    id: root
    spacing: 12

    readonly property var order: ({ waiting: 0, working: 1, idle: 2 })
    readonly property var sessions: Activity.claude.slice().sort((a, b) =>
        (order[a.state] - order[b.state]) || (b.since - a.since))
    readonly property int nWaiting: sessions.filter(s => s.state === "waiting").length
    readonly property int nWorking: sessions.filter(s => s.state === "working").length

    property real now: Date.now() / 1000
    Timer { interval: 1000; repeat: true; running: true; onTriggered: root.now = Date.now() / 1000 }

    PanelHeader {
        icon: "auto_awesome"
        title: "Claude"
        tint: Theme.accent("claude")
        subtitle: sessions.length === 0 ? "No sessions"
                : [nWaiting ? nWaiting + " need" + (nWaiting === 1 ? "s" : "") + " you" : "",
                   nWorking ? nWorking + " working" : "",
                   sessions.length - nWaiting - nWorking ? (sessions.length - nWaiting - nWorking) + " idle" : ""]
                  .filter(s => s).join("  ·  ")
    }

    ListView {
        id: list
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 8
        model: sessions
        delegate: SessionCard {
            required property var modelData
            session: modelData
            now: root.now
            width: ListView.view.width
        }
        displaced: Transition { NumberAnimation { property: "y"; duration: 220; easing.type: Easing.OutCubic } }

        Text {
            parent: list   // not the content item, which is 0px tall when empty
            anchors.centerIn: parent
            visible: sessions.length === 0
            text: "Start `claude` in a terminal\nand it shows up here."
            horizontalAlignment: Text.AlignHCenter
            color: Theme.muted
            font { family: Theme.font; pixelSize: 12 }
        }
    }
}
