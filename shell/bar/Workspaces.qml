import Quickshell
import QtQuick
import "../services"

// niri workspaces on this output: active = gradient capsule with its number,
// occupied = solid dot, empty = hollow ring, urgent = red.
Rectangle {
    id: root
    property string output: ""
    property var accent

    implicitWidth: row.implicitWidth + 14
    implicitHeight: 24
    radius: height / 2
    color: Qt.rgba(1, 1, 1, 0.04)
    border.width: 1
    border.color: Theme.hairline

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5

        Repeater {
            model: Activity.workspaces.filter(w => !root.output || w.output === root.output)
            delegate: Item {
                id: ws
                required property var modelData
                readonly property bool active: modelData.is_active
                readonly property bool occupied: modelData.active_window_id !== null
                width: active ? 26 : 12
                height: 16
                anchors.verticalCenter: parent.verticalCenter
                Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }

                Rectangle {
                    anchors.centerIn: parent
                    width: ws.active ? parent.width : (area.containsMouse ? 10 : 8)
                    height: ws.active ? 16 : width
                    radius: height / 2
                    Behavior on width { NumberAnimation { duration: 160 } }
                    gradient: ws.active ? activeGrad : null
                    color: ws.modelData.is_urgent ? Theme.danger
                         : ws.occupied ? Qt.rgba(1, 1, 1, area.containsMouse ? 0.75 : 0.5)
                         : "transparent"
                    border.width: ws.active || ws.occupied || ws.modelData.is_urgent ? 0 : 1.5
                    border.color: Qt.rgba(1, 1, 1, area.containsMouse ? 0.6 : 0.3)

                    Text {
                        anchors.centerIn: parent
                        visible: ws.active
                        text: ws.modelData.idx
                        color: Theme.onAccent
                        font { family: Theme.font; pixelSize: 10; weight: Font.Black }
                    }
                }
                Gradient {
                    id: activeGrad
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: root.accent.a1 }
                    GradientStop { position: 1; color: root.accent.a2 }
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["niri", "msg", "action", "focus-workspace",
                                                        String(ws.modelData.idx)])
                }
            }
        }
    }
}
