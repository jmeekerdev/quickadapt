import Quickshell
import Quickshell.Wayland
import Quickshell.Networking
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

// Quick settings: drops down from the status pill. Battery header with lock
// and suspend, toggles (Wi-Fi, Do Not Disturb, Keep awake), the power
// profile (when power-profiles-daemon is there), volume and
// brightness sliders, the Wi-Fi network list, and what's playing.
// Click outside or press Esc to close.
PanelWindow {
    id: qs
    screen: Activity.focusedScreen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickadapt-quicksettings"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"

    readonly property bool open: Sys.panelOpen
    visible: open || blob.visible

    AnimatedAccent { id: acc }

    // Ask NetworkManager for fresh scans while open.
    Binding { target: Sys.wifiDevice; property: "scannerEnabled"; value: qs.open; when: Sys.wifiDevice !== null }

    // Click outside to close.
    MouseArea {
        anchors.fill: parent
        onClicked: Sys.panelOpen = false
    }
    // The panel grows down out of the bar, merged into the frame's corner.
    EdgeBlob {
        id: blob
        anchors.fill: parent
        edge: "top"
        line: Theme.barReserve
        length: 380
        start: parent.width - Theme.frameThickness - length
        flushEnd: true
        depth: qs.open ? panel.height : 0
        Behavior on depth { NumberAnimation { duration: Theme.spatialMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.spatial } }
        glow: Theme.alpha(acc.a1, 0.3)
    }

    Item {
        x: blob.start
        y: blob.line
        width: blob.length
        height: Math.max(0, blob.depth)
        clip: true

        Item {
            id: panel
            width: parent.width
            // Rides on the blob's lower edge as it grows.
            y: parent.height - height
            height: col.implicitHeight + 32
            opacity: open ? 1 : 0
            focus: open
            Keys.onEscapePressed: Sys.panelOpen = false
            Behavior on opacity { NumberAnimation { duration: Theme.calmMs } }
            Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            // Swallow clicks so they don't reach the backdrop.
            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: col
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                spacing: 14

                // ── Header: battery, lock, suspend ──────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Rectangle {
                        visible: Sys.hasBattery
                        implicitWidth: 40; implicitHeight: 40; radius: 13
                        color: Theme.alpha(batTone, 0.16)
                        readonly property color batTone: Sys.lowBattery ? Theme.danger : Sys.charging ? Theme.charging : Theme.fg
                        Icon {
                            anchors.centerIn: parent
                            name: Sys.charging ? "battery_charging_full"
                                : "battery_" + Math.min(6, Math.floor(Sys.battery / 15)) + "_bar"
                            fill: 1; size: 22; rotation: 90
                            color: parent.batTone
                        }
                    }
                    ColumnLayout {
                        spacing: 0
                        Text {
                            text: Sys.hasBattery ? Sys.battery + "%" : "Quick settings"
                            color: Theme.fg
                            font { family: Theme.font; pixelSize: 18; weight: Font.Bold; features: { "tnum": 1 } }
                        }
                        Text {
                            visible: Sys.hasBattery
                            text: {
                                const t = Sys.minutesLeft > 0
                                    ? ` · ${Math.floor(Sys.minutesLeft / 60)}h ${String(Sys.minutesLeft % 60).padStart(2, "0")}m` : "";
                                if (Sys.charging) return "Charging" + (t ? t + " to full" : "");
                                if (Sys.onAc) return "Plugged in";
                                return "On battery" + (t ? t + " left" : "");
                            }
                            color: Theme.muted
                            font { family: Theme.font; pixelSize: 11; weight: Font.Medium }
                        }
                    }
                    Item { Layout.fillWidth: true }
                    RoundButton { icon: "tune"; onClicked: { Sys.panelOpen = false; Prefs.open = true; } }
                    RoundButton { icon: "lock"; onClicked: { Sys.panelOpen = false; Session.lock(); } }
                    RoundButton {
                        icon: "bedtime"
                        onClicked: { Sys.panelOpen = false; Quickshell.execDetached(["systemctl", "suspend"]); }
                    }
                }

                // ── Toggles ─────────────────────────────────────────────
                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    columnSpacing: 8
                    Tile {
                        icon: Sys.wifiEnabled ? "wifi" : "wifi_off"
                        title: "Wi-Fi"
                        subtitle: !Sys.wifiEnabled ? "Off" : Sys.ssid || "Not connected"
                        active: Sys.wifiEnabled
                        tint: Theme.accent("browsing")
                        onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                    }
                    Tile {
                        icon: Notifs.dnd ? "notifications_off" : "notifications"
                        title: "Silence"
                        subtitle: Notifs.dnd ? "On" : Notifs.holding ? "Holding" : "Off"
                        active: Notifs.dnd
                        tint: Theme.accent("email")
                        onClicked: Notifs.dnd = !Notifs.dnd
                    }
                    Tile {
                        icon: "coffee"
                        title: "Awake"
                        subtitle: Session.keepAwake ? "On" : Session.watching ? "Video" : "Off"
                        active: Session.keepAwake
                        semi: Session.watching
                        tint: Theme.accent("claude")
                        onClicked: Session.keepAwake = !Session.keepAwake
                    }
                }

                // ── Power profile ───────────────────────────────────────
                // Loaded only when the daemon is there, so nothing touches its D-Bus name otherwise.
                Loader {
                    Layout.fillWidth: true
                    active: Power.available
                    visible: active
                    sourceComponent: RowLayout {
                        spacing: 6
                        ProfileButton { profile: PowerProfile.PowerSaver; icon: "eco"; title: "Saver"; tint: Theme.charging }
                        ProfileButton { profile: PowerProfile.Balanced; icon: "balance"; title: "Balanced"; tint: acc.a1 }
                        ProfileButton {
                            visible: PowerProfiles.hasPerformanceProfile
                            profile: PowerProfile.Performance; icon: "speed"; title: "Performance"; tint: Theme.danger
                        }
                    }
                }

                // ── Sliders ─────────────────────────────────────────────
                Slider {
                    Layout.fillWidth: true
                    visible: Sys.hasAudio
                    value: Sys.volume
                    dimmed: Sys.muted
                    icon: Sys.muted || Sys.volume === 0 ? "volume_off" : Sys.volume < 0.5 ? "volume_down" : "volume_up"
                    c1: acc.a1; c2: acc.a2
                    onMoved: v => { if (Sys.muted) Sys.toggleMute(); Sys.setVolume(v); }
                    iconClickable: true
                    onIconClicked: Sys.toggleMute()
                }
                Slider {
                    Layout.fillWidth: true
                    visible: Sys.hasBrightness
                    value: Sys.brightness
                    icon: Sys.brightness < 0.5 ? "brightness_low" : "brightness_high"
                    c1: Theme.brightness; c2: Theme.brightness2
                    onMoved: v => Sys.setBrightness(v)
                }

                // ── Wi-Fi networks ──────────────────────────────────────
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: Sys.wifiEnabled && Sys.wifiDevice !== null
                    spacing: 2
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "NETWORKS"
                            color: Theme.muted
                            font { family: Theme.font; pixelSize: 10; weight: Font.Bold; letterSpacing: 1.2 }
                        }
                        Item { Layout.fillWidth: true }
                        SpinIcon {
                            name: "sync"
                            size: 14
                            color: Theme.muted
                            visible: qs.open
                            spinning: qs.open
                            period: 1600
                        }
                    }
                    Repeater {
                        id: netRep
                        model: {
                            if (!Sys.wifiDevice) return [];
                            const seen = {};
                            return Sys.wifiDevice.networks.values
                                .filter(n => n.name && !seen[n.name] && (seen[n.name] = true))
                                .sort((a, b) => (b.connected - a.connected) || (b.known - a.known)
                                                || (b.signalStrength - a.signalStrength))
                                .slice(0, 6);
                        }
                        delegate: NetworkRow { required property var modelData; network: modelData }
                    }
                    Text {
                        visible: netRep.count === 0
                        Layout.leftMargin: 4
                        text: Sys.wifiDevice ? "Looking for networks…" : "No Wi-Fi adapter"
                        color: Theme.muted
                        font { family: Theme.font; pixelSize: 11 }
                    }
                }

                // ── Now playing ─────────────────────────────────────────
                Rectangle {
                    Layout.fillWidth: true
                    visible: Media.active
                    implicitHeight: 64
                    radius: 14
                    color: Qt.rgba(1, 1, 1, 0.04)
                    border.width: 1
                    border.color: Theme.hairline
                    Rectangle {
                        id: artBox
                        x: 10; anchors.verticalCenter: parent.verticalCenter
                        width: 44; height: 44; radius: 10
                        color: Theme.alpha(acc.a1, 0.2)
                        clip: true
                        Image {
                            id: art
                            anchors.fill: parent
                            source: Media.art
                            fillMode: Image.PreserveAspectCrop
                            sourceSize: Qt.size(88, 88)
                            visible: status === Image.Ready
                        }
                        Icon { anchors.centerIn: parent; visible: !art.visible; name: "music_note"; fill: 1; size: 22; color: acc.a1 }
                    }
                    ColumnLayout {
                        anchors { left: artBox.right; leftMargin: 10; right: ctl.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                        spacing: 1
                        Text {
                            Layout.fillWidth: true; elide: Text.ElideRight
                            text: Media.title; color: Theme.fg
                            font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
                        }
                        Text {
                            Layout.fillWidth: true; elide: Text.ElideRight
                            text: Media.artist || Media.identity; color: Theme.muted
                            font { family: Theme.font; pixelSize: 11 }
                        }
                        Rectangle {
                            Layout.fillWidth: true; Layout.topMargin: 4
                            visible: Media.progress >= 0
                            implicitHeight: 3; radius: 1.5
                            color: Qt.rgba(1, 1, 1, 0.08)
                            Rectangle {
                                height: parent.height; radius: 1.5
                                width: parent.width * Math.max(0, Media.progress)
                                color: acc.a1
                            }
                        }
                    }
                    Row {
                        id: ctl
                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        RoundButton { icon: "skip_previous"; size: 30; onClicked: Media.previous() }
                        RoundButton { icon: Media.playing ? "pause" : "play_arrow"; size: 34; filled: true; tint: acc.a1; onClicked: Media.toggle() }
                        RoundButton { icon: "skip_next"; size: 30; onClicked: Media.next() }
                    }
                }
            }
        }
    }

    // ── Components ──────────────────────────────────────────────────
    component RoundButton: Rectangle {
        id: rb
        property string icon
        property int size: 34
        property bool filled: false
        property color tint: Theme.fg
        signal clicked()
        implicitWidth: size; implicitHeight: size; radius: size / 2
        color: filled ? Theme.alpha(tint, ma.containsMouse ? 0.32 : 0.22)
             : ma.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.04)
        scale: ma.pressed ? 0.9 : 1
        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutBack } }
        Icon { anchors.centerIn: parent; name: rb.icon; fill: 1; size: Math.round(rb.size * 0.52); color: rb.filled ? rb.tint : Theme.fg }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rb.clicked() }
    }

    component Tile: Rectangle {
        id: tile
        property string icon
        property string title
        property string subtitle
        property bool active: false
        property bool semi: false       // on automatically (e.g. kept awake by video)
        property color tint: Theme.accent("generic")
        signal clicked()
        Layout.fillWidth: true
        implicitHeight: 64
        radius: 16
        gradient: Gradient {
            GradientStop { position: 0; color: tile.active ? Theme.alpha(tile.tint, 0.30) : tile.semi ? Theme.alpha(tile.tint, 0.12) : Qt.rgba(1, 1, 1, ma2.containsMouse ? 0.08 : 0.04) }
            GradientStop { position: 1; color: tile.active ? Theme.alpha(tile.tint, 0.16) : tile.semi ? Theme.alpha(tile.tint, 0.05) : Qt.rgba(1, 1, 1, ma2.containsMouse ? 0.06 : 0.03) }
        }
        border.width: 1
        border.color: tile.active ? Theme.alpha(tile.tint, 0.55) : tile.semi ? Theme.alpha(tile.tint, 0.3) : Theme.hairline
        scale: ma2.pressed ? 0.95 : 1
        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutBack } }
        Column {
            anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
            spacing: 3
            Icon { name: tile.icon; fill: tile.active ? 1 : 0; size: 20; color: tile.active || tile.semi ? tile.tint : Theme.fg }
            Text {
                text: tile.title; color: Theme.fg
                font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
            }
            Text {
                width: tile.width - 24; elide: Text.ElideRight
                text: tile.subtitle; color: tile.active ? Theme.alpha(Theme.fg, 0.75) : Theme.muted
                font { family: Theme.font; pixelSize: 10; weight: Font.Medium }
            }
        }
        MouseArea { id: ma2; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tile.clicked() }
    }

    // One segment of the power profile row; lit when it's the current profile.
    component ProfileButton: Rectangle {
        id: pb
        property int profile
        property string icon
        property string title
        property color tint
        readonly property bool current: PowerProfiles.profile === profile
        Layout.fillWidth: true
        implicitHeight: 34
        radius: 17
        color: current ? Theme.alpha(tint, 0.24) : Qt.rgba(1, 1, 1, pma.containsMouse ? 0.08 : 0.04)
        border.width: 1
        border.color: current ? Theme.alpha(tint, 0.55) : Theme.hairline
        Row {
            anchors.centerIn: parent
            spacing: 5
            Icon { anchors.verticalCenter: parent.verticalCenter; name: pb.icon; fill: pb.current ? 1 : 0; size: 16; color: pb.current ? pb.tint : Theme.fg }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: pb.title; color: Theme.fg
                font { family: Theme.font; pixelSize: 11; weight: pb.current ? Font.DemiBold : Font.Medium }
            }
        }
        MouseArea { id: pma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: PowerProfiles.profile = pb.profile }
    }

    component NetworkRow: Rectangle {
        id: nr
        property var network
        readonly property bool secured: network.security !== WifiSecurityType.Open && network.security !== WifiSecurityType.Unknown
        readonly property bool asking: qs.askingFor === network.name
        Layout.fillWidth: true
        implicitHeight: asking ? 76 : 36
        radius: 10
        color: network.connected ? Theme.alpha(Theme.accent("browsing"), 0.12)
             : rowArea.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
        Behavior on implicitHeight { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        clip: true

        RowLayout {
            x: 10; width: parent.width - 20; height: 36
            spacing: 10
            Icon {
                name: nr.network.signalStrength > 0.75 ? "signal_wifi_4_bar"
                    : nr.network.signalStrength > 0.5 ? "network_wifi_3_bar"
                    : nr.network.signalStrength > 0.25 ? "network_wifi_2_bar" : "network_wifi_1_bar"
                fill: 1; size: 17
                color: nr.network.connected ? Theme.accent("browsing") : Theme.fg
            }
            Text {
                Layout.fillWidth: true; elide: Text.ElideRight
                text: nr.network.name
                color: Theme.fg
                font { family: Theme.font; pixelSize: 12; weight: nr.network.connected ? Font.DemiBold : Font.Normal }
            }
            Text {
                visible: nr.network.stateChanging || nr.network.connected
                text: nr.network.stateChanging ? "Connecting…" : "Connected"
                color: Theme.accent("browsing")
                font { family: Theme.font; pixelSize: 10; weight: Font.DemiBold }
            }
            Icon { visible: nr.secured && !nr.network.connected; name: "lock"; size: 13; color: Theme.muted }
        }
        MouseArea {
            id: rowArea
            width: parent.width; height: 36
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                const n = nr.network;
                if (n.connected) n.disconnect();
                else if (n.known || !nr.secured) n.connect();
                else { qs.askingFor = n.name; psk.text = ""; psk.forceActiveFocus(); }
            }
        }
        // Password for a new secured network.
        Rectangle {
            visible: nr.asking
            x: 10; y: 38; width: parent.width - 20; height: 30; radius: 15
            color: Qt.rgba(1, 1, 1, 0.06)
            border.width: 1
            border.color: psk.activeFocus ? Theme.alpha(Theme.accent("browsing"), 0.6) : Theme.hairline
            TextInput {
                id: psk
                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                verticalAlignment: TextInput.AlignVCenter
                echoMode: TextInput.Password
                color: Theme.fg
                font { family: Theme.font; pixelSize: 12 }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: psk.text === ""
                    text: "Password"
                    color: Theme.muted
                    font: psk.font
                }
                Keys.onReturnPressed: { nr.network.connectWithPsk(text); text = ""; qs.askingFor = ""; panel.forceActiveFocus(); }
                Keys.onEscapePressed: { text = ""; qs.askingFor = ""; panel.forceActiveFocus(); }
            }
        }
    }

    property string askingFor: ""
    onOpenChanged: { if (!open) askingFor = ""; else Power.check(); }
}
