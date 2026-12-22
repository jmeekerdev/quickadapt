import Quickshell
import QtQuick
import "../services"
import "../widgets"

// Glowing dots for the mic (amber), camera (green) and screen share (blue)
// while any app captures them. Hover lists who. During a call, the pill also
// carries the call's name and timer (unless the call is focused and the
// centre shows it), and the mic dot becomes a mute button.
Rectangle {
    id: pill
    readonly property bool shown: Privacy.anyLive || Privacy.inMeeting
    readonly property bool showCall: Privacy.inMeeting && !Privacy.callFocused
    readonly property color callTint: Theme.accent("meeting")

    visible: implicitWidth > 1
    implicitWidth: shown ? row.implicitWidth + 10 : 0
    implicitHeight: 28
    clip: true
    radius: 14
    color: Privacy.inMeeting ? Theme.alpha(callTint, 0.10) : Qt.rgba(1, 1, 1, 0.04)
    border.width: 1
    border.color: Privacy.inMeeting && Privacy.micMuted ? Theme.alpha(Theme.danger, 0.55)
        : Privacy.inMeeting ? Theme.alpha(callTint, 0.40) : Theme.hairline
    Behavior on implicitWidth { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on border.color { ColorAnimation { duration: 200 } }

    SystemClock { id: clock; precision: SystemClock.Seconds; enabled: pill.showCall }

    function names(list) { return list.map(e => e.name).join(", "); }
    readonly property string who: [
        Privacy.micLive ? `Mic: ${names(Privacy.mic)}` : "",
        Privacy.cameraLive ? `Camera: ${names(Privacy.camera)}` : "",
        Privacy.screenLive ? `Screen: ${names(Privacy.screen)}` : ""
    ].filter(s => s).join(" · ")

    Row {
        id: row
        x: 5
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        // Call name + timer.
        Row {
            visible: pill.showCall
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            leftPadding: 4
            rightPadding: 4
            Rectangle {
                id: live
                anchors.verticalCenter: parent.verticalCenter
                width: 7; height: 7; radius: 3.5
                color: Theme.danger
                SequentialAnimation on opacity {
                    running: pill.showCall
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.3; duration: 900; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: `${Privacy.label} · ${Privacy.elapsed(clock.date)}`
                width: Math.min(implicitWidth, 220)
                elide: Text.ElideMiddle   // keep the start of the name and the timer
                color: Theme.fg
                font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold; features: { "tnum": 1 } }
            }
        }

        Dot {
            visible: Privacy.micLive || Privacy.inMeeting
            icon: Privacy.micMuted ? "mic_off" : "mic"
            tint: Privacy.micMuted ? Theme.danger : Theme.mic
            live: Privacy.micLive && !Privacy.micMuted
            clickable: true
            onClicked: Privacy.toggleMic()
        }
        Dot { visible: Privacy.cameraLive; icon: "videocam"; tint: Theme.camera; live: true }
        Dot { visible: Privacy.screenLive; icon: "screen_share"; tint: Theme.screen; live: true }

        // Who's capturing, on hover.
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: hover.hovered && pill.who !== ""
            leftPadding: 2
            rightPadding: 6
            text: pill.who
            width: Math.min(implicitWidth, 320)
            elide: Text.ElideRight
            color: Theme.muted
            font { family: Theme.font; pixelSize: 11; weight: Font.Medium }
        }
    }
    HoverHandler { id: hover }

    component Dot: Item {
        id: dot
        property string icon
        property color tint
        property bool live
        property bool clickable: false
        signal clicked()

        implicitWidth: 26
        implicitHeight: 26
        anchors.verticalCenter: parent.verticalCenter

        // Halo that breathes while live.
        Rectangle {
            id: halo
            anchors.centerIn: parent
            width: 22; height: 22; radius: 11
            color: Theme.alpha(dot.tint, area.containsMouse && dot.clickable ? 0.30 : 0.16)
            Behavior on color { ColorAnimation { duration: 150 } }
            SequentialAnimation on scale {
                running: dot.live && dot.visible
                loops: Animation.Infinite
                NumberAnimation { to: 1.12; duration: 1100; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.92; duration: 1100; easing.type: Easing.InOutSine }
                onRunningChanged: if (!running) halo.scale = 1
            }
        }
        Icon {
            anchors.centerIn: parent
            name: dot.icon
            fill: 1
            size: 15
            color: dot.tint
        }
        // The glowing dot.
        Rectangle {
            visible: dot.live
            x: parent.width - 8; y: 3
            width: 5; height: 5; radius: 2.5
            color: dot.tint
            border.width: 1
            border.color: Qt.lighter(dot.tint, 1.4)
        }
        MouseArea {
            id: area
            anchors.fill: parent
            enabled: dot.clickable
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: dot.clicked()
        }
        scale: area.pressed ? 0.88 : 1
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
    }
}
