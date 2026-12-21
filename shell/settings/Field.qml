import QtQuick
import QtQuick.Layouts
import "../services"

// A labelled setting row: title and hint on the left, the control on the right.
RowLayout {
    id: f
    property string title
    property string hint
    default property alias control: slot.data

    Layout.fillWidth: true
    spacing: 16

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        Text {
            text: f.title
            color: Theme.fg
            font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
        }
        Text {
            visible: f.hint !== ""
            Layout.fillWidth: true
            text: f.hint
            wrapMode: Text.WordWrap
            color: Theme.muted
            font { family: Theme.font; pixelSize: 11 }
        }
    }
    Item {
        id: slot
        implicitWidth: childrenRect.width
        implicitHeight: childrenRect.height
    }
}
