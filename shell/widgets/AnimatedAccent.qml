import QtQuick
import "../services"

// The current activity's two accent colours, eased when the activity changes.
QtObject {
    property string kind: Activity.kind
    property color a1: Activity.online ? Theme.accent(kind) : Theme.muted
    property color a2: Activity.online ? Theme.accent2(kind) : Theme.surfaceHi
    Behavior on a1 { ColorAnimation { duration: 450; easing.type: Easing.OutCubic } }
    Behavior on a2 { ColorAnimation { duration: 450; easing.type: Easing.OutCubic } }
}
