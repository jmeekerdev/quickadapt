import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

// Title row for a dock panel: tinted glyph tile, title, one line of status.
// Leaves room on the right for the pin button.
RowLayout {
    property string icon
    property string title
    property string subtitle
    property color tint: Theme.fg
    Layout.fillWidth: true
    Layout.rightMargin: 30
    spacing: 10

    Rectangle {
        implicitWidth: 34; implicitHeight: 34; radius: 10
        color: Theme.alpha(tint, 0.16)
        border.width: 1
        border.color: Theme.alpha(tint, 0.35)
        Icon { anchors.centerIn: parent; name: icon; fill: 1; size: 19; color: tint }
    }
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 0
        Text {
            text: title
            color: Theme.fg
            font { family: Theme.font; pixelSize: 16; weight: Font.Bold }
        }
        Text {
            Layout.fillWidth: true
            visible: subtitle !== ""
            text: subtitle
            elide: Text.ElideRight
            color: Theme.muted
            font { family: Theme.font; pixelSize: 11; weight: Font.Medium }
        }
    }
}
