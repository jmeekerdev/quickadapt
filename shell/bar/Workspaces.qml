import Quickshell
import QtQuick
import "../services"

Row {
    id: root
    property string output: ""
    spacing: 4

    Repeater {
        model: Activity.workspaces.filter(w => !root.output || w.output === root.output)
        delegate: Rectangle {
            required property var modelData
            width: modelData.is_active ? 22 : 8
            height: 8
            radius: 4
            anchors.verticalCenter: parent.verticalCenter
            color: modelData.is_urgent ? "#f7768e"
                 : modelData.is_active ? Theme.accent(Activity.kind)
                 : modelData.active_window_id !== null ? Theme.muted : Theme.surface
            Behavior on width { NumberAnimation { duration: 150 } }

            MouseArea {
                anchors.fill: parent
                onClicked: Quickshell.execDetached(["niri", "msg", "action", "focus-workspace",
                                                    String(parent.modelData.idx)])
            }
        }
    }
}
