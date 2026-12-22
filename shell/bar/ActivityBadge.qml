import QtQuick
import "../services"
import "../widgets"

// Gradient pill naming the current activity; its icon pops on every change.
// Click it to open the launcher.
Rectangle {
    id: badge
    property var accent

    implicitWidth: row.implicitWidth + 22
    implicitHeight: 26
    radius: height / 2
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: badge.accent.a1 }
        GradientStop { position: 1; color: badge.accent.a2 }
    }
    Behavior on implicitWidth { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

    // Inner sheen.
    Rectangle {
        anchors { fill: parent; margins: 1 }
        radius: height / 2
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.22) }
            GradientStop { position: 0.55; color: Qt.rgba(1, 1, 1, 0.0) }
        }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5
        Icon {
            id: icon
            anchors.verticalCenter: parent.verticalCenter
            name: Activity.online ? Theme.icon(Activity.kind) : "cloud_off"
            fill: 1
            size: 17
            color: Theme.onAccent
            onNameChanged: pop.restart()
            SequentialAnimation {
                id: pop
                NumberAnimation { target: icon; property: "scale"; to: 0.4; duration: 90 }
                NumberAnimation { target: icon; property: "scale"; to: 1; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 3 }
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Activity.online ? Activity.label : "offline"
            color: Theme.onAccent
            font { family: Theme.font; pixelSize: 12; weight: Font.Bold; letterSpacing: 0.2 }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Launcher.toggle()
    }
    scale: area.pressed ? 0.94 : area.containsMouse ? 1.04 : 1
    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
}
