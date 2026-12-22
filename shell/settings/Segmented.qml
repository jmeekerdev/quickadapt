import QtQuick
import "../services"
import "../widgets"

// A row of mutually exclusive options. options: [{ value, label, icon? }]
Rectangle {
    id: seg
    property var options: []
    property var value
    property color tint: Theme.accent("generic")
    signal picked(var value)

    implicitHeight: 34
    implicitWidth: row.implicitWidth + 6
    radius: 11
    color: Qt.rgba(1, 1, 1, 0.05)
    border.width: 1
    border.color: Theme.hairline

    readonly property int index: options.findIndex(o => o.value === value)

    Row {
        id: row
        x: 3; y: 3
        height: parent.height - 6
        Repeater {
            id: rep
            model: seg.options
            Item {
                id: opt
                required property var modelData
                required property int index
                readonly property bool on: seg.index === index
                width: r.implicitWidth + 24
                height: row.height
                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    opacity: opt.on ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Theme.alpha(seg.tint, 0.9) }
                        GradientStop { position: 1; color: Theme.alpha(Qt.lighter(seg.tint, 1.25), 0.9) }
                    }
                }
                Row {
                    id: r
                    anchors.centerIn: parent
                    spacing: 6
                    Icon {
                        visible: !!opt.modelData.icon
                        anchors.verticalCenter: parent.verticalCenter
                        name: opt.modelData.icon || ""
                        size: 16
                        fill: opt.on ? 1 : 0
                        color: opt.on ? Theme.onAccent : a.containsMouse ? Theme.fg : Theme.muted
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: opt.modelData.label
                        color: opt.on ? Theme.onAccent : a.containsMouse ? Theme.fg : Theme.muted
                        font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
                    }
                }
                MouseArea {
                    id: a
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: seg.picked(opt.modelData.value)
                }
            }
        }
    }
}
