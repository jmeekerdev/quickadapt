import Quickshell
import QtQuick
import "../services"
import "../widgets"

// Chooses the application that opens a file or link.
FocusScope {
    id: root
    required property var dialog
    readonly property var question: dialog.question
    property bool always: false

    function open() {
        const chosen = question.applications[list.currentIndex];
        if (chosen) dialog.answer({ id: chosen.id, always: always });
    }
    Keys.onEscapePressed: Qt.quit()
    Keys.onReturnPressed: open()
    Keys.onEnterPressed: open()
    Keys.onUpPressed: list.decrementCurrentIndex()
    Keys.onDownPressed: list.incrementCurrentIndex()
    Component.onCompleted: forceActiveFocus()

    Column {
        id: head
        anchors { top: parent.top; left: parent.left; right: parent.right; margins: 24 }
        spacing: 6
        Text {
            width: parent.width
            text: root.question.application === "" ? "Open with" : root.question.application + " wants to open"
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.fg
            font { family: Theme.font; pixelSize: 18; weight: Font.DemiBold }
        }
        Text {
            width: parent.width
            text: root.question.target
            textFormat: Text.PlainText
            wrapMode: Text.WrapAnywhere
            maximumLineCount: 4
            elide: Text.ElideRight
            color: Theme.muted
            font { family: Theme.font; pixelSize: 13 }
        }
    }
    ListView {
        id: list
        anchors { top: head.bottom; bottom: foot.top; left: parent.left; right: parent.right; margins: 16 }
        clip: true
        spacing: 4
        model: root.question.applications
        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            width: list.width; height: 48; radius: 12
            color: ListView.isCurrentItem ? Theme.alpha("#7aa2f7", 0.22) : area.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent"
            Icon {
                x: 14; anchors.verticalCenter: parent.verticalCenter
                visible: picture.source == ""
                name: "apps"
                size: 24
                color: Theme.muted
            }
            Image {
                id: picture
                x: 12; anchors.verticalCenter: parent.verticalCenter
                width: 28; height: 28
                sourceSize { width: 56; height: 56 }
                source: Quickshell.iconPath(row.modelData.icon, true)
            }
            Text {
                x: 54; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 66
                text: row.modelData.name
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.fg
                font { family: Theme.font; pixelSize: 14; weight: Font.Medium }
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                onClicked: list.currentIndex = row.index
                onDoubleClicked: { list.currentIndex = row.index; root.open(); }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: list.count === 0
            text: "No application can open this"
            color: Theme.muted
            font { family: Theme.font; pixelSize: 14 }
        }
    }
    Item {
        id: foot
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 20 }
        height: 36
        Row {
            visible: list.count > 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: root.always ? "check_box" : "check_box_outline_blank"
                fill: root.always ? 1 : 0
                size: 20
                color: root.always ? "#7aa2f7" : Theme.muted
                MouseArea { anchors.fill: parent; onClicked: root.always = !root.always }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Always use this"
                color: Theme.fg
                font { family: Theme.font; pixelSize: 13 }
                MouseArea { anchors.fill: parent; onClicked: root.always = !root.always }
            }
        }
        Row {
            anchors.right: parent.right
            spacing: 10
            DialogButton { text: list.count > 0 ? "Cancel" : "Close"; onClicked: Qt.quit() }
            DialogButton { visible: list.count > 0; main: true; text: "Open"; onClicked: root.open() }
        }
    }
}
