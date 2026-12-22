import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

// Per-activity layout editor. The activity picked here is previewed on screen
// while the page is open, so every change shows up live around the window.
RowLayout {
    id: page
    property string kind: "claude"
    readonly property color tint: Theme.accent(kind)
    readonly property var profile: ShellLayout.profileFor(kind)
    readonly property var dock: profile.dock || null
    readonly property bool edited: ShellLayout.overrides[kind] !== undefined

    spacing: 18

    readonly property var panelLabels: ({ claude: "Claude", dev: "Dev", inbox: "Inbox",
                                          media: "Media", meeting: "Calls", browse: "Browse" })
    function describe(p) {
        const d = p.dock;
        const bar = p.bar === "autohide" ? "Auto-hide bar" : "";
        if (!d) return bar || "Bar only";
        const s = `${panelLabels[d.panel] || d.panel} ${d.rest === "rail" ? "rail" : "strip"}, ${d.edge === "auto" ? "beside window" : d.edge}`;
        return bar ? s + " · " + bar.toLowerCase() : s;
    }

    function defaultFor(k) { return Object.assign({}, ShellLayout.plain, ShellLayout.defaults[k] || {}); }
    // Apply a change; a profile equal to the default is stored as no override.
    function update(patch) {
        const p = Object.assign({}, profile, patch);
        const same = JSON.stringify(p) === JSON.stringify(defaultFor(kind));
        ShellLayout.setProfile(kind, same ? null : p);
    }
    function setDock(patch) {
        if (patch === null) return update({ dock: null });
        const base = dock || defaultFor(kind).dock || { edge: "right", panel: "dev", rest: "peek" };
        update({ dock: Object.assign({}, base, patch) });
    }

    // ── Activity list ───────────────────────────────────────────────
    ColumnLayout {
        Layout.preferredWidth: 196
        Layout.fillWidth: false
        Layout.fillHeight: true
        Layout.alignment: Qt.AlignTop
        spacing: 2
        Repeater {
            model: Prefs.kinds
            Rectangle {
                id: row
                required property string modelData
                readonly property bool on: page.kind === modelData
                readonly property color c: Theme.accent(modelData)
                Layout.fillWidth: true
                implicitHeight: 46
                radius: 12
                color: on ? Theme.alpha(c, 0.16) : ra.containsMouse ? Qt.rgba(1, 1, 1, 0.04) : "transparent"
                border.width: on ? 1 : 0
                border.color: Theme.alpha(c, 0.35)
                Behavior on color { ColorAnimation { duration: 120 } }
                RowLayout {
                    anchors { fill: parent; leftMargin: 8; rightMargin: 10 }
                    spacing: 10
                    Rectangle {
                        implicitWidth: 30; implicitHeight: 30; radius: 10
                        color: Theme.alpha(row.c, row.on ? 0.9 : 0.18)
                        Icon {
                            anchors.centerIn: parent
                            name: Theme.icon(row.modelData)
                            size: 17; fill: 1
                            color: row.on ? Theme.onAccent : row.c
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            text: Prefs.kindLabel(row.modelData)
                            color: Theme.fg
                            font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
                        }
                        Text {
                            Layout.fillWidth: true
                            text: page.describe(ShellLayout.profileFor(row.modelData))
                            elide: Text.ElideRight
                            color: Theme.muted
                            font { family: Theme.font; pixelSize: 11 }
                        }
                    }
                    Rectangle {
                        visible: ShellLayout.overrides[row.modelData] !== undefined
                        implicitWidth: 6; implicitHeight: 6; radius: 3
                        color: row.c
                    }
                }
                MouseArea {
                    id: ra
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: page.kind = row.modelData
                }
            }
        }
        Item { Layout.fillHeight: true }
    }

    Rectangle { Layout.fillHeight: true; implicitWidth: 1; color: Theme.hairline }

    // ── Editor ──────────────────────────────────────────────────────
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.alignment: Qt.AlignTop
        spacing: 16

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    text: Prefs.kindLabel(page.kind)
                    color: Theme.fg
                    font { family: Theme.font; pixelSize: 20; weight: Font.Bold }
                }
                Text {
                    text: page.edited ? "Customised · showing on screen now" : "Default · showing on screen now"
                    color: Theme.muted
                    font { family: Theme.font; pixelSize: 11 }
                }
            }
            TextButton {
                visible: page.edited
                text: "Reset"
                icon: "restart_alt"
                onClicked: ShellLayout.setProfile(page.kind, null)
            }
        }

        ScreenDiagram {
            Layout.alignment: Qt.AlignHCenter
            profile: page.profile
            tint: page.tint
            tint2: Theme.accent2(page.kind)
        }

        Field {
            title: "Top bar"
            hint: page.profile.bar === "autohide" ? "Slides away; touch the top edge to bring it back" : "Always on screen; fullscreen windows cover it"
            Segmented {
                tint: page.tint
                value: page.profile.bar
                options: [{ value: "full", label: "Always" }, { value: "autohide", label: "Auto-hide" }]
                onPicked: v => page.update({ bar: v })
            }
        }
        Field {
            title: "Side dock"
            hint: page.dock && page.dock.edge === "auto"
                  ? "Beside the focused window, so reaching it never crosses another window"
                  : "A panel on a screen edge for this activity"
            Segmented {
                tint: page.tint
                value: page.dock ? page.dock.edge : "none"
                options: [{ value: "none", label: "None" }, { value: "auto", label: "Beside window", icon: "swap_horiz" },
                          { value: "left", label: "Left", icon: "align_horizontal_left" },
                          { value: "right", label: "Right", icon: "align_horizontal_right" }]
                onPicked: v => page.setDock(v === "none" ? null : { edge: v })
            }
        }
        Field {
            visible: !!page.dock
            title: "When closed"
            hint: page.dock && page.dock.rest === "rail" ? "Icons float at the edge, over windows"
                                                        : "A thin strip; hover the edge to open"
            Segmented {
                tint: page.tint
                value: page.dock ? page.dock.rest : ""
                options: [{ value: "peek", label: "Strip" }, { value: "rail", label: "Icon rail" }]
                onPicked: v => page.setDock({ rest: v })
            }
        }
        ColumnLayout {
            visible: !!page.dock
            Layout.fillWidth: true
            spacing: 8
            Text {
                text: "Panel"
                color: Theme.fg
                font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
            }
            Segmented {
                tint: page.tint
                value: page.dock ? page.dock.panel : ""
                options: ShellLayout.panels.map(p => ({ value: p, label: page.panelLabels[p] || p }))
                onPicked: v => page.setDock({ panel: v })
            }
        }
        Item { Layout.fillHeight: true }
    }

    // A miniature of the screen: wallpaper, bar, two windows and the dock.
    component ScreenDiagram: Rectangle {
        id: sd
        property var profile
        property color tint
        property color tint2
        readonly property var d: profile ? profile.dock : null
        readonly property bool auto: profile && profile.bar === "autohide"
        implicitWidth: 300
        implicitHeight: 200
        radius: 12
        clip: true
        border.width: 1
        border.color: Theme.hairline
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.tint("#101016", Theme.alpha(sd.tint, 0.25)) }
            GradientStop { position: 1; color: Qt.tint("#101016", Theme.alpha(sd.tint2, 0.18)) }
        }

        readonly property int railW: d && d.rest === "rail" ? 18 : 0
        readonly property int barH: auto ? 0 : 14
        readonly property int padL: 6 + (d && d.edge === "left" ? railW : 0)
        readonly property int padR: 6 + (d && d.edge !== "left" ? railW : 0)

        // Bar (or the thin hint of an auto-hiding one).
        Rectangle {
            x: 6; y: sd.auto ? 2 : 5
            width: sd.width - 12
            height: sd.auto ? 3 : 10
            radius: height / 2
            color: sd.auto ? Theme.alpha(sd.tint, 0.5) : Qt.rgba(0.12, 0.12, 0.17, 0.95)
            border.width: sd.auto ? 0 : 1
            border.color: Theme.alpha(sd.tint, 0.4)
            Behavior on height { NumberAnimation { duration: 180 } }
            Rectangle {
                visible: !sd.auto
                anchors.centerIn: parent
                width: 30; height: 4; radius: 2
                color: sd.tint
            }
        }
        // Two tiled windows.
        Row {
            x: 8   // windows keep the full width: the rail floats over them
            y: sd.barH + 8
            spacing: 4
            Repeater {
                model: 2
                Rectangle {
                    required property int index
                    width: (sd.width - 20) / 2
                    height: sd.height - sd.barH - 16
                    radius: 6
                    color: Qt.rgba(0.10, 0.10, 0.14, 0.85)
                    border.width: 1
                    border.color: index === 0 ? Theme.alpha(sd.tint, 0.5) : Theme.hairline
                    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }
            }
        }
        // The dock at rest, and its open panel as a ghost.
        Rectangle {
            visible: !!sd.d
            readonly property bool rail: sd.d && sd.d.rest === "rail"
            width: rail ? 14 : 3
            height: rail ? sd.height - sd.barH - 16 : sd.height * 0.4
            y: rail ? sd.barH + 8 : (sd.height - height) / 2
            x: sd.d && sd.d.edge === "left" ? (rail ? 4 : 1) : sd.width - width - (rail ? 4 : 1)
            radius: width / 2
            color: rail ? Qt.rgba(0.12, 0.12, 0.17, 0.95) : sd.tint
            border.width: rail ? 1 : 0
            border.color: Theme.alpha(sd.tint, 0.5)
            Column {
                visible: parent.rail
                anchors.horizontalCenter: parent.horizontalCenter
                y: 8
                spacing: 6
                Repeater {
                    model: 4
                    Rectangle { width: 6; height: 6; radius: 3; color: Theme.alpha(sd.tint, 0.8 - modelData * 0.15) }
                }
            }
        }
        Rectangle {
            visible: !!sd.d
            width: 74
            height: sd.height - sd.barH - 24
            y: sd.barH + 12
            x: sd.d && sd.d.edge === "left" ? sd.padL + 4 : sd.width - sd.padR - width - 4
            radius: 8
            color: Theme.alpha(sd.tint, 0.10)
            border.width: 1
            border.color: Theme.alpha(sd.tint, 0.45)
            Text {
                anchors.centerIn: parent
                text: "on hover"
                color: Theme.alpha(sd.tint, 0.9)
                font { family: Theme.font; pixelSize: 9; weight: Font.DemiBold }
            }
        }
    }
}
