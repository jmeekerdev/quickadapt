import QtQuick
import QtQuick.Layouts
import "../../../services"
import "../../../widgets"
import "../.."

// While coding: how hard the machine is working, and your Claude sessions.
ColumnLayout {
    id: root
    spacing: 12
    Component.onCompleted: SysMon.users++
    Component.onDestruction: SysMon.users--

    property real now: Date.now() / 1000
    Timer { interval: 1000; repeat: true; running: true; onTriggered: root.now = Date.now() / 1000 }

    function pct(v) { return Math.round(v * 100) + "%"; }

    PanelHeader {
        icon: "monitoring"
        title: "System"
        tint: Theme.accent("coding")
        subtitle: SysMon.load ? "load  " + SysMon.load : ""
    }

    Meter {
        label: "CPU"
        value: SysMon.cpu
        history: SysMon.cpuHistory
        tint: Theme.accent("coding")
        detail: SysMon.temp > 0 ? Math.round(SysMon.temp) + "°C" : ""
    }
    Meter {
        label: "Memory"
        value: SysMon.mem
        history: SysMon.memHistory
        tint: Theme.accent2("coding")
        detail: SysMon.memUsedGb.toFixed(1) + " / " + SysMon.memTotalGb.toFixed(0) + " GB"
                + (SysMon.swap > 0.01 ? "  ·  swap " + root.pct(SysMon.swap) : "")
    }

    Text {
        Layout.topMargin: 6
        visible: Activity.claude.length > 0
        text: "CLAUDE SESSIONS"
        color: Theme.muted
        font { family: Theme.font; pixelSize: 9; weight: Font.Black; letterSpacing: 1.4 }
    }
    ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 6
        model: Activity.claude
        delegate: SessionCard {
            required property var modelData
            session: modelData
            compact: true
            now: root.now
            width: ListView.view.width
        }
    }

    component Meter: Rectangle {
        id: m
        property string label
        property real value
        property var history: []
        property color tint
        property string detail
        Layout.fillWidth: true
        implicitHeight: 92
        radius: 12
        color: Qt.rgba(1, 1, 1, 0.035)
        border.width: 1
        border.color: Theme.hairline
        clip: true

        Sparkline {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
            height: parent.height * 0.62
            values: m.history
            capacity: SysMon.historyLen
            color: m.tint
        }
        Text {
            anchors { left: parent.left; top: parent.top; margins: 12 }
            text: m.label.toUpperCase()
            color: Theme.muted
            font { family: Theme.font; pixelSize: 9; weight: Font.Black; letterSpacing: 1.4 }
        }
        Text {
            anchors { left: parent.left; top: parent.top; leftMargin: 12; topMargin: 24 }
            text: root.pct(m.value)
            color: Theme.fg
            font { family: Theme.font; pixelSize: 22; weight: Font.Bold; features: { "tnum": 1 } }
        }
        Text {
            anchors { right: parent.right; top: parent.top; margins: 12 }
            text: m.detail
            color: Theme.muted
            font { family: Theme.font; pixelSize: 11; weight: Font.Medium; features: { "tnum": 1 } }
        }
    }
}
