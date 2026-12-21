import QtQuick
import "../../../services"
import "../../../widgets"

// One spark per session: spinning while it works, a red hand when it needs
// you, dim when idle. Click to jump to it.
Column {
    spacing: 16
    bottomPadding: 8
    readonly property var order: ({ waiting: 0, working: 1, idle: 2 })

    Icon {
        anchors.horizontalCenter: parent.horizontalCenter
        name: "auto_awesome"
        fill: 1
        size: 18
        color: Theme.accent("claude")
    }
    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 22; height: 1; color: Theme.hairline }

    Repeater {
        model: Activity.claude.slice().sort((a, b) => order[a.state] - order[b.state])
        delegate: Rectangle {
            id: pip
            required property var modelData
            readonly property bool waiting: modelData.state === "waiting"
            readonly property bool working: modelData.state === "working"
            readonly property bool here: Activity.focused !== null && modelData.window_id === Activity.focused.id
            readonly property color tint: waiting ? Theme.danger : Theme.accent("claude")
            anchors.horizontalCenter: parent.horizontalCenter
            width: 34; height: 34; radius: 17
            color: waiting ? Theme.alpha(Theme.danger, 0.22) : working ? Theme.alpha(tint, 0.14)
                 : area.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
            border.width: here || waiting ? 1.5 : 0
            border.color: Theme.alpha(tint, 0.7)
            SequentialAnimation on scale {
                running: pip.waiting
                loops: Animation.Infinite
                NumberAnimation { to: 1.1; duration: 420; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 420; easing.type: Easing.InOutSine }
                onRunningChanged: if (!running) pip.scale = 1
            }
            Icon {
                id: glyph
                anchors.centerIn: parent
                name: pip.waiting ? "front_hand" : "asterisk"
                size: 17; weight: 700; fill: 1
                color: pip.waiting || pip.working ? pip.tint : Theme.muted
                RotationAnimation on rotation {
                    running: pip.working
                    from: 0; to: 360; duration: 2200
                    loops: Animation.Infinite
                    onRunningChanged: if (!running) glyph.rotation = 0
                }
            }
            // First letters of the project, under the spark.
            Text {
                anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: 2 }
                text: (pip.modelData.project || "?").slice(0, 3)
                color: Theme.muted
                font { family: Theme.font; pixelSize: 7; weight: Font.Bold; capitalization: Font.AllUppercase }
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                enabled: pip.modelData.window_id !== null
                cursorShape: Qt.PointingHandCursor
                onClicked: Activity.focusWindow(pip.modelData.window_id)
            }
        }
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: Activity.claude.length === 0
        text: "—"
        color: Theme.muted
        font { family: Theme.font; pixelSize: 12 }
    }
}
