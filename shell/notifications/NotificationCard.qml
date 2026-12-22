import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

// One notification. As a popup it slides in and drains a lifetime bar
// (paused while hovered); in the history it sits still.
Glass {
    id: card
    required property var notif
    property bool popup: false
    property int more: 0          // earlier popups from the same app this one replaced
    signal timedOut()

    readonly property bool critical: notif.urgency === NotificationUrgency.Critical
    readonly property bool low: notif.urgency === NotificationUrgency.Low
    readonly property var defaultAction: notif.actions.find(a => a.identifier === "default")
    readonly property string iconSource: notif.image !== "" ? notif.image
                                       : notif.appIcon !== "" ? Quickshell.iconPath(notif.appIcon, true) : ""
    readonly property bool iconOk: iconSource !== "" && img.status === Image.Ready
    tint: critical ? Theme.danger : low ? Theme.muted : Theme.accent("coding")
    glow: popup ? (critical ? 0.45 : 0.25) : 0
    wash: critical ? 0.16 : 0.06
    border.color: critical ? Theme.alpha(Theme.danger, 0.6) : Theme.hairline

    implicitWidth: 380
    implicitHeight: content.implicitHeight + 24 + (life.visible ? 6 : 0)
    transform: SlideIn { target: card; active: card.popup }

    HoverHandler { id: hover }
    TapHandler {
        onTapped: {
            if (card.defaultAction) card.defaultAction.invoke();
            else if (card.popup) card.timedOut();
        }
    }

    RowLayout {
        id: content
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
        spacing: 12

        // App icon / image in a rounded tile, or a tinted glyph.
        Rectangle {
            Layout.alignment: Qt.AlignTop
            implicitWidth: 40; implicitHeight: 40
            radius: 11
            color: Theme.alpha(card.tint, 0.14)
            border.width: 1
            border.color: Theme.alpha(card.tint, 0.25)
            clip: true
            IconImage {
                id: img
                anchors { fill: parent; margins: card.notif.image !== "" ? 0 : 6 }
                visible: card.iconOk
                source: card.iconSource
            }
            Icon {
                anchors.centerIn: parent
                visible: !card.iconOk
                name: card.critical ? "priority_high" : "notifications"
                fill: 1
                size: 22
                color: card.tint
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: card.notif.appName || "Notification"
                    color: card.critical ? Theme.danger : Theme.muted
                    font { family: Theme.font; pixelSize: 10; weight: Font.Bold; capitalization: Font.AllUppercase; letterSpacing: 0.8 }
                }
                Rectangle {
                    visible: card.more > 0
                    implicitWidth: moreText.implicitWidth + 10; implicitHeight: 16
                    radius: 8
                    color: Theme.alpha(card.tint, 0.18)
                    Text {
                        id: moreText
                        anchors.centerIn: parent
                        text: "+" + card.more
                        color: card.tint
                        font { family: Theme.font; pixelSize: 9; weight: Font.Black }
                    }
                }
                Text {
                    text: Qt.formatTime(Notifs.timeOf(card.notif), Prefs.timeFormat)
                    color: Theme.muted
                    font { family: Theme.font; pixelSize: 10; features: { "tnum": 1 } }
                }
                IconButton { icon: "close"; size: 20; onClicked: card.notif.dismiss() }
            }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: card.notif.summary
                color: Theme.fg
                font { family: Theme.font; pixelSize: 14; weight: Font.DemiBold }
            }
            Text {
                Layout.fillWidth: true
                visible: text !== ""
                wrapMode: Text.Wrap
                maximumLineCount: card.popup ? 4 : 8
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: card.notif.body
                color: Theme.alpha(Theme.fg, 0.78)
                lineHeight: 1.1
                font { family: Theme.font; pixelSize: 12 }
            }
            Flow {
                Layout.fillWidth: true
                Layout.topMargin: 6
                spacing: 6
                visible: actionRepeater.count > 0
                Repeater {
                    id: actionRepeater
                    model: card.notif.actions.filter(a => a.identifier !== "default")
                    delegate: Rectangle {
                        required property var modelData
                        implicitWidth: label.implicitWidth + 22
                        implicitHeight: 26
                        radius: 13
                        color: actArea.containsMouse ? Theme.alpha(card.tint, 0.28) : Qt.rgba(1, 1, 1, 0.06)
                        border.width: 1
                        border.color: actArea.containsMouse ? Theme.alpha(card.tint, 0.6) : Theme.hairline
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Text {
                            id: label
                            anchors.centerIn: parent
                            text: modelData.text
                            color: Theme.fg
                            font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
                        }
                        MouseArea {
                            id: actArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: modelData.invoke()
                        }
                    }
                }
            }
        }
    }

    Lifetime {
        id: life
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12; bottomMargin: 8 }
        running: card.popup && !card.critical
        paused: hover.hovered
        duration: card.low ? 4000 : 7000
        color: card.tint
        onExpired: card.timedOut()
    }
}
