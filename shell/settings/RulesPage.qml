import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

// Activity rules: which apps, sites or window titles count as which activity.
// Yours are checked top to bottom before the built-in list; the one matching
// what's in front right now is highlighted.
ColumnLayout {
    id: page
    readonly property color tint: Theme.accent("coding")
    spacing: 12

    // Row whose activity picker is open (-1: none).
    property int picking: -1
    onVisibleChanged: picking = -1

    // ── What's in front ─────────────────────────────────────────
    SectionTitle { text: "In front now" }
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 58
        radius: 14
        color: Qt.rgba(1, 1, 1, 0.04)
        border.width: 1
        border.color: Theme.hairline

        RowLayout {
            anchors { fill: parent; leftMargin: 14; rightMargin: 10 }
            spacing: 12
            Rectangle {
                implicitWidth: 34; implicitHeight: 34; radius: 11
                color: Theme.alpha(Theme.accent(Activity.kind), 0.18)
                Icon {
                    anchors.centerIn: parent
                    name: Theme.icon(Activity.kind)
                    size: 19; fill: 1
                    color: Theme.accent(Activity.kind)
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: Rules.currentSite || Rules.currentApp || "Nothing focused"
                    color: Theme.fg
                    font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
                }
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: `${Prefs.kindLabel(Activity.kind)}, ` +
                          (Activity.rule >= 0 ? `by your rule ${Activity.rule + 1}`
                           : Activity.focusedClaude ? "because a Claude Code session runs here" : "by the built-in list")
                    color: Activity.rule >= 0 ? page.tint : Theme.muted
                    font { family: Theme.font; pixelSize: 11 }
                }
            }
            TextButton {
                visible: Rules.currentApp !== ""
                icon: "apps"
                text: "Rule for this app"
                tint: page.tint
                onClicked: page.added(Rules.add({ match: "app", pattern: Rules.currentApp.toLowerCase(),
                                                  kind: Rules.kinds.indexOf(Activity.kind) !== -1 ? Activity.kind : "coding" }))
            }
            TextButton {
                visible: Rules.currentSite !== ""
                icon: "language"
                text: "Rule for this site"
                tint: page.tint
                onClicked: page.added(Rules.add({ match: "site", pattern: Rules.currentSite,
                                                  kind: Rules.kinds.indexOf(Activity.kind) !== -1 ? Activity.kind : "browsing" }))
            }
        }
    }

    // A new rule opens its activity picker, since that's what you came to set.
    function added(i) { picking = i; list.positionViewAtEnd(); }

    // ── Rules ───────────────────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        SectionTitle { text: "Your rules"; Layout.fillWidth: true }
        TextButton { icon: "add"; text: "Add rule"; tint: page.tint; onClicked: page.added(Rules.add()) }
    }
    Text {
        Layout.fillWidth: true
        text: "Checked top to bottom before the built-in list; the first match wins. A Claude Code session always counts as Claude in its own window."
        wrapMode: Text.WordWrap
        color: Theme.muted
        font { family: Theme.font; pixelSize: 12 }
    }

    ListView {
        id: list
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 8
        boundsBehavior: Flickable.StopAtBounds
        model: Rules.list

        Text {
            visible: Rules.list.length === 0
            anchors.centerIn: parent
            width: parent.width - 40
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: "No rules yet. Use “Rule for this app” above while the window you want is in front, or Add rule."
            color: Theme.muted
            font { family: Theme.font; pixelSize: 12 }
        }

        delegate: RuleRow {
            required property var modelData
            required property int index
            width: ListView.view.width
            rule: modelData
            idx: index
            count: Rules.list.length
            matching: Activity.rule === index
            picking: page.picking === index
            tint: page.tint
            onPick: page.picking = page.picking === index ? -1 : index
            onPicked: k => { Rules.update(index, { kind: k }); page.picking = -1; }
        }
    }
}
