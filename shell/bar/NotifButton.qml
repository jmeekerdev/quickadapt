import QtQuick
import "../services"

// Bell: left click toggles history, right click toggles Do Not Disturb.
// The count turns the activity accent while notifications are being held.
Item {
    implicitWidth: row.implicitWidth
    implicitHeight: 22

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4
        Text {
            text: Notifs.dnd ? "🔕" : "🔔"
            font.pixelSize: 13
            opacity: Notifs.holding ? 0.6 : 1
        }
        Text {
            visible: Notifs.count > 0
            text: Notifs.count
            color: Notifs.held.length > 0 ? Theme.accent(Activity.kind) : Theme.muted
            font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
        }
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => {
            if (m.button === Qt.RightButton) Notifs.dnd = !Notifs.dnd;
            else Notifs.toggleCenter();
        }
    }
}
