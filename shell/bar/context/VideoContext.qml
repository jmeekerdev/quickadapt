import QtQuick
import QtQuick.Layouts
import "../../services"

// Watching something: title + play/pause and mute, driven through the extension.
Item {
    readonly property bool fromBrowser: Activity.browser !== null
    readonly property bool playing: fromBrowser && Activity.browser.audible
    readonly property bool muted: fromBrowser && Activity.browser.muted

    RowLayout {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width)
        spacing: 10

        BarButton {
            visible: fromBrowser
            glyph: playing ? "⏸" : "▶"
            onClicked: Activity.browserCommand("toggle-media")
        }
        BarButton {
            visible: fromBrowser
            glyph: muted ? "🔇" : "🔊"
            onClicked: Activity.browserCommand("toggle-mute")
        }
        Text {
            Layout.fillWidth: true
            Layout.maximumWidth: 600
            elide: Text.ElideRight
            text: Activity.detail.replace(/ - YouTube$/, "")
            color: Theme.fg
            font { family: Theme.font; pixelSize: 13 }
        }
    }
}
