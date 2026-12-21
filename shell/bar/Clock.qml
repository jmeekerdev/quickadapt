import Quickshell
import QtQuick
import "../services"

Text {
    SystemClock { id: clock; precision: SystemClock.Minutes }
    text: Qt.formatDateTime(clock.date, "ddd d MMM  HH:mm")
    color: Theme.fg
    font { family: Theme.font; pixelSize: 13 }
}
