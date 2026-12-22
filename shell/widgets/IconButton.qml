import QtQuick
import "../services"

// Small round icon button (close, clear...).
Rectangle {
    id: btn
    property string icon
    property int size: 24
    property color tint: Theme.fg
    signal clicked()

    implicitWidth: size
    implicitHeight: size
    radius: size / 2
    color: area.containsMouse ? Theme.alpha(tint, 0.14) : "transparent"
    scale: area.pressed ? 0.85 : 1
    opacity: enabled ? 1 : 0.35
    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutBack } }
    Behavior on color { ColorAnimation { duration: 110 } }

    Icon {
        anchors.centerIn: parent
        name: btn.icon
        size: Math.round(btn.size * 0.66)
        color: area.containsMouse ? btn.tint : Theme.muted
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }
}
