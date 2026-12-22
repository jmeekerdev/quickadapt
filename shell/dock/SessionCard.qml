import Quickshell
import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

// One Claude Code session: project, state, how long it's been in that state,
// and what it's asking for (or where it runs). Click to jump to its window.
Rectangle {
    id: card
    required property var session
    property real now: Date.now() / 1000
    property bool compact: false

    readonly property bool waiting: session.state === "waiting"
    readonly property bool working: session.state === "working"
    readonly property bool here: Activity.focused !== null && session.window_id === Activity.focused.id
    readonly property color tint: waiting ? Theme.danger : Theme.accent("claude")

    function ago(t) {
        const s = Math.max(0, Math.round(now - t));
        if (s < 60) return s + "s";
        if (s < 3600) return Math.floor(s / 60) + "m";
        return Math.floor(s / 3600) + "h " + Math.floor((s % 3600) / 60) + "m";
    }
    function shortPath(p) {
        const home = Quickshell.env("HOME");
        return p && home && p.startsWith(home) ? "~" + p.slice(home.length) : (p || "");
    }

    implicitHeight: col.implicitHeight + (compact ? 16 : 22)
    radius: 12
    color: waiting ? Theme.alpha(Theme.danger, 0.13)
         : area.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(1, 1, 1, 0.035)
    border.width: 1
    border.color: waiting ? Theme.alpha(Theme.danger, 0.55) : here ? Theme.alpha(tint, 0.45) : Theme.hairline
    Behavior on color { ColorAnimation { duration: 160 } }

    // State bar on the leading edge.
    Rectangle {
        x: 0; y: 10
        width: 3; height: parent.height - 20
        radius: 1.5
        color: card.waiting || card.working ? card.tint : Theme.alpha(Theme.muted, 0.5)
        SequentialAnimation on opacity {
            running: card.working
            loops: Animation.Infinite
            NumberAnimation { to: 0.3; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
        }
    }

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                  leftMargin: 14; rightMargin: 12 }
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            spacing: 7
            Icon {
                id: spark
                name: card.waiting ? "front_hand" : "asterisk"
                size: 16
                weight: 700
                fill: 1
                color: card.waiting || card.working ? card.tint : Theme.muted
                RotationAnimation on rotation {
                    running: card.working
                    from: 0; to: 360; duration: 2200
                    loops: Animation.Infinite
                    onRunningChanged: if (!running) spark.rotation = 0
                }
            }
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: card.session.project || "claude"
                color: Theme.fg
                font { family: Theme.font; pixelSize: 13; weight: Font.Bold }
            }
            Text {
                visible: card.here
                text: "HERE"
                color: card.tint
                font { family: Theme.font; pixelSize: 8; weight: Font.Black; letterSpacing: 1.2 }
            }
            Text {
                text: (card.waiting ? "waiting " : card.working ? "" : "idle ") + card.ago(card.session.since)
                color: card.waiting ? Theme.danger : Theme.muted
                font { family: Theme.font; pixelSize: 10; weight: Font.DemiBold; features: { "tnum": 1 } }
            }
        }
        Text {
            Layout.fillWidth: true
            visible: !card.compact || card.waiting
            text: card.waiting && card.session.message ? card.session.message : card.shortPath(card.session.cwd)
            color: card.waiting ? Theme.fg : Theme.muted
            elide: card.waiting ? Text.ElideRight : Text.ElideMiddle   // middle elide only works unwrapped
            wrapMode: card.waiting ? Text.Wrap : Text.NoWrap
            maximumLineCount: 3
            font { family: Theme.font; pixelSize: 11; weight: card.waiting ? Font.Medium : Font.Normal }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        enabled: card.session.window_id !== null
        cursorShape: Qt.PointingHandCursor
        onClicked: Activity.focusWindow(card.session.window_id)
    }
}
