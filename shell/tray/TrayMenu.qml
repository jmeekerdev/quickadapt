import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

// A tray app's menu, drawn as shell surface instead of the toolkit's own
// popup: a blob that grows down out of the bar under its icon.
// Submenus open in place with a back row. Click outside or press Esc to close.
PanelWindow {
    id: win
    screen: Tray.screen ?? Activity.focusedScreen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickadapt-traymenu"
    WlrLayershell.keyboardFocus: Tray.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"
    visible: Tray.open || blob.visible

    AnimatedAccent { id: acc }

    // Submenu trail; the last entry is the menu on screen.
    property var stack: []
    // The item being drawn: kept through the fade-out after Tray.close(), so
    // the menu doesn't empty and collapse while it disappears.
    property var shownItem: null
    readonly property var current: stack.length ? stack[stack.length - 1] : (shownItem ? shownItem.menu : null)
    Connections {
        target: Tray
        function onItemChanged() { if (Tray.item) { win.shownItem = Tray.item; win.stack = []; } }
    }

    function label(t) {
        // DBusMenu mnemonics: "_File" → "File", "__" → "_".
        return (t || "").replace(/__/g, "\u0000").replace(/_/g, "").replace(/\u0000/g, "_");
    }

    QsMenuOpener { id: opener; menu: win.current }

    MouseArea { anchors.fill: parent; onClicked: Tray.close() }

    EdgeBlob {
        id: blob
        anchors.fill: parent
        edge: "top"
        line: Theme.barReserve
        length: panel.width
        // Under the icon, kept clear of the frame's corners.
        readonly property real room: Theme.frameThickness + 2 * Theme.frameRadius
        start: Math.max(room, Math.min(win.width - length - room, Tray.anchorX - length / 2))
        radius: 16
        depth: Tray.open ? panel.height : 0
        Behavior on depth { NumberAnimation { duration: Theme.spatialMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.spatial } }
        glow: Theme.alpha(acc.a1, 0.3)
    }

    Item {
        x: blob.start
        y: blob.line
        width: blob.length
        height: Math.max(0, blob.depth)
        clip: true

        Item {
            id: panel
            width: Math.max(220, Math.min(340, col.implicitWidth + 16))
            height: col.implicitHeight + 16
            y: parent.height - height
            opacity: Tray.open ? 1 : 0
            onOpacityChanged: if (opacity === 0 && !Tray.open) { win.shownItem = null; win.stack = []; }
            focus: Tray.open
            Keys.onEscapePressed: {
                if (win.stack.length) win.stack = win.stack.slice(0, -1);
                else Tray.close();
            }
            Behavior on opacity { NumberAnimation { duration: Theme.calmMs } }

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: col
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                spacing: 1

                // Header: the app's icon and name, or "back" inside a submenu.
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 30
                    implicitWidth: head.implicitWidth + 20
                    radius: 9
                    color: backArea.containsMouse && win.stack.length ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
                    RowLayout {
                        id: head
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        spacing: 8
                        Icon {
                            visible: win.stack.length > 0
                            name: "chevron_left"; size: 18; color: acc.a1
                        }
                        IconImage {
                            visible: win.stack.length === 0 && win.shownItem !== null
                            implicitSize: 16
                            source: win.shownItem ? win.shownItem.icon : ""
                        }
                        Text {
                            Layout.fillWidth: true
                            text: win.stack.length ? win.label(win.current.text)
                                : win.shownItem ? (win.shownItem.tooltipTitle || win.shownItem.title || win.shownItem.id) : ""
                            color: acc.a1
                            elide: Text.ElideRight
                            font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold; letterSpacing: 0.3 }
                        }
                    }
                    MouseArea {
                        id: backArea
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: win.stack.length > 0
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.stack = win.stack.slice(0, -1)
                    }
                }
                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.hairline; Layout.bottomMargin: 3 }

                Repeater {
                    model: opener.children
                    delegate: Loader {
                        id: ld
                        required property var modelData
                        Layout.fillWidth: true
                        sourceComponent: modelData.isSeparator ? sep : row
                        property var entry: modelData
                    }
                }
            }
        }
    }

    Component {
        id: sep
        Item {
            implicitHeight: 9
            Rectangle { anchors.centerIn: parent; width: parent.width - 16; height: 1; color: Theme.hairline }
        }
    }

    Component {
        id: row
        Rectangle {
            id: r
            readonly property var e: parent ? parent.entry : null
            readonly property bool check: e && e.buttonType !== QsMenuButtonType.None
            readonly property bool on: e && e.checkState === Qt.Checked
            implicitHeight: 30
            implicitWidth: rl.implicitWidth + 20
            radius: 9
            opacity: e && e.enabled ? 1 : 0.4
            color: ra.containsMouse && e.enabled ? Theme.alpha(acc.a1, 0.16) : "transparent"
            Behavior on color { ColorAnimation { duration: 90 } }

            RowLayout {
                id: rl
                anchors { fill: parent; leftMargin: 10; rightMargin: 8 }
                spacing: 9
                // Checkbox / radio state.
                Icon {
                    visible: r.check
                    name: !r.e ? "" : r.e.buttonType === QsMenuButtonType.RadioButton
                        ? (r.on ? "radio_button_checked" : "radio_button_unchecked")
                        : (r.on ? "check_box" : "check_box_outline_blank")
                    fill: r.on ? 1 : 0
                    size: 16
                    color: r.on ? acc.a1 : Theme.muted
                }
                IconImage {
                    visible: r.e && r.e.icon !== ""
                    implicitSize: 16
                    source: r.e ? r.e.icon : ""
                }
                Text {
                    Layout.fillWidth: true
                    text: r.e ? win.label(r.e.text) : ""
                    color: Theme.fg
                    elide: Text.ElideRight
                    font { family: Theme.font; pixelSize: 13 }
                }
                Icon {
                    visible: r.e && r.e.hasChildren
                    name: "chevron_right"; size: 16; color: Theme.muted
                }
            }
            MouseArea {
                id: ra
                anchors.fill: parent
                hoverEnabled: true
                enabled: r.e && r.e.enabled
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (r.e.hasChildren) { win.stack = win.stack.concat([r.e]); return; }
                    r.e.triggered();
                    Tray.close();
                }
            }
        }
    }
}
