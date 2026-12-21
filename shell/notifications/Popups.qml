import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"

// Popup stack in the top-right corner, tucked under the bar's right edge.
PanelWindow {
    screen: Quickshell.screens[0]
    anchors { top: true; right: true }
    margins { top: 2; right: Theme.barGap + 4 - pad }
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickadapt-popups"
    color: "transparent"
    mask: Region { item: stack }

    // Transparent padding so card glows aren't clipped.
    readonly property int pad: 24

    visible: Notifs.popups.length > 0
    implicitWidth: 380 + 2 * pad
    implicitHeight: stack.implicitHeight + 2 * pad

    ColumnLayout {
        id: stack
        x: pad; y: pad / 2
        width: 380
        spacing: 10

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
                        more: modelData.more || 0
                        onTimedOut: Notifs.hidePopup(modelData.key)
                    }
                }
                Component {
                    id: summaryC
                    SummaryCard {
                        count: modelData.summary
                        during: modelData.during
                        apps: modelData.apps || ""
                        onTimedOut: Notifs.hidePopup(modelData.key)
                    }
                }
            }
        }
    }
}
