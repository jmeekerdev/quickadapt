import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../widgets"

// Watching something: equalizer, title, site, and play/pause + mute through the extension.
Item {
    id: root
    property var accent
    readonly property bool fromBrowser: Activity.browser !== null
    readonly property bool playing: fromBrowser && Activity.browser.audible
    readonly property bool muted: fromBrowser && Activity.browser.muted
    readonly property string site: {
        if (!fromBrowser) return "";
        const m = (Activity.browser.url || "").match(/^https?:\/\/(?:www\.|m\.)?([^/]+)/);
        return m ? m[1].replace(/\.(com|tv|org)$/, "") : "";
    }

    RowLayout {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width)
        spacing: 8

        Equalizer {
            Layout.alignment: Qt.AlignVCenter
            playing: root.playing
            color: accent.a1
        }
        Text {
            Layout.fillWidth: true
            Layout.maximumWidth: 560
            elide: Text.ElideRight
            text: Activity.detail.replace(/ [-–—] YouTube$/, "")
            color: Theme.fg
            font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }

            // Playback position, when the browser exposes it over MPRIS.
            Rectangle {
                visible: Media.fromBrowser && Media.progress >= 0
                anchors { left: parent.left; right: parent.right; top: parent.bottom; topMargin: 3 }
                height: 2; radius: 1
                color: Qt.rgba(1, 1, 1, 0.08)
                Rectangle {
                    height: parent.height; radius: 1
                    width: parent.width * Math.max(0, Media.progress)
                    color: accent.a1
                    Behavior on width { NumberAnimation { duration: 900 } }
                }
            }
        }
        Text {
            visible: site !== ""
            text: site
            color: Theme.alpha(accent.a1, 0.9)
            font { family: Theme.font; pixelSize: 10; weight: Font.Bold; capitalization: Font.AllUppercase; letterSpacing: 1 }
        }
        Rectangle { visible: fromBrowser; width: 1; height: 16; color: Theme.hairline }
        BarButton {
            visible: fromBrowser
            icon: playing ? "pause" : "play_arrow"
            tint: accent.a1
            filled: true
            onClicked: Activity.browserCommand("toggle-media")
        }
        BarButton {
            visible: fromBrowser
            icon: muted ? "volume_off" : "volume_up"
            onClicked: Activity.browserCommand("toggle-mute")
        }
    }
}
