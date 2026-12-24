import QtQuick

// Little bouncing bars while media plays; they settle flat when paused.
Row {
    id: eq
    property bool playing: false
    property color color: "white"
    spacing: 2
    height: 14

    Repeater {
        model: [ 520, 380, 610, 450 ]
        delegate: Rectangle {
            id: barItem
            required property int modelData
            required property int index
            anchors.bottom: parent.bottom
            width: 3
            height: 3
            radius: 1.5
            color: eq.color
            SequentialAnimation on height {
                running: eq.playing && Motion.loops
                loops: Animation.Infinite
                NumberAnimation { to: 14; duration: barItem.modelData; easing.type: Easing.InOutSine }
                NumberAnimation { to: 4 + barItem.index * 2; duration: barItem.modelData * 0.8; easing.type: Easing.InOutSine }
                NumberAnimation { to: 10; duration: barItem.modelData * 0.6; easing.type: Easing.InOutSine }
                NumberAnimation { to: 3; duration: barItem.modelData; easing.type: Easing.InOutSine }
                onRunningChanged: if (!running) barItem.height = 3
            }
        }
    }
}
