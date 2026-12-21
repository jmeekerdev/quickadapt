import Quickshell
import QtQuick
import QtQuick.Layouts
import "../services"
import "context"

PanelWindow {
    id: bar
    required property var modelData
    screen: modelData

    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.barHeight
    color: Theme.bg

    readonly property color accent: Theme.accent(Activity.kind)

    // Thin accent line that recolours with the activity.
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 2
        color: bar.accent
        Behavior on color { ColorAnimation { duration: 250 } }
    }

    RowLayout {
        anchors { fill: parent; leftMargin: 8; rightMargin: 10; bottomMargin: 2 }
        spacing: 12

        Workspaces { output: bar.screen ? bar.screen.name : "" }
        ActivityBadge {}

        // Activity-specific middle section.
        Loader {
            Layout.fillWidth: true
            Layout.fillHeight: true
            sourceComponent: {
                switch (Activity.kind) {
                case "video": return videoCtx;
                case "claude": return claudeCtx;
                case "email": return emailCtx;
                default: return defaultCtx;
                }
            }
        }

        ClaudeSessions {}
        NotifButton {}
        Clock {}
    }

    Component { id: videoCtx; VideoContext {} }
    Component { id: claudeCtx; ClaudeContext {} }
    Component { id: emailCtx; EmailContext {} }
    Component { id: defaultCtx; DefaultContext {} }
}
