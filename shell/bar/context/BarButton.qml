import QtQuick
import "../../services"
import "../../widgets"

// Round icon button with an accent hover and a press squish.
Rectangle {
    id: btn
    property string icon
    property color tint: Theme.fg
    property bool filled: false
    signal clicked()

    implicitWidth: 28
    implicitHeight: 28
    radius: 14
    color: filled ? Theme.alpha(tint, area.containsMouse ? 0.32 : 0.22)
         : area.containsMouse ? Theme.alpha(tint, 0.16) : "transparent"
    scale: area.pressed ? 0.88 : 1
    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
    Behavior on color { ColorAnimation { duration: 120 } }

    Icon {
        anchors.centerIn: parent
        name: btn.icon
        fill: 1
        size: 18
        color: btn.filled ? btn.tint : Theme.fg
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }
}
