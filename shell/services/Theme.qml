pragma Singleton
import Quickshell
import QtQuick

Singleton {
    // Base palette: a deep blue-violet night with glassy surfaces.
    readonly property color bg: "#16161c"
    readonly property color glass: Qt.rgba(0.07, 0.07, 0.10, 0.95)
    readonly property color glassHi: Qt.rgba(0.12, 0.12, 0.17, 0.96)
    readonly property color surface: "#22222b"
    readonly property color surfaceHi: "#2c2c38"
    readonly property color hairline: Qt.rgba(1, 1, 1, 0.07)
    readonly property color fg: "#e6e6ee"
    readonly property color muted: "#8a8a99"
    readonly property color danger: "#f7768e"
    // Text and icons drawn on an accent fill.
    readonly property color onAccent: "#14141a"
    // Fixed meanings, whatever the activity.
    readonly property color charging: "#9ece6a"
    readonly property color mic: "#ff9e64"
    readonly property color camera: "#9ece6a"
    readonly property color screen: "#7aa2f7"
    readonly property color brightness: "#e0af68"
    readonly property color brightness2: "#ffd479"

    readonly property string font: "Inter"
    readonly property string monoFont: "monospace"
    readonly property string iconFont: "Material Symbols Rounded"

    // The frame: one solid surface around the whole screen. The bar is its top
    // arm, and panels grow out of its inner edge with concave joins.
    readonly property color frame: Qt.rgba(0.075, 0.075, 0.105, 1)
    readonly property int frameThickness: 8
    readonly property int frameRadius: 20     // inner corners, and panel joins

    // Bar geometry: the frame's top arm.
    readonly property int barHeight: 38
    readonly property int dockWidth: 360      // the side dock's open panel
    readonly property int barGap: frameThickness - 4   // legacy: side inset is barGap + 4
    readonly property int barReserve: barHeight        // exclusive zone
    readonly property int radius: 13

    // Motion: surfaces that move use a springy curve with a little overshoot,
    // fades and colours a calm one.
    readonly property var spatial: [0.38, 1.21, 0.22, 1.0, 1, 1]
    readonly property var calm: [0.2, 0.0, 0.0, 1.0, 1, 1]
    readonly property int spatialMs: 500
    readonly property int calmMs: 250

    readonly property var accents: ({
        idle: "#8a8a99",
        claude: "#d97757",
        coding: "#7aa2f7",
        terminal: "#9ece6a",
        video: "#f7768e",
        email: "#e0af68",
        chat: "#bb9af7",
        meeting: "#2ac3de",
        browsing: "#7dcfff",
        generic: "#a9b1d6"
    })
    // A second hue per kind, for gradients.
    readonly property var accents2: ({
        idle: "#5a5a6e",
        claude: "#f0a35e",
        coding: "#bb9af7",
        terminal: "#73daca",
        video: "#ff9e64",
        email: "#ff9e64",
        chat: "#7aa2f7",
        meeting: "#73daca",
        browsing: "#7aa2f7",
        generic: "#7aa2f7"
    })
    // Material Symbols ligatures.
    readonly property var icons: ({
        idle: "bedtime",
        claude: "auto_awesome",
        coding: "code",
        terminal: "terminal",
        video: "smart_display",
        email: "mail",
        chat: "forum",
        meeting: "videocam",
        browsing: "travel_explore",
        generic: "widgets"
    })

    // Prefs.accents holds the user's overrides from the settings window.
    function accent(kind) { const o = Prefs.accents[kind]; return o ? o[0] : accents[kind] || accents.generic; }
    function accent2(kind) { const o = Prefs.accents[kind]; return o ? o[1] : accents2[kind] || accents2.generic; }
    function icon(kind) { return icons[kind] || icons.generic; }
    // Accepts a color or a "#rrggbb" string.
    function alpha(c, a) { const k = Qt.darker(c, 1.0); return Qt.rgba(k.r, k.g, k.b, a); }
}
