import QtQuick
import "../services"
import "../widgets"

// Bell: left click toggles history, right click toggles Do Not Disturb.
// Held notifications (during video/Claude) tint it with the activity accent.
Rectangle {
    id: btn
    property var accent
    readonly property bool held: Notifs.held.length > 0

    implicitWidth: 28
    implicitHeight: 28
    radius: 14
    color: area.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
    Behavior on color { ColorAnimation { duration: 120 } }

    Icon {
        id: bell
        anchors.centerIn: parent
        name: Notifs.dnd ? "notifications_off" : btn.held ? "notifications_paused"
            : Notifs.count > 0 ? "notifications_unread" : "notifications"
        fill: Notifs.count > 0 ? 1 : 0
        size: 18
        color: Notifs.dnd ? Theme.muted : btn.held ? btn.accent.a1 : Theme.fg
    }

    // Count bubble.
    Rectangle {
        visible: Notifs.count > 0 && !Notifs.dnd
        anchors { right: parent.right; top: parent.top; rightMargin: -1; topMargin: 0 }
        width: Math.max(14, n.implicitWidth + 6)
        height: 14
        radius: 7
        color: btn.held ? btn.accent.a1 : Theme.danger
        border.width: 1.5
        border.color: Theme.glassHi
        Text {
            id: n
            anchors.centerIn: parent
            text: Notifs.count > 9 ? "9+" : Notifs.count
            color: Theme.onAccent
            font { family: Theme.font; pixelSize: 8; weight: Font.Black }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => {
            if (m.button === Qt.RightButton) Notifs.dnd = !Notifs.dnd;
            else Notifs.toggleCenter();
        }
    }
}
