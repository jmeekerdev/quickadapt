import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Layouts
import "../services"

// One notification. In popup mode it times out (paused while hovered).
Rectangle {
    id: card
    required property var notif
    property bool popup: false
    signal timedOut()

    readonly property bool critical: notif.urgency === NotificationUrgency.Critical
    readonly property var defaultAction: notif.actions.find(a => a.identifier === "default")

    implicitWidth: 380
    implicitHeight: content.implicitHeight + 20
    radius: 10
    color: Theme.surface
    border.width: 1
    border.color: critical ? Theme.accent("video") : Qt.rgba(1, 1, 1, 0.08)

    Timer {
        running: card.popup && !card.critical && !hover.hovered
        interval: card.notif.urgency === NotificationUrgency.Low ? 4000 : 7000
        onTriggered: card.timedOut()
    }
    HoverHandler { id: hover }
    TapHandler {
        onTapped: {
            if (card.defaultAction) card.defaultAction.invoke();
            else if (card.popup) card.timedOut();
        }
    }

    RowLayout {
        id: content
        anchors { fill: parent; margins: 10 }
        spacing: 10

        IconImage {
            Layout.alignment: Qt.AlignTop
            implicitSize: 36
            visible: source != ""
            source: card.notif.image !== "" ? card.notif.image
                  : card.notif.appIcon !== "" ? Quickshell.iconPath(card.notif.appIcon, true) : ""
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: card.notif.appName || "Notification"
                    color: Theme.muted
                    font { family: Theme.font; pixelSize: 11 }
                }
                Text {
                    text: Qt.formatTime(Notifs.timeOf(card.notif), "HH:mm")
                    color: Theme.muted
                    font { family: Theme.font; pixelSize: 11 }
                }
                Text {
                    text: "✕"
                    color: closeArea.containsMouse ? Theme.fg : Theme.muted
                    font.pixelSize: 12
                    MouseArea {
                        id: closeArea
                        anchors { fill: parent; margins: -4 }
                        hoverEnabled: true
                        onClicked: card.notif.dismiss()
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: card.notif.summary
                color: Theme.fg
                font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
            }
            Text {
                Layout.fillWidth: true
                visible: text !== ""
                wrapMode: Text.Wrap
                maximumLineCount: card.popup ? 4 : 8
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: card.notif.body
                color: Theme.fg
                opacity: 0.85
                font { family: Theme.font; pixelSize: 12 }
            }
            Flow {
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 6
                visible: actionRepeater.count > 0
                Repeater {
                    id: actionRepeater
                    model: card.notif.actions.filter(a => a.identifier !== "default")
                    delegate: Rectangle {
                        required property var modelData
                        implicitWidth: label.implicitWidth + 16
                        implicitHeight: 24
                        radius: 6
                        color: actArea.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06)
                        Text {
                            id: label
                            anchors.centerIn: parent
                            text: modelData.text
                            color: Theme.fg
                            font { family: Theme.font; pixelSize: 12 }
                        }
                        MouseArea {
                            id: actArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: modelData.invoke()
                        }
                    }
                }
            }
        }
    }
}
