pragma Singleton
// CPU, memory, load and temperature, sampled from /proc and /sys every two
// seconds, with a short history for sparklines. /proc is read all the time
// (small file reads, no processes) so a graph has a past when it opens; the
// temperature, which needs a process, only while something shows it.
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property int users: 0
    readonly property int historyLen: 60

    property real cpu: 0            // 0..1
    property real mem: 0            // 0..1
    property real memUsedGb: 0
    property real memTotalGb: 0
    property real swap: 0           // 0..1
    property string load: ""
    property real temp: -1          // °C, hottest zone; -1 if none
    property var cpuHistory: []
    property var memHistory: []

    property var prevCpu: null
    function push(list, v) {
        const l = list.concat([v]);
        return l.length > historyLen ? l.slice(l.length - historyLen) : l;
    }

    function sampleCpu(text) {
        const f = text.split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
        const idle = f[3] + (f[4] || 0);
        const total = f.reduce((a, b) => a + b, 0);
        if (prevCpu) {
            const dt = total - prevCpu.total;
            cpu = dt > 0 ? Math.max(0, Math.min(1, 1 - (idle - prevCpu.idle) / dt)) : 0;
            cpuHistory = push(cpuHistory, cpu);
        }
        prevCpu = { idle: idle, total: total };
    }
    function sampleMem(text) {
        const v = {};
        for (const line of text.split("\n")) {
            const m = line.match(/^(\w+):\s+(\d+)/);
            if (m) v[m[1]] = Number(m[2]);
        }
        if (!v.MemTotal) return;
        const used = v.MemTotal - (v.MemAvailable || v.MemFree);
        mem = used / v.MemTotal;
        memUsedGb = used / 1048576;
        memTotalGb = v.MemTotal / 1048576;
        swap = v.SwapTotal ? (v.SwapTotal - v.SwapFree) / v.SwapTotal : 0;
        memHistory = push(memHistory, mem);
    }

    FileView { id: stat; path: "/proc/stat"; onLoaded: root.sampleCpu(text()) }
    FileView { id: meminfo; path: "/proc/meminfo"; onLoaded: root.sampleMem(text()) }
    FileView { id: loadavg; path: "/proc/loadavg"; onLoaded: root.load = text().split(" ").slice(0, 3).join("  ") }

    // Hottest thermal zone, found once.
    property var zones: []
    Process {
        running: true
        command: ["sh", "-c", "ls -d /sys/class/thermal/thermal_zone* 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: root.zones = text.split("\n").filter(s => s) }
    }
    Process {
        id: temps
        command: ["sh", "-c", "cat " + root.zones.map(z => z + "/temp").join(" ") + " 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.split("\n").filter(s => s).map(Number).filter(n => n > 0);
                root.temp = t.length ? Math.max.apply(null, t) / 1000 : -1;
            }
        }
    }

    Timer {
        interval: 2000
        repeat: true
        triggeredOnStart: true
        running: true
        readonly property bool shown: root.users > 0 || (ShellLayout.dock !== null && ShellLayout.dock.panel === "dev")
        onTriggered: {
            stat.reload(); meminfo.reload(); loadavg.reload();
            if (shown && root.zones.length && !temps.running) temps.running = true;
        }
    }
}
