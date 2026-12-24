pragma Singleton
// Whether decorative looping animations run. Prefs.motion: "battery" (the
// default) pauses them on battery or in the power-saver profile; "calm"
// always; "full" never. Urgent alerts and a critically low battery still move.
import Quickshell
import Quickshell.Services.UPower
import QtQuick

Singleton {
    readonly property bool saving: (Sys.hasBattery && !Sys.onAc)
                                   || (Power.available && PowerProfiles.profile === PowerProfile.PowerSaver)
    readonly property bool loops: Prefs.motion === "full" || (Prefs.motion === "battery" && !saving)
}
