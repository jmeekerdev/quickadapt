import QtQuick
import "../services"

// The main button has the color, and Enter presses it, too.
Rectangle {
    id: button
    property string text
    property bool main: false
    property bool chosen: false // With the keyboard.
    property color tint: "#7aa2f7"
    signal clicked()

    implicitWidth: Math.max(96, label.implicitWidth + 36)
    implicitHeight: 36
    radius: 12
    opacity: enabled ? 1 : 0.4
    color: main ? (area.containsMouse ? Qt.lighter(tint, 1.12) : tint) : area.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06)
    border.width: chosen ? 2 : main ? 0 : 1
    border.color: chosen ? Theme.fg : Theme.hairline
    Text {
        id: label
        anchors.centerIn: parent
        text: button.text
        color: button.main ? Theme.onAccent : Theme.fg
        font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: button.clicked() }
}
