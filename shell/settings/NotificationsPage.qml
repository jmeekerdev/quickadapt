import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

// When notifications are held back, and the Do Not Disturb schedule.
ColumnLayout {
    id: page
    readonly property color tint: Theme.accent("email")
    spacing: 14

    SectionTitle { text: "Hold while you're busy" }
    Text {
        Layout.fillWidth: true
        text: "While one of these is in front, notifications go quietly to the list and pop up when you leave it. Calls always hold; urgent notifications always show."
        wrapMode: Text.WordWrap
        color: Theme.muted
        font { family: Theme.font; pixelSize: 12 }
    }
    Flow {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: Prefs.kinds.filter(k => k !== "meeting")
            Rectangle {
                id: chip
                required property string modelData
                readonly property bool on: Prefs.hold.indexOf(modelData) !== -1
                readonly property color c: Theme.accent(modelData)
                width: cr.implicitWidth + 24
                height: 34
                radius: 11
                color: on ? Theme.alpha(c, 0.85) : ca.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04)
                border.width: 1
                border.color: on ? "transparent" : Theme.hairline
                Behavior on color { ColorAnimation { duration: 140 } }
                Row {
                    id: cr
                    anchors.centerIn: parent
                    spacing: 7
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: chip.on ? "check" : Theme.icon(chip.modelData)
                        size: 16; fill: 1; weight: chip.on ? 700 : 500
                        color: chip.on ? Theme.onAccent : chip.c
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Prefs.kindLabel(chip.modelData)
                        color: chip.on ? Theme.onAccent : Theme.fg
                        font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
                    }
                }
                MouseArea {
                    id: ca
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Prefs.toggleHold(chip.modelData)
                }
            }
        }
    }
    Field {
        title: "Replay afterwards"
        hint: "Held notifications that pop up when holding ends; the rest are summed up in one card"
        Stepper {
            value: Prefs.replayMax
            from: 0; to: 8
            label: String(Prefs.replayMax)
            onStep: d => Prefs.set("replayMax", Math.max(0, Math.min(8, Prefs.replayMax + d)))
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.topMargin: 6; implicitHeight: 1; color: Theme.hairline }

    SectionTitle { text: "Do Not Disturb" }
    Field {
        title: "Do Not Disturb now"
        hint: Notifs.dnd && Notifs.inSchedule ? "On until " + Prefs.dndSchedule.to + " (scheduled)"
            : Notifs.dnd ? "On. Everything but urgent notifications waits in the list" : "Off"
        Toggle { tint: page.tint; checked: Notifs.dnd; onToggled: Notifs.dnd = !Notifs.dnd }
    }
    Field {
        title: "Every day"
        hint: "Turns on and off by itself; you can still switch it by hand in between"
        Toggle {
            tint: page.tint
            checked: Prefs.dndSchedule.enabled
            onToggled: Prefs.setSchedule({ enabled: !Prefs.dndSchedule.enabled })
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 12
        opacity: Prefs.dndSchedule.enabled ? 1 : 0.4
        enabled: Prefs.dndSchedule.enabled
        Behavior on opacity { NumberAnimation { duration: 150 } }
        Text { text: "From"; color: Theme.muted; font { family: Theme.font; pixelSize: 12 } }
        Stepper {
            label: Prefs.dndSchedule.from
            onStep: d => Prefs.setSchedule({ from: page.shift(Prefs.dndSchedule.from, d * 30) })
        }
        Text { text: "until"; color: Theme.muted; font { family: Theme.font; pixelSize: 12 } }
        Stepper {
            label: Prefs.dndSchedule.to
            onStep: d => Prefs.setSchedule({ to: page.shift(Prefs.dndSchedule.to, d * 30) })
        }
        Item { Layout.fillWidth: true }
    }
    Item { Layout.fillHeight: true }

    // "HH:MM" moved by n minutes, wrapping around midnight.
    function shift(s, n) {
        let m = Prefs.minutes(s);
        if (m < 0) m = 0;
        m = ((Math.round(m / 30) * 30 + n) % 1440 + 1440) % 1440;
        return String(Math.floor(m / 60)).padStart(2, "0") + ":" + String(m % 60).padStart(2, "0");
    }

    component SectionTitle: Text {
        color: Theme.fg
        font { family: Theme.font; pixelSize: 15; weight: Font.Bold }
    }

    // − value +, also stepped by the scroll wheel.
    component Stepper: Rectangle {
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
}
