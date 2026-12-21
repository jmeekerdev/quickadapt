import QtQuick
import "../services"

// One chip per Claude Code session. Dot: pulsing = working, red = waiting on
// you, dim = idle. Click to jump to the session's window.
Row {
    spacing: 6
    visible: Activity.claude.length > 0

    Repeater {
        model: Activity.claude
        delegate: Rectangle {
            id: chip
            required property var modelData
            readonly property bool waiting: modelData.state === "waiting"
            readonly property bool working: modelData.state === "working"
            readonly property bool focusedHere: Activity.focused !== null
                                                && modelData.window_id === Activity.focused.id

            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: row.implicitWidth + 14
            implicitHeight: 20
            radius: 10
            color: waiting ? Qt.rgba(0.97, 0.46, 0.56, 0.18) : Theme.surface
            border.width: 1
            border.color: focusedHere ? Theme.accent("claude") : "transparent"

            Row {
                id: row
                anchors.centerIn: parent
                spacing: 6
                Rectangle {
                    id: dot
                    anchors.verticalCenter: parent.verticalCenter
                    width: 7; height: 7; radius: 3.5
                    color: chip.waiting ? "#f7768e" : chip.working ? Theme.accent("claude") : Theme.muted
                    SequentialAnimation on opacity {
                        running: chip.working || chip.waiting
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.25; duration: chip.waiting ? 350 : 700 }
                        NumberAnimation { to: 1; duration: chip.waiting ? 350 : 700 }
                        onRunningChanged: if (!running) dot.opacity = 1
                    }
                }
                Text {
                    text: chip.modelData.project || "claude"
                    color: chip.waiting ? Theme.fg : Theme.muted
                    font { family: Theme.font; pixelSize: 11; weight: chip.waiting ? Font.DemiBold : Font.Normal }
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: chip.modelData.window_id !== null
                cursorShape: Qt.PointingHandCursor
                onClicked: Activity.focusWindow(chip.modelData.window_id)
            }
        }
    }
}
