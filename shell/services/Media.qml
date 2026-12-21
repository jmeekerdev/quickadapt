pragma Singleton
// MPRIS media players (Spotify, mpv, Firefox tabs, ...). `player` is the one
// that matters right now: whatever is playing, else the last one that was.
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick

Singleton {
    id: root

    readonly property var players: Mpris.players.values
    property var last: null

    readonly property var player: {
        const ps = players;
        const playing = ps.filter(p => p.isPlaying);
        if (playing.length) return playing.indexOf(last) !== -1 ? last : playing[0];
        if (last && ps.indexOf(last) !== -1) return last;
        return ps.find(p => p.canControl) || null;
    }
    readonly property bool active: player !== null && (player.trackTitle || "") !== ""
    readonly property bool playing: player !== null && player.isPlaying
    readonly property string title: player ? player.trackTitle || "" : ""
    readonly property string artist: player ? (player.trackArtist || "") : ""
    readonly property string art: player ? player.trackArtUrl || "" : ""
    readonly property string identity: player ? player.identity || "" : ""
    readonly property bool fromBrowser: player !== null
        && /firefox|chrom|browser/i.test((player.identity || "") + " " + (player.desktopEntry || ""))
    readonly property real progress: player && player.positionSupported && player.length > 0
        ? Math.max(0, Math.min(1, player.position / player.length)) : -1

    function toggle() { if (player && player.canTogglePlaying) player.togglePlaying(); }
    function next() { if (player && player.canGoNext) player.next(); }
    function previous() { if (player && player.canGoPrevious) player.previous(); }

    // Remember the most recent player to start playing.
    Variants {
        model: root.players
        delegate: Connections {
            required property var modelData
            target: modelData
            function onIsPlayingChanged() { if (modelData.isPlaying) root.last = modelData; }
        }
    }

    // MPRIS doesn't push position updates; poll while playing.
    Timer {
        running: root.playing
        interval: 1000
        repeat: true
        onTriggered: if (root.player) root.player.positionChanged()
    }

    // `qs -p shell ipc call media <fn>` — for media keys.
    IpcHandler {
        target: "media"
        function playPause(): void { root.toggle(); }
        function next(): void { root.next(); }
        function previous(): void { root.previous(); }
        function stop(): void { if (root.player && root.player.canControl) root.player.stop(); }
    }
}
