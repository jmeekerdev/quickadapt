import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes
import "../services"

// The wallpaper: a background-layer surface per screen. Three pools of soft
// light in the activity's two colours drift to a new arrangement whenever the
// activity changes, then stay still (nothing animates while idle). An optional
// image sits underneath them.
//
// With `backdrop` set, this is the copy niri shows behind workspaces in the
// overview (see the layer-rule in niri/quickadapt.kdl): darker and quieter.
PanelWindow {
    id: win
    required property var modelData
    property bool backdrop: false
    screen: modelData

    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: backdrop ? "quickadapt-backdrop" : "quickadapt-wallpaper"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: Theme.bg

    // Colours, eased more slowly than the bar so the change feels ambient.
    // "idle" is grey in the bar; here it gets a calm indigo instead.
    readonly property string kind: Activity.online ? Activity.kind : "idle"
    property color a1: kind === "idle" ? "#565f89" : Theme.accent(kind)
    property color a2: kind === "idle" ? "#3d59a1" : Theme.accent2(kind)
    Behavior on a1 { ColorAnimation { duration: 1400; easing.type: Easing.InOutQuad } }
    Behavior on a2 { ColorAnimation { duration: 1400; easing.type: Easing.InOutQuad } }

    readonly property bool hasImage: Wallpaper.image !== "" && photo.status === Image.Ready
    // Overall strength of the light: full on the generative wallpaper, the tint
    // setting over an image, and quieter in the overview backdrop.
    readonly property real glow: (hasImage ? Wallpaper.tint : 1) * (backdrop ? 0.6 : 1)

    // A stable pseudo-random arrangement per activity, so each one has its own
    // recognisable layout.
    function rand(seed, i) {
        let h = 2166136261;
        const s = seed + ":" + i;
        for (let k = 0; k < s.length; k++) { h ^= s.charCodeAt(k); h = Math.imul(h, 16777619); }
        return ((h >>> 0) % 10000) / 10000;
    }

    // Base: a faint vertical gradient so the generative wallpaper isn't flat.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.darker(Theme.bg, 1.25) }
            GradientStop { position: 1; color: Qt.tint(Theme.bg, Theme.alpha(win.a2, 0.06)) }
        }
    }

    Image {
        id: photo
        anchors.fill: parent
        source: Wallpaper.image ? "file://" + Wallpaper.image : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: win.width * (win.screen ? win.screen.devicePixelRatio : 1)
        asynchronous: true
        cache: false
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 600 } }
    }
    Rectangle {
        anchors.fill: parent
        visible: win.hasImage
        color: "black"
        opacity: Wallpaper.dim + (win.backdrop ? 0.25 : 0)
    }
    // Over an image the pools alone get lost, so wash the whole picture too.
    Rectangle {
        anchors.fill: parent
        visible: win.hasImage
        opacity: Wallpaper.tint * 0.5
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.alpha(win.a1, 0.7) }
            GradientStop { position: 1; color: Theme.alpha(win.a2, 0.5) }
        }
    }

    // A pool of light: a radial gradient fading to nothing at its edge.
    component Pool: Shape {
        id: pool
        property color c
        property real strength: 1
        property int index
        readonly property real r: width / 2
        readonly property real span: Math.max(win.width, win.height)

        width: span * [1.05, 0.8, 0.6][index]
        height: width
        x: win.width * (0.1 + 0.8 * win.rand(win.kind, index * 2)) - r
        y: win.height * (0.1 + 0.8 * win.rand(win.kind, index * 2 + 1)) - r
        Behavior on x { NumberAnimation { duration: 1800; easing.type: Easing.InOutCubic } }
        Behavior on y { NumberAnimation { duration: 1800; easing.type: Easing.InOutCubic } }

        ShapePath {
            strokeColor: "transparent"
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: pool.r; centerY: pool.r; centerRadius: pool.r
                focalX: pool.r; focalY: pool.r
                GradientStop { position: 0.0; color: Theme.alpha(pool.c, 0.42 * pool.strength * win.glow) }
                GradientStop { position: 0.35; color: Theme.alpha(pool.c, 0.20 * pool.strength * win.glow) }
                GradientStop { position: 0.7; color: Theme.alpha(pool.c, 0.06 * pool.strength * win.glow) }
                GradientStop { position: 1.0; color: Theme.alpha(pool.c, 0) }
            }
            PathRectangle { x: 0; y: 0; width: pool.width; height: pool.height }
        }
    }

    Pool { index: 0; c: win.a1 }
    Pool { index: 1; c: win.a2; strength: 0.9 }
    Pool { index: 2; c: Qt.tint(win.a1, Theme.alpha(win.a2, 0.5)); strength: 0.7 }

    // Vignette, to settle the edges and keep the bar and windows the focus.
    Shape {
        anchors.fill: parent
        ShapePath {
            strokeColor: "transparent"
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: win.width / 2; centerY: win.height / 2
                focalX: centerX; focalY: centerY
                centerRadius: Math.hypot(win.width, win.height) / 2
                GradientStop { position: 0.55; color: "transparent" }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, win.backdrop ? 0.6 : 0.42) }
            }
            PathRectangle { x: 0; y: 0; width: win.width; height: win.height }
        }
    }

    // Fine grain over everything: breaks up banding in the dark gradients.
    Image {
        anchors.fill: parent
        source: "grain.png"
        fillMode: Image.Tile
        opacity: 0.035
        smooth: false
    }
}
