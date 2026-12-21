import QtQuick
import "../services"

// A thin bar that drains over `duration` ms (paused while `paused`), then emits expired().
Item {
    id: life
    property int duration: 7000
    property bool running: true
    property bool paused: false
    property color color: Theme.fg
    property real remaining: 1
    signal expired()

    implicitHeight: 2
    visible: running

    NumberAnimation on remaining {
        running: life.running
        paused: life.paused && running
        from: 1; to: 0
        duration: life.duration
        onFinished: life.expired()
    }
    Rectangle {
        width: parent.width * life.remaining
        height: parent.height
        radius: height / 2
        color: life.color
        opacity: life.paused ? 0.35 : 0.8
        Behavior on opacity { NumberAnimation { duration: 150 } }
    }
}
