import QtQuick
import "../services"

Rectangle {
    implicitWidth: text.implicitWidth + 16
    implicitHeight: 20
    radius: 10
    color: Theme.surface
    border.color: Theme.accent(Activity.kind)
    border.width: 1
    opacity: Activity.online ? 1 : 0.5

    Text {
        id: text
        anchors.centerIn: parent
        text: Activity.online ? Activity.label : "offline"
        color: Theme.accent(Activity.kind)
        font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
    }
}
