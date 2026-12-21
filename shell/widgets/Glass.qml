import QtQuick
import QtQuick.Effects
import "../services"

// The shell's surface material: dark glass with a top sheen, a hairline
// border and a soft glow in `tint` underneath.
Rectangle {
    id: g
    property color tint: Theme.accent("generic")
    property real glow: 0.22
    property real wash: 0.0      // strength of a tint wash from the left

    radius: 14
    gradient: Gradient {
        GradientStop { position: 0; color: Qt.rgba(0.12, 0.12, 0.17, 1) }
        GradientStop { position: 1; color: Qt.rgba(0.075, 0.075, 0.105, 1) }
    }
    border.width: 1
    border.color: Theme.hairline

    RectangularShadow {
        z: -1
        anchors.fill: parent
        radius: g.radius
        blur: 22
        spread: -3
        offset.y: 5
        color: Theme.alpha(g.tint, g.glow)
    }
    Rectangle {
        visible: g.wash > 0
        anchors.fill: parent
        radius: g.radius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.alpha(g.tint, g.wash) }
            GradientStop { position: 0.6; color: Theme.alpha(g.tint, 0) }
        }
    }
    Rectangle {
        x: g.radius; width: g.width - 2 * g.radius
        y: 1; height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.10) }
            GradientStop { position: 1; color: "transparent" }
        }
    }
}
