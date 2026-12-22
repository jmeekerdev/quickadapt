pragma Singleton
// Light or dark for other apps. The shell itself is always dark; this sets the
// desktop-wide setting that apps read, in dconf (org.gnome.desktop.interface):
//   color-scheme  read through the Settings portal by GTK4/libadwaita, Firefox,
//                 Chromium, Electron and Qt 6; they switch live.
//   gtk-theme     for GTK3 (and Qt with QT_QPA_PLATFORMTHEME=gtk3), flipped only
//                 between Adwaita and Adwaita-dark so a custom theme is left alone.
// Modes (Prefs.appTheme): "system" leaves dconf to the system defaults (the NixOS
// module defaults to dark), "dark", "light", or "auto": dark during
// Prefs.darkSchedule.
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property string mode: Prefs.appTheme
    property bool night: false
    readonly property bool dark: mode === "dark" || (mode === "auto" && night)
    // What `dark` means for the current mode, so a mode change and a sunset
    // both land in apply().
    readonly property string wanted: mode === "system" ? "system" : dark ? "dark" : "light"

    readonly property string key: "/org/gnome/desktop/interface/"
    property string applied: ""      // the last `wanted` written; "" before the first

    function checkNight() { night = Prefs.inWindow(new Date(), Prefs.darkSchedule); }
    Timer { interval: 30000; running: root.mode === "auto"; repeat: true; triggeredOnStart: true; onTriggered: root.checkNight() }
    Connections { target: Prefs; function onDarkScheduleChanged() { root.checkNight(); } }

    onWantedChanged: Qt.callLater(apply)
    Component.onCompleted: Qt.callLater(apply)

    function apply() {
        if (mode === "auto") checkNight();   // before the timer's first tick
        if (wanted === applied) return;
        const first = applied === "";
        applied = wanted;
        if (wanted === "system") {
            // At startup "system" means hands off: keep whatever is there. Only
            // undo our own writes when switched back to it.
            if (!first) {
                Quickshell.execDetached(["dconf", "reset", key + "color-scheme"]);
                gtk.reset = true;
                gtk.running = true;
            }
            return;
        }
        Quickshell.execDetached(["dconf", "write", key + "color-scheme",
                                 dark ? "'prefer-dark'" : "'default'"]);
        gtk.reset = false;
        gtk.running = true;
    }

    // Read gtk-theme, then flip it if it's one of Adwaita's.
    Process {
        id: gtk
        property bool reset: false
        command: ["dconf", "read", root.key + "gtk-theme"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim();
                if (["", "'Adwaita'", "'Adwaita-dark'"].indexOf(t) === -1) return;
                if (gtk.reset) {
                    if (t !== "") Quickshell.execDetached(["dconf", "reset", root.key + "gtk-theme"]);
                    return;
                }
                const want = root.dark ? "'Adwaita-dark'" : "'Adwaita'";
                if (t !== want) Quickshell.execDetached(["dconf", "write", root.key + "gtk-theme", want]);
            }
        }
    }

    IpcHandler {
        target: "appTheme"
        // system, dark, light or auto.
        function set(mode: string): string {
            if (["system", "dark", "light", "auto"].indexOf(mode) === -1) return "use system, dark, light or auto";
            Prefs.set("appTheme", mode === "system" ? undefined : mode);
            return mode;
        }
        // Flip between dark and light (leaving auto or system).
        function toggle(): string { return set(root.dark ? "light" : "dark"); }
        function get(): string { return JSON.stringify({ mode: root.mode, dark: root.dark, schedule: Prefs.darkSchedule }); }
    }
}
