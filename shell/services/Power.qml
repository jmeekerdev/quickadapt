pragma Singleton
// power-profiles-daemon, or any service with the same interface: whether it
// can be reached on the system bus (running or D-Bus activatable). With
// Prefs.autoProfile, the profile follows the power source: Performance on AC
// (Balanced where there is none), Balanced on battery. A profile picked by hand
// holds until the next plug or unplug.
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick

Singleton {
    id: root

    property bool available: false

    // Checked at start and each time quick settings opens.
    function check() { probe.running = true; }

    Process {
        id: probe
        command: ["sh", "-c", "for names in ListNames ListActivatableNames; do dbus-send --system --print-reply --dest=org.freedesktop.DBus / org.freedesktop.DBus.$names; done"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.available = text.includes('"org.freedesktop.UPower.PowerProfiles"')
        }
    }

    // "ac" or "battery" while the automatic switch applies, else "".
    readonly property string source: Prefs.autoProfile && available && Sys.hasBattery
                                     ? (Sys.onAc ? "ac" : "battery") : ""
    onSourceChanged: apply()

    function apply() {
        if (source === "") return;
        PowerProfiles.profile = source === "battery" ? PowerProfile.Balanced
            : PowerProfiles.hasPerformanceProfile ? PowerProfile.Performance : PowerProfile.Balanced;
    }

    // The daemon's profile list can arrive after the first apply.
    Connections {
        target: root.source === "ac" ? PowerProfiles : null
        function onHasPerformanceProfileChanged() { if (PowerProfiles.hasPerformanceProfile) root.apply(); }
    }
}
