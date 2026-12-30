import Quickshell
import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

// One Claude Code session: project, state, how long it's been in that state,
// and what it's asking for (or where it runs). Click to jump to its window.
Rectangle {
    id: card
    required property var session
    property real now: Date.now() / 1000
    property bool compact: false

    readonly property bool waiting: session.state === "waiting"
    readonly property bool working: session.state === "working"
    readonly property bool here: Activity.focused !== null && session.window_id === Activity.focused.id
    readonly property color tint: waiting ? Theme.danger : Theme.accent("claude")
    readonly property bool canJump: session.window_id !== null
    readonly property var prompts: session.prompts || []
    readonly property var tools: session.tools || []
    // Time blocked on you: finished waits plus the current one.
    readonly property real waitedTotal: (session.waited || 0) + (waiting ? now - session.since : 0)
    // The running turn, or the last one (it ended when the session went idle).
    readonly property real turnTime: session.turn_start ? (working || waiting ? now : session.since) - session.turn_start : 0

    function ago(t) { return dur(now - t); }
    function dur(s) {
        s = Math.max(0, Math.round(s));
        if (s < 60) return s + "s";
        if (s < 3600) return Math.floor(s / 60) + "m";
        return Math.floor(s / 3600) + "h " + Math.floor((s % 3600) / 60) + "m";
    }
    function toolIcon(t) {
        switch (t) {
        case "Bash": return "terminal";
        case "Read": return "description";
        case "Edit": case "Write": case "MultiEdit": case "NotebookEdit": return "edit_note";
        case "Grep": case "Glob": return "search";
        case "WebFetch": case "WebSearch": return "public";
        case "Agent": case "Task": return "smart_toy";
        case "Skill": return "bolt";
        case "TodoWrite": case "TaskCreate": case "TaskUpdate": return "checklist";
        default: return "build";
        }
    }
    function shortPath(p) {
        const home = Quickshell.env("HOME");
        return p && home && p.startsWith(home) ? "~" + p.slice(home.length) : (p || "");
    }

    implicitHeight: col.implicitHeight + (compact ? 16 : 22)
    radius: 12
    color: waiting ? Theme.alpha(Theme.danger, 0.13)
         : area.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(1, 1, 1, 0.035)
    border.width: 1
    border.color: waiting ? Theme.alpha(Theme.danger, 0.55) : here ? Theme.alpha(tint, 0.45) : Theme.hairline
    Behavior on color { ColorAnimation { duration: 160 } }

    // State bar on the leading edge.
    Rectangle {
        id: stateBar
        x: 0; y: 10
        width: 3; height: parent.height - 20
        radius: 1.5
        color: card.waiting || card.working ? card.tint : Theme.alpha(Theme.muted, 0.5)
        SequentialAnimation on opacity {
            running: card.working && Motion.loops
            loops: Animation.Infinite
            NumberAnimation { to: 0.3; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
            onRunningChanged: if (!running) stateBar.opacity = 1
        }
    }

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
                  leftMargin: 14; rightMargin: 12 }
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            spacing: 7
            SpinIcon {
                id: spark
                name: card.waiting ? "front_hand" : "asterisk"
                size: 16
                weight: 700
                fill: 1
                color: card.waiting || card.working ? card.tint : Theme.muted
                spinning: card.working
            }
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: card.session.project || "claude"
                color: Theme.fg
                font { family: Theme.font; pixelSize: 13; weight: Font.Bold }
            }
            Icon {
                visible: card.canJump && !card.here && area.containsMouse
                name: "arrow_outward"; size: 14; weight: 600
                color: card.tint
            }
            Text {
                visible: card.here
                text: "HERE"
                color: card.tint
                font { family: Theme.font; pixelSize: 8; weight: Font.Black; letterSpacing: 1.2 }
            }
            Text {
                text: (card.waiting ? "waiting " : card.working ? "" : "idle ") + card.ago(card.session.since)
                color: card.waiting ? Theme.danger : Theme.muted
                font { family: Theme.font; pixelSize: 10; weight: Font.DemiBold; features: { "tnum": 1 } }
            }
        }
        Text {
            Layout.fillWidth: true
            visible: !card.compact || card.waiting
            textFormat: Text.PlainText
            text: card.waiting && card.session.message ? card.session.message : card.shortPath(card.session.cwd)
            color: card.waiting ? Theme.fg : Theme.muted
            elide: card.waiting ? Text.ElideRight : Text.ElideMiddle   // middle elide only works unwrapped
            wrapMode: card.waiting ? Text.Wrap : Text.NoWrap
            maximumLineCount: 3
            font { family: Theme.font; pixelSize: 11; weight: card.waiting ? Font.Medium : Font.Normal }
        }

        // ── Detail (full panel only) ──
        // What you last asked for.
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4
            visible: !card.compact && card.prompts.length > 0
            spacing: 6
            Icon {
                Layout.alignment: Qt.AlignTop
                name: "format_quote"; size: 13; fill: 1
                color: Theme.alpha(card.tint, 0.8)
            }
            Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: card.prompts.length ? card.prompts[0].text : ""
                color: Theme.alpha(Theme.fg, 0.88)
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                font { family: Theme.font; pixelSize: 11; italic: true }
            }
        }

        // What it has done since, newest first.
        Column {
            Layout.fillWidth: true
            Layout.topMargin: 2
            visible: !card.compact && card.tools.length > 0
            spacing: 1
            Repeater {
                model: card.compact ? [] : card.tools.slice(0, 4)
                delegate: RowLayout {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool live: index === 0 && card.working
                    width: parent.width
                    spacing: 6
                    opacity: 1 - index * 0.17
                    Icon {
                        name: card.toolIcon(row.modelData.tool)
                        size: 12
                        color: row.live ? card.tint : Theme.muted
                    }
                    Text {
                        textFormat: Text.PlainText
                        text: row.modelData.tool
                        color: row.live ? Theme.fg : Theme.muted
                        font { family: Theme.font; pixelSize: 10; weight: Font.Bold }
                    }
                    Text {
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                        text: row.modelData.target || ""
                        color: Theme.muted
                        elide: Text.ElideRight
                        font { family: Theme.monoFont; pixelSize: 10 }
                    }
                    Text {
                        text: card.ago(row.modelData.at)
                        color: Theme.alpha(Theme.muted, 0.8)
                        font { family: Theme.font; pixelSize: 9; features: { "tnum": 1 } }
                    }
                }
            }
        }

        // Turn length, tool count, and how long it has sat waiting on you.
        Row {
            Layout.topMargin: 3
            visible: !card.compact && (card.turnTime > 0 || card.waitedTotal >= 1)
            spacing: 6
            Stat {
                visible: card.turnTime > 0
                icon: "timer"
                label: (card.working || card.waiting ? "turn " : "last turn ") + card.dur(card.turnTime)
                       + (card.session.turn_tools ? "  ·  " + card.session.turn_tools + " tool"
                          + (card.session.turn_tools === 1 ? "" : "s") : "")
            }
            Stat {
                visible: card.waitedTotal >= 1
                icon: "hourglass_top"
                label: "waited on you " + card.dur(card.waitedTotal)
                hot: card.waiting
            }
        }
    }

    component Stat: Rectangle {
        id: st
        property string icon
        property string label
        property bool hot: false
        implicitWidth: statRow.implicitWidth + 12
        implicitHeight: 18
        radius: 9
        color: hot ? Theme.alpha(Theme.danger, 0.18) : Qt.rgba(1, 1, 1, 0.05)
        Row {
            id: statRow
            anchors.centerIn: parent
            spacing: 4
            Icon { name: st.icon; size: 11; color: st.hot ? Theme.danger : Theme.muted; anchors.verticalCenter: parent.verticalCenter }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: st.label
                color: st.hot ? Theme.danger : Theme.muted
                font { family: Theme.font; pixelSize: 9; weight: Font.DemiBold; features: { "tnum": 1 } }
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        enabled: card.session.window_id !== null
        cursorShape: Qt.PointingHandCursor
        onClicked: Activity.focusWindow(card.session.window_id)
    }
}
