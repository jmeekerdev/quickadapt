import QtQuick
import QtQuick.Layouts
import "../../../services"
import "../../../widgets"
import "../../../notifications"
import "../.."

// While reading mail or chatting: the date, this month, and what came in.
ColumnLayout {
    id: root
    spacing: 14

    property date today: new Date()
    Timer { interval: 30000; repeat: true; running: true; onTriggered: root.today = new Date() }
    // Month shown in the calendar; arrows page through it.
    property int offset: 0
    readonly property date month: new Date(today.getFullYear(), today.getMonth() + offset, 1)

    PanelHeader {
        icon: "calendar_month"
        title: Qt.formatDate(root.today, "dddd")
        subtitle: Qt.formatDate(root.today, "MMMM d, yyyy") + "  ·  " + Qt.formatTime(root.today, "h:mm AP")
        tint: Theme.accent("email")
    }

    // ── Month ─────────────────────────────────────────────────────────
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: cal.implicitHeight + 20
        radius: 12
        color: Qt.rgba(1, 1, 1, 0.035)
        border.width: 1
        border.color: Theme.hairline

        ColumnLayout {
            id: cal
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                IconButton { icon: "chevron_left"; size: 24; onClicked: root.offset-- }
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: Qt.formatDate(root.month, "MMMM yyyy")
                    // Away from this month, it reads as a way back to today.
                    color: root.offset !== 0 && monthArea.containsMouse ? Theme.accent("email") : Theme.fg
                    font { family: Theme.font; pixelSize: 12; weight: Font.Bold }
                    MouseArea {
                        id: monthArea
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: root.offset !== 0
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.offset = 0
                    }
                }
                IconButton { icon: "chevron_right"; size: 24; onClicked: root.offset++ }
            }
            Grid {
                Layout.fillWidth: true
                columns: 7
                readonly property real cell: (cal.width) / 7
                Repeater {
                    model: ["S", "M", "T", "W", "T", "F", "S"]
                    Text {
                        required property string modelData
                        width: parent.cell; height: 20
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: modelData
                        color: Theme.muted
                        font { family: Theme.font; pixelSize: 9; weight: Font.Black }
                    }
                }
                Repeater {
                    // Six weeks starting on the Sunday on or before the 1st.
                    model: 42
                    Item {
                        id: day
                        required property int index
                        readonly property date d: new Date(root.month.getFullYear(), root.month.getMonth(),
                                                           1 - root.month.getDay() + index)
                        readonly property bool inMonth: d.getMonth() === root.month.getMonth()
                        readonly property bool isToday: d.toDateString() === root.today.toDateString()
                        width: parent.cell; height: 28
                        Rectangle {
                            anchors.centerIn: parent
                            width: 26; height: 26; radius: 13
                            visible: day.isToday
                            gradient: Gradient {
                                GradientStop { position: 0; color: Theme.accent("email") }
                                GradientStop { position: 1; color: Theme.accent2("email") }
                            }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: day.d.getDate()
                            color: day.isToday ? Theme.bg : day.inMonth ? Theme.fg : Theme.alpha(Theme.muted, 0.5)
                            font { family: Theme.font; pixelSize: 11; weight: day.isToday ? Font.Black : Font.Medium
                                   features: { "tnum": 1 } }
                        }
                    }
                }
            }
        }
    }

    // ── Recent notifications ─────────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: "RECENT"
            color: Theme.muted
            font { family: Theme.font; pixelSize: 9; weight: Font.Black; letterSpacing: 1.4 }
        }
        Text {
            visible: Notifs.count > 0
            text: "All " + Notifs.count + " ›"
            color: allArea.containsMouse ? Theme.fg : Theme.accent("email")
            font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
            MouseArea {
                id: allArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Notifs.toggleCenter()
            }
        }
    }
    ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 8
        model: Notifs.groups
        delegate: NotificationGroup {
            width: ListView.view.width
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 20
            visible: Notifs.count === 0
            text: "All caught up"
            color: Theme.muted
            font { family: Theme.font; pixelSize: 12 }
        }
    }
}
