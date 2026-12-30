import Quickshell
import QtQuick
import "../services"
import "../widgets"

// Asks whether an application may connect to another machine. No button is chosen at first,
// because the question can appear while someone is typing.
FocusScope {
    id: root
    required property var dialog
    readonly property var question: dialog.question
    readonly property var answers: ["no", "now", "always"]
    property int chosen: -1

    function press() { if (chosen >= 0) dialog.answer({ answer: answers[chosen] }); }
    Keys.onEscapePressed: Qt.quit()
    Keys.onReturnPressed: press()
    Keys.onEnterPressed: press()
    Keys.onLeftPressed: chosen = Math.max(0, chosen - 1)
    Keys.onRightPressed: chosen = Math.min(answers.length - 1, chosen + 1)
    Keys.onTabPressed: chosen = (chosen + 1) % answers.length
    Component.onCompleted: forceActiveFocus()

    Icon {
        id: symbol
        anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: 26 }
        name: "language"
        size: 40
        color: "#7aa2f7"
    }
    Column {
        anchors { top: symbol.bottom; left: parent.left; right: parent.right; margins: 24; topMargin: 14 }
        spacing: 8
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.question.application + " wants to connect to"
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.fg
            font { family: Theme.font; pixelSize: 17; weight: Font.DemiBold }
        }
        // The end of a name says whose it is, so a long one loses its beginning.
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.question.host
            textFormat: Text.PlainText
            elide: Text.ElideLeft
            color: "#7aa2f7"
            font { family: Theme.font; pixelSize: 17; weight: Font.DemiBold }
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "It could send anything it knows to this host.\nA refusal counts until it ends."
            wrapMode: Text.Wrap
            color: Theme.muted
            font { family: Theme.font; pixelSize: 13 }
        }
    }
    Row {
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; margins: 22 }
        spacing: 12
        DialogButton { text: "Don't allow"; chosen: root.chosen === 0; onClicked: root.dialog.answer({ answer: "no" }) }
        DialogButton { main: true; text: "Until it ends"; chosen: root.chosen === 1; onClicked: root.dialog.answer({ answer: "now" }) }
        DialogButton { text: "Always"; chosen: root.chosen === 2; onClicked: root.dialog.answer({ answer: "always" }) }
    }
}
