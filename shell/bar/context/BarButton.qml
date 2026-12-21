import QtQuick
import "../../services"

Rectangle {
    id: btn
    property string glyph
    signal clicked()

    implicitWidth: 24
    implicitHeight: 22
    radius: 6
    color: area.containsMouse ? Theme.surface : "transparent"

    Text {
        anchors.centerIn: parent
        text: btn.glyph
        color: Theme.fg
        font.pixelSize: 13
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        onClicked: btn.clicked()
    }
}
