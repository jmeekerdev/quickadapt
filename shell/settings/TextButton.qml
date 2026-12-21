import QtQuick
import "../services"
import "../widgets"

// A small pill button with an optional icon.
Rectangle {
    id: b
    property string text
    property string icon
    property color tint: Theme.fg
    signal clicked()

    implicitWidth: r.implicitWidth + 22
    implicitHeight: 30
    radius: 10
    color: a.containsMouse ? Theme.alpha(tint, 0.14) : Qt.rgba(1, 1, 1, 0.05)
    border.width: 1
    border.color: a.containsMouse ? Theme.alpha(tint, 0.4) : Theme.hairline
    scale: a.pressed ? 0.95 : 1
    Behavior on color { ColorAnimation { duration: 120 } }
    Behavior on scale { NumberAnimation { duration: 100 } }

    Row {
        id: r
        anchors.centerIn: parent
        spacing: 6
        Icon {
            visible: b.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: b.icon
            size: 15
            color: b.tint
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: b.text
            color: b.tint
            font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
        }
    }
    MouseArea {
        id: a
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: b.clicked()
    }
}
