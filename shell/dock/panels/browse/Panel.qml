import Quickshell
import QtQuick
import QtQuick.Layouts
import "../../../services"
import "../../../widgets"
import "../.."

// While browsing: the page you're on (copy its link) and recent clipboard
// entries, one click to copy back.
ColumnLayout {
    id: root
    spacing: 12

    readonly property color tint: Theme.accent("browsing")
    readonly property var page: Activity.browser
    readonly property string url: page && page.url ? page.url : ""
    readonly property string host: url.replace(/^[a-z-]+:\/\//, "").replace(/^www\./, "").split(/[/?#]/)[0]
    property string flash: ""          // id of the row just copied, or "url"
    Timer { id: flashOff; interval: 1200; onTriggered: root.flash = "" }
    function copied(what) { flash = what; flashOff.restart(); }

    property real now: Date.now()
    Timer { interval: 30000; repeat: true; running: true; onTriggered: root.now = Date.now() }

    PanelHeader {
        icon: "travel_explore"
        title: root.host || "Browser"
        subtitle: root.page ? (root.page.audible ? "Playing audio" : "Current tab") : "No tab reported"
        tint: root.tint
    }

    // ── This page ────────────────────────────────────────────────────
    Rectangle {
        Layout.fillWidth: true
        visible: root.url !== ""
        implicitHeight: pageCol.implicitHeight + 24
        radius: 12
        color: Theme.alpha(root.tint, 0.07)
        border.width: 1
        border.color: Theme.alpha(root.tint, 0.25)
        ColumnLayout {
            id: pageCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            spacing: 6
            Text {
                Layout.fillWidth: true
                text: root.page && root.page.title ? root.page.title : root.host
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                color: Theme.fg
                font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
            }
            Text {
                Layout.fillWidth: true
                text: root.url
                elide: Text.ElideMiddle
                color: Theme.muted
                font { family: Theme.font; pixelSize: 10 }
            }
            RowLayout {
                Layout.topMargin: 2
                spacing: 6
                Chip {
                    icon: root.flash === "url" ? "check" : "link"
                    text: root.flash === "url" ? "Copied" : "Copy link"
                    onClicked: {
                        Quickshell.execDetached(["sh", "-c", 'wl-copy -- "$1" >/dev/null 2>&1', "sh", root.url]);
                        root.copied("url");
                    }
                }
                Chip {
                    icon: "markdown"
                    text: root.flash === "md" ? "Copied" : "As Markdown"
                    onClicked: {
                        const t = (root.page.title || root.host).replace(/[\[\]]/g, "");
                        Quickshell.execDetached(["sh", "-c", 'wl-copy -- "$1" >/dev/null 2>&1', "sh", `[${t}](${root.url})`]);
                        root.copied("md");
                    }
                }
            }
        }
    }

    // ── Clipboard ────────────────────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        Text {
            Layout.fillWidth: true
            text: ClipHistory.paused ? "CLIPBOARD  ·  PAUSED" : "CLIPBOARD"
            color: Theme.muted
            font { family: Theme.font; pixelSize: 9; weight: Font.Black; letterSpacing: 1.4 }
        }
        Text {
            visible: ClipHistory.entries.length > 0
            text: "All " + ClipHistory.entries.length + " ›"
            color: allArea.containsMouse ? Theme.fg : root.tint
            font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
            MouseArea {
                id: allArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Launcher.openClipboard()
            }
        }
    }
    ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 4
        model: ClipHistory.entries.slice(0, 30)
        delegate: Rectangle {
            id: row
            required property var modelData
            readonly property bool justCopied: root.flash === modelData.id
            width: ListView.view.width
            height: 44
            radius: 10
            color: justCopied ? Theme.alpha(root.tint, 0.18)
                 : rowArea.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(1, 1, 1, 0.025)
            border.width: 1
            border.color: justCopied ? Theme.alpha(root.tint, 0.5) : Theme.hairline
            Behavior on color { ColorAnimation { duration: 120 } }
            RowLayout {
                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                spacing: 10
                Icon {
                    name: row.justCopied ? "check" : row.modelData.kind === "image" ? "image"
                        : row.modelData.pinned ? "keep" : "content_paste"
                    fill: row.modelData.pinned || row.justCopied ? 1 : 0
                    size: 16
                    color: row.justCopied || row.modelData.pinned ? root.tint : Theme.muted
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Text {
                        Layout.fillWidth: true
                        text: row.modelData.text.replace(/\s+/g, " ").trim() || "(blank)"
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        textFormat: Text.PlainText
                        color: Theme.fg
                        font { family: Theme.font; pixelSize: 12 }
                    }
                    Text {
                        text: (root.now, ClipHistory.ago(row.modelData.t))
                              + (row.modelData.lines > 1 ? "  ·  " + row.modelData.lines + " lines" : "")
                        color: Theme.muted
                        font { family: Theme.font; pixelSize: 9 }
                    }
                }
            }
            MouseArea {
                id: rowArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { ClipHistory.copy(row.modelData); root.copied(row.modelData.id); }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 20
            visible: ClipHistory.entries.length === 0
            text: "Nothing copied yet"
            color: Theme.muted
            font { family: Theme.font; pixelSize: 12 }
        }
    }

    component Chip: Rectangle {
        id: chip
        property string icon
        property string text
        signal clicked()
        implicitWidth: r.implicitWidth + 18
        implicitHeight: 26
        radius: 13
        color: a.containsMouse ? Theme.alpha(root.tint, 0.25) : Qt.rgba(1, 1, 1, 0.06)
        border.width: 1
        border.color: a.containsMouse ? Theme.alpha(root.tint, 0.55) : Theme.hairline
        Behavior on color { ColorAnimation { duration: 120 } }
        Row {
            id: r
            anchors.centerIn: parent
            spacing: 5
            Icon { anchors.verticalCenter: parent.verticalCenter; name: chip.icon; size: 14; color: Theme.fg }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: chip.text
                color: Theme.fg
                font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
            }
        }
        MouseArea { id: a; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.clicked() }
    }
}
