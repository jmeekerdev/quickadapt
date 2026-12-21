import QtQuick
import "../../../services"
import "../../../widgets"

// Two upright gauges (CPU, memory), the temperature, then a spark per
// Claude session.
Column {
    spacing: 8
    Component.onCompleted: SysMon.users++
    Component.onDestruction: SysMon.users--

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 6
        Gauge { value: SysMon.cpu; tint: Theme.accent("coding"); label: "C" }
        Gauge { value: SysMon.mem; tint: Theme.accent2("coding"); label: "M" }
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: SysMon.temp > 0
        text: Math.round(SysMon.temp) + "°"
        color: SysMon.temp > 85 ? Theme.danger : Theme.muted
        font { family: Theme.font; pixelSize: 10; weight: Font.Bold; features: { "tnum": 1 } }
    }
    Repeater {
        model: Activity.claude
        delegate: Icon {
            id: g
            required property var modelData
            anchors.horizontalCenter: parent.horizontalCenter
            name: modelData.state === "waiting" ? "front_hand" : "asterisk"
            size: 16; weight: 700; fill: 1
            color: modelData.state === "waiting" ? Theme.danger
                 : modelData.state === "working" ? Theme.accent("claude") : Theme.muted
            RotationAnimation on rotation {
                running: g.modelData.state === "working"
                from: 0; to: 360; duration: 2200; loops: Animation.Infinite
                onRunningChanged: if (!running) g.rotation = 0
            }
            MouseArea {
                anchors.fill: parent
                enabled: g.modelData.window_id !== null
                cursorShape: Qt.PointingHandCursor
                onClicked: Activity.focusWindow(g.modelData.window_id)
            }
        }
    }

    component Gauge: Column {
        property real value
        property color tint
        property string label
        spacing: 3
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 7; height: 64; radius: 3.5
            color: Qt.rgba(1, 1, 1, 0.07)
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: Math.max(width, parent.height * value)
                radius: width / 2
                color: value > 0.9 ? Theme.danger : tint
                Behavior on height { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: label
            color: Theme.muted
            font { family: Theme.font; pixelSize: 8; weight: Font.Black }
        }
    }
}
