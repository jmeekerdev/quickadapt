pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray
import QtQuick

// Which tray item's menu is open, and where. The bar icons call open(); the
// TrayMenu window draws the menu in the shell's own style.
Singleton {
    id: root
    property var item: null          // SystemTrayItem whose menu is showing
    property real anchorX: 0          // screen x the menu centres under
    property var screen: null
    readonly property bool open: item !== null

    function show(it, x, scr): void {
        if (item === it) { close(); return; }
        anchorX = x;
        screen = scr;
        item = it;
    }
    function close(): void { item = null; }

    IpcHandler {
        target: "tray"
        function close(): void { root.close(); }
        function list(): string {
            return SystemTray.items.values.map(i => i.id + " (" + i.title + ")").join("\n");
        }
        // Open an item's menu by id (for scripting and testing; it sits near the right edge).
        function menu(id: string): void {
            const it = SystemTray.items.values.find(i => i.id === id);
            const scr = Activity.focusedScreen;
            if (it) root.show(it, scr.width - 420, scr);
        }
    }
}
