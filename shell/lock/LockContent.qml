import QtQuick
import QtQuick.Effects
import Quickshell
import "../services"
import "../widgets"

// The lock screen: a big clock over a slow-drifting aurora, a glass password
// pill, and a row of "while you're away" cards — Claude sessions, held
// notifications, what's playing, battery.
Item {
    id: root
    property bool preview: false

    // Fade in on lock, out on unlock.
    opacity: Session.unlocking ? 0 : 1
    Component.onCompleted: { opacity = 0; opacity = Qt.binding(() => Session.unlocking ? 0 : 1); }
    Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

    // ── Background ──────────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#121219" }
            GradientStop { position: 1; color: "#0a0a0f" }
        }
    }
    Item {
        id: aurora
        anchors.fill: parent
        opacity: 0.8
        Blob { color: "#7aa2f7"; size: root.height * 0.75; cx: 0.28; cy: 0.30; period: 23000 }
        Blob { color: "#bb9af7"; size: root.height * 0.65; cx: 0.72; cy: 0.62; period: 29000 }
        Blob { color: "#d97757"; size: root.height * 0.45; cx: 0.55; cy: 0.15; period: 31000; strength: 0.5 }
    }
    // Vignette.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.55; color: "transparent" }
            GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.55) }
        }
    }

    // ── Clock ───────────────────────────────────────────────────────
    SystemClock { id: clock; precision: SystemClock.Seconds }
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height * 0.20
        spacing: 2
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(clock.date, "HH:mm")
            color: Theme.fg
            font { family: Theme.font; pixelSize: 132; weight: Font.Light; letterSpacing: -4; features: { "tnum": 1 } }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDate(clock.date, "dddd, d MMMM")
            color: Theme.alpha(Theme.fg, 0.75)
            font { family: Theme.font; pixelSize: 20; weight: Font.Medium }
        }
    }

    // ── Password ────────────────────────────────────────────────────
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height * 0.53
        spacing: 12

        Glass {
            id: pill
            anchors.horizontalCenter: parent.horizontalCenter
            width: 340; height: 54; radius: 27
            tint: Session.failed ? Theme.danger : "#7aa2f7"
            glow: input.activeFocus || root.preview ? 0.45 : 0.25
            border.color: Session.failed ? Theme.alpha(Theme.danger, 0.6) : Theme.hairline

            Rectangle {
                id: disc
                x: 8; anchors.verticalCenter: parent.verticalCenter
                width: 38; height: 38; radius: 19
                gradient: Gradient {
                    GradientStop { position: 0; color: Session.failed ? Theme.danger : "#7aa2f7" }
                    GradientStop { position: 1; color: Session.failed ? "#ff9e64" : "#bb9af7" }
                }
                Icon {
                    id: lockIcon
                    anchors.centerIn: parent
                    name: Session.unlocking ? "lock_open" : "lock"
                    fill: 1; size: 20; color: Theme.onAccent
                    RotationAnimation on rotation {
                        running: Session.authenticating
                        from: -12; to: 12; duration: 260
                        loops: Animation.Infinite
                        easing.type: Easing.InOutSine
                        onRunningChanged: if (!running) lockIcon.rotation = 0
                    }
                }
            }

            // Dots, one per character (capped), or a placeholder.
            Row {
                anchors { left: disc.right; leftMargin: 16; verticalCenter: parent.verticalCenter }
                spacing: 7
                visible: Session.buffer.length > 0
                Repeater {
                    model: Math.min(Session.buffer.length, 18)
                    delegate: Rectangle {
                        width: 9; height: 9; radius: 4.5
                        color: Theme.fg
                        scale: 0
                        Component.onCompleted: scale = 1
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                    }
                }
            }
            Text {
                anchors { left: disc.right; leftMargin: 16; verticalCenter: parent.verticalCenter }
                visible: Session.buffer.length === 0
                text: Session.authenticating ? "Checking…" : root.preview ? "Enter password" : "Enter password"
                color: Theme.muted
                font { family: Theme.font; pixelSize: 14; weight: Font.Medium }
            }
            Icon {
                anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                name: "arrow_forward"
                size: 20
                color: Session.buffer.length > 0 ? Theme.fg : Theme.alpha(Theme.fg, 0.25)
                Behavior on color { ColorAnimation { duration: 150 } }
            }

            // Shake when rejected.
            SequentialAnimation {
                id: shake
                property real base: 0
                NumberAnimation { target: pill; property: "anchors.horizontalCenterOffset"; to: -14; duration: 50 }
                NumberAnimation { target: pill; property: "anchors.horizontalCenterOffset"; to: 12; duration: 70 }
                NumberAnimation { target: pill; property: "anchors.horizontalCenterOffset"; to: -8; duration: 70 }
                NumberAnimation { target: pill; property: "anchors.horizontalCenterOffset"; to: 4; duration: 60 }
                NumberAnimation { target: pill; property: "anchors.horizontalCenterOffset"; to: 0; duration: 60 }
            }
            Connections { target: Session; function onRejected() { shake.restart(); } }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            height: 16
            text: Session.message || (Session.failures > 0 ? "" : `Locked ${Qt.formatTime(Session.lockedAt, "HH:mm")}`)
            color: Session.failed ? Theme.danger : Theme.muted
            font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
        }
    }

    // Invisible input; the pill above draws it.
    TextInput {
        id: input
        visible: !root.preview
        opacity: 0
        width: 1; height: 1
        focus: !root.preview
        echoMode: TextInput.Password
        onTextChanged: if (text !== Session.buffer) Session.buffer = text
        Connections {
            target: Session
            function onBufferChanged() { if (input.text !== Session.buffer) input.text = Session.buffer; }
        }
        Keys.onReturnPressed: Session.submit()
        Keys.onEnterPressed: Session.submit()
        Keys.onEscapePressed: Session.buffer = ""
        Keys.onPressed: e => { if (Session.failed && e.text) Session.failed = false; }
    }

    // ── While you're away ───────────────────────────────────────────
    Row {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 48 }
        spacing: 12

        Repeater {
            model: Activity.claude
            delegate: AwayCard {
                required property var modelData
                readonly property bool waiting: modelData.state === "waiting"
                readonly property bool working: modelData.state === "working"
                tint: waiting ? Theme.danger : Theme.accent("claude")
                icon: waiting ? "front_hand" : working ? "asterisk" : "check"
                spin: working
                title: modelData.project || "Claude Code"
                subtitle: waiting ? "Needs you" : working ? "Working…" : "Ready"
            }
        }
        AwayCard {
            visible: Notifs.count > 0
            tint: Theme.accent("email")
            icon: "notifications_unread"
            title: Notifs.count === 1 ? "1 notification" : `${Notifs.count} notifications`
            subtitle: Notifs.history.length ? (Notifs.history[Notifs.history.length - 1].appName || "") : ""
        }
        AwayCard {
            visible: Media.active
            tint: Theme.accent("video")
            icon: Media.playing ? "pause" : "play_arrow"
            title: Media.title
            subtitle: Media.artist || Media.identity
            onClicked: Media.toggle()
        }
        AwayCard {
            visible: Sys.hasBattery
            tint: Sys.lowBattery ? Theme.danger : Sys.charging ? Theme.charging : Theme.accent("generic")
            icon: Sys.charging ? "battery_charging_full" : "battery_" + Math.min(6, Math.floor(Sys.battery / 15)) + "_bar"
            title: Sys.battery + "%"
            subtitle: Sys.charging ? "Charging" : Sys.onAc ? "Plugged in" : "On battery"
        }
    }

    component AwayCard: Glass {
        id: card
        property string icon
        property string title
        property string subtitle
        property bool spin: false
        signal clicked()
        // From the texts' natural widths: the Column's own width is bound back
        // to the card's, so sizing from it would loop.
        width: Math.min(240, Math.max(150, Math.max(t1.implicitWidth, t2.implicitWidth) + 66))
        height: 56
        radius: 16
        glow: 0.25
        wash: hov.containsMouse ? 0.22 : 0.12
        Rectangle {
            x: 10; anchors.verticalCenter: parent.verticalCenter
            width: 34; height: 34; radius: 11
            color: Theme.alpha(card.tint, 0.18)
            Icon {
                id: ic
                anchors.centerIn: parent
                name: card.icon; fill: 1; size: 18; color: card.tint
                RotationAnimation on rotation {
                    running: card.spin
                    onRunningChanged: if (!running) ic.rotation = 0
                    from: 0; to: 360; duration: 2200; loops: Animation.Infinite
                }
            }
        }
        Column {
            id: col
            x: 54; anchors.verticalCenter: parent.verticalCenter
            width: card.width - x - 12
            spacing: 1
            Text {
                id: t1
                width: parent.width; elide: Text.ElideRight
                text: card.title
                color: Theme.fg
                font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
            }
            Text {
                id: t2
                width: parent.width; elide: Text.ElideRight
                visible: text !== ""
                text: card.subtitle
                color: Theme.muted
                font { family: Theme.font; pixelSize: 11 }
            }
        }
        MouseArea { id: hov; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: card.clicked() }
    }

    // A very soft disc of light (an analytic blur, so it costs nothing).
    component Blob: RectangularShadow {
        id: blob
        property real size: 400
        property real cx: 0.5
        property real cy: 0.5
        property int period: 25000
        property real strength: 0.8
        property real t: 0
        width: size * 0.55; height: width; radius: width / 2
        blur: size * 0.45
        spread: 0
        opacity: strength
        x: root.width * cx - width / 2 + Math.sin(t * 2 * Math.PI) * root.width * 0.06
        y: root.height * cy - height / 2 + Math.cos(t * 2 * Math.PI) * root.height * 0.05
        NumberAnimation on t { from: 0; to: 1; duration: blob.period; loops: Animation.Infinite }
    }
}
