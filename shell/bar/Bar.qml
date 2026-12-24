import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import "../services"
import "../widgets"
import "context"

// The frame: one solid surface around the whole screen with rounded inner
// corners, so windows sit in a soft-edged hole. The bar is its top arm.
// Panels grow out of the frame's inner edge (see EdgeBlob). The inner edge
// glows in the current activity's colours, a light runs along the bar's edge
// while Claude works, and the glow pulses red when a session needs you.
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "quickadapt-frame"
    mask: Region {}   // no input: the strip window (below) takes it

    // Auto-hide (per activity, see Layout): the top arm thins to the frame's
    // width and the bar slides up out of sight, leaving a small accent lip.
    // Touch the top edge to bring it back; it also comes back while Claude
    // needs you. Only the focused screen's bar steps aside for video.
    readonly property bool autohide: ShellLayout.barAutohide && Activity.isFocusedScreen(screen)
    property bool hoverReveal: false
    readonly property bool revealed: !autohide || hoverReveal || claudeWaiting
                                     || Tray.open || Sys.panelOpen || Notifs.centerOpen || Launcher.open

    readonly property int t: Theme.frameThickness
    // The top arm's height, eased between the bar and a plain frame edge.
    property real top: revealed ? Theme.barHeight : t
    Behavior on top { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

    // A pinned side dock becomes the frame's side arm, the full height of the
    // screen like the bar is its full width; the dock draws its panel there.
    readonly property bool dockPinned: ShellLayout.pinned && ShellLayout.dock !== null && !ShellLayout.hidden
                                       && (Quickshell.screens.length < 2 || screen === ShellLayout.dockScreen)
    property real armL: t + (dockPinned && ShellLayout.dock.edge === "left" ? Theme.dockWidth : 0)
    property real armR: t + (dockPinned && ShellLayout.dock.edge !== "left" ? Theme.dockWidth : 0)
    Behavior on armL { NumberAnimation { duration: Theme.spatialMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.spatial } }
    Behavior on armR { NumberAnimation { duration: Theme.spatialMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.spatial } }

    // Exclusive zones come from four empty windows, one per edge: this one
    // covers the screen and must ignore them.
    readonly property var zones: [
        { edge: "top", size: autohide ? t : Theme.barReserve },
        { edge: "left", size: t }, { edge: "right", size: t }, { edge: "bottom", size: t }
    ]
    Variants {
        model: bar.zones
        PanelWindow {
            required property var modelData
            screen: bar.screen
            anchors {
                top: modelData.edge === "top"; bottom: modelData.edge === "bottom"
                left: modelData.edge === "left"; right: modelData.edge === "right"
            }
            implicitWidth: 1; implicitHeight: 1
            exclusiveZone: modelData.size
            color: "transparent"
            mask: Region {}
            WlrLayershell.namespace: "quickadapt-frame-zone"
        }
    }


    // The frame has put its first frame on screen (so it has mapped).
    property bool framed: false
    Connections {
        target: frame.Window.window
        enabled: !bar.framed
        function onFrameSwapped() { bar.framed = true; }
    }

    AnimatedAccent { id: acc }
    readonly property bool claudeBusy: Activity.claude.some(s => s.state === "working")
    readonly property bool claudeWaiting: Activity.claude.some(s => s.state === "waiting")

    // ── The frame ────────────────────────────────────────────────────
    Item {
        id: frame
        anchors.fill: parent
        // The glow that the frame casts onto the screen inside it.
        property real glow: 0.3
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowBlur: 1.0
            blurMax: 28
            shadowScale: 1.0
            shadowColor: Theme.alpha(bar.claudeWaiting ? Theme.danger : acc.a1, frame.glow)
        }
        SequentialAnimation on glow {
            running: bar.claudeWaiting && Motion.loops
            loops: Animation.Infinite
            NumberAnimation { to: 0.9; duration: 600; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.25; duration: 600; easing.type: Easing.InOutSine }
            onRunningChanged: if (!running) frame.glow = 0.3
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: Theme.frame
                fillRule: ShapePath.OddEvenFill
                strokeColor: "transparent"
                PathRectangle { x: 0; y: 0; width: frame.width; height: frame.height }
                PathRectangle {
                    x: bar.armL; y: bar.top
                    width: frame.width - bar.armL - bar.armR; height: frame.height - bar.top - bar.t
                    radius: Theme.frameRadius
                }
            }
        }
    }

    // The bar's contents get a window of their own, the bar's height, so their
    // animations (and the sweep) redraw a strip, not the whole screen.
    PanelWindow {
        id: strip
        screen: bar.screen
        // niri stacks surfaces in the order they map, so map only once the frame is up.
        visible: bar.framed
        anchors { top: true; left: true; right: true }
        implicitHeight: Theme.barHeight
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.namespace: "quickadapt-bar"
        mask: Region { item: hitArea }

        Item {
            id: hitArea
            width: parent.width
            height: bar.revealed ? Theme.barHeight : Math.max(4, bar.t)
        }
        // On the window, not hitArea: the bar's buttons take hover themselves and
        // would read as the pointer leaving. Input only arrives inside the mask.
        HoverHandler {
            onHoveredChanged: {
                if (hovered) { hideDelay.stop(); showDelay.restart(); }
                else { showDelay.stop(); hideDelay.restart(); }
            }
        }

        // The lip shown while hidden.
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 0
            width: 120; height: 3
            radius: 1.5
            opacity: bar.revealed ? 0 : 0.85
            Behavior on opacity { NumberAnimation { duration: 250 } }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.5; color: acc.a1 }
                GradientStop { position: 1; color: "transparent" }
            }
        }

        // Light sweep along the bar's inner edge while any Claude session works.
        Item {
            x: bar.armL + Theme.frameRadius; width: parent.width - x - bar.armR - Theme.frameRadius
            y: bar.top - 1.5; height: 1.5
            clip: true
            visible: bar.claudeBusy
            Rectangle {
                id: sweep
                x: (parent.width - width) / 2   // where it rests while paused
                width: parent.width * 0.28
                height: parent.height
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.5; color: Theme.accent2("claude") }
                    GradientStop { position: 1; color: "transparent" }
                }
                NumberAnimation on x {
                    running: bar.claudeBusy && Motion.loops
                    loops: Animation.Infinite
                    from: -sweep.width; to: sweep.parent.width
                    duration: 1800
                    easing.type: Easing.InOutQuad
                    onRunningChanged: if (!running) sweep.x = (sweep.parent.width - sweep.width) / 2
                }
            }
        }

        // ── The bar: the top arm's contents ──────────────────────────────
        Item {
            id: island
            width: parent.width
            height: Theme.barHeight
            y: bar.top - Theme.barHeight
            opacity: bar.revealed ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 200 } }

            // Soft accent light behind each end.
            Rectangle {
                x: bar.t; y: 5; height: parent.height - 10
                width: Math.min(420, parent.width * 0.3)
                radius: height / 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Theme.alpha(acc.a1, 0.20) }
                    GradientStop { position: 1.0; color: Theme.alpha(acc.a1, 0.0) }
                }
            }
            Rectangle {
                x: parent.width - width - bar.t; y: 5; height: parent.height - 10
                width: Math.min(320, parent.width * 0.2)
                radius: height / 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Theme.alpha(acc.a2, 0.0) }
                    GradientStop { position: 1.0; color: Theme.alpha(acc.a2, 0.10) }
                }
            }

            // ── Left: activity + workspaces ────────────────────────────────
            Row {
                id: left
                anchors { left: parent.left; leftMargin: bar.t + 6; verticalCenter: parent.verticalCenter }
                spacing: 10
                ActivityBadge { accent: acc }
                Workspaces { output: bar.screen ? bar.screen.name : ""; accent: acc }
            }

            // ── Centre: what you're doing right now ────────────────────────
            Loader {
                id: ctx
                anchors.centerIn: parent
                height: parent.height
                width: Math.max(0, parent.width - 2 * Math.max(left.width, right.width) - 48)
                sourceComponent: {
                    if (Privacy.callFocused) return meetingCtx;
                    switch (Activity.kind) {
                    case "video": return videoCtx;
                    case "claude": return claudeCtx;
                    case "email": return emailCtx;
                    case "meeting": return meetingCtx;
                    default: return defaultCtx;
                    }
                }
                onLoaded: enter.restart()
                ParallelAnimation {
                    id: enter
                    NumberAnimation { target: ctx; property: "opacity"; from: 0; to: 1; duration: 280; easing.type: Easing.OutCubic }
                    NumberAnimation { target: ctx; property: "anchors.verticalCenterOffset"; from: 6; to: 0; duration: 320; easing.type: Easing.OutBack }
                }
            }

            // ── Right: sessions, notifications, clock ──────────────────────
            Row {
                id: right
                anchors { right: parent.right; rightMargin: bar.t + 8; verticalCenter: parent.verticalCenter }
                spacing: 8
                PrivacyIndicator {}
                ClaudeSessions {}
                TrayIcons { accent: acc; screen: bar.screen }
                MediaChip { accent: acc }
                SystemStatus { accent: acc }
                NotifButton { accent: acc }
                Rectangle { width: 1; height: 16; color: Theme.hairline; anchors.verticalCenter: parent.verticalCenter }
                Clock {}
            }
        }
    }

    Timer { id: showDelay; interval: 120; onTriggered: bar.hoverReveal = true }
    Timer { id: hideDelay; interval: 600; onTriggered: bar.hoverReveal = false }

    Component { id: videoCtx; VideoContext { accent: acc } }
    Component { id: claudeCtx; ClaudeContext {} }
    Component { id: emailCtx; EmailContext { accent: acc } }
    Component { id: meetingCtx; MeetingContext { accent: acc } }
    Component { id: defaultCtx; DefaultContext { accent: acc } }
}
