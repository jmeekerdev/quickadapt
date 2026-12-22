import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../widgets"

// Checking mail: unread count (parsed from "Inbox (N)") and the subject/inbox title.
Item {
    property var accent
    readonly property int unread: {
        const m = Activity.detail.match(/\((\d+)\)/);
        return m ? parseInt(m[1]) : 0;
    }

    RowLayout {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width)
        spacing: 8

        Item {
            implicitWidth: 22; implicitHeight: 22
            Icon { anchors.centerIn: parent; name: unread > 0 ? "mark_email_unread" : "drafts"; fill: 1; size: 19; color: accent.a1 }
        }
        Rectangle {
            visible: unread > 0
            implicitWidth: count.implicitWidth + 14
            implicitHeight: 18
            radius: 9
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: accent.a1 }
                GradientStop { position: 1; color: accent.a2 }
            }
            Text {
                id: count
                anchors.centerIn: parent
                text: unread + " unread"
                color: Theme.onAccent
                font { family: Theme.font; pixelSize: 10; weight: Font.Black }
            }
        }
        Text {
            Layout.fillWidth: true
            Layout.maximumWidth: 600
            elide: Text.ElideRight
            text: Activity.detail.replace(/^\S*\s*\(\d+\)\s*[-–—]?\s*/, "") || Activity.detail
            color: Theme.fg
            font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
        }
    }
}
