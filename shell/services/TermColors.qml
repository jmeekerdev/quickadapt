pragma Singleton
// Terminal colours per activity, for kitty and Alacritty. The daemon gives each
// terminal window its own activity's style (see daemon/src/termcolors.rs); this
// sends it the palette, built from the theme, whenever the palette or the
// connection changes. Prefs.termColors turns it on.
//   background  the shell's background tinted toward the activity's accent
//   cursor      the accent (danger red while Claude waits in that window)
//   selection   a stronger tint of the accent
// Prefs.termOpacity (default 0.92) is the background opacity.
import Quickshell
import QtQuick

Singleton {
    id: root

    readonly property bool enabled: Prefs.termColors
    readonly property real opacity: Prefs.termOpacity

    // Theme.accent() gives strings; Qt.darker(c, 1) makes them colours.
    function mix(a, b, t) {
        a = Qt.darker(a, 1.0); b = Qt.darker(b, 1.0);
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1);
    }
    function hex(c) { return String(c).slice(0, 7); }

    readonly property var palette: {
        const kinds = {};
        for (const k of Prefs.kinds) {
            const a = Theme.accent(k);
            kinds[k] = {
                background: hex(mix(Theme.bg, a, 0.07)),
                cursor: hex(a),
                selection: hex(mix(Theme.bg, a, 0.38))
            };
        }
        return { type: "term-colors", enabled: enabled, opacity: opacity,
                 kinds: kinds, waiting_cursor: hex(Theme.danger) };
    }

    function push() { Activity.send(palette); }
    onPaletteChanged: Qt.callLater(push)
    Connections {
        target: Activity
        function onOnlineChanged() { if (Activity.online) Qt.callLater(root.push); }
    }
    Component.onCompleted: Qt.callLater(push)
}
