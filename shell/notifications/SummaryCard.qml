import QtQuick
import "../services"

// "N more arrived while you were in X" — click to open the notification center.
Rectangle {
    id: card
    property int count
    property string during
    signal timedOut()

    implicitWidth: 380
    implicitHeight: 40
    radius: 10
    color: Theme.surface
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.08)

    Timer { running: !hover.hovered; interval: 7000; onTriggered: card.timedOut() }
    HoverHandler { id: hover }
    TapHandler { onTapped: { card.timedOut(); Notifs.toggleCenter(); } }

    Text {
        anchors.centerIn: parent
        text: `${card.count} more held during ${card.during} — open history`
        color: Theme.fg
        font { family: Theme.font; pixelSize: 12 }
    }
}
