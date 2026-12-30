import Quickshell
import QtQuick
import "../services"
import "../widgets"

// Asks whether an application may do something from now on. No button is chosen at first,
// because the question can appear while someone is typing.
FocusScope {
    id: root
    required property var dialog
    readonly property var question: dialog.question
    property int chosen: -1
    readonly property var about: ({
        "microphone": { icon: "mic", text: "use the microphone" },
        "camera": { icon: "videocam", text: "use the camera" },
    })[question.permission] || { icon: "lock", text: "use " + question.permission }

    function press() { if (chosen >= 0) dialog.answer({ allow: chosen === 1 }); }
    Keys.onEscapePressed: Qt.quit()
    Keys.onReturnPressed: press()
    Keys.onEnterPressed: press()
    Keys.onLeftPressed: chosen = 0
    Keys.onRightPressed: chosen = 1
    Keys.onTabPressed: chosen = chosen === 0 ? 1 : 0
    Component.onCompleted: forceActiveFocus()

    Icon {
        id: symbol
        anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: 26 }
        name: root.about.icon
        size: 40
        color: "#7aa2f7"
    }
    Column {
        anchors { top: symbol.bottom; left: parent.left; right: parent.right; margins: 24; topMargin: 14 }
        spacing: 8
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.question.application + " wants to " + root.about.text
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            color: Theme.fg
            font { family: Theme.font; pixelSize: 17; weight: Font.DemiBold }
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "Your answer counts until you change it."
            color: Theme.muted
            font { family: Theme.font; pixelSize: 13 }
        }
    }
    Row {
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; margins: 22 }
        spacing: 12
        DialogButton { text: "Don't allow"; chosen: root.chosen === 0; onClicked: root.dialog.answer({ allow: false }) }
        DialogButton { main: true; text: "Allow"; chosen: root.chosen === 1; onClicked: root.dialog.answer({ allow: true }) }
    }
}
