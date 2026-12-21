import Quickshell
import Quickshell.Wayland
import QtQuick
import "../services"

// The session lock (ext-session-lock), driven by Session.locked, plus a
// look-only preview (`qs -p shell ipc call lock preview`) that never locks.
Scope {
    WlSessionLock {
        id: sessionLock
        locked: Session.locked
        onSecureChanged: Session.secure = secure
        // The compositor refused or dropped the lock: reflect it.
        onLockedChanged: if (!locked && Session.locked && !Session.unlocking) Session.locked = false

        WlSessionLockSurface {
            color: "#0a0a0f"
            LockContent { anchors.fill: parent }
        }
    }

    Variants {
        model: Session.previewing ? Quickshell.screens : []
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickadapt-lock-preview"
            color: "#0a0a0f"
            mask: Region {}
            LockContent { anchors.fill: parent; preview: true }
        }
    }
}
