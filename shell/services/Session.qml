pragma Singleton
// Idle handling and the lock screen.
//
// Idle (unless inhibited): dim at `dimAfter`, lock at `lockAfter`, then turn
// the monitors off `screenOffAfter` later. Inhibited while you keep the
// machine awake from quick settings, while video is playing, or while an app
// holds an idle inhibitor (fullscreen video etc.).
//
// Locking: `loginctl lock-session`, the `lock` IPC target, idle, or
// suspend all lock. The screen is locked before the machine sleeps (a logind
// delay inhibitor holds sleep until the lock is up). `loginctl
// unlock-sessions` from a TTY unlocks, as an escape hatch.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import QtQuick

Singleton {
    id: root

    // ── Idle policy ──────────────────────────────────────────────────
    readonly property int dimAfter: 240          // seconds
    readonly property int lockAfter: 300
    readonly property int screenOffAfter: 30     // after locking, when idle

    property bool keepAwake: false
    readonly property bool watching: Activity.kind === "video"
        && (Media.playing || (Activity.browser !== null && Activity.browser.audible))
    readonly property bool inhibited: keepAwake || watching || Privacy.inMeeting
    readonly property string inhibitReason: keepAwake ? "Keeping awake" : Privacy.inMeeting ? "In a call"
        : watching ? "Watching video" : ""

    IdleMonitor {
        id: dimIdle
        enabled: !root.inhibited && !root.locked
        timeout: root.dimAfter
        respectInhibitors: true
        onIsIdleChanged: isIdle ? root.dim() : root.undim()
    }
    IdleMonitor {
        enabled: !root.inhibited && !root.locked
        timeout: root.lockAfter
        respectInhibitors: true
        onIsIdleChanged: if (isIdle) root.lock()
    }
    IdleMonitor {
        enabled: root.locked
        timeout: root.screenOffAfter
        respectInhibitors: false
        onIsIdleChanged: if (isIdle) Quickshell.execDetached(["niri", "msg", "action", "power-off-monitors"])
    }

    property bool dimmed: false
    function dim() {
        if (dimmed || !Sys.hasBrightness) return;
        dimmed = true;
        Sys.quiet(2000);
        Quickshell.execDetached(["brightnessctl", "-q", "-s", "-d", Sys.backlight, "set",
                                 Math.max(1, Math.round(Sys.brightness * 30)) + "%"]);
    }
    function undim() {
        if (!dimmed) return;
        dimmed = false;
        Sys.quiet(2000);
        Quickshell.execDetached(["brightnessctl", "-q", "-r", "-d", Sys.backlight]);
    }

    // ── Lock ─────────────────────────────────────────────────────────
    property bool locked: false          // requested; lock/Lock.qml makes it so
    property bool secure: false          // the compositor confirmed the lock
    property date lockedAt: new Date()

    // Shared across every monitor's lock surface.
    property string buffer: ""
    property bool authenticating: pam.active
    property string message: ""
    property bool failed: false
    property int failures: 0
    signal rejected()

    function lock() {
        if (locked) return;
        undim();
        buffer = ""; message = ""; failed = false;
        lockedAt = new Date();
        locked = true;
        Quickshell.execDetached(["sh", "-c", `mkdir -p "${marker.dir}" && touch "${marker.path}"`]);
    }
    property bool unlocking: false
    function unlock() {
        if (!locked || unlocking) return;
        if (pam.active) pam.abort();
        buffer = "";
        failures = 0;
        unlocking = true;       // let the lock screen fade out first
        unlockTimer.restart();
        Quickshell.execDetached(["rm", "-f", marker.path]);
    }
    Timer { id: unlockTimer; interval: 340; onTriggered: { root.locked = false; root.unlocking = false; } }
    function submit() {
        if (pam.active || buffer === "") return;
        failed = false;
        message = "";
        if (!pam.start()) { message = "Couldn't start authentication"; failed = true; }
    }

    PamContext {
        id: pam
        config: "swaylock"     // NixOS: security.pam.services.swaylock
        onResponseRequiredChanged: {
            if (!responseRequired) return;
            respond(root.buffer);
            root.buffer = "";
        }
        onPamMessage: if (messageIsError) root.message = message
        onCompleted: result => {
            if (result === PamResult.Success) { root.unlock(); return; }
            root.failures++;
            root.failed = true;
            root.message = result === PamResult.MaxTries ? "Too many attempts" : "Wrong password";
            root.rejected();
        }
        onError: err => { root.failed = true; root.message = "Authentication error"; root.rejected(); }
    }

    // If the shell restarts while locked (a crash), lock again straight away.
    QtObject {
        id: marker
        readonly property string dir: Quickshell.env("XDG_RUNTIME_DIR") + "/quickadapt"
        readonly property string path: dir + "/locked"
    }
    Process {
        command: ["test", "-e", marker.path]
        running: true
        onExited: code => { if (code === 0) root.lock(); }
    }

    // ── logind: lock / unlock requests, and lock before sleep ────────
    // `busctl wait` subscribes with a match rule, so no extra privileges.
    readonly property string logindWatch: `
        sid=$(loginctl show-user "$(id -u)" -p Display --value)
        sp=$(busctl --system call org.freedesktop.login1 /org/freedesktop/login1 \\
             org.freedesktop.login1.Manager GetSession s "$sid" | cut -d'"' -f2)
        (while true; do busctl --system wait org.freedesktop.login1 "$sp" org.freedesktop.login1.Session Lock >/dev/null 2>&1 && echo lock || sleep 5; done) &
        (while true; do busctl --system wait org.freedesktop.login1 "$sp" org.freedesktop.login1.Session Unlock >/dev/null 2>&1 && echo unlock || sleep 5; done) &
        while true; do
            out=$(busctl --system wait org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager PrepareForSleep 2>/dev/null) || { sleep 5; continue; }
            case "$out" in *true*) echo sleep ;; *) echo wake ;; esac
        done`
    Process {
        command: ["sh", "-c", root.logindWatch]
        running: true
        stdout: SplitParser {
            onRead: line => {
                switch (line.trim()) {
                case "lock": root.lock(); break;
                case "unlock": root.unlock(); break;
                case "sleep": root.lock(); root.sleeping = true; break;
                case "wake": root.sleeping = false; break;
                }
            }
        }
    }

    // Hold sleep until the lock is up, so the machine never wakes unlocked.
    property bool sleeping: false
    Process {
        running: !(root.sleeping && root.secure)
        command: ["systemd-inhibit", "--what=sleep", "--mode=delay", "--who=quickAdapt",
                  "--why=Lock the screen before sleep", "sleep", "infinity"]
    }

    // ── Preview (for screenshots / tweaking): shows the lock UI without locking.
    property bool previewing: false
    Timer { id: previewEnd; interval: 10000; onTriggered: root.previewing = false }

    IpcHandler {
        target: "lock"
        function lock(): void { root.lock(); }
        function preview(): void { root.previewing = true; previewEnd.restart(); }
        function toggleKeepAwake(): void { root.keepAwake = !root.keepAwake; }
        function status(): string {
            return JSON.stringify({ locked: root.locked, secure: root.secure, dimmed: root.dimmed,
                                    inhibited: root.inhibited, reason: root.inhibitReason,
                                    keepAwake: root.keepAwake });
        }
    }
}
