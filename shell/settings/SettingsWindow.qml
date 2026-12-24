import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

// Settings: per-activity layouts, activity rules, notification holding and Do
// Not Disturb, colours and wallpaper. Everything applies as you change it and
// is saved to ~/.config/quickadapt/{layouts,rules,settings}.json. Esc or click
// outside closes.
PanelWindow {
    id: win
    screen: Activity.focusedScreen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickadapt-settings"
    WlrLayershell.keyboardFocus: Prefs.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    visible: Prefs.open || card.opacity > 0

    readonly property var pages: [
        { key: "layouts", label: "Layouts", icon: "dashboard", hint: "Bar and dock per activity" },
        { key: "rules", label: "Activity rules", icon: "rule", hint: "What counts as which activity" },
        { key: "notifications", label: "Notifications", icon: "notifications", hint: "Holding and Do Not Disturb" },
        { key: "appearance", label: "Appearance", icon: "palette", hint: "Colours and wallpaper" }
    ]
    property color tint: Prefs.page === "layouts" ? layouts.tint
                                : Prefs.page === "rules" ? rules.tint
                                : Prefs.page === "notifications" ? notifications.tint : appearance.tint
    Behavior on tint { ColorAnimation { duration: 300 } }

    // The layouts page shows the activity being edited on screen. Start on
    // whatever you were doing when the window opened.
    Connections {
        target: Prefs
        function onOpenChanged() {
            if (!Prefs.open) return;
            const k = Activity.kind;
            if (Prefs.kinds.indexOf(k) !== -1) { layouts.kind = k; appearance.kind = k; }
            card.forceActiveFocus();
        }
    }
    Binding {
        target: ShellLayout
        property: "previewKind"
        value: layouts.kind
        when: Prefs.open && Prefs.page === "layouts"
        restoreMode: Binding.RestoreValue
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, Prefs.open ? 0.3 : 0)
        Behavior on color { ColorAnimation { duration: 200 } }
        MouseArea { anchors.fill: parent; onClicked: Prefs.open = false }
    }

    Glass {
        id: card
        width: 940
        height: 600
        anchors.centerIn: parent
        anchors.verticalCenterOffset: Prefs.open ? 0 : 14
        radius: 24
        tint: win.tint
        glow: 0.35
        opacity: Prefs.open ? 1 : 0
        scale: Prefs.open ? 1 : 0.97
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent }   // keep clicks off the backdrop

        focus: true
        Keys.onEscapePressed: Prefs.open = false
        Keys.onPressed: e => {
            if (e.modifiers & Qt.ControlModifier && e.key >= Qt.Key_1 && e.key < Qt.Key_1 + win.pages.length) {
                Prefs.page = win.pages[e.key - Qt.Key_1].key;
                e.accepted = true;
            }
        }

        RowLayout {
            anchors { fill: parent; margins: 14 }
            spacing: 0

            // ── Sidebar ─────────────────────────────────────────────
            ColumnLayout {
                Layout.preferredWidth: 200
                Layout.fillWidth: false
                Layout.fillHeight: true
                spacing: 4
                RowLayout {
                    Layout.margins: 8
                    Layout.bottomMargin: 14
                    spacing: 10
                    Rectangle {
                        implicitWidth: 34; implicitHeight: 34; radius: 11
                        gradient: Gradient {
                            GradientStop { position: 0; color: win.tint }
                            GradientStop { position: 1; color: Qt.lighter(win.tint, 1.3) }
                        }
                        Icon { anchors.centerIn: parent; name: "tune"; size: 19; fill: 1; weight: 600; color: Theme.onAccent }
                    }
                    Text {
                        text: "Settings"
                        color: Theme.fg
                        font { family: Theme.font; pixelSize: 18; weight: Font.Bold }
                    }
                }
                Repeater {
                    model: win.pages
                    Rectangle {
                        id: nav
                        required property var modelData
                        required property int index
                        readonly property bool on: Prefs.page === modelData.key
                        Layout.fillWidth: true
                        implicitHeight: 50
                        radius: 13
                        color: on ? Theme.alpha(win.tint, 0.16) : na.containsMouse ? Qt.rgba(1, 1, 1, 0.04) : "transparent"
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Rectangle {
                            visible: nav.on
                            x: 0; anchors.verticalCenter: parent.verticalCenter
                            width: 3; height: 20; radius: 2
                            color: win.tint
                        }
                        RowLayout {
                            anchors { fill: parent; leftMargin: 12; rightMargin: 8 }
                            spacing: 11
                            Icon {
                                name: nav.modelData.icon
                                size: 20; fill: nav.on ? 1 : 0
                                color: nav.on ? win.tint : Theme.muted
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Text {
                                    text: nav.modelData.label
                                    color: nav.on ? Theme.fg : Qt.lighter(Theme.muted, 1.2)
                                    font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: nav.modelData.hint
                                    elide: Text.ElideRight
                                    color: Theme.muted
                                    font { family: Theme.font; pixelSize: 11 }
                                }
                            }
                        }
                        MouseArea {
                            id: na
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Prefs.page = nav.modelData.key
                        }
                    }
                }
                Item { Layout.fillHeight: true }
                Text {
                    Layout.margins: 8
                    Layout.fillWidth: true
                    text: "Changes apply right away.\nSaved in ~/.config/quickadapt"
                    wrapMode: Text.WordWrap
                    color: Theme.muted
                    opacity: 0.8
                    font { family: Theme.font; pixelSize: 11 }
                }
            }

            // ── Page ────────────────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 16
                color: Qt.rgba(0, 0, 0, 0.18)
                border.width: 1
                border.color: Theme.hairline

                IconButton {
                    z: 2
                    anchors { top: parent.top; right: parent.right; margins: 10 }
                    icon: "close"
                    size: 28
                    onClicked: Prefs.open = false
                }

                LayoutsPage {
                    id: layouts
                    anchors { fill: parent; margins: 20; rightMargin: 44 }
                    visible: Prefs.page === "layouts"
                }
                RulesPage {
                    id: rules
                    anchors { fill: parent; margins: 22; rightMargin: 44 }
                    visible: Prefs.page === "rules"
                }
                NotificationsPage {
                    id: notifications
                    anchors { fill: parent; margins: 22; rightMargin: 44 }
                    visible: Prefs.page === "notifications"
                }
                // Taller than the window, so it scrolls.
                Flickable {
                    id: appearanceScroll
                    anchors { fill: parent; margins: 22; rightMargin: 44 }
                    visible: Prefs.page === "appearance"
                    clip: true
                    contentHeight: appearance.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    AppearancePage {
                        id: appearance
                        width: appearanceScroll.width
                        onFinished: card.forceActiveFocus()
                    }
                }
                // Where you are in it.
                Rectangle {
                    readonly property real ratio: appearanceScroll.height / Math.max(1, appearanceScroll.contentHeight)
                    visible: appearanceScroll.visible && ratio < 1
                    x: parent.width - 30; width: 3; radius: 1.5
                    y: appearanceScroll.y + appearanceScroll.visibleArea.yPosition * appearanceScroll.height
                    height: ratio * appearanceScroll.height
                    color: Theme.alpha(Theme.fg, 0.25)
                }
            }
        }
    }
}
