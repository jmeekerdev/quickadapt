import Quickshell
import QtQuick
import "../services"

// "Mon 21 Dec  14:32" (or "2:32 PM" on the 12-hour clock), the time set heavier than the date.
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
    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3
        Text {
            id: time
            text: Prefs.timeShort(clock.date)
            color: Theme.fg
            font { family: Theme.font; pixelSize: 14; weight: Font.Bold; features: { "tnum": 1 } }
        }
        // AM/PM, smaller, on the 12-hour clock.
        Text {
            visible: !Prefs.clock24
            anchors.baseline: time.baseline
            text: Qt.formatDateTime(clock.date, "AP")
            color: Theme.muted
            font { family: Theme.font; pixelSize: 10; weight: Font.DemiBold }
        }
    }
}
