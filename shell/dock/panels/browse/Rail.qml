import Quickshell
import QtQuick
import "../../../services"
import "../../../widgets"

// Copy the current link; the clipboard with its count.
Column {
    id: rail
    spacing: 10
    readonly property string url: Activity.browser && Activity.browser.url ? Activity.browser.url : ""
    property bool copied: false
    Timer { id: off; interval: 1200; onTriggered: rail.copied = false }

    IconButton {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: rail.url !== ""
        icon: rail.copied ? "check" : "link"
        size: 32
        onClicked: {
            Quickshell.execDetached(["sh", "-c", 'wl-copy -- "$1" >/dev/null 2>&1', "sh", rail.url]);
            rail.copied = true;
            off.restart();
        }
    }
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        width: 32; height: 32
        Icon { anchors.centerIn: parent; name: "content_paste"; size: 19; color: Theme.accent("browsing") }
        Rectangle {
            visible: ClipHistory.entries.length > 0
            anchors { right: parent.right; top: parent.top; rightMargin: -2 }
            width: Math.max(15, n.implicitWidth + 6); height: 15; radius: 7.5
            color: Theme.accent("browsing")
            Text {
                id: n
                anchors.centerIn: parent
                text: ClipHistory.entries.length
                color: Theme.bg
                font { family: Theme.font; pixelSize: 9; weight: Font.Black }
            }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Launcher.openClipboard() }
    }
}
