import QtQuick
import "../../services"

// Fallback: just the focused window's title.
Item {
    Text {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width)
        elide: Text.ElideRight
        text: Activity.detail
        color: Theme.muted
        font { family: Theme.font; pixelSize: 13 }
    }
}
