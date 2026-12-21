import QtQuick
import QtQuick.Layouts
import "../../services"

// Working with Claude: show the session/task title prominently.
Item {
    RowLayout {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width)
        spacing: 8

        Text {
            text: "✳"
            color: Theme.accent("claude")
            font.pixelSize: 14
        }
        Text {
            Layout.fillWidth: true
            Layout.maximumWidth: 600
            elide: Text.ElideRight
            text: Activity.detail.replace(/^✳\s*/, "")
            color: Theme.fg
            font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
        }
    }
}
