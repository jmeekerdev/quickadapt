//@ pragma IconTheme Papirus-Dark
// quickAdapt — a Quickshell shell that adapts to what you're doing.
// Run: qs -p shell
import Quickshell
import QtQuick
import "bar"
import "notifications"
import "osd"

ShellRoot {
    Variants {
        model: Quickshell.screens
        Bar {}
    }
    Popups {}
    NotificationCenter {}
    Osd {}
}
