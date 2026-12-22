import QtQuick
import "../services"
import "../widgets"

// One chip per Claude Code session you aren't looking at (the focused one is
// already the centre of the bar). Working = spinning spark, waiting = red
// pulsing chip, idle = dim. Click to jump to the session's window.
Row {
    spacing: 5
    visible: Activity.claude.some(s => !Activity.focused || s.window_id !== Activity.focused.id)
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined

    Repeater {
        model: Activity.claude
        delegate: Rectangle {
            id: chip
            required property var modelData
            readonly property bool waiting: modelData.state === "waiting"
            readonly property bool working: modelData.state === "working"
            readonly property bool focusedHere: Activity.focused !== null
                                                && modelData.window_id === Activity.focused.id
            readonly property color tint: waiting ? Theme.danger : Theme.accent("claude")
            visible: !focusedHere

            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: row.implicitWidth + 16
            implicitHeight: 24
            radius: 12
            color: waiting ? Theme.alpha(Theme.danger, 0.20)
                 : working ? Theme.alpha(Theme.accent("claude"), 0.14)
                 : area.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04)
            border.width: 1
            border.color: focusedHere || waiting ? Theme.alpha(tint, 0.7) : Theme.hairline
            Behavior on color { ColorAnimation { duration: 200 } }

            SequentialAnimation on scale {
                running: chip.waiting
                loops: Animation.Infinite
                NumberAnimation { to: 1.06; duration: 420; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 420; easing.type: Easing.InOutSine }
                onRunningChanged: if (!running) chip.scale = 1
            }

            Row {
                id: row
                anchors.centerIn: parent
                spacing: 4
                Icon {
                    id: spark
                    anchors.verticalCenter: parent.verticalCenter
                    name: chip.waiting ? "front_hand" : "asterisk"
                    size: 15
                    weight: 700
                    fill: 1
                    color: chip.working || chip.waiting ? chip.tint : Theme.muted
                    RotationAnimation on rotation {
                        running: chip.working
                        from: 0; to: 360; duration: 2200
                        loops: Animation.Infinite
                        onRunningChanged: if (!running) spark.rotation = 0
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: chip.modelData.project || "claude"
                    width: Math.min(implicitWidth, 120)
                    elide: Text.ElideRight
                    color: chip.waiting || chip.working ? Theme.fg : Theme.muted
                    font { family: Theme.font; pixelSize: 11; weight: chip.waiting ? Font.Bold : Font.Medium }
                }
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                enabled: chip.modelData.window_id !== null
                cursorShape: Qt.PointingHandCursor
                onClicked: Activity.focusWindow(chip.modelData.window_id)
            }
        }
    }
}
