import Quickshell
import Quickshell.Wayland
import QtQuick
import "../services"
import "../widgets"

// Volume / brightness on-screen display: a tab that grows down out of the bar
// when either changes, then draws back in. Volume takes the activity's
// accent, brightness is a warm sun.
PanelWindow {
    id: osd
    screen: Activity.focusedScreen

    property string what: "volume"
    property bool shown: false

    readonly property bool isVolume: what === "volume"
    readonly property bool isMic: what === "mic"
    readonly property real value: isVolume ? Sys.volume : isMic ? Privacy.micVolume : Sys.brightness
    readonly property bool off: isVolume ? Sys.muted : isMic && Privacy.micMuted
    readonly property color c1: isVolume ? acc.a1 : isMic ? Theme.mic : Theme.brightness
    readonly property color c2: isVolume ? acc.a2 : isMic ? Theme.brightness : Theme.brightness2

    // The window starts just inside the frame's top arm, which thins while
    // the bar is hidden.
    readonly property int lip: 10
    anchors.top: true
    margins.top: (ShellLayout.barAutohide ? Theme.frameThickness : Theme.barReserve) - lip
    implicitWidth: 320 + 2 * Theme.frameRadius + 48
    implicitHeight: lip + 56 + 40
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "quickadapt-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region {}
    visible: shown || blob.visible

    AnimatedAccent { id: acc }

    Connections {
        target: Sys
        function onChanged(w) {
            osd.what = w;
            osd.shown = true;
            hide.restart();
        }
    }
    Timer { id: hide; interval: 1400; onTriggered: osd.shown = false }

    EdgeBlob {
        id: blob
        anchors.fill: parent
        edge: "top"
        line: osd.lip
        length: 320
        start: (parent.width - length) / 2
        radius: 24
        depth: osd.shown ? 56 : 0
        Behavior on depth { NumberAnimation { duration: Theme.spatialMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.spatial } }
        glow: Theme.alpha(osd.off ? Theme.muted : osd.c1, 0.35)
    }

    Item {
        x: blob.start
        y: blob.line
        width: blob.length
        height: Math.max(0, blob.depth)
        clip: true

        Item {
            id: card
            width: parent.width
            height: 56
            y: parent.height - height
            opacity: osd.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.calmMs } }

            // Icon disc.
            Rectangle {
                id: disc
                x: 8
                anchors.verticalCenter: parent.verticalCenter
                width: 36; height: 36; radius: 18
                gradient: Gradient {
                    GradientStop { position: 0; color: osd.off ? Theme.surfaceHi : osd.c1 }
                    GradientStop { position: 1; color: osd.off ? Theme.surface : osd.c2 }
                }
                Icon {
                    anchors.centerIn: parent
                    fill: 1
                    size: 20
                    color: osd.off ? Theme.muted : Theme.onAccent
                    name: osd.isMic ? (osd.off ? "mic_off" : "mic")
                        : osd.isVolume
                        ? (osd.off || osd.value === 0 ? "volume_off" : osd.value < 0.34 ? "volume_mute"
                           : osd.value < 0.67 ? "volume_down" : "volume_up")
                        : (osd.value < 0.34 ? "brightness_low" : osd.value < 0.67 ? "brightness_medium" : "brightness_high")
                }
            }

            // Track + fill.
            Rectangle {
                id: track
                anchors { left: disc.right; leftMargin: 14; right: num.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                height: 6
                radius: 3
                color: Qt.rgba(1, 1, 1, 0.08)
                Rectangle {
                    height: parent.height
                    radius: parent.radius
                    width: Math.max(height, parent.width * Math.min(1, osd.value))
                    opacity: osd.off ? 0.35 : 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: osd.c1 }
                        GradientStop { position: 1; color: osd.c2 }
                    }
                    Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                }
            }

            Text {
                id: num
                anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                width: 38
                horizontalAlignment: Text.AlignRight
                text: osd.off ? "Muted" : Math.round(osd.value * 100)
                color: osd.off ? Theme.muted : Theme.fg
                font { family: Theme.font; pixelSize: osd.off ? 11 : 15; weight: Font.Bold; features: { "tnum": 1 } }
            }
        }
    }
}
