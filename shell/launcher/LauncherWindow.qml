import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import "../services"
import "../widgets"

// The launcher: a glass panel near the top of the screen. Activity-aware
// suggestions on top (jump to a waiting Claude session, terminal in this
// project, media controls), then apps ranked by how often you use them.
// Type to search; ↑/↓ or Tab to move, Enter to run, Esc to close.
PanelWindow {
    id: win
    screen: Activity.focusedScreen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickadapt-launcher"
    WlrLayershell.keyboardFocus: Launcher.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    visible: Launcher.open || panel.opacity > 0

    AnimatedAccent { id: acc }

    property var items: []
    property int current: 0
    property point mouseAt: Qt.point(-1, -1)
    function refresh() { items = Launcher.results(search.text); current = 0; }

    Connections {
        target: Launcher
        function onInitialQueryChanged() {
            if (!Launcher.open || Launcher.initialQuery === "") return;
            search.text = Launcher.initialQuery;
            Launcher.initialQuery = "";
        }
        function onOpenChanged() {
            if (!Launcher.open) return;
            search.text = Launcher.initialQuery;
            Launcher.initialQuery = "";
            win.refresh();
            search.forceActiveFocus();
        }
    }

    // Apps load asynchronously; refresh when they arrive.
    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() { if (Launcher.open) win.refresh(); }
    }
    // Switching to clipboard history starts a fresh search; keep the list
    // live while it's showing (removals, pins, new copies).
    Connections {
        target: Launcher
        function onModeChanged() { if (!Launcher.open) return; search.text = ""; win.refresh(); }
    }
    Connections {
        target: ClipHistory
        function onEntriesChanged() {
            if (!Launcher.open || Launcher.mode !== "clip") return;
            const c = win.current;
            win.refresh();
            win.current = Math.min(c, Math.max(0, win.items.length - 1));
        }
    }
    readonly property bool clipMode: Launcher.mode === "clip"
    readonly property var selected: items[current] || null

    // Dim the desktop a touch; click outside to close.
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, Launcher.open ? 0.25 : 0)
        Behavior on color { ColorAnimation { duration: 200 } }
        MouseArea { anchors.fill: parent; onClicked: Launcher.open = false }
    }

    Glass {
        id: panel
        width: 620
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.16 + (Launcher.open ? 0 : -12)
        height: content.implicitHeight + 20
        radius: 22
        tint: acc.a1
        glow: 0.38
        opacity: Launcher.open ? 1 : 0
        scale: Launcher.open ? 1 : 0.97
        Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent }   // keep clicks off the backdrop

        Column {
            id: content
            x: 10; y: 10
            width: parent.width - 20
            spacing: 6

            // ── Search field ─────────────────────────────────────────
            Item {
                width: parent.width
                height: 52
                Rectangle {
                    id: badge
                    x: 6; anchors.verticalCenter: parent.verticalCenter
                    width: 36; height: 36; radius: 12
                    gradient: Gradient {
                        GradientStop { position: 0; color: acc.a1 }
                        GradientStop { position: 1; color: acc.a2 }
                    }
                    Icon { anchors.centerIn: parent; name: win.clipMode ? "content_paste" : "search"; fill: 1; size: 20; weight: 600; color: Theme.onAccent }
                }
                TextInput {
                    id: search
                    anchors { left: badge.right; leftMargin: 14; right: hint.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    color: Theme.fg
                    selectionColor: Theme.alpha(acc.a1, 0.5)
                    font { family: Theme.font; pixelSize: 19; weight: Font.Medium }
                    onTextChanged: win.refresh()
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: search.text === ""
                        text: win.clipMode ? (ClipHistory.paused ? "Clipboard history · paused" : "Search clipboard history")
                            : Activity.kind === "idle" ? "Search apps and actions" : `Search · ${Activity.label}`
                        color: Theme.muted
                        font: search.font
                    }
                    Keys.onEscapePressed: Launcher.open = false
                    Keys.onReturnPressed: Launcher.run(win.items[win.current])
                    Keys.onEnterPressed: Launcher.run(win.items[win.current])
                    Keys.onDownPressed: win.current = Math.min(win.items.length - 1, win.current + 1)
                    Keys.onUpPressed: win.current = Math.max(0, win.current - 1)
                    Keys.onTabPressed: win.current = (win.current + 1) % Math.max(1, win.items.length)
                    Keys.onBacktabPressed: win.current = (win.current - 1 + win.items.length) % Math.max(1, win.items.length)
                    // Clipboard mode: Backspace on an empty search goes back to apps;
                    // Shift+Delete forgets the selected entry, Ctrl+P pins it.
                    Keys.onPressed: (ev) => {
                        if (!win.clipMode) return;
                        const e = win.selected && win.selected.entry;
                        if (ev.key === Qt.Key_Backspace && search.text === "") {
                            Launcher.mode = "apps"; ev.accepted = true;
                        } else if (e && ev.key === Qt.Key_Delete && (ev.modifiers & Qt.ShiftModifier)) {
                            ClipHistory.remove(e.id); ev.accepted = true;
                        } else if (e && ev.key === Qt.Key_P && (ev.modifiers & Qt.ControlModifier)) {
                            ClipHistory.togglePin(e.id); ev.accepted = true;
                        }
                    }
                }
                Text {
                    id: hint
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    text: win.clipMode ? "⇧del forget · ^p pin · esc" : "esc"
                    color: Theme.alpha(Theme.fg, 0.3)
                    font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold; letterSpacing: 1 }
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.hairline; visible: win.items.length > 0 }

            // ── Results ──────────────────────────────────────────────
            Column {
                width: parent.width
                spacing: 2
                Repeater {
                    model: win.items
                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool selected: index === win.current
                        readonly property bool isAction: modelData.kind === "action"
                        readonly property color tint: modelData.tint || acc.a1
                        // A section label above the first app when actions precede it.
                        readonly property bool firstApp: !isAction && index > 0 && win.items[index - 1].kind === "action"

                        width: parent.width
                        height: 52 + (firstApp ? 22 : 0)
                        color: "transparent"

                        Text {
                            visible: row.firstApp
                            x: 12; y: 6
                            text: "APPS"
                            color: Theme.muted
                            font { family: Theme.font; pixelSize: 10; weight: Font.Bold; letterSpacing: 1.2 }
                        }

                        Rectangle {
                            id: hl
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                            height: 52
                            radius: 14
                            color: row.selected ? Theme.alpha(row.tint, 0.16) : area.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent"
                            border.width: row.selected ? 1 : 0
                            border.color: Theme.alpha(row.tint, 0.35)
                            Behavior on color { ColorAnimation { duration: 90 } }

                            // Icon: app icon from the theme, or a glyph tile.
                            Item {
                                id: ico
                                x: 8; anchors.verticalCenter: parent.verticalCenter
                                width: row.modelData.image ? 60 : 36; height: 36
                                // Copied image: a cropped thumbnail.
                                Rectangle {
                                    id: thumb
                                    anchors.fill: parent
                                    visible: !!row.modelData.image && shot.status === Image.Ready
                                    radius: 8
                                    color: Theme.alpha(row.tint, 0.12)
                                    clip: true
                                    Image {
                                        id: shot
                                        anchors.fill: parent
                                        source: row.modelData.image || ""
                                        fillMode: Image.PreserveAspectCrop
                                        sourceSize: Qt.size(180, 108)
                                        asynchronous: true
                                    }
                                }
                                IconImage {
                                    id: appIcon
                                    anchors.fill: parent
                                    visible: !row.isAction && status === Image.Ready
                                    source: !row.isAction && row.modelData.icon ? Quickshell.iconPath(row.modelData.icon, true) : ""
                                    asynchronous: true
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    visible: !appIcon.visible && !thumb.visible
                                    radius: 11
                                    color: Theme.alpha(row.tint, row.isAction ? 0.20 : 0.12)
                                    Icon {
                                        anchors.centerIn: parent
                                        name: row.modelData.glyph || "apps"
                                        fill: 1; size: 19
                                        color: row.tint
                                    }
                                }
                            }
                            Column {
                                anchors { left: ico.right; leftMargin: 12; right: tag.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                spacing: 1
                                Text {
                                    width: parent.width; elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                    text: row.modelData.title
                                    color: Theme.fg
                                    font { family: Theme.font; pixelSize: 14; weight: row.selected ? Font.DemiBold : Font.Medium }
                                }
                                Text {
                                    width: parent.width; elide: Text.ElideRight
                                    visible: text !== ""
                                    textFormat: Text.PlainText
                                    text: row.modelData.subtitle || ""
                                    color: Theme.muted
                                    font { family: Theme.font; pixelSize: 11 }
                                }
                            }
                            Text {
                                id: tag
                                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                                text: row.selected ? "↵" : row.isAction ? "ACTION"
                                    : row.modelData.entry && row.modelData.entry.pinned ? "PINNED" : ""
                                color: row.selected ? Theme.fg : Theme.alpha(row.tint, 0.8)
                                font { family: Theme.font; pixelSize: row.selected ? 15 : 9; weight: Font.Bold; letterSpacing: row.selected ? 0 : 1 }
                            }
                            MouseArea {
                                id: area
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                // Only a real mouse move selects: rows sliding in under a
                                // resting cursor while you type must not steal the selection.
                                onPositionChanged: m => {
                                    const p = mapToItem(null, m.x, m.y);
                                    if (p.x === win.mouseAt.x && p.y === win.mouseAt.y) return;
                                    win.mouseAt = p;
                                    win.current = row.index;
                                }
                                onClicked: Launcher.run(row.modelData)
                            }
                        }
                    }
                }
            }

            Text {
                visible: win.items.length === 0 && (search.text !== "" || win.clipMode)
                width: parent.width
                height: 44
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: search.text !== "" ? `Nothing matches “${search.text}”`
                    : ClipHistory.paused ? "Clipboard history is paused" : "Nothing copied yet"
                color: Theme.muted
                font { family: Theme.font; pixelSize: 13 }
            }
        }
    }
}
