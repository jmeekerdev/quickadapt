pragma Singleton
// Whether power-profiles-daemon can be reached on the system bus, running or
// D-Bus activatable. Quick settings only shows its profile row when it can.
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property bool available: false

    // Checked at start and each time quick settings opens.
    function check() { probe.running = true; }

    Process {
        id: probe
        command: ["busctl", "--system", "--no-legend", "--no-pager", "list"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.available = /^(org\.freedesktop\.UPower\.PowerProfiles|net\.hadess\.PowerProfiles)\s/m.test(text)
        }
    }
}
