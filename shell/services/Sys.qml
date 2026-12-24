pragma Singleton
// System status: battery, volume, screen brightness and Wi-Fi.
//
//   battery    — /sys/class/power_supply (polled; UPower isn't required)
//   volume     — PipeWire default sink
//   brightness — /sys/class/backlight (inotify), set with brightnessctl
//   wifi       — NetworkManager via Quickshell.Networking
//
// `changed(what)` fires when volume or brightness changes, for the OSD.
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import QtQuick

Singleton {
    id: root

    signal changed(string what)

    property bool panelOpen: false     // quick settings

    // Silence the OSD for a moment (idle dimming changes brightness quietly).
    property bool muteOsd: false
    function quiet(ms) { muteOsd = true; quietTimer.interval = ms; quietTimer.restart(); }
    Timer { id: quietTimer; onTriggered: root.muteOsd = false }
    function notify(what) { if (!muteOsd) changed(what); }

    // ── Battery ──────────────────────────────────────────────────────
    property bool hasBattery: false
    property int battery: 100            // percent
    property string batteryStatus: ""    // Charging | Discharging | Full | Not charging
    property bool onAc: true
    property int minutesLeft: -1          // to empty (discharging) or full (charging)
    readonly property bool charging: batteryStatus === "Charging"
    readonly property bool lowBattery: hasBattery && !onAc && battery <= 15

    function parsePower(text) {
        let bat = null, ac = null;
        for (const block of text.split("POWER_SUPPLY_NAME=").slice(1)) {
            const f = {};
            for (const line of ("NAME=" + block).split("\n")) {
                const i = line.indexOf("=");
                if (i > 0) f[line.slice(0, i).replace("POWER_SUPPLY_", "")] = line.slice(i + 1);
            }
            if (f.TYPE === "Battery" && f.SCOPE !== "Device" && !bat) bat = f;
            if (f.TYPE === "Mains" && f.ONLINE !== undefined) ac = f;
        }
        root.hasBattery = bat !== null;
        if (ac) root.onAc = ac.ONLINE === "1";
        if (!bat) return;
        root.battery = parseInt(bat.CAPACITY) || 0;
        root.batteryStatus = bat.STATUS || "";
        if (!ac) root.onAc = root.batteryStatus !== "Discharging";
        // Remaining time from energy (µWh/µW) or charge (µAh/µA).
        const now = parseFloat(bat.ENERGY_NOW || bat.CHARGE_NOW);
        const full = parseFloat(bat.ENERGY_FULL || bat.CHARGE_FULL);
        const rate = Math.abs(parseFloat(bat.POWER_NOW || bat.CURRENT_NOW));
        if (rate > 0 && root.batteryStatus === "Discharging") root.minutesLeft = Math.round(now / rate * 60);
        else if (rate > 0 && root.charging) root.minutesLeft = Math.round((full - now) / rate * 60);
        else root.minutesLeft = -1;
    }

    Process {
        id: power
        command: ["sh", "-c", "cat /sys/class/power_supply/*/uevent 2>/dev/null"]
        running: true
        stdout: StdioCollector { onStreamFinished: root.parsePower(text) }
    }
    // Plugging in or out shows up at once through udev; the timer below keeps
    // the charge level current.
    Process {
        command: ["udevadm", "monitor", "--udev", "--subsystem-match=power_supply"]
        running: true
        stdout: SplitParser { onRead: plugged.restart() }
    }
    Timer { id: plugged; interval: 300; onTriggered: power.running = true }
    Timer {
        interval: root.onAc ? 15000 : 30000
        running: true
        repeat: true
        onTriggered: power.running = true
    }

    // ── Volume ───────────────────────────────────────────────────────
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool hasAudio: !!(sink && sink.audio)
    readonly property real volume: hasAudio ? sink.audio.volume : 0
    readonly property bool muted: hasAudio ? sink.audio.muted : false

    function setVolume(v) {
        if (hasAudio) sink.audio.volume = Math.max(0, Math.min(1, v));
    }
    function nudgeVolume(d) { if (hasAudio) { sink.audio.muted = false; setVolume(volume + d); } }
    function toggleMute() { if (hasAudio) sink.audio.muted = !sink.audio.muted; }

    PwObjectTracker { objects: root.sink ? [root.sink] : [] }

    // Report changes only once the sink has settled, so startup and device
    // switches don't flash the OSD.
    property bool sinkSettled: false
    onSinkChanged: { sinkSettled = false; settle.restart(); }
    Timer { id: settle; interval: 800; running: true; onTriggered: root.sinkSettled = true }
    onVolumeChanged: if (sinkSettled) notify("volume")
    onMutedChanged: if (sinkSettled) notify("volume")

    // ── Brightness ───────────────────────────────────────────────────
    property string backlight: ""
    property int maxBrightness: 0
    property int rawBrightness: 0
    readonly property bool hasBrightness: backlight !== "" && maxBrightness > 0
    readonly property real brightness: hasBrightness ? rawBrightness / maxBrightness : 0

    // Throttled: a slider drag would otherwise spawn brightnessctl per pixel.
    property int pendingBrightness: -1
    function setBrightness(v) {
        if (!hasBrightness) return;
        pendingBrightness = Math.round(Math.max(0.01, Math.min(1, v)) * 100);
        if (!brightnessTimer.running) { applyBrightness(); brightnessTimer.start(); }
    }
    function applyBrightness() {
        if (pendingBrightness < 0) return;
        Quickshell.execDetached(["brightnessctl", "-q", "-d", backlight, "set", pendingBrightness + "%"]);
        pendingBrightness = -1;
    }
    Timer { id: brightnessTimer; interval: 60; onTriggered: root.applyBrightness() }
    function nudgeBrightness(d) { setBrightness(brightness + d); }

    Process {
        command: ["sh", "-c", "ls /sys/class/backlight | head -n1"]
        running: true
        stdout: StdioCollector { onStreamFinished: root.backlight = text.trim() }
    }
    FileView {
        path: root.backlight ? `/sys/class/backlight/${root.backlight}/max_brightness` : ""
        onLoaded: root.maxBrightness = parseInt(text()) || 0
    }
    FileView {
        id: level
        path: root.backlight ? `/sys/class/backlight/${root.backlight}/actual_brightness` : ""
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const v = parseInt(text()) || 0;
            const first = root.rawBrightness === 0;
            if (v === root.rawBrightness) return;
            root.rawBrightness = v;
            if (!first) root.notify("brightness");
        }
    }

    // ── Wi-Fi ────────────────────────────────────────────────────────
    readonly property var wifiDevice: Networking.devices.values.find(d => d.type === DeviceType.Wifi) || null
    readonly property var wifiNetwork: wifiDevice ? wifiDevice.networks.values.find(n => n.connected) || null : null
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool wired: Networking.devices.values.some(d => d.type === DeviceType.Wired && d.connected)
    readonly property string ssid: wifiNetwork ? wifiNetwork.name : ""
    readonly property real signal: wifiNetwork ? wifiNetwork.signalStrength : 0
    readonly property bool online: Networking.connectivity === NetworkConnectivity.Full
        || Networking.connectivity === NetworkConnectivity.Unknown

    // `qs -p shell ipc call sys <fn>` — for keybinds that should go through the shell.
    IpcHandler {
        target: "sys"
        function volumeUp(): void { root.nudgeVolume(0.05); }
        function volumeDown(): void { root.nudgeVolume(-0.05); }
        function mute(): void { root.toggleMute(); }
        function brightnessUp(): void { root.nudgeBrightness(0.05); }
        function brightnessDown(): void { root.nudgeBrightness(-0.05); }
        function togglePanel(): void { root.panelOpen = !root.panelOpen; }
        function status(): string {
            return JSON.stringify({
                battery: root.battery, status: root.batteryStatus, onAc: root.onAc, minutesLeft: root.minutesLeft,
                volume: Math.round(root.volume * 100), muted: root.muted,
                brightness: Math.round(root.brightness * 100), backlight: root.backlight,
                wifi: root.ssid, signal: Math.round(root.signal * 100), wifiEnabled: root.wifiEnabled,
                wired: root.wired, online: root.online
            });
        }
    }
}
