import QtQuick
import Quickshell.Widgets
import "../services"
import "../widgets"
import "context"

// Now playing, from any MPRIS player. Album art (or an equalizer), title and
// artist, a progress hairline along the bottom; hover for previous / next.
// Click toggles play. Stays out of the way while the video view already
// shows the same browser player.
Rectangle {
    id: chip
    property var accent

    readonly property bool redundant: Activity.kind === "video" && Media.fromBrowser
    readonly property bool hovered: hover.hovered
    visible: Media.active && !redundant

    implicitHeight: 28
    implicitWidth: row.implicitWidth + 12
    radius: 14
    clip: true
    color: hovered ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04)
    border.width: 1
    border.color: Media.playing ? Theme.alpha(accent.a1, 0.35) : Theme.hairline
    Behavior on color { ColorAnimation { duration: 120 } }
    Behavior on implicitWidth { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    // A handler, not the MouseArea: the styled title takes hover events itself
    // (for links), which would make the area below it lose containsMouse.
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Media.toggle()
    }

    Row {
        id: row
        x: 4
        anchors.verticalCenter: parent.verticalCenter
        spacing: 7

        // Art, or an equalizer when the player has none.
        ClippingRectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 20; height: 20; radius: 10
            color: Theme.alpha(chip.accent.a1, 0.18)
            Image {
                id: art
                anchors.fill: parent
                source: Media.art
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(40, 40)
                visible: status === Image.Ready
                RotationAnimation on rotation {
                    running: Media.playing && art.visible && Motion.loops
                    from: 0; to: 360; duration: 12000
                    loops: Animation.Infinite
                }
            }
            Equalizer {
                anchors.centerIn: parent
                visible: !art.visible
                playing: Media.playing
                color: chip.accent.a1
                scale: 0.7
            }
            Icon {
                anchors.centerIn: parent
                visible: art.visible && !Media.playing
                name: "pause"; fill: 1; size: 14
                style: Text.Outline; styleColor: "#80000000"
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 200)
            elide: Text.ElideRight
            textFormat: Text.StyledText
            text: Media.title.replace(/&/g, "&amp;").replace(/</g, "&lt;")
                + (Media.artist ? `<font color="${Theme.muted}"> · ${Media.artist.replace(/&/g, "&amp;").replace(/</g, "&lt;")}</font>` : "")
            color: Media.playing ? Theme.fg : Theme.muted
            font { family: Theme.font; pixelSize: 11; weight: Font.Medium }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            visible: chip.hovered
            spacing: 0
            SmallButton { id: prev; icon: "skip_previous"; enabled: Media.player && Media.player.canGoPrevious; onClicked: Media.previous() }
            SmallButton { id: next; icon: "skip_next"; enabled: Media.player && Media.player.canGoNext; onClicked: Media.next() }
        }
    }

    // Progress along the bottom edge.
    Rectangle {
        visible: Media.progress >= 0
        x: chip.radius * 0.6
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        height: 1.5
        radius: 1
        width: (chip.width - 2 * x) * Math.max(0, Media.progress)
        color: chip.accent.a1
        opacity: 0.8
        Behavior on width { NumberAnimation { duration: 900 } }
    }

    component SmallButton: Item {
        id: b
        property string icon
        readonly property bool hovered: ma.containsMouse
        signal clicked()
        width: 22; height: 22
        opacity: enabled ? 1 : 0.35
        Icon { anchors.centerIn: parent; name: b.icon; fill: 1; size: 16; color: ma.containsMouse ? chip.accent.a1 : Theme.fg }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
    }
}
