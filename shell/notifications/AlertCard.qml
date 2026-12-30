import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

// Internal shell alert (Claude Code needs you / is done). Click jumps to the window.
Glass {
    id: card
    required property var alert
    signal timedOut()

    readonly property color hue: alert.urgent ? Theme.danger : Theme.accent("claude")
    tint: hue
    glow: 0.45
    wash: 0.20
    border.color: Theme.alpha(hue, 0.55)
    implicitWidth: 380
    implicitHeight: row.implicitHeight + 24 + (life.visible ? 6 : 0)
    transform: SlideIn { target: card }

    // Urgent alerts breathe until handled.
    SequentialAnimation on glow {
        running: card.alert.urgent
        loops: Animation.Infinite
        NumberAnimation { to: 0.75; duration: 700; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0.30; duration: 700; easing.type: Easing.InOutSine }
    }

    HoverHandler { id: hover }
    TapHandler {
        onTapped: {
            if (card.alert.windowId !== null) Activity.focusWindow(card.alert.windowId);
            card.timedOut();
        }
    }

    RowLayout {
        id: row
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
        spacing: 12

        Rectangle {
            Layout.alignment: Qt.AlignTop
            implicitWidth: 40; implicitHeight: 40
            radius: 20
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: card.hue }
                GradientStop { position: 1; color: card.alert.urgent ? Theme.accent2("video") : Theme.accent2("claude") }
            }
            Icon {
                id: glyph
                anchors.centerIn: parent
                name: card.alert.urgent ? "front_hand" : "check"
                fill: 1
                size: 22
                weight: 700
                color: Theme.onAccent
                SequentialAnimation on rotation {
                    running: card.alert.urgent
                    loops: Animation.Infinite
                    NumberAnimation { to: -14; duration: 140 }
                    NumberAnimation { to: 14; duration: 180 }
                    NumberAnimation { to: 0; duration: 140 }
                    PauseAnimation { duration: 1200 }
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: card.alert.urgent ? "Claude needs you" : "Claude is done"
                    color: card.hue
                    font { family: Theme.font; pixelSize: 10; weight: Font.Bold; capitalization: Font.AllUppercase; letterSpacing: 0.8 }
                }
                IconButton { icon: "close"; size: 20; onClicked: card.timedOut() }
            }
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: card.alert.title
                color: Theme.fg
                font { family: Theme.font; pixelSize: 14; weight: Font.DemiBold }
            }
            Text {
                Layout.fillWidth: true
                visible: text !== ""
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: card.alert.body
                color: Theme.alpha(Theme.fg, 0.78)
                font { family: Theme.font; pixelSize: 12 }
            }
            Text {
                visible: card.alert.windowId !== null
                text: "Click to jump there →"
                color: Theme.muted
                font { family: Theme.font; pixelSize: 10; italic: true }
            }
        }
    }

    // "Needs you" stays until handled (or the session moves on); "done" drains away.
    Lifetime {
        id: life
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12; bottomMargin: 8 }
        running: !card.alert.urgent
        paused: hover.hovered
        duration: 7000
        color: card.hue
        onExpired: card.timedOut()
    }
}
