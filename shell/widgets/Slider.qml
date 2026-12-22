import QtQuick
import "../services"

// A chunky rounded slider: gradient fill, the icon riding inside the fill.
// Click / drag / scroll to change. Emits moved(v) with v in 0..1.
Item {
    id: s
    property real value: 0
    property string icon
    property color c1: Theme.accent("generic")
    property color c2: Theme.accent2("generic")
    property bool dimmed: false
    signal moved(real v)
    signal iconClicked()
    property bool iconClickable: false   // the icon is a button (mute etc.)

    // While dragging, show the local value rather than waiting for the backend.
    property real dragValue: 0
    readonly property real shown: drag.pressed ? dragValue : value

    implicitHeight: 36
    implicitWidth: 200

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: Qt.rgba(1, 1, 1, 0.06)
        border.width: 1
        border.color: Theme.hairline
        clip: true

        Rectangle {
            id: fill
            height: parent.height
            radius: parent.radius
            width: Math.max(height, parent.width * Math.max(0, Math.min(1, s.shown)))
            opacity: s.dimmed ? 0.35 : 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: s.c1 }
                GradientStop { position: 1; color: s.c2 }
            }
            Behavior on width { enabled: !drag.pressed; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }
    }

    MouseArea {
        id: drag
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function set(mx) { s.dragValue = Math.max(0, Math.min(1, mx / width)); s.moved(s.dragValue); }
        onPressed: m => {
            if (s.iconClickable && m.x < 36) { m.accepted = false; return; }   // the icon is a button
            set(m.x);
        }
        onPositionChanged: m => set(m.x)
        onWheel: w => s.moved(Math.max(0, Math.min(1, s.value + (w.angleDelta.y > 0 ? 0.05 : -0.05))))
    }

    // The icon, a button (mute etc.), sitting at the start of the fill.
    Rectangle {
        x: 3; y: 3
        width: parent.height - 6; height: width; radius: width / 2
        color: iconArea.containsMouse ? Qt.rgba(0, 0, 0, 0.18) : "transparent"
        Icon {
            anchors.centerIn: parent
            name: s.icon
            fill: 1
            size: 18
            color: s.dimmed ? Theme.fg : Theme.onAccent
        }
        MouseArea {
            id: iconArea
            anchors.fill: parent
            enabled: s.iconClickable
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: s.iconClicked()
        }
    }

    // The value label, split where the fill edge crosses it: light over the
    // track, dark over the (light) fill, so every part of it stays readable.
    Text {
        id: pct
        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        text: Math.round(s.shown * 100) + "%"
        visible: false
        font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold; features: { "tnum": 1 } }
    }
    Item {
        x: fill.width; width: Math.max(0, parent.width - fill.width); height: parent.height
        clip: true
        Text { x: pct.x - parent.x; y: pct.y; text: pct.text; font: pct.font; color: Theme.fg; opacity: 0.85 }
    }
    Item {
        width: fill.width; height: parent.height
        clip: true
        Text { x: pct.x; y: pct.y; text: pct.text; font: pct.font; color: s.dimmed ? Theme.fg : Theme.onAccent; opacity: 0.85 }
    }
}
