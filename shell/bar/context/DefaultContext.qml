import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../widgets"

// Fallback: the focused app's icon and window title.
Item {
    property var accent
    readonly property var entry: Activity.focused && Activity.focused.app_id
                                 ? DesktopEntries.heuristicLookup(Activity.focused.app_id) : null
    readonly property string iconPath: entry && entry.icon ? Quickshell.iconPath(entry.icon, true) : ""

    RowLayout {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width)
        spacing: 8

        Item {
            visible: Activity.detail !== ""
            implicitWidth: 18; implicitHeight: 18
            IconImage { anchors.fill: parent; source: iconPath; visible: iconPath !== "" }
            Icon { anchors.centerIn: parent; visible: iconPath === ""; name: Theme.icon(Activity.kind); size: 17; color: accent.a1 }
        }
        Text {
            Layout.fillWidth: true
            Layout.maximumWidth: 640
            elide: Text.ElideRight
            text: Activity.detail.replace(/\s+[-–—]\s+(Mozilla Firefox|Firefox|Chromium|Google Chrome)$/, "") || "Nothing focused — enjoy the view"
            color: Activity.detail ? Theme.fg : Theme.muted
            font { family: Theme.font; pixelSize: 13; weight: Font.Medium; italic: !Activity.detail }
        }
    }
}
