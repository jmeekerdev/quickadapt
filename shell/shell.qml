//@ pragma IconTheme Papirus-Dark
// quickAdapt — a Quickshell shell that adapts to what you're doing.
// Run: qs -p shell
import Quickshell
import QtQuick
import "bar"
import "notifications"
import "osd"
import "lock"
import "quicksettings"
import "launcher"
import "tray"
import "services"
import "desktop"

ShellRoot {
    // Wallpaper, and its darker copy for the overview backdrop.
    Variants {
        model: Quickshell.screens
        DesktopLayer {}
    }
    Variants {
        model: Quickshell.screens
        DesktopLayer { backdrop: true }
    }
    Variants {
        model: Quickshell.screens
        Bar {}
    }
    Popups {}
    NotificationCenter {}
    Osd {}
    Lock {}
    QuickSettings {}
    LauncherWindow {}
    TrayMenu {}

    // Services that must run from startup rather than on first use.
    Component.onCompleted: ClipHistory.paused
}
