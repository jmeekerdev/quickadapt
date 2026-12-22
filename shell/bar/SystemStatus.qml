import QtQuick
import "../services"
import "../widgets"

// Wi-Fi, volume, brightness and battery in one pill. Each item shows its
// value when hovered; scrolling adjusts volume / brightness. Click opens quick
// settings; middle-click the speaker to mute. It adapts too: while watching
// video the volume stays expanded, and on battery the charge is always shown.
Rectangle {
    id: pill
    property var accent

    implicitWidth: row.implicitWidth + 8
    implicitHeight: 28
    radius: 14
    color: Qt.rgba(1, 1, 1, 0.04)
    border.width: 1
    border.color: Sys.panelOpen ? Theme.alpha(accent.a1, 0.5) : Theme.hairline

    function pct(v) { return Math.round(v * 100) + "%"; }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 0

        StatusItem {
            icon: !Sys.wifiEnabled ? "wifi_off"
                : Sys.wired ? "lan"
                : !Sys.wifiNetwork ? "signal_wifi_statusbar_not_connected"
                : !Sys.online ? "signal_wifi_bad"
                : Sys.signal > 0.75 ? "signal_wifi_4_bar"
                : Sys.signal > 0.5 ? "network_wifi_3_bar"
                : Sys.signal > 0.25 ? "network_wifi_2_bar" : "network_wifi_1_bar"
            iconColor: Sys.wifiNetwork || Sys.wired ? Theme.fg : Theme.muted
            label: Sys.wired ? "Wired" : Sys.ssid || (Sys.wifiEnabled ? "Offline" : "Wi-Fi off")
        }

        StatusItem {
            visible: Sys.hasAudio
            icon: Sys.muted || Sys.volume === 0 ? "volume_off"
                : Sys.volume < 0.34 ? "volume_mute"
                : Sys.volume < 0.67 ? "volume_down" : "volume_up"
            iconColor: Sys.muted ? Theme.muted : Theme.fg
            label: Sys.muted ? "Muted" : pill.pct(Sys.volume)
            pinned: Activity.kind === "video"
            labelColor: pinned ? pill.accent.a1 : Theme.fg
            onMiddleClicked: Sys.toggleMute()
            onScrolled: d => Sys.nudgeVolume(d * 0.05)
        }

        StatusItem {
            visible: Sys.hasBrightness
            icon: Sys.brightness < 0.34 ? "brightness_low"
                : Sys.brightness < 0.67 ? "brightness_medium" : "brightness_high"
            label: pill.pct(Sys.brightness)
            onScrolled: d => Sys.nudgeBrightness(d * 0.05)
        }

        StatusItem {
            id: bat
            visible: Sys.hasBattery
            readonly property color tone: Sys.lowBattery ? Theme.danger
                : Sys.charging ? Theme.charging : Theme.fg
            icon: Sys.charging ? "battery_charging_full"
                : Sys.onAc && Sys.battery >= 95 ? "battery_full"
                : "battery_" + Math.min(6, Math.floor(Sys.battery / 15)) + "_bar"
            fill: 1
            iconColor: tone
            labelColor: tone
            label: Sys.battery + "%"
            pinned: !Sys.onAc || Sys.charging
            hint: Sys.minutesLeft > 0
                ? `${Math.floor(Sys.minutesLeft / 60)}h ${String(Sys.minutesLeft % 60).padStart(2, "0")}m ${Sys.charging ? "to full" : "left"}`
                : Sys.batteryStatus === "Not charging" ? "plugged in" : ""

            // Critically low: breathe.
            SequentialAnimation on opacity {
                running: Sys.lowBattery && Sys.battery <= 8
                loops: Animation.Infinite
                NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                onRunningChanged: if (!running) bat.opacity = 1
            }
        }
    }

    component StatusItem: Item {
        id: item
        property string icon
        property real fill: 0
        property color iconColor: Theme.fg
        property string label
        property string hint
        property color labelColor: Theme.fg
        property bool pinned: false
        readonly property bool expanded: pinned || area.containsMouse
        signal middleClicked()
        signal scrolled(int delta)

        implicitHeight: 28
        implicitWidth: 28 + (expanded ? text.implicitWidth + 4 : 0)
        clip: true
        Behavior on implicitWidth { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            radius: height / 2
            color: area.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        Icon {
            id: glyph
            x: 5
            anchors.verticalCenter: parent.verticalCenter
            name: item.icon
            fill: item.fill
            size: 17
            color: item.iconColor
            Behavior on color { ColorAnimation { duration: 200 } }
        }
        Text {
            id: text
            anchors { left: glyph.right; leftMargin: 3; verticalCenter: parent.verticalCenter }
            text: area.containsMouse && item.hint ? `${item.label} · ${item.hint}` : item.label
            color: item.labelColor
            opacity: item.expanded ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
            font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold; features: { "tnum": 1 } }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            onClicked: m => m.button === Qt.MiddleButton ? item.middleClicked() : (Sys.panelOpen = !Sys.panelOpen)
            onWheel: w => item.scrolled(w.angleDelta.y > 0 ? 1 : w.angleDelta.y < 0 ? -1 : 0)
        }
    }
}
