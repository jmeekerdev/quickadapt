import QtQuick
import "../../../services"
import "../../../widgets"

// Play/pause with a progress ring.
// Dimmed and inert when nothing is playing.
Column {
    spacing: 8
    enabled: Media.active
    opacity: enabled ? 1 : 0.4
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        width: 36; height: 36
        Rectangle { anchors.fill: parent; radius: 18; color: Theme.alpha(Theme.accent("video"), 0.15) }
        Icon {
            anchors.centerIn: parent
            name: Media.playing ? "pause" : "play_arrow"
            fill: 1; size: 20
            color: Theme.accent("video")
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.toggle() }
    }
    IconButton { anchors.horizontalCenter: parent.horizontalCenter; icon: "skip_next"; size: 30; onClicked: Media.next() }
}
