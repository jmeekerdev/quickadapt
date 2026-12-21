import Quickshell
import QtQuick
import "../services"

// "Mon 21 Dec  14:32", the time set heavier than the date.
Row {
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    spacing: 7
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 1
        text: Qt.formatDateTime(clock.date, "ddd d MMM")
        color: Theme.muted
        font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
    }
    Text {
        id: time
        anchors.verticalCenter: parent.verticalCenter
        text: Qt.formatDateTime(clock.date, "HH:mm")
        color: Theme.fg
        font { family: Theme.font; pixelSize: 14; weight: Font.Bold; features: { "tnum": 1 } }
    }
}
