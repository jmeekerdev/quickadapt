import Quickshell
import QtQuick
import "../services"
import "../widgets"

// Chooses the screens and windows that an application may see. Nothing is chosen at first.
FocusScope {
    id: root
    required property var dialog
    readonly property var question: dialog.question
    property var chosen: []

    function toggle(id) {
        const without = chosen.filter(other => other !== id);
        chosen = without.length < chosen.length ? without : question.multiple ? chosen.concat([id]) : [id];
    }
    function share() { if (chosen.length > 0) dialog.answer({ ids: chosen }); }
    function toggleCurrent() {
        const source = question.sources[list.currentIndex];
        if (source) toggle(source.id);
    }
    Keys.onEscapePressed: Qt.quit()
    Keys.onReturnPressed: share()
    Keys.onEnterPressed: share()
    Keys.onSpacePressed: toggleCurrent()
    Keys.onUpPressed: list.decrementCurrentIndex()
    Keys.onDownPressed: list.incrementCurrentIndex()
    Component.onCompleted: forceActiveFocus()

    Column {
        id: head
        anchors { top: parent.top; left: parent.left; right: parent.right; margins: 24 }
        spacing: 6
        Text {
            width: parent.width
            text: root.question.application === "" ? "Share the screen" : root.question.application + " wants to see your screen"
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.fg
            font { family: Theme.font; pixelSize: 18; weight: Font.DemiBold }
        }
        Text {
            text: root.question.multiple ? "Choose what to share" : "Choose one to share"
            color: Theme.muted
            font { family: Theme.font; pixelSize: 13 }
        }
    }
    ListView {
        id: list
        anchors { top: head.bottom; bottom: foot.top; left: parent.left; right: parent.right; margins: 16 }
        clip: true
        spacing: 4
        currentIndex: -1
        model: root.question.sources
        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool chosen: root.chosen.includes(modelData.id)
            width: list.width; height: 48; radius: 12
            color: chosen ? Theme.alpha("#7aa2f7", 0.22) : area.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent"
            border.width: ListView.isCurrentItem ? 1 : 0
            border.color: Theme.alpha("#7aa2f7", 0.6)
            Icon {
                x: 14; anchors.verticalCenter: parent.verticalCenter
                visible: picture.source == ""
                name: row.modelData.kind === "screen" ? "desktop_windows" : "web_asset"
                size: 24
                color: Theme.muted
            }
            Image {
                id: picture
                x: 12; anchors.verticalCenter: parent.verticalCenter
                width: 28; height: 28
                sourceSize { width: 56; height: 56 }
                source: row.modelData.icon === "" ? "" : Quickshell.iconPath(row.modelData.icon, true)
            }
            Text {
                x: 54; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 100
                text: row.modelData.name
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.fg
                font { family: Theme.font; pixelSize: 14; weight: Font.Medium }
            }
            Icon {
                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                visible: row.chosen
                name: "check"
                size: 20
                color: "#7aa2f7"
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                onClicked: { list.currentIndex = row.index; root.toggle(row.modelData.id); }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: list.count === 0
            text: "There is nothing to share"
            color: Theme.muted
            font { family: Theme.font; pixelSize: 14 }
        }
    }
    Row {
        id: foot
        anchors { bottom: parent.bottom; right: parent.right; margins: 20 }
        spacing: 10
        DialogButton { text: "Cancel"; onClicked: Qt.quit() }
        DialogButton { main: true; text: "Share"; enabled: root.chosen.length > 0; onClicked: root.share() }
    }
}
