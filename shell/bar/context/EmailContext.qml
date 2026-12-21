import QtQuick
import QtQuick.Layouts
import "../../services"

// Checking mail: subject/inbox title, plus unread count parsed from "Inbox (N)".
Item {
    readonly property var unread: {
        const m = Activity.detail.match(/\((\d+)\)/);
        return m ? parseInt(m[1]) : 0;
    }

    RowLayout {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width)
        spacing: 8

        Rectangle {
            visible: unread > 0
            implicitWidth: count.implicitWidth + 12
            implicitHeight: 18
            radius: 9
            color: Theme.accent("email")
            Text {
                id: count
                anchors.centerIn: parent
                text: unread
                color: Theme.bg
                font { family: Theme.font; pixelSize: 11; weight: Font.Bold }
            }
        }
        Text {
            Layout.fillWidth: true
            Layout.maximumWidth: 600
            elide: Text.ElideRight
            text: Activity.detail
            color: Theme.fg
            font { family: Theme.font; pixelSize: 13 }
        }
    }
}
