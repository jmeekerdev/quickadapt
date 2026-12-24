import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import "../services"
import "../widgets"

// App tray icons (StatusNotifierItem) in a pill. Left click activates the app
// (or opens its menu if that's all it has), right click opens the menu,
// middle click is the app's secondary action and scrolling passes through.
// Passive items stay hidden; items asking for attention get a pulsing dot.
Rectangle {
    id: pill
    property var accent
    property var screen

    readonly property var items: SystemTray.items.values.filter(i => i.status !== Status.Passive)

    visible: items.length > 0
    implicitWidth: row.implicitWidth + 8
    implicitHeight: 28
    radius: 14
    color: Qt.rgba(1, 1, 1, 0.04)
    border.width: 1
    border.color: Tray.open && Tray.screen === screen ? Theme.alpha(accent.a1, 0.5) : Theme.hairline
    Behavior on implicitWidth { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 0

        Repeater {
            model: pill.items
            delegate: Item {
                id: cell
                required property var modelData
                readonly property var it: modelData
                readonly property bool active: Tray.item === it
                readonly property bool attention: it.status === Status.NeedsAttention

                width: 26; height: 26

                Rectangle {
                    anchors.centerIn: parent
                    width: 24; height: 24; radius: 12
                    color: cell.active ? Theme.alpha(pill.accent.a1, 0.22)
                        : area.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                    Behavior on color { ColorAnimation { duration: 120 } }
                }

                IconImage {
                    id: img
                    anchors.centerIn: parent
                    implicitSize: 16
                    source: cell.it.icon
                    asynchronous: true
                    scale: area.pressed ? 0.85 : area.containsMouse ? 1.1 : 1
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
                }
                // Fallback glyph when the app gives no usable icon.
                Icon {
                    anchors.centerIn: parent
                    visible: img.status === Image.Error || cell.it.icon === ""
                    name: "apps"; size: 16; color: Theme.muted
                }

                // Needs-attention dot.
                Rectangle {
                    id: dot
                    visible: cell.attention
                    anchors { right: parent.right; top: parent.top; margins: 2 }
                    width: 7; height: 7; radius: 3.5
                    color: pill.accent.a1
                    border.width: 1; border.color: Theme.glassHi
                    SequentialAnimation on opacity {
                        running: cell.attention && Motion.loops
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.3; duration: 700; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                        onRunningChanged: if (!running) dot.opacity = 1
                    }
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    function menu() {
                        if (!cell.it.hasMenu) return;
                        const p = cell.mapToItem(null, cell.width / 2, 0);
                        Tray.show(cell.it, p.x, pill.screen);
                    }
                    onClicked: m => {
                        if (m.button === Qt.MiddleButton) cell.it.secondaryActivate();
                        else if (m.button === Qt.RightButton || cell.it.onlyMenu) menu();
                        else { Tray.close(); cell.it.activate(); }
                    }
                    onWheel: w => {
                        const h = Math.abs(w.angleDelta.x) > Math.abs(w.angleDelta.y);
                        cell.it.scroll(h ? w.angleDelta.x : w.angleDelta.y, h);
                    }
                }
            }
        }
    }
}
