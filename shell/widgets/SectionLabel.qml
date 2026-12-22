import QtQuick
import "../services"

// The small spaced capitals that head a group in a dock panel ("RECENT").
Text {
    color: Theme.muted
    elide: Text.ElideRight
    font { family: Theme.font; pixelSize: 9; weight: Font.Black; letterSpacing: 1.4; capitalization: Font.AllUppercase }
}
