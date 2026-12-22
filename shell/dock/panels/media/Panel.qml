import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../../services"
import "../../../widgets"
import "../.."

// Now playing: big art, title, a seekable progress line, transport, volume.
ColumnLayout {
    id: root
    spacing: 14

    function clock(us) {
        const s = Math.max(0, Math.floor(us));
        const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), r = s % 60;
        return (h ? h + ":" + String(m).padStart(2, "0") : m) + ":" + String(r).padStart(2, "0");
    }
    readonly property var p: Media.player

    PanelHeader {
        icon: "smart_display"
        title: "Now playing"
        tint: Theme.accent("video")
        subtitle: Media.identity
    }

    // Art, with a soft coloured glow behind it.
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: width * 9 / 16
        RectangularShadow {
            anchors.fill: frame
            radius: frame.radius
            blur: 30
            spread: -6
            offset.y: 8
            color: Theme.alpha(Theme.accent("video"), 0.35)
        }
        Rectangle {
            id: frame
            anchors.fill: parent
            radius: 14
            color: Theme.surface
            clip: true
            Image {
                id: art
                anchors.fill: parent
                source: Media.art
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: art
                visible: art.status === Image.Ready
                maskEnabled: true
                maskSource: mask
            }
            Item {
                id: mask
                anchors.fill: parent
                layer.enabled: true
                visible: false
                Rectangle { anchors.fill: parent; radius: frame.radius }
            }
            Icon {
                anchors.centerIn: parent
                visible: art.status !== Image.Ready
                name: Media.active ? "music_note" : "music_off"
                size: 48
                color: Theme.alpha(Theme.fg, 0.25)
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        Text {
            Layout.fillWidth: true
            text: Media.title || "Nothing playing"
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            color: Theme.fg
            font { family: Theme.font; pixelSize: 15; weight: Font.Bold }
        }
        Text {
            Layout.fillWidth: true
            visible: Media.artist !== ""
            text: Media.artist
            elide: Text.ElideRight
            color: Theme.muted
            font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
        }
    }

    // Progress; click to seek.
    ColumnLayout {
        Layout.fillWidth: true
        visible: Media.progress >= 0
        spacing: 4
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 5
            radius: 2.5
            color: Qt.rgba(1, 1, 1, 0.08)
            Rectangle {
                width: parent.width * Math.max(0, Media.progress)
                height: parent.height
                radius: parent.radius
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Theme.accent("video") }
                    GradientStop { position: 1; color: Theme.accent2("video") }
                }
            }
            MouseArea {
                anchors { fill: parent; topMargin: -6; bottomMargin: -6 }
                enabled: root.p !== null && root.p.canSeek
                cursorShape: Qt.PointingHandCursor
                onClicked: e => root.p.position = root.p.length * Math.max(0, Math.min(1, e.x / width))
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Text {
                text: root.p ? root.clock(root.p.position) : ""
                color: Theme.muted
                font { family: Theme.font; pixelSize: 10; weight: Font.Medium; features: { "tnum": 1 } }
            }
            Item { Layout.fillWidth: true }
            Text {
                text: root.p ? root.clock(root.p.length) : ""
                color: Theme.muted
                font { family: Theme.font; pixelSize: 10; weight: Font.Medium; features: { "tnum": 1 } }
            }
        }
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: 18
        IconButton { icon: "skip_previous"; size: 40; enabled: root.p && root.p.canGoPrevious; onClicked: Media.previous() }
        Rectangle {
            implicitWidth: 54; implicitHeight: 54; radius: 27
            gradient: Gradient {
                GradientStop { position: 0; color: Theme.accent("video") }
                GradientStop { position: 1; color: Theme.accent2("video") }
            }
            scale: playArea.pressed ? 0.9 : 1
            Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutBack } }
            Icon {
                anchors.centerIn: parent
                name: Media.playing ? "pause" : "play_arrow"
                fill: 1; size: 30
                color: Theme.bg
            }
            MouseArea { id: playArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.toggle() }
        }
        IconButton { icon: "skip_next"; size: 40; enabled: root.p && root.p.canGoNext; onClicked: Media.next() }
    }

    Slider {
        Layout.fillWidth: true
        Layout.topMargin: 4
        visible: Sys.hasAudio
        value: Sys.volume
        icon: Sys.muted ? "volume_off" : "volume_up"
        dimmed: Sys.muted
        c1: Theme.accent("video")
        c2: Theme.accent2("video")
        onMoved: v => { Sys.quiet(800); Sys.setVolume(v); }
        iconClickable: true
        onIconClicked: Sys.toggleMute()
    }

    Item { Layout.fillHeight: true }
}
