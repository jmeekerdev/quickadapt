import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

// All of one app's notifications. A single one is just its card. Several
// collapse to the newest card with the others stacked underneath; click the
// stack or the header chevron to fan them out.
ColumnLayout {
    id: root
    // A delegate of a view over Notifs.groups: { key, app, items }.
    required property var modelData
    readonly property var group: modelData
    readonly property var items: group.items
    readonly property bool multi: items.length > 1
    readonly property bool open: multi && Notifs.expanded[group.key] === true
    readonly property var first: items[0]
    readonly property string iconSource: first.appIcon !== "" ? Quickshell.iconPath(first.appIcon, true) : ""
    spacing: 6

    // ── Header (only for real groups) ────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 4
        visible: root.multi
        spacing: 7
        Item {
            implicitWidth: 16; implicitHeight: 16
            IconImage {
                id: hIcon
                anchors.fill: parent
                source: root.iconSource
                visible: status === Image.Ready
            }
            Icon {
                anchors.centerIn: parent
                visible: !hIcon.visible
                name: "notifications"; fill: 1; size: 14
                color: Theme.muted
            }
        }
        Text {
            text: root.group.app
            Layout.maximumWidth: 220
            elide: Text.ElideRight
            color: Theme.fg
            font { family: Theme.font; pixelSize: 11; weight: Font.Bold; capitalization: Font.AllUppercase; letterSpacing: 0.8 }
        }
        Rectangle {
            implicitWidth: cnt.implicitWidth + 10; implicitHeight: 16
            radius: 8
            color: Theme.alpha(Theme.fg, 0.10)
            Text {
                id: cnt
                anchors.centerIn: parent
                text: root.items.length
                color: Theme.fg
                font { family: Theme.font; pixelSize: 9; weight: Font.Black }
            }
        }
        Item { Layout.fillWidth: true }
        Text {
            text: root.open ? "Show less" : "Show all"
            color: toggleArea.containsMouse ? Theme.fg : Theme.muted
            font { family: Theme.font; pixelSize: 10; weight: Font.DemiBold }
            MouseArea {
                id: toggleArea
                anchors { fill: parent; margins: -4 }
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Notifs.toggleGroup(root.group.key)
            }
        }
        IconButton {
            icon: root.open ? "expand_less" : "expand_more"
            size: 22
            onClicked: Notifs.toggleGroup(root.group.key)
        }
        IconButton { icon: "close"; size: 22; onClicked: Notifs.dismissGroup(root.group) }
    }

    // ── Collapsed: newest card with the rest peeking out below ───────
    Item {
        id: stack
        Layout.fillWidth: true
        visible: !root.open
        readonly property int layers: Math.min(2, root.items.length - 1)
        implicitHeight: newest.implicitHeight + layers * 8

        Repeater {
            model: stack.layers
            Rectangle {
                required property int index
                readonly property int depth: index + 1
                x: depth * 10
                width: stack.width - depth * 20
                y: newest.implicitHeight - 30 + depth * 8
                height: 30
                radius: 14
                color: Qt.rgba(0.16, 0.16, 0.21, 1 - depth * 0.3)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.10)
            }
        }
        // Clicking the peeking layers fans the group out.
        MouseArea {
            visible: stack.layers > 0
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: stack.layers * 8 + 4
            cursorShape: Qt.PointingHandCursor
            onClicked: Notifs.toggleGroup(root.group.key)
        }
        NotificationCard {
            id: newest
            width: stack.width
            notif: root.first
        }
    }

    // ── Expanded: every card ─────────────────────────────────────────
    Repeater {
        model: root.open ? root.items : []
        NotificationCard {
            required property var modelData
            Layout.fillWidth: true
            notif: modelData
        }
    }
}
