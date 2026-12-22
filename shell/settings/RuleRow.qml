import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

// One activity rule: what it matches (app / site / title, click to cycle),
// the pattern, the activity it means (click to pick), an optional bar label,
// and move / delete. Text is saved when you press Enter or leave the field.
Rectangle {
    id: row
    property var rule
    property int idx
    property int count
    property bool matching
    property bool picking
    property color tint
    signal pick()
    signal picked(string kind)

    readonly property color kc: Theme.accent(rule.kind)
    readonly property var types: Rules.matchTypes
    readonly property int typeIdx: Math.max(0, types.findIndex(t => t.value === rule.match))

    implicitHeight: col.implicitHeight + 16
    radius: 13
    color: matching ? Theme.alpha(tint, 0.08) : Qt.rgba(1, 1, 1, 0.035)
    border.width: 1
    border.color: matching ? Theme.alpha(tint, 0.5) : Theme.hairline
    Behavior on color { ColorAnimation { duration: 160 } }

    Column {
        id: col
        x: 8; y: 8
        width: parent.width - 16
        spacing: 8

        RowLayout {
            width: parent.width
            spacing: 6

            // Number, or a check when it's the rule in effect now.
            Item {
                implicitWidth: 20; implicitHeight: 30
                Icon {
                    anchors.centerIn: parent
                    visible: row.matching
                    name: "check_circle"; size: 17; fill: 1
                    color: row.tint
                }
                Text {
                    anchors.centerIn: parent
                    visible: !row.matching
                    text: row.idx + 1
                    color: Theme.muted
                    font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
                }
            }

            // Match type: click to cycle App → Site → Title.
            Chip {
                implicitWidth: 80
                icon: row.types[row.typeIdx].icon
                label: row.types[row.typeIdx].label
                c: Theme.fg
                onClicked: Rules.update(row.idx, { match: row.types[(row.typeIdx + 1) % row.types.length].value })
            }

            Box {
                Layout.fillWidth: true
                input: pattern
                TextInput {
                    id: pattern
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    text: row.rule.pattern || ""
                    color: Theme.fg
                    selectionColor: Theme.alpha(row.tint, 0.5)
                    font { family: Theme.monoFont; pixelSize: 12 }
                    onEditingFinished: if (text !== (row.rule.pattern || "")) Rules.update(row.idx, { pattern: text.trim() })
                    Text {
                        visible: !pattern.text && !pattern.activeFocus
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.rule.match === "site" ? "example.com or example.com/path"
                            : row.rule.match === "title" ? "text in the window title"
                            : "app id, e.g. obsidian or jetbrains-*"
                        color: Theme.muted
                        font { family: Theme.font; pixelSize: 12 }
                    }
                }
            }

            Icon { name: "arrow_forward"; size: 15; color: Theme.muted }

            // Activity: click to open the picker below.
            Chip {
                implicitWidth: 124
                icon: Theme.icon(row.rule.kind)
                label: Prefs.kindLabel(row.rule.kind)
                c: row.kc
                on: row.picking
                trailing: row.picking ? "expand_less" : "expand_more"
                onClicked: row.pick()
            }

            Box {
                implicitWidth: 104
                input: label
                TextInput {
                    id: label
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    text: row.rule.label || ""
                    color: Theme.fg
                    selectionColor: Theme.alpha(row.tint, 0.5)
                    font { family: Theme.font; pixelSize: 12 }
                    onEditingFinished: if (text !== (row.rule.label || "")) Rules.update(row.idx, { label: text.trim() })
                    Text {
                        visible: !label.text && !label.activeFocus
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Bar label"
                        color: Theme.muted
                        font { family: Theme.font; pixelSize: 12 }
                    }
                }
            }

            IconButton { icon: "arrow_upward"; size: 26; enabled: row.idx > 0; onClicked: Rules.move(row.idx, -1) }
            IconButton { icon: "arrow_downward"; size: 26; enabled: row.idx < row.count - 1; onClicked: Rules.move(row.idx, 1) }
            IconButton { icon: "delete"; size: 26; tint: Theme.danger; onClicked: Rules.remove(row.idx) }
        }

        // Activity picker.
        Flow {
            visible: row.picking
            width: parent.width
            leftPadding: 26
            spacing: 6
            Repeater {
                model: row.picking ? Rules.kinds : []
                Chip {
                    required property string modelData
                    icon: Theme.icon(modelData)
                    label: Prefs.kindLabel(modelData)
                    c: Theme.accent(modelData)
                    on: modelData === row.rule.kind
                    onClicked: row.picked(modelData)
                }
            }
        }
    }

    // A text box frame that lights up while its input has focus.
    component Box: Rectangle {
        property Item input
        implicitHeight: 30
        radius: 9
        color: Qt.rgba(1, 1, 1, 0.05)
        border.width: 1
        border.color: input && input.activeFocus ? Theme.alpha(row.tint, 0.6) : Theme.hairline
    }

    // A small clickable pill: icon, label, optional trailing icon. `on` fills it.
    component Chip: Rectangle {
        id: chip
        property string icon
        property string label
        property string trailing
        property color c
        property bool on: false
        signal clicked()
        implicitWidth: cr.implicitWidth + 18
        implicitHeight: 30
        radius: 9
        color: on ? Theme.alpha(c, 0.85) : ca.containsMouse ? Theme.alpha(c, 0.14) : Qt.rgba(1, 1, 1, 0.05)
        border.width: 1
        border.color: on ? "transparent" : ca.containsMouse ? Theme.alpha(c, 0.4) : Theme.hairline
        Behavior on color { ColorAnimation { duration: 120 } }
        Row {
            id: cr
            anchors.centerIn: parent
            spacing: 5
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: chip.icon; size: 15; fill: 1
                color: chip.on ? Theme.onAccent : chip.c
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: chip.label
                color: chip.on ? Theme.onAccent : Theme.fg
                font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
            }
            Icon {
                visible: chip.trailing !== ""
                anchors.verticalCenter: parent.verticalCenter
                name: chip.trailing; size: 15
                color: chip.on ? Theme.onAccent : Theme.muted
            }
        }
        MouseArea {
            id: ca
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }
}
