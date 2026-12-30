pragma Singleton
// Who is using the microphone, camera or screen, and whether you're in a call.
//
// Capture comes from PipeWire: an app recording the mic has a
// Stream/Input/Audio node; one reading the camera or a screencast has a
// Stream/Input/Video node, and the node it's linked to tells which (a video
// source is a camera, anything else is a screen share). Apps that
// open the camera directly through V4L2 never show up in PipeWire, so
// /dev/video* holders are scanned for too.
//
// A call: a communication app (or a browser) is capturing the mic or camera.
// While in a call, notifications are held, the screen stays awake, and the bar
// grows a mute button.
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick

Singleton {
    id: root

    // ── Capture streams ──────────────────────────────────────────────
    // Quickshell doesn't know streams of video, so their type is "untracked".
    readonly property var streams: Pipewire.nodes.values.filter(n => n.isStream || n.type === PwNodeType.Untracked)
    PwObjectTracker { objects: root.streams.concat(root.source ? [root.source] : []) }

    function cls(n) { return (n && n.properties && n.properties["media.class"]) || ""; }
    function prop(n, k) { return (n && n.properties && n.properties[k]) || ""; }
    // What a capture stream is reading from (null until linked).
    function sourceOf(n) {
        const g = Pipewire.linkGroups.values.find(g => g.target === n);
        return g ? g.source : null;
    }
    function appOf(n) {
        return prop(n, "application.name") || prop(n, "application.process.binary") || n.name || "Unknown";
    }
    function entry(n) {
        return { name: appOf(n), binary: prop(n, "application.process.binary").toLowerCase(),
                 pid: Number(prop(n, "application.process.id")) || 0 };
    }
    function unique(list) {
        const seen = {};
        return list.filter(e => seen[e.name] ? false : (seen[e.name] = true));
    }

    readonly property var mic: unique(streams.filter(n => {
        if (cls(n) !== "Stream/Input/Audio") return false;
        if (prop(n, "stream.capture.sink") === "true") return false;   // desktop audio, not the mic
        const s = sourceOf(n);
        return !(s && s.isSink);                                        // a sink monitor
    }).map(entry))

    readonly property var videoStreams: streams.filter(n => cls(n) === "Stream/Input/Video")
    function isCamera(n) {
        const s = sourceOf(n);
        return !!s && s.type === PwNodeType.VideoSource;
    }
    readonly property var camera: unique(videoStreams.filter(n => isCamera(n)).map(entry).concat(v4l2Users))
    readonly property var screen: unique(videoStreams.filter(n => !isCamera(n) && sourceOf(n)).map(entry))

    readonly property bool micLive: mic.length > 0
    readonly property bool cameraLive: camera.length > 0
    readonly property bool screenLive: screen.length > 0
    readonly property bool anyLive: micLive || cameraLive || screenLive

    // Direct V4L2 users (PipeWire's own daemons are the PipeWire path, above).
    property var v4l2Users: []
    Process {
        id: v4l2
        command: ["sh", "-c", `find /proc/[0-9]*/fd -lname '/dev/video*' 2>/dev/null | cut -d/ -f3 | sort -u |
                   while read p; do echo "$p $(cat /proc/$p/comm 2>/dev/null)"; done`]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const users = [];
                for (const line of text.split("\n")) {
                    const m = line.match(/^(\d+) (.+)$/);
                    if (!m || /^(pipewire|wireplumber)/.test(m[2])) continue;
                    users.push({ name: m[2], binary: m[2].toLowerCase(), pid: Number(m[1]) });
                }
                if (JSON.stringify(users) !== JSON.stringify(root.v4l2Users)) root.v4l2Users = users;
            }
        }
    }
    Timer { interval: 3000; running: true; repeat: true; onTriggered: v4l2.running = true }

    // ── Microphone mute (the default source, so it covers every app) ─
    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool hasMic: !!(source && source.audio)
    readonly property bool micMuted: hasMic && source.audio.muted
    readonly property real micVolume: hasMic ? source.audio.volume : 0
    function toggleMic() { if (hasMic) source.audio.muted = !source.audio.muted; }
    // Only report changes once the source has settled (startup, device switches).
    property bool settled: false
    onSourceChanged: { settled = false; settle.restart(); }
    Timer { id: settle; interval: 1000; running: true; onTriggered: root.settled = true }
    onMicMutedChanged: if (settled) Sys.notify("mic")

    // ── Calls ────────────────────────────────────────────────────────
    readonly property var callApps: /zoom|teams|discord|vesktop|webcord|slack|webex|skype|signal|element|telegram|jitsi|firefox|librewolf|chrom|brave|vivaldi/i
    function isCallApp(e) { return callApps.test(e.name) || callApps.test(e.binary); }
    readonly property var callers: unique(mic.concat(camera).filter(isCallApp))
    readonly property bool inMeeting: callers.length > 0 || forced

    // The name to show: the meeting site / app you last looked at, else the app.
    property string meetingLabel: "Call"
    Connections {
        target: Activity
        function onKindChanged() { if (Activity.kind === "meeting") root.meetingLabel = Activity.label; }
    }
    function prettyApp(e) {
        if (!e) return "Call";
        if (/firefox|librewolf|chrom|brave|vivaldi/i.test(e.name + e.binary)) return "Call";
        return e.name.charAt(0).toUpperCase() + e.name.slice(1);
    }
    readonly property string label: Activity.kind === "meeting" ? Activity.label
        : meetingLabel !== "Call" ? meetingLabel : prettyApp(callers[0])

    // Is the focused window the call?
    readonly property bool callFocused: inMeeting && (Activity.kind === "meeting"
        || (Activity.focused !== null && callers.some(c => c.pid && c.pid === Activity.focused.pid)))

    property date since: new Date()
    onInMeetingChanged: {
        if (inMeeting) since = new Date();
        else meetingLabel = "Call";
    }

    function elapsed(now) {
        const s = Math.max(0, Math.floor((now - since) / 1000));
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), ss = String(s % 60).padStart(2, "0");
        return h > 0 ? `${h}:${String(m).padStart(2, "0")}:${ss}` : `${m}:${ss}`;
    }

    // For testing the UI without a real call.
    property bool forced: false

    IpcHandler {
        target: "privacy"
        function toggleMic(): void { root.toggleMic(); }
        function forceMeeting(): void { root.forced = !root.forced; }
        function status(): string {
            return JSON.stringify({ mic: root.mic, camera: root.camera, screen: root.screen,
                                    micMuted: root.micMuted, inMeeting: root.inMeeting,
                                    label: root.label, callFocused: root.callFocused });
        }
    }
}
