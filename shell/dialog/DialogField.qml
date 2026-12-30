import QtQuick
import "../services"

// One line of text.
Rectangle {
    id: field
    property alias text: input.text
    property alias input: input
    property string hint
    signal accepted()

    implicitHeight: 36
    radius: 12
    color: Qt.rgba(1, 1, 1, 0.05)
    border.width: 1
    border.color: input.activeFocus ? Theme.alpha("#7aa2f7", 0.6) : Theme.hairline
    TextInput {
        id: input
        anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
        verticalAlignment: TextInput.AlignVCenter
        clip: true
        color: Theme.fg
        selectionColor: Theme.alpha("#7aa2f7", 0.5)
        selectByMouse: true
        font { family: Theme.font; pixelSize: 13 }
        onAccepted: field.accepted()
    }
    Text {
        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
        visible: input.text === ""
        text: field.hint
        color: Theme.muted
        font: input.font
    }
}
