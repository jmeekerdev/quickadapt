import QtQuick
import "../../../services"
import "../../../widgets"

// Call time, a mute button, and dots for camera / screen capture.
Column {
    id: rail
    spacing: 10
    property date now: new Date()
    Timer { interval: 1000; repeat: true; running: Privacy.inMeeting; onTriggered: rail.now = new Date() }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Privacy.inMeeting ? Privacy.elapsed(rail.now) : "—"
        color: Theme.accent("meeting")
        font { family: Theme.font; pixelSize: 10; weight: Font.Black; features: { "tnum": 1 } }
    }
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        width: 36; height: 36
        visible: Privacy.hasMic
        Rectangle {
            anchors.fill: parent; radius: 18
            color: Theme.alpha(Privacy.micMuted ? Theme.danger : Theme.accent("meeting"), micArea.containsMouse ? 0.32 : Privacy.micMuted ? 0.22 : 0.18)
            border.width: 1
            border.color: Privacy.micMuted ? Theme.alpha(Theme.danger, 0.6) : Theme.alpha(Theme.accent("meeting"), 0.45)
        }
        Icon {
            anchors.centerIn: parent
            name: Privacy.micMuted ? "mic_off" : "mic"
            fill: 1; size: 19
            color: Privacy.micMuted ? Theme.danger : Theme.accent("meeting")
        }
        MouseArea { id: micArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Privacy.toggleMic() }
    }
    Repeater {
        model: [{ icon: "videocam", on: Privacy.cameraLive }, { icon: "screen_share", on: Privacy.screenLive }]
        Icon {
            required property var modelData
            anchors.horizontalCenter: parent.horizontalCenter
            name: modelData.icon
            fill: modelData.on ? 1 : 0
            size: 17
            color: modelData.on ? Theme.accent("meeting") : Theme.alpha(Theme.muted, 0.5)
        }
    }
}
