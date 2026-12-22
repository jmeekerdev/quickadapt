import QtQuick
import "../services"
import "../widgets"

// − value +, also stepped by the scroll wheel.
Rectangle {
    id: st
    property string label
    property real value
    property real from: -Infinity
    property real to: Infinity
    signal step(int d)
    implicitWidth: 120
    implicitHeight: 34
    radius: 11
    color: Qt.rgba(1, 1, 1, 0.05)
    border.width: 1
    border.color: Theme.hairline
    MouseArea {
        anchors.fill: parent
        onWheel: w => st.step(w.angleDelta.y > 0 ? 1 : -1)
    }
    IconButton { x: 4; anchors.verticalCenter: parent.verticalCenter; size: 26; icon: "remove"; onClicked: st.step(-1) }
    Text {
        anchors.centerIn: parent
        text: st.label
        color: Theme.fg
        font { family: Theme.font; pixelSize: 14; weight: Font.DemiBold; features: { "tnum": 1 } }
    }
    IconButton {
        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
        size: 26; icon: "add"
        onClicked: st.step(1)
    }
}
