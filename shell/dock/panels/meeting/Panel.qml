import QtQuick
import QtQuick.Layouts
import "../../../services"
import "../../../widgets"
import "../.."

// In a call: how long, a big mute button, what's being captured, and what's
// waiting for you when it ends.
ColumnLayout {
    id: root
    spacing: 14

    property date now: new Date()
    Timer { interval: 1000; repeat: true; running: true; onTriggered: root.now = new Date() }

    readonly property color tint: Theme.accent("meeting")
    readonly property color tint2: Theme.accent2("meeting")

    PanelHeader {
        icon: "videocam"
        title: Privacy.inMeeting ? Privacy.label : "No call"
        subtitle: Privacy.inMeeting ? "In call  ·  " + Privacy.elapsed(root.now) : "Nothing is using the mic or camera"
        tint: root.tint
    }

    // ── Mute ─────────────────────────────────────────────────────────
    Item {
        Layout.fillWidth: true
        implicitHeight: 150
        visible: Privacy.hasMic

        Rectangle {
            id: ring
            anchors.horizontalCenter: parent.horizontalCenter
            y: 6
            width: 104; height: 104; radius: 52
            color: "transparent"
            border.width: 2
            border.color: Privacy.micMuted ? Theme.alpha(Theme.danger, 0.5) : Theme.alpha(root.tint, 0.45)
            // Breathes while you're live.
            SequentialAnimation on scale {
                running: Privacy.micLive && !Privacy.micMuted
                loops: Animation.Infinite
                NumberAnimation { to: 1.06; duration: 900; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 900; easing.type: Easing.InOutSine }
            }
        }
        Rectangle {
            anchors.centerIn: ring
            width: 88; height: 88; radius: 44
            gradient: Gradient {
                GradientStop { position: 0; color: Privacy.micMuted ? Theme.danger : root.tint }
                GradientStop { position: 1; color: Privacy.micMuted ? Qt.darker(Theme.danger, 1.4) : root.tint2 }
            }
            scale: muteArea.pressed ? 0.94 : muteArea.containsMouse ? 1.03 : 1
            Behavior on scale { NumberAnimation { duration: 120 } }
            Icon {
                anchors.centerIn: parent
                name: Privacy.micMuted ? "mic_off" : "mic"
                fill: 1; size: 40
                color: Theme.bg
            }
            MouseArea {
                id: muteArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Privacy.toggleMic()
            }
        }
        Text {
            anchors { horizontalCenter: parent.horizontalCenter; top: ring.bottom; topMargin: 10 }
            text: Privacy.micMuted ? "Muted — click to talk" : "Mic on — click to mute"
            color: Privacy.micMuted ? Theme.danger : Theme.fg
            font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
        }
    }

    Slider {
        Layout.fillWidth: true
        visible: Privacy.hasMic
        value: Privacy.micVolume
        icon: Privacy.micMuted ? "mic_off" : "mic"
        dimmed: Privacy.micMuted
        c1: root.tint
        c2: root.tint2
        onMoved: v => { if (Privacy.hasMic) Privacy.source.audio.volume = v; }
        iconClickable: true
        onIconClicked: Privacy.toggleMic()
    }
    Slider {
        Layout.fillWidth: true
        visible: Sys.hasAudio
        value: Sys.volume
        icon: Sys.muted ? "volume_off" : "volume_up"
        dimmed: Sys.muted
        c1: root.tint
        c2: root.tint2
        onMoved: v => { Sys.quiet(800); Sys.setVolume(v); }
        iconClickable: true
        onIconClicked: Sys.toggleMute()
    }

    // ── What's being captured ────────────────────────────────────────
    Text {
        Layout.topMargin: 4
        text: "CAPTURING"
        color: Theme.muted
        font { family: Theme.font; pixelSize: 9; weight: Font.Black; letterSpacing: 1.4 }
    }
    Capture { icon: "mic"; label: "Microphone"; apps: Privacy.mic }
    Capture { icon: "videocam"; label: "Camera"; apps: Privacy.camera }
    Capture { icon: "screen_share"; label: "Screen"; apps: Privacy.screen }

    // ── Held notifications ───────────────────────────────────────────
    Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: 4
        implicitHeight: held.implicitHeight + 20
        radius: 12
        color: Qt.rgba(1, 1, 1, 0.035)
        border.width: 1
        border.color: Theme.hairline
        RowLayout {
            id: held
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 12 }
            spacing: 10
            Icon {
                name: Notifs.dnd ? "notifications_off" : "notifications_paused"
                fill: 1; size: 20
                color: Notifs.held.length > 0 ? root.tint : Theme.muted
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    Layout.fillWidth: true
                    text: Notifs.held.length === 0 ? "Notifications held"
                        : Notifs.held.length + " held until the call ends"
                    color: Theme.fg
                    font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
                }
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: Notifs.held.length ? Notifs.breakdown(Notifs.held) : "Nothing yet"
                    color: Theme.muted
                    font { family: Theme.font; pixelSize: 11 }
                }
            }
        }
    }

    Item { Layout.fillHeight: true }

    // One capture kind: live dot, name, which apps.
    component Capture: RowLayout {
        id: cap
        property string icon
        property string label
        property var apps: []
        readonly property bool live: apps.length > 0
        Layout.fillWidth: true
        spacing: 10
        Rectangle {
            implicitWidth: 30; implicitHeight: 30; radius: 9
            color: cap.live ? Theme.alpha(root.tint, 0.18) : Qt.rgba(1, 1, 1, 0.04)
            border.width: 1
            border.color: cap.live ? Theme.alpha(root.tint, 0.4) : Theme.hairline
            Icon { anchors.centerIn: parent; name: cap.icon; fill: cap.live ? 1 : 0; size: 16
                   color: cap.live ? root.tint : Theme.muted }
        }
        Text {
            text: cap.label
            color: cap.live ? Theme.fg : Theme.muted
            font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
        }
        Item { Layout.fillWidth: true }
        Text {
            Layout.maximumWidth: 170
            elide: Text.ElideRight
            text: cap.live ? cap.apps.map(a => a.name).join(", ") : "off"
            color: cap.live ? root.tint : Theme.alpha(Theme.muted, 0.6)
            font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
        }
        Rectangle {
            implicitWidth: 7; implicitHeight: 7; radius: 3.5
            color: cap.live ? Theme.danger : "transparent"
        }
    }
}
