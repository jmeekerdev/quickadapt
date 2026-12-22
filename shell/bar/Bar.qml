import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import "../services"
import "../widgets"
import "context"

// A floating glass island along the top edge. Its glow, tint and border follow
// the current activity; a light sweeps along the bottom while Claude works,
// and the border pulses red when a session needs you.
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData

    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.barGap + Theme.barHeight + 18   // extra room for the glow
    // Auto-hide (per activity, see Layout): reserve nothing, tuck the island up
    // out of sight, and leave a small accent lip at the top edge. Touch the top
    // edge to bring it back; it also comes back while Claude needs you.
    // Only the focused screen's bar steps aside for video; others stay put.
    readonly property bool autohide: ShellLayout.barAutohide && Activity.isFocusedScreen(screen)
    property bool hoverReveal: false
    readonly property bool revealed: !autohide || hoverReveal || claudeWaiting
                                     || Tray.open || Sys.panelOpen || Notifs.centerOpen || Launcher.open
    exclusiveZone: autohide ? 0 : Theme.barReserve
    color: "transparent"
    WlrLayershell.namespace: "quickadapt-bar"
    mask: Region { item: hitArea }

    Item {
        id: hitArea
        width: parent.width
        height: bar.revealed ? island.y + island.height + 4 : 4
        HoverHandler {
            onHoveredChanged: {
                if (hovered) { hideDelay.stop(); showDelay.restart(); }
                else { showDelay.stop(); hideDelay.restart(); }
            }
        }
    }
    Timer { id: showDelay; interval: 120; onTriggered: bar.hoverReveal = true }
    Timer { id: hideDelay; interval: 600; onTriggered: bar.hoverReveal = false }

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

    AnimatedAccent { id: acc }
    readonly property bool claudeBusy: Activity.claude.some(s => s.state === "working")
    readonly property bool claudeWaiting: Activity.claude.some(s => s.state === "waiting")

    // Soft coloured glow under the island.
    RectangularShadow {
        anchors.fill: island
        radius: island.radius
        blur: 22
        spread: -2
        offset.y: 3
        color: Theme.alpha(bar.claudeWaiting ? Theme.danger : acc.a1, 0.33)
        Behavior on color { ColorAnimation { duration: 400 } }
    }

    Rectangle {
        id: island
        x: Theme.barGap + 4
        y: bar.revealed ? Theme.barGap : -(Theme.barHeight + 30)
        Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
        width: parent.width - 2 * x
        height: Theme.barHeight
        radius: Theme.radius
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.glassHi }
            GradientStop { position: 1; color: Theme.glass }
        }
        border.width: 1
        border.color: Theme.alpha(acc.a1, 0.30)

        // Accent wash from the left, a cooler echo on the right.
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.alpha(acc.a1, 0.26) }
                GradientStop { position: 0.35; color: Theme.alpha(acc.a1, 0.0) }
                GradientStop { position: 0.75; color: Theme.alpha(acc.a2, 0.0) }
                GradientStop { position: 1.0; color: Theme.alpha(acc.a2, 0.12) }
            }
        }

        // Glass highlight along the top edge.
        Rectangle {
            x: parent.radius; width: parent.width - 2 * parent.radius
            y: 1; height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.10) }
                GradientStop { position: 1; color: "transparent" }
            }
        }

        // "Needs you" pulse on the border.
        Rectangle {
            id: pulse
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            border.width: 1.5
            border.color: Theme.danger
            opacity: 0
            SequentialAnimation on opacity {
                running: bar.claudeWaiting
                loops: Animation.Infinite
                NumberAnimation { to: 0.9; duration: 600; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.15; duration: 600; easing.type: Easing.InOutSine }
                onRunningChanged: if (!running) pulse.opacity = 0
            }
        }

        // Light sweep along the bottom while any Claude session is working.
        Item {
            x: parent.radius; width: parent.width - 2 * parent.radius
            y: parent.height - 2; height: 1.5
            clip: true
            visible: bar.claudeBusy
            Rectangle {
                id: sweep
                width: parent.width * 0.28
                height: parent.height
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.5; color: Theme.accent2("claude") }
                    GradientStop { position: 1; color: "transparent" }
                }
                NumberAnimation on x {
                    running: bar.claudeBusy
                    loops: Animation.Infinite
                    from: -sweep.width; to: sweep.parent.width
                    duration: 1800
                    easing.type: Easing.InOutQuad
                }
            }
        }

        // ── Left: activity + workspaces ────────────────────────────────
        Row {
            id: left
            anchors { left: parent.left; leftMargin: 6; verticalCenter: parent.verticalCenter }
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
            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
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

    Component { id: videoCtx; VideoContext { accent: acc } }
    Component { id: claudeCtx; ClaudeContext {} }
    Component { id: emailCtx; EmailContext { accent: acc } }
    Component { id: meetingCtx; MeetingContext { accent: acc } }
    Component { id: defaultCtx; DefaultContext { accent: acc } }
}
