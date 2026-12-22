import Quickshell
import Quickshell.Wayland
import QtQuick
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

    // The flat layers (base gradient, image, dim, tint) are drawn into one
    // 16-bit float layer; wallpaper.frag then adds the pools of light and the
    // vignette in float and dithers once on the way to the 8-bit surface.
    // Shape gradients can't be used for the pools: Qt bakes them into an 8-bit
    // colour ramp, and at these low alphas its steps show as bands. Nothing
    // redraws while idle; the uniforms only change during the drift after an
    // activity change.
    Item {
        id: scene
        anchors.fill: parent
        layer.enabled: true
        layer.format: ShaderEffectSource.RGBA16F
        layer.effect: ShaderEffect {
            fragmentShader: "wallpaper.frag.qsb"
            readonly property size size: Qt.size(win.width, win.height)
            // Per pool: centre x, y and radius in item pixels, then strength.
            readonly property vector4d p0: pool0.uniform
            readonly property vector4d p1: pool1.uniform
            readonly property vector4d p2: pool2.uniform
            readonly property color c0: pool0.c
            readonly property color c1: pool1.c
            readonly property color c2: pool2.c
            readonly property real vignette: win.backdrop ? 0.6 : 0.42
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

    }

    // Where each pool of light sits: invisible placeholders, so the drift can
    // still be a Behavior; the shader draws them.
    component Pool: Item {
        property color c
        property real strength: 1
        property int index
        readonly property real r: width / 2
        readonly property real span: Math.max(win.width, win.height)
        readonly property vector4d uniform: Qt.vector4d(x + r, y + r, r, strength * win.glow)

        visible: false
        width: span * [1.05, 0.8, 0.6][index]
        height: width
        x: win.width * (0.1 + 0.8 * win.rand(win.kind, index * 2)) - r
        y: win.height * (0.1 + 0.8 * win.rand(win.kind, index * 2 + 1)) - r
        Behavior on x { NumberAnimation { duration: 1800; easing.type: Easing.InOutCubic } }
        Behavior on y { NumberAnimation { duration: 1800; easing.type: Easing.InOutCubic } }
    }

    Pool { id: pool0; index: 0; c: win.a1 }
    Pool { id: pool1; index: 1; c: win.a2; strength: 0.9 }
    Pool { id: pool2; index: 2; c: Qt.tint(win.a1, Theme.alpha(win.a2, 0.5)); strength: 0.7 }
}
