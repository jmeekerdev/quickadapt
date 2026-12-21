import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"

// Popup stack in the top-right corner, below the bar.
PanelWindow {
    screen: Quickshell.screens[0]
    anchors { top: true; right: true }
    margins { top: 8; right: 8 }
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickadapt-popups"
    color: "transparent"

    visible: Notifs.popups.length > 0
    implicitWidth: 380
    implicitHeight: stack.implicitHeight

    ColumnLayout {
        id: stack
        width: parent.width
        spacing: 8

        Repeater {
            model: Notifs.popups
            delegate: Loader {
                required property var modelData
                Layout.fillWidth: true
                sourceComponent: modelData.notif ? cardC : modelData.alert ? alertC : summaryC

                Component {
                    id: alertC
                    AlertCard {
                        alert: modelData.alert
                        onTimedOut: Notifs.hidePopup(modelData.key)
                    }
                }

                Component {
                    id: cardC
                    NotificationCard {
                        notif: modelData.notif
                        popup: true
                        onTimedOut: Notifs.hidePopup(modelData.key)
                    }
                }
                Component {
                    id: summaryC
                    SummaryCard {
                        count: modelData.summary
                        during: modelData.during
                        onTimedOut: Notifs.hidePopup(modelData.key)
                    }
                }
            }
        }
    }
}
