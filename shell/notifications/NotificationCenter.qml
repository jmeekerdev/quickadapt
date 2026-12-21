import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

// History sidebar that slides in from the right. Toggle from the bar bell; Esc closes.
PanelWindow {
    id: center
    screen: Quickshell.screens[0]
    anchors { top: true; right: true; bottom: true }
    margins { top: 2; bottom: Theme.barGap; right: Theme.barGap + 4 }
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickadapt-center"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    color: "transparent"
    mask: Region { item: panel }

    readonly property int pad: 24
    readonly property bool open: Notifs.centerOpen

    // Stay mapped while sliding out.
    visible: open || slide.running
    implicitWidth: 410 + pad

    Glass {
        id: panel
        y: center.pad / 2
        width: 410
        height: parent.height - y
        x: center.open ? center.pad : center.pad + 440
        tint: Theme.accent(Notifs.openedKind)
        glow: 0.30
        radius: 18
        focus: true
        Keys.onEscapePressed: Notifs.centerOpen = false

        Behavior on x {
            NumberAnimation { id: slide; duration: 340; easing.type: Easing.OutCubic }
        }

        ColumnLayout {
            anchors { fill: parent; margins: 16 }
            spacing: 12

            // Header: title + count, DND toggle, clear.
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    text: "Notifications"
                    color: Theme.fg
                    font { family: Theme.font; pixelSize: 18; weight: Font.Bold }
                }
                Rectangle {
                    visible: Notifs.count > 0
                    implicitWidth: cnt.implicitWidth + 12; implicitHeight: 18
                    radius: 9
                    color: Theme.alpha(Theme.fg, 0.10)
                    Text {
                        id: cnt
                        anchors.centerIn: parent
                        text: Notifs.count
                        color: Theme.fg
                        font { family: Theme.font; pixelSize: 10; weight: Font.Bold }
                    }
                }
                Item { Layout.fillWidth: true }
                Toggle {
                    icon: Notifs.dnd ? "notifications_off" : "notifications_active"
                    text: Notifs.dnd ? "Silenced" : "Alerts on"
                    active: Notifs.dnd
                    onClicked: Notifs.dnd = !Notifs.dnd
                }
                IconButton {
                    icon: "clear_all"
                    size: 30
                    visible: Notifs.count > 0
                    onClicked: Notifs.clearAll()
                }
            }

            // Why popups are quiet right now.
            Rectangle {
                Layout.fillWidth: true
                visible: Notifs.openedHolding && !Notifs.dnd
                implicitHeight: 34
                radius: 10
                color: Theme.alpha(Theme.accent(Notifs.openedKind), 0.12)
                border.width: 1
                border.color: Theme.alpha(Theme.accent(Notifs.openedKind), 0.35)
                RowLayout {
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    spacing: 8
                    Icon { name: Theme.icon(Notifs.openedKind); fill: 1; size: 16; color: Theme.accent(Notifs.openedKind) }
                    Text {
                        Layout.fillWidth: true
                        text: `Popups held while you're in ${Notifs.openedLabel}`
                        color: Theme.fg
                        font { family: Theme.font; pixelSize: 11; weight: Font.Medium }
                    }
                }
            }

            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 10
                model: Notifs.history.slice().reverse()
                delegate: NotificationCard {
                    required property var modelData
                    notif: modelData
                    width: ListView.view.width
                }
                add: Transition {
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 200 }
                }
                displaced: Transition {
                    NumberAnimation { property: "y"; duration: 220; easing.type: Easing.OutCubic }
                }

                // Empty state.
                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height * 0.22
                    visible: Notifs.count === 0
                    spacing: 10
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 72; height: 72; radius: 36
                        color: Theme.alpha(Theme.accent(Notifs.openedKind), 0.10)
                        border.width: 1
                        border.color: Theme.alpha(Theme.accent(Notifs.openedKind), 0.25)
                        Icon {
                            anchors.centerIn: parent
                            name: "done_all"
                            size: 34
                            color: Theme.accent(Notifs.openedKind)
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "All caught up"
                        color: Theme.fg
                        font { family: Theme.font; pixelSize: 15; weight: Font.DemiBold }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Nothing new — go make something."
                        color: Theme.muted
                        font { family: Theme.font; pixelSize: 12 }
                    }
                }
            }
        }
    }

    component Toggle: Rectangle {
        id: tog
        property string icon
        property string text
        property bool active: false
        signal clicked()
        implicitWidth: r.implicitWidth + 20
        implicitHeight: 30
        radius: 15
        color: active ? Theme.alpha(Theme.accent("email"), 0.22)
             : a.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04)
        border.width: 1
        border.color: active ? Theme.alpha(Theme.accent("email"), 0.6) : Theme.hairline
        Behavior on color { ColorAnimation { duration: 150 } }
        Row {
            id: r
            anchors.centerIn: parent
            spacing: 5
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: tog.icon; fill: tog.active ? 1 : 0; size: 16
                color: tog.active ? Theme.accent("email") : Theme.fg
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: tog.text
                color: tog.active ? Theme.accent("email") : Theme.fg
                font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
            }
        }
        MouseArea { id: a; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tog.clicked() }
    }
}
