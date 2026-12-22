import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

// "N held while you were in X" — click to open the notification center.
Glass {
    id: card
    property int count
    property string during
    property string apps: ""      // per-app breakdown, e.g. "Slack 4  ·  Mail 2"
    signal timedOut()

    tint: Theme.accent(Activity.kind)
    glow: 0.25
    wash: 0.12
    implicitWidth: 380
    implicitHeight: apps ? 66 : 52
    transform: SlideIn { target: card }

    HoverHandler { id: hover }
    TapHandler { onTapped: { card.timedOut(); Notifs.toggleCenter(); } }

    RowLayout {
        anchors { fill: parent; leftMargin: 14; rightMargin: 12; bottomMargin: 4 }
        spacing: 10
        Rectangle {
            implicitWidth: n.implicitWidth + 14; implicitHeight: 22
            radius: 11
            color: card.tint
            Text {
                id: n
                anchors.centerIn: parent
                text: "+" + card.count
                color: Theme.onAccent
                font { family: Theme.font; pixelSize: 11; weight: Font.Black }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: `held while you were in ${card.during}`
                color: Theme.fg
                font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
            }
            Text {
                Layout.fillWidth: true
                visible: card.apps !== ""
                elide: Text.ElideRight
                text: card.apps
                color: Theme.muted
                font { family: Theme.font; pixelSize: 11 }
            }
        }
        Icon { name: "arrow_forward"; size: 16; color: Theme.muted }
    }
    Lifetime {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12; bottomMargin: 6 }
        paused: hover.hovered
        duration: 7000
        color: card.tint
        onExpired: card.timedOut()
    }
}
