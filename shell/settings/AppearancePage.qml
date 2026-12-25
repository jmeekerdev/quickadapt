import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

// Activity colours and the wallpaper.
ColumnLayout {
    id: page
    property string kind: "claude"
    readonly property color tint: Theme.accent(kind)
    spacing: 14

    // The opacity being dragged, saved (and sent to terminals) once it settles; -1 when none.
    property real termOpacity: -1
    Timer {
        id: termSave
        interval: 300
        onTriggered: {
            Prefs.set("termOpacity", page.termOpacity === 0.92 ? undefined : page.termOpacity);
            page.termOpacity = -1;
        }
    }

    // Colour pairs that sit well on the dark glass (first, second hue).
    readonly property var palette: [
        ["#d97757", "#f0a35e"], ["#f7768e", "#ff9e64"], ["#ff007c", "#bb9af7"], ["#e0af68", "#ff9e64"],
        ["#9ece6a", "#73daca"], ["#41a6b5", "#9ece6a"], ["#2ac3de", "#73daca"], ["#7dcfff", "#7aa2f7"],
        ["#7aa2f7", "#bb9af7"], ["#bb9af7", "#7aa2f7"], ["#c0caf5", "#a9b1d6"], ["#8a8a99", "#5a5a6e"]
    ]

    SectionTitle { text: "Activity colours" }
    Text {
        Layout.fillWidth: true
        text: "Each activity tints the bar, docks, launcher and wallpaper. Pick an activity, then a colour."
        wrapMode: Text.WordWrap
        color: Theme.muted
        font { family: Theme.font; pixelSize: 12 }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: 5
        rowSpacing: 8
        columnSpacing: 8
        Repeater {
            model: Prefs.kinds
            Rectangle {
                id: tile
                required property string modelData
                readonly property bool on: page.kind === modelData
                readonly property color c1: Theme.accent(modelData)
                readonly property color c2: Theme.accent2(modelData)
                Layout.fillWidth: true
                implicitHeight: 64
                radius: 14
                color: on ? Theme.alpha(c1, 0.14) : ta.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(1, 1, 1, 0.025)
                border.width: 1
                border.color: on ? Theme.alpha(c1, 0.6) : Theme.hairline
                Behavior on color { ColorAnimation { duration: 140 } }
                Column {
                    anchors.centerIn: parent
                    spacing: 5
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 28; height: 28; radius: 14
                        gradient: Gradient {
                            GradientStop { position: 0; color: tile.c1 }
                            GradientStop { position: 1; color: tile.c2 }
                        }
                        Icon { anchors.centerIn: parent; name: Theme.icon(tile.modelData); size: 16; fill: 1; color: Theme.onAccent }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Prefs.kindLabel(tile.modelData)
                        color: tile.on ? Theme.fg : Theme.muted
                        font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
                    }
                }
                MouseArea {
                    id: ta
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: page.kind = tile.modelData
                }
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 7
        Repeater {
            model: page.palette
            Rectangle {
                id: sw
                required property var modelData
                readonly property bool on: Theme.accent(page.kind).toString() === Qt.color(modelData[0]).toString()
                                        && Theme.accent2(page.kind).toString() === Qt.color(modelData[1]).toString()
                implicitWidth: 30; implicitHeight: 30; radius: 15
                scale: sa.containsMouse ? 1.12 : 1
                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
                gradient: Gradient {
                    GradientStop { position: 0; color: sw.modelData[0] }
                    GradientStop { position: 1; color: sw.modelData[1] }
                }
                border.width: sw.on ? 2 : 0
                border.color: Theme.fg
                Icon { visible: sw.on; anchors.centerIn: parent; name: "check"; size: 16; weight: 700; color: Theme.onAccent }
                MouseArea {
                    id: sa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Prefs.setAccent(page.kind, sw.modelData)
                }
            }
        }
        Item { Layout.fillWidth: true }
        TextButton {
            visible: Prefs.accents[page.kind] !== undefined
            text: "Default"
            icon: "restart_alt"
            onClicked: Prefs.setAccent(page.kind, null)
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.topMargin: 6; implicitHeight: 1; color: Theme.hairline }

    SectionTitle { text: "Apps and clock" }
    Field {
        title: "Apps light or dark"
        hint: AppTheme.mode === "system" ? "Left to the system setting"
            : AppTheme.mode === "auto" ? (AppTheme.dark ? "Dark now, light from " : "Light now, dark from ")
                                         + Prefs.showTime(AppTheme.dark ? Prefs.darkSchedule.to : Prefs.darkSchedule.from)
            : "GTK, Qt, Firefox and Electron apps follow this; some only after a restart"
        Segmented {
            tint: page.tint
            value: AppTheme.mode
            options: [
                { value: "system", label: "System" },
                { value: "dark", label: "Dark", icon: "dark_mode" },
                { value: "light", label: "Light", icon: "light_mode" },
                { value: "auto", label: "Auto", icon: "brightness_6" }
            ]
            onPicked: v => Prefs.set("appTheme", v === "system" ? undefined : v)
        }
    }
    RowLayout {
        visible: AppTheme.mode === "auto"
        Layout.fillWidth: true
        spacing: 12
        Text { text: "Dark from"; color: Theme.muted; font { family: Theme.font; pixelSize: 12 } }
        Stepper {
            label: Prefs.showTime(Prefs.darkSchedule.from)
            onStep: d => Prefs.setDarkSchedule({ from: Prefs.shiftTime(Prefs.darkSchedule.from, d * 30) })
        }
        Text { text: "until"; color: Theme.muted; font { family: Theme.font; pixelSize: 12 } }
        Stepper {
            label: Prefs.showTime(Prefs.darkSchedule.to)
            onStep: d => Prefs.setDarkSchedule({ to: Prefs.shiftTime(Prefs.darkSchedule.to, d * 30) })
        }
        Item { Layout.fillWidth: true }
    }

    Field {
        title: "Clock"
        hint: "In the bar, on the lock screen and on notifications"
        Segmented {
            tint: page.tint
            value: Prefs.clock24
            options: [
                { value: true, label: "24-hour" },
                { value: false, label: "12-hour" }
            ]
            onPicked: v => Prefs.set("clock24", v ? undefined : false)
        }
    }

    Field {
        title: "Window focus ring"
        hint: Prefs.niriColors ? "In the activity's colours. niri's config.kdl needs include \"quickadapt-colors.kdl\" at the end"
                               : "Left to niri's config"
        Segmented {
            tint: page.tint
            value: Prefs.niriColors
            options: [
                { value: false, label: "niri's own" },
                { value: true, label: "Activity colours", icon: "palette" }
            ]
            onPicked: v => Prefs.set("niriColors", v ? true : undefined)
        }
    }

    Field {
        title: "Terminal colours"
        hint: Prefs.termColors ? "Each kitty or Alacritty window in its own activity's colours. kitty needs remote control on (see the README)"
                               : "Left to the terminal's config"
        Segmented {
            tint: page.tint
            value: Prefs.termColors
            options: [
                { value: false, label: "Terminal's own" },
                { value: true, label: "Activity colours", icon: "terminal" }
            ]
            onPicked: v => Prefs.set("termColors", v ? true : undefined)
        }
    }
    Field {
        visible: Prefs.termColors
        title: "Terminal opacity"
        hint: "How much of the wallpaper shows through. Fully opaque avoids banding"
        Slider {
            implicitWidth: 260
            icon: "opacity"
            c1: page.tint; c2: Theme.accent2(page.kind)
            value: page.termOpacity >= 0 ? page.termOpacity : Prefs.termOpacity
            onMoved: v => { page.termOpacity = Math.round(Math.max(0.3, v) * 100) / 100; termSave.restart(); }
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.topMargin: 6; implicitHeight: 1; color: Theme.hairline }

    SectionTitle { text: "Power" }
    Field {
        title: "Switch profile with the charger"
        hint: !Power.available ? "Needs power-profiles-daemon"
            : !Sys.hasBattery ? "Only on machines with a battery"
            : Prefs.autoProfile ? "Performance plugged in, Balanced on battery. A profile picked by hand holds until the next plug or unplug"
            : "Off: the profile only changes when you pick one"
        Toggle {
            tint: page.tint
            checked: Prefs.autoProfile
            onToggled: Prefs.set("autoProfile", Prefs.autoProfile ? undefined : true)
        }
    }
    Field {
        title: "Looping animations"
        hint: Prefs.motion === "battery" ? "Paused on battery and in the power-saver profile"
            : Prefs.motion === "calm" ? "Always paused; urgent alerts still move" : "Always on"
        Segmented {
            tint: page.tint
            value: Prefs.motion
            options: [
                { value: "full", label: "Always" },
                { value: "battery", label: "Save battery", icon: "battery_saver" },
                { value: "calm", label: "Off" }
            ]
            onPicked: v => Prefs.set("motion", v === "battery" ? undefined : v)
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.topMargin: 6; implicitHeight: 1; color: Theme.hairline }

    SectionTitle { text: "Wallpaper" }
    Field {
        title: "Image"
        hint: Wallpaper.image ? "The activity colour is washed over it" : "None: soft light in the activity's colours"
        RowLayout {
            spacing: 8
            Rectangle {
                implicitWidth: 260
                implicitHeight: 32
                radius: 10
                color: Qt.rgba(1, 1, 1, 0.05)
                border.width: 1
                border.color: path.activeFocus ? Theme.alpha(page.tint, 0.6) : Theme.hairline
                TextInput {
                    id: path
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    text: Wallpaper.image
                    color: Theme.fg
                    selectionColor: Theme.alpha(page.tint, 0.5)
                    font { family: Theme.font; pixelSize: 12 }
                    onAccepted: page.applyImage()
                    Text {
                        visible: !path.text && !path.activeFocus
                        anchors.verticalCenter: parent.verticalCenter
                        text: "~/Pictures/wall.jpg, then Enter"
                        color: Theme.muted
                        font: path.font
                    }
                }
            }
            TextButton {
                visible: Wallpaper.image !== "" || path.text !== ""
                text: "Clear"
                onClicked: { Wallpaper.image = ""; Wallpaper.save(); path.text = ""; page.imageError = ""; }
            }
        }
    }
    Text {
        visible: page.imageError !== ""
        text: page.imageError
        color: Theme.danger
        font { family: Theme.font; pixelSize: 11 }
    }
    Field {
        visible: Wallpaper.image !== ""
        title: "Colour wash"
        Slider {
            implicitWidth: 260
            icon: "palette"
            c1: Theme.accent(Activity.kind); c2: Theme.accent2(Activity.kind)
            value: Wallpaper.tint
            onMoved: v => { Wallpaper.tint = v; Wallpaper.saveLater(); }
        }
    }
    Field {
        visible: Wallpaper.image !== ""
        title: "Darken"
        Slider {
            implicitWidth: 260
            icon: "contrast"
            c1: Theme.accent(Activity.kind); c2: Theme.accent2(Activity.kind)
            value: Wallpaper.dim
            onMoved: v => { Wallpaper.dim = v; Wallpaper.saveLater(); }
        }
    }
    Item { Layout.fillHeight: true }

    // Emitted when the path field is done, so the window can take focus back
    // (Esc and Ctrl+1..4 live there).
    signal finished()
    // The field follows outside changes too (IPC, Clear), not only typing.
    Connections {
        target: Wallpaper
        function onImageChanged() { if (!path.activeFocus) path.text = Wallpaper.image; }
    }
    // An abandoned edit (a bad path, or Esc) doesn't outlive the window: each
    // time it opens the field shows the wallpaper actually in use.
    Connections {
        target: Prefs
        function onOpenChanged() { if (Prefs.open) { path.text = Wallpaper.image; page.imageError = ""; } }
    }

    property string imageError: ""
    function applyImage() {
        const p = Wallpaper.expand(path.text.trim());
        if (p === "") { Wallpaper.image = ""; Wallpaper.save(); imageError = ""; page.finished(); return; }
        if (!p.startsWith("/")) { imageError = "Use a full path, or one starting with ~/"; return; }
        // Load it once first, so a wrong path says so instead of silently
        // falling back to the generated wallpaper.
        imageError = "";
        probe.pending = p;
        probe.source = "";
        probe.source = "file://" + p;
    }
    Image {
        id: probe
        property string pending
        visible: false
        asynchronous: true
        sourceSize { width: 64; height: 64 }
        onStatusChanged: {
            if (status === Image.Ready) {
                Wallpaper.image = pending;
                Wallpaper.save();
                page.finished();
            } else if (status === Image.Error) {
                page.imageError = "Can't open that image";
            }
        }
    }
}
