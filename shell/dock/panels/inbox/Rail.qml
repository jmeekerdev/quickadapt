import QtQuick
import "../../../services"
import "../../../widgets"

// Today's date and how many notifications are waiting.
Column {
    id: rail
    spacing: 6
    property date today: new Date()
    Timer { interval: 60000; repeat: true; running: true; onTriggered: rail.today = new Date() }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Qt.formatDate(today, "ddd").toUpperCase()
        color: Theme.accent("email")
        font { family: Theme.font; pixelSize: 9; weight: Font.Black; letterSpacing: 1.2 }
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: today.getDate()
        color: Theme.fg
        font { family: Theme.font; pixelSize: 20; weight: Font.Bold }
    }
    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 22; height: 1; color: Theme.hairline }
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        width: 30; height: 30
        Icon {
            anchors.centerIn: parent
            name: Notifs.dnd ? "notifications_off" : "notifications"
            fill: Notifs.count > 0 ? 1 : 0
            size: 20
            color: Notifs.count > 0 ? Theme.fg : Theme.muted
        }
        Rectangle {
            visible: Notifs.count > 0
            anchors { right: parent.right; top: parent.top }
            width: Math.max(15, n.implicitWidth + 6); height: 15; radius: 7.5
            color: Theme.accent("email")
            Text {
                id: n
                anchors.centerIn: parent
                text: Notifs.count
                color: Theme.bg
                font { family: Theme.font; pixelSize: 9; weight: Font.Black }
            }
        }
    }
}
