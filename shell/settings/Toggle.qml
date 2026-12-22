import QtQuick
import "../services"

// An on/off switch.
Rectangle {
    id: t
    property bool checked: false
    property color tint: Theme.accent("generic")
    signal toggled()

    implicitWidth: 42
    implicitHeight: 24
    radius: height / 2
    color: checked ? Theme.alpha(tint, 0.85) : Qt.rgba(1, 1, 1, 0.08)
    border.width: 1
    border.color: checked ? "transparent" : Theme.hairline
    Behavior on color { ColorAnimation { duration: 150 } }

    Rectangle {
        width: parent.height - 6; height: width; radius: width / 2
        y: 3
        x: t.checked ? parent.width - width - 3 : 3
        color: t.checked ? Theme.onAccent : Theme.fg
        opacity: t.checked ? 1 : 0.7
        Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: t.toggled()
    }
}
