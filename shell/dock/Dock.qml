import Quickshell
import Quickshell.Wayland
import QtQuick
import "../services"
import "../widgets"

// A side dock on one screen edge, chosen by the current activity's layout.
// At rest it is either a "peek" (a thin glowing strip inside niri's gap, so it
// covers nothing) or a "rail" (a slim icon column floating over windows).
// Hover it, or `qa layout toggle`, to slide the full panel out over your
// windows; `qa layout pin` keeps it open and makes room for it.
PanelWindow {
    id: dock
    required property var modelData
    screen: modelData

    // Keep the last dock while sliding out after the activity changes.
    property var cfg: ShellLayout.dock || ({ edge: "right", panel: "claude", rest: "peek" })
    Connections {
        target: ShellLayout
        function onDockChanged() { if (ShellLayout.dock) dock.cfg = ShellLayout.dock; }
    }
    // One dock at a time, on the screen ShellLayout picks (it follows focus).
    readonly property bool here: Quickshell.screens.length < 2 || screen === ShellLayout.dockScreen
    readonly property bool active: here && ShellLayout.dock !== null && !ShellLayout.hidden
    readonly property bool left: cfg.edge === "left"
    readonly property bool rail: cfg.rest === "rail"
    readonly property string panel: cfg.panel

    readonly property var tints: ({ claude: "claude", dev: "coding", inbox: "email", media: "video",
                                    meeting: "meeting", browse: "browsing" })
    readonly property color tint: Theme.accent(tints[panel] || "generic")
    readonly property color tint2: Theme.accent2(tints[panel] || "generic")
    readonly property bool claudeWaiting: Activity.claude.some(s => s.state === "waiting")

    readonly property int inset: Theme.barGap + 4      // matches the bar island's side inset
    readonly property int railW: 50
    readonly property int panelW: 360
    readonly property int glowPad: 26

    // Open: pinned, toggled from the keyboard, or hovered.
    property bool hoverOpen: false
    readonly property bool open: active && (ShellLayout.pinned || ShellLayout.expanded || hoverOpen)

    // Opened from the keyboard (not pinned), the window widens to the whole
    // screen so a click anywhere else, or Esc, can put the panel away.
    readonly property bool catching: open && ShellLayout.expanded && !ShellLayout.pinned
    function close() { ShellLayout.expanded = false; hoverOpen = false; openDelay.stop(); }

    anchors { top: true; bottom: true; left: dock.left; right: !dock.left }
    implicitWidth: catching && screen ? screen.width : inset + panelW + glowPad
    // Only a pinned panel makes room; the rail floats over windows, so an
    // activity change never re-tiles them.
    exclusiveZone: active && ShellLayout.pinned ? inset + panelW : 0
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickadapt-dock"
    // A Region takes its item's geometry even when the item is hidden, so the
    // full-window catcher must leave the mask entirely when not catching, or
    // it eats every click in the dock's strip.
    mask: Region { item: hit; Region { item: dock.catching ? catcher : null } }
    WlrLayershell.keyboardFocus: catching ? WlrKeyboardFocus.Exclusive
                               : open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Stay mapped while animating out.
    property bool mapped: active
    onActiveChanged: {
        if (active) mapped = true;
        else { unmap.restart(); hoverOpen = false; }
    }
    Timer { id: unmap; interval: 450; onTriggered: if (!dock.active) dock.mapped = false }
    visible: mapped

    // x for something `d` from the docked edge and `w` wide.
    function ex(d, w) { return left ? d : width - d - w; }

    // Input region: the strip/rail at rest, the whole panel (out to the screen
    // edge) when open.
    Item {
        id: hit
        readonly property real reach: dock.open ? dock.inset + dock.panelW
                                    : dock.rail ? dock.inset + dock.railW : dock.inset
        x: dock.ex(0, reach)
        width: dock.active ? reach : 0
        y: dock.open ? 0 : restBox.y - 20
        height: dock.open ? dock.height : restBox.height + 40

        HoverHandler {
            id: hover
            onHoveredChanged: {
                if (hovered) { closeDelay.stop(); openDelay.restart(); }
                else { openDelay.stop(); closeDelay.restart(); }
            }
        }
    }
    // Everything outside the panel while catching.
    MouseArea {
        id: catcher
        anchors.fill: parent
        enabled: dock.catching
        visible: enabled
        onClicked: dock.close()
    }

    // A short intent delay: the screen edge is where scrollbars live.
    Timer { id: openDelay; interval: dock.rail ? 140 : 260; onTriggered: dock.hoverOpen = true }
    Timer { id: closeDelay; interval: 380; onTriggered: dock.hoverOpen = false }

    // ── At rest: peek strip or rail ──────────────────────────────────
    Item {
        id: restBox
        readonly property real h: dock.rail ? railContent.implicitHeight + 20 : Math.min(260, dock.height * 0.3)
        width: dock.rail ? dock.railW : 5
        height: h
        x: dock.ex(dock.rail ? dock.inset : 3, width)
        y: (dock.height - height) / 2
        opacity: dock.active && !dock.open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 220 } }
        transform: Translate {
            x: dock.active && !dock.open ? 0 : (dock.left ? -24 : 24)
            Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        }

        // Peek: a glowing pill. Breathes while Claude works, pulses red when it needs you.
        Rectangle {
            id: strip
            visible: !dock.rail
            anchors.fill: parent
            radius: width / 2
            gradient: Gradient {
                GradientStop { position: 0; color: dock.claudeWaiting ? Theme.danger : dock.tint }
                GradientStop { position: 1; color: dock.claudeWaiting ? Theme.danger : dock.tint2 }
            }
            opacity: 0.75
            SequentialAnimation on opacity {
                running: strip.visible && (dock.claudeWaiting || Activity.claude.some(s => s.state === "working"))
                loops: Animation.Infinite
                NumberAnimation { to: 1.0; duration: dock.claudeWaiting ? 500 : 1400; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.35; duration: dock.claudeWaiting ? 500 : 1400; easing.type: Easing.InOutSine }
                onRunningChanged: if (!running) strip.opacity = 0.75
            }
        }

        // Rail: a slim glass column of live icons.
        Glass {
            visible: dock.rail
            anchors.fill: parent
            radius: dock.railW / 2
            tint: dock.claudeWaiting ? Theme.danger : dock.tint
            glow: 0.28
            Loader {
                id: railContent
                anchors.centerIn: parent
                width: dock.railW
                active: dock.rail && dock.mapped
                source: "panels/" + dock.panel + "/Rail.qml"
            }
        }
    }

    // ── Open: the full panel ─────────────────────────────────────────
    Glass {
        id: full
        width: dock.panelW
        y: Theme.barGap
        height: dock.height - y - Theme.barGap - 4
        x: dock.ex(dock.inset, width)
        tint: dock.tint
        glow: 0.32
        wash: 0.05
        radius: 18
        opacity: dock.open ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        transform: Translate {
            x: dock.open ? 0 : (dock.left ? -1 : 1) * (dock.panelW * 0.35)
            Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
        }

        // Pin, top corner.
        IconButton {
            z: 2
            anchors { top: parent.top; topMargin: 12; right: parent.right; rightMargin: 12 }
            size: 26
            icon: "push_pin"
            tint: dock.tint
            opacity: ShellLayout.pinned ? 1 : 0.6
            onClicked: ShellLayout.pinned = !ShellLayout.pinned
        }

        // Swallow clicks on the glass so they never reach the catcher.
        MouseArea { anchors.fill: parent }

        FocusScope {
            anchors.fill: parent
            focus: dock.open
            Keys.onEscapePressed: if (!ShellLayout.pinned) dock.close()
            Loader {
                anchors { fill: parent; margins: 16 }
                active: dock.mapped
                source: "panels/" + dock.panel + "/Panel.qml"
            }
        }
    }
}
