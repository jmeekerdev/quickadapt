import QtQuick

// Entrance for popup cards: slide in from the right with a little overshoot.
Translate {
    id: t
    property Item target
    property bool active: true
    x: active ? 60 : 0
    Component.onCompleted: if (active) anim.start()
    property var _a: ParallelAnimation {
        id: anim
        NumberAnimation { target: t; property: "x"; from: 60; to: 0; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
        NumberAnimation { target: t.target; property: "opacity"; from: 0; to: 1; duration: 260 }
    }
}
