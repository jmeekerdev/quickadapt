import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

// Notification history: grows down out of the bar under the bell at its
// right end, as tall as its content (up to the screen). Toggle from the bell; click
// outside or press Esc to close.
PanelWindow {
    id: center
    screen: Activity.focusedScreen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickadapt-center"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"

    readonly property bool open: Notifs.centerOpen
    AnimatedAccent { id: acc }
    readonly property int inset: Theme.frameThickness
    // The screen's width, not the window's: the window is 0 wide until it
    // maps, which would sweep the panel in from the left edge.
    readonly property int sw: screen ? screen.width : 1920

    // Stay mapped while closing. A timer, not the animation: the blob
    // depends on the window's width, which depends on it being mapped.
    visible: open || unmapDelay.running
    onOpenChanged: if (!open) unmapDelay.restart()
    Timer { id: unmapDelay; interval: Theme.spatialMs + 60 }

    // Click outside to close.
    MouseArea {
        anchors.fill: parent
        onClicked: Notifs.centerOpen = false
    }

    // The panel grows down out of the bar, merged into the frame's corner.
    EdgeBlob {
        id: blob
        anchors.fill: parent
        edge: "top"
        line: Theme.barReserve
        length: 410
        start: center.sw - Theme.frameThickness - length
        flushEnd: true
        depth: center.open ? panel.height : 0
        Behavior on depth { NumberAnimation { duration: Theme.spatialMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.spatial } }
        glow: Theme.alpha(acc.a1, 0.3)
    }

    Item {
        x: blob.start
        y: blob.line
        width: blob.length
        height: Math.max(0, blob.depth)
        clip: true

        Item {
            id: panel
            width: parent.width
            // Rides on the blob's lower edge as it grows.
            y: parent.height - height
            height: Math.min(center.height - blob.line - center.inset - Theme.frameRadius, col.implicitHeight + 32)
            opacity: center.open ? 1 : 0
            focus: true
            Keys.onEscapePressed: Notifs.centerOpen = false
            Behavior on opacity { NumberAnimation { duration: Theme.calmMs } }
            // Clicks on the panel stay on the panel.
            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: col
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
                    // Asks for what it holds; the panel caps it at the screen.
                    Layout.preferredHeight: Notifs.count === 0 ? 200 : contentHeight + bottomMargin
                    bottomMargin: 8   // room for the last group's stacked-card edge
                    clip: true
                    spacing: 10
                    model: Notifs.groups
                    delegate: NotificationGroup {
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
                        parent: list   // not the content item, which is 0px tall when empty
                        anchors.centerIn: parent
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
