import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"

// History sidebar on the right. Toggle from the bar bell; Esc closes.
PanelWindow {
    id: center
    screen: Quickshell.screens[0]
    anchors { top: true; right: true; bottom: true }
    margins { top: 8; right: 8; bottom: 8 }
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickadapt-center"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    color: "transparent"

    visible: Notifs.centerOpen
    implicitWidth: 400

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: Theme.bg
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)
        focus: true
        Keys.onEscapePressed: Notifs.centerOpen = false

        ColumnLayout {
            anchors { fill: parent; margins: 12 }
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: "Notifications"
                    color: Theme.fg
                    font { family: Theme.font; pixelSize: 15; weight: Font.DemiBold }
                }
                Pill {
                    text: Notifs.dnd ? "DND on" : "DND off"
                    active: Notifs.dnd
                    onClicked: Notifs.dnd = !Notifs.dnd
                }
                Pill {
                    text: "Clear"
                    visible: Notifs.count > 0
                    onClicked: Notifs.clearAll()
                }
            }

            Text {
                visible: Notifs.holding && !Notifs.dnd
                text: `Popups held while in ${Activity.label}`
                color: Theme.muted
                font { family: Theme.font; pixelSize: 11 }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 8
                model: Notifs.history.slice().reverse()
                delegate: NotificationCard {
                    required property var modelData
                    notif: modelData
                    width: ListView.view.width
                }

                Text {
                    anchors.centerIn: parent
                    visible: Notifs.count === 0
                    text: "Nothing here"
                    color: Theme.muted
                    font { family: Theme.font; pixelSize: 13 }
                }
            }
        }
    }

    component Pill: Rectangle {
        id: pill
        property string text
        property bool active: false
        signal clicked()
        implicitWidth: t.implicitWidth + 16
        implicitHeight: 24
        radius: 12
        color: active ? Theme.accent("email") : (a.containsMouse ? Theme.surface : "transparent")
        border.width: 1
        border.color: Theme.surface
        Text {
            id: t
            anchors.centerIn: parent
            text: pill.text
            color: pill.active ? Theme.bg : Theme.fg
            font { family: Theme.font; pixelSize: 11 }
        }
        MouseArea { id: a; anchors.fill: parent; hoverEnabled: true; onClicked: pill.clicked() }
    }
}
