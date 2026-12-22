import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import "../services"
import "../widgets"
import "../bar"

// A side dock that grows out of the frame on one screen edge, chosen by the
// current activity's layout. It is one blob that morphs between three
// shapes: a "peek" (a thin glowing nub on the frame, covering nothing), a
// "rail" (a slim column of live icons) and the full panel. Hover it, or
// `qa layout toggle`, to swell it out over your windows; `qa layout pin`
// keeps it open and makes room for it.
PanelWindow {
    id: dock
    required property var modelData
    screen: modelData

    // Keep the last dock while sliding out after the activity changes.
    property var cfg: ShellLayout.dock || ({ edge: "right", panel: "claude", rest: "peek" })
    // Changing sides: tuck the blob into the frame, move, then grow it again.
    property bool moving: false
    Connections {
        target: ShellLayout
        function onDockChanged() {
            const d = ShellLayout.dock;
            if (!d) return;
            if (d.edge !== dock.cfg.edge && dock.active) { dock.moving = true; move.restart(); }
            else if (!dock.moving) dock.cfg = d;
        }
    }
    Timer {
        id: move
        interval: 300
        onTriggered: { if (ShellLayout.dock) dock.cfg = ShellLayout.dock; dock.moving = false; }
    }
    Binding { target: ShellLayout; property: "dockOpen"; value: dock.open; when: dock.here }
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

    readonly property int inset: Theme.frameThickness
    readonly property int railW: 50
    readonly property int panelW: Theme.dockWidth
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
    // activity change never re-tiles them. The frame reserves its own edge,
    // so the room comes from a separate zone window on top of it.
    exclusionMode: ExclusionMode.Ignore
    FrameZone {
        screen: dock.screen
        edge: dock.left ? "left" : "right"
        size: dock.active && ShellLayout.pinned ? dock.panelW : 0
    }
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

    // ── The blob's shape in each state ───────────────────────────────
    readonly property real innerTop: Theme.barReserve
    readonly property real innerBottom: height - inset
    readonly property real peekLen: Math.min(260, height * 0.3)
    readonly property real railLen: railContent.implicitHeight + 24
    // The open panel keeps clear of the frame's corners so both fillets show.
    // Centred inside the frame, with the same room at each end: the fillet, a
    // short straight, then the frame's own corner.
    readonly property real endGap: 2 * Theme.frameRadius + 15
    readonly property real innerMid: (innerTop + innerBottom) / 2
    readonly property real openLen: innerBottom - innerTop - 2 * endGap
    readonly property real wantDepth: !active || moving ? 0 : open ? panelW : rail ? railW : 11
    // Pinned, it is the frame's whole side arm, merged into both corners.
    readonly property bool pinnedHere: active && open && ShellLayout.pinned
    readonly property real wantLen: pinnedHere ? innerBottom - innerTop : open ? openLen : rail ? railLen : peekLen
    readonly property real wantStart: pinnedHere ? innerTop : innerMid - wantLen / 2

    // x for something `d` from the docked edge and `w` wide.
    function ex(d, w) { return left ? d : width - d - w; }

    // Input region: the rest shape, padded so the edge is easy to find, or
    // the whole panel out to the screen edge when open.
    Item {
        id: hit
        readonly property real reach: dock.open ? dock.inset + dock.panelW
                                    : dock.rail ? dock.inset + dock.railW : dock.inset + 11
        x: dock.ex(0, reach)
        width: dock.active ? reach : 0
        y: dock.open ? 0 : dock.innerMid - dock.wantLen / 2 - 20
        height: dock.open ? dock.height : dock.wantLen + 40
    }
    // Hover over the whole window, so the panel's own buttons and cards
    // (which take hover themselves) don't read as the pointer leaving. Input
    // only arrives inside `hit` (the mask), so this is hovering `hit`.
    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (hovered && !dock.catching) { closeDelay.stop(); openDelay.restart(); }
            else { openDelay.stop(); closeDelay.restart(); }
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

    // ── The blob ─────────────────────────────────────────────────────
    EdgeBlob {
        id: blob
        anchors.fill: parent
        edge: dock.left ? "left" : "right"
        line: dock.left ? dock.inset : dock.width - dock.inset
        depth: dock.wantDepth
        length: dock.wantLen
        start: dock.wantStart
        // Merge into the corners once it reaches them.
        flushStart: dock.pinnedHere && start - dock.innerTop < 1.5
        flushEnd: dock.pinnedHere && dock.innerBottom - start - length < 1.5
        Behavior on start { NumberAnimation { duration: Theme.spatialMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.spatial } }
        Behavior on depth { NumberAnimation { duration: Theme.spatialMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.spatial } }
        Behavior on length { NumberAnimation { duration: Theme.spatialMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.spatial } }

        // Pinned, it is part of the frame, which lights the inner edge itself.
        glow: dock.pinnedHere ? "transparent" : Theme.alpha(dock.claudeWaiting ? Theme.danger : dock.tint, 0.3)
    }

    // The blob's face, for laying out what it holds.
    Item {
        id: face
        readonly property real d: Math.max(0, blob.depth)
        x: dock.ex(dock.inset, d)
        width: d
        y: blob.start
        height: blob.length
        // The peek strip's glow spills past the nub; panels stay inside it.
        clip: dock.open || dock.rail || d > 20

        // Peek: a glowing line along the nub. Breathes while Claude works,
        // pulses red when it needs you; a soft glow swells with it.
        Item {
            id: strip
            width: 5
            height: parent.height - 18
            anchors.centerIn: parent
            visible: !dock.rail
            opacity: dock.active && !dock.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.calmMs } }

            readonly property color c1: dock.claudeWaiting ? Theme.danger : dock.tint
            readonly property color c2: dock.claudeWaiting ? Theme.danger : dock.tint2
            // How lit it is: 0.8 at rest, swinging between 0.3 and 1 while pulsing.
            property real level: 0.8
            SequentialAnimation on level {
                running: strip.visible && !dock.open
                         && (dock.claudeWaiting || Activity.claude.some(s => s.state === "working"))
                loops: Animation.Infinite
                NumberAnimation { to: 1.0; duration: dock.claudeWaiting ? 500 : 1400; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.3; duration: dock.claudeWaiting ? 500 : 1400; easing.type: Easing.InOutSine }
                onRunningChanged: if (!running) strip.level = 0.8
            }

            RectangularShadow {
                anchors.fill: parent
                radius: width / 2
                blur: 14
                spread: 1
                color: strip.c1
                opacity: Math.max(0, strip.level - 0.25) * 1.1
            }
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                opacity: 0.35 + 0.65 * strip.level
                gradient: Gradient {
                    GradientStop { position: 0; color: strip.c1 }
                    GradientStop { position: 1; color: strip.c2 }
                }
            }
        }

        // Rail: live icons, centred on the blob.
        Loader {
            id: railContent
            width: dock.railW
            x: dock.left ? parent.width - width : 0
            anchors.verticalCenter: parent.verticalCenter
            active: dock.rail && dock.mapped
            source: "panels/" + dock.panel + "/Rail.qml"
            opacity: dock.rail && dock.active && !dock.open ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.calmMs } }
        }

        // Open: the full panel, held against the blob's outer face so it rides
        // out with it.
        Item {
            id: full
            width: dock.panelW
            height: parent.height
            x: dock.left ? parent.width - width : 0
            opacity: dock.open ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.calmMs } }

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

            // Swallow clicks on the panel so they never reach the catcher.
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
}
