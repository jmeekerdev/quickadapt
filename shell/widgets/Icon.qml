import QtQuick
import "../services"

// A Material Symbols Rounded glyph, by ligature name ("play_arrow", "mail"...).
Text {
    property string name
    property real fill: 0
    property int size: 18
    property int weight: 500

    text: name
    color: Theme.fg
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    font.family: Theme.iconFont
    font.pixelSize: size
    font.variableAxes: ({ "FILL": fill, "wght": weight, "opsz": Math.max(20, Math.min(48, size)) })
}
