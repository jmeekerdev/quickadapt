pragma Singleton
import Quickshell
import QtQuick

Singleton {
    readonly property color bg: "#16161c"
    readonly property color surface: "#22222b"
    readonly property color fg: "#e6e6ee"
    readonly property color muted: "#8a8a99"
    readonly property string font: "Inter"
    readonly property int barHeight: 32

    readonly property var accents: ({
        idle: "#8a8a99",
        claude: "#d97757",
        coding: "#7aa2f7",
        terminal: "#9ece6a",
        video: "#f7768e",
        email: "#e0af68",
        chat: "#bb9af7",
        browsing: "#7dcfff",
        generic: "#a9b1d6"
    })
    function accent(kind) { return accents[kind] || accents.generic; }
}
