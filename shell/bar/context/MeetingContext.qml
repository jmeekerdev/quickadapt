import Quickshell
import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../widgets"

// In a call: a live dot, the call's name and timer, what's being shared, and
// a big mute button for the microphone.
Item {
    id: root
    property var accent
    readonly property bool muted: Privacy.micMuted

    SystemClock { id: clock; precision: SystemClock.Seconds; enabled: Privacy.inMeeting }

    RowLayout {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width)
        spacing: 10

        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            width: 8; height: 8; radius: 4
            color: Privacy.inMeeting ? Theme.danger : Theme.muted
            SequentialAnimation on opacity {
                running: Privacy.inMeeting
                loops: Animation.Infinite
                NumberAnimation { to: 0.3; duration: 900; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
            }
        }
        Text {
            text: Privacy.label
            color: accent.a1
            font { family: Theme.font; pixelSize: 13; weight: Font.Bold }
        }
        Text {
            text: Privacy.inMeeting ? Privacy.elapsed(clock.date) : "Not connected"
            color: Theme.muted
            font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold; features: { "tnum": 1 } }
        }
        Text {
            Layout.fillWidth: true
            Layout.maximumWidth: 360
            visible: text !== ""
            elide: Text.ElideRight
            text: Activity.kind === "meeting"
                ? Activity.detail.replace(/\s+[-–—]\s+(Mozilla Firefox|Firefox|Chromium|Google Chrome)$/, "")
                    .replace(new RegExp("^" + Privacy.label + "\\s*[-–—:]\\s*"), "") : ""
            color: Theme.fg
            font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
        }

        Chip { visible: Privacy.cameraLive; icon: "videocam"; label: "Camera"; tint: Theme.camera }
        Chip { visible: Privacy.screenLive; icon: "screen_share"; label: "Sharing"; tint: Theme.screen }

        // The mute button.
        Rectangle {
            id: mute
            visible: Privacy.hasMic
            implicitWidth: muteRow.implicitWidth + 22
            implicitHeight: 28
            radius: 14
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: root.muted ? Theme.danger : Theme.alpha(accent.a1, area.containsMouse ? 0.34 : 0.22) }
                GradientStop { position: 1; color: root.muted ? Theme.mic : Theme.alpha(accent.a2, area.containsMouse ? 0.30 : 0.16) }
            }
            border.width: 1
            border.color: root.muted ? Qt.lighter(Theme.danger, 1.2) : Theme.alpha(accent.a1, 0.5)
            scale: area.pressed ? 0.92 : 1
            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }

            Row {
                id: muteRow
                anchors.centerIn: parent
                spacing: 5
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.muted ? "mic_off" : "mic"
                    fill: 1
                    size: 17
                    color: root.muted ? Theme.onAccent : Theme.fg
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.muted ? "Muted" : "Mute"
                    color: root.muted ? Theme.onAccent : Theme.fg
                    font { family: Theme.font; pixelSize: 12; weight: Font.Bold }
                }
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Privacy.toggleMic()
            }
        }
    }

    component Chip: Rectangle {
        property string icon
        property string label
        property color tint
        implicitWidth: chipRow.implicitWidth + 16
        implicitHeight: 22
        radius: 11
        color: Theme.alpha(tint, 0.14)
        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 4
            Icon { anchors.verticalCenter: parent.verticalCenter; name: parent.parent.icon; fill: 1; size: 14; color: parent.parent.tint }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: parent.parent.label
                color: parent.parent.tint
                font { family: Theme.font; pixelSize: 10; weight: Font.Bold; capitalization: Font.AllUppercase; letterSpacing: 0.8 }
            }
        }
    }
}
