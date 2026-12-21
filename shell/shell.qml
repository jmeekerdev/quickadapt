// quickAdapt — a Quickshell shell that adapts to what you're doing.
// Run: qs -p shell
import Quickshell
import QtQuick
import "bar"

ShellRoot {
    Variants {
        model: Quickshell.screens
        Bar {}
    }
}
