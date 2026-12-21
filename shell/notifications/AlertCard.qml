import QtQuick
import QtQuick.Layouts
import "../services"

// Internal shell alert (e.g. Claude Code needs you). Click jumps to the window.
Rectangle {
    id: card
    required property var alert
    signal timedOut()

    implicitWidth: 380
    implicitHeight: col.implicitHeight + 20
    radius: 10
    color: Theme.surface
    border.width: 1
    border.color: alert.urgent ? "#f7768e" : Theme.accent("claude")

    // "Needs you" stays until handled (or the session moves on); "done" times out.
    Timer { running: !card.alert.urgent && !hover.hovered; interval: 7000; onTriggered: card.timedOut() }
    HoverHandler { id: hover }
    TapHandler {
        onTapped: {
            if (card.alert.windowId !== null) Activity.focusWindow(card.alert.windowId);
            card.timedOut();
        }
    }

    ColumnLayout {
        id: col
        anchors { fill: parent; margins: 10 }
        spacing: 3
        RowLayout {
            Layout.fillWidth: true
            Text { text: "✳"; color: Theme.accent("claude"); font.pixelSize: 13 }
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: card.alert.title
                color: Theme.fg
                font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
            }
            Text {
                text: "✕"
                color: Theme.muted
                font.pixelSize: 12
                MouseArea { anchors { fill: parent; margins: -4 } onClicked: card.timedOut() }
            }
        }
        Text {
            Layout.fillWidth: true
            visible: text !== ""
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            text: card.alert.body
            color: Theme.fg
            opacity: 0.85
            font { family: Theme.font; pixelSize: 12 }
        }
    }
}
