import QtQuick
import "../services"
import "../widgets"

// Chooses files or folders. The list, and what is possible, come from the program that asks.
FocusScope {
    id: root
    required property var dialog
    readonly property var question: dialog.question
    property var picked: ({})        // The paths that are marked, if there can be several.
    property var decided: ({})       // What was changed among the choices of the application.
    property bool naming: false      // While a new folder gets its name.
    readonly property var current: list.currentIndex >= 0 ? question.entries[list.currentIndex] : undefined
    readonly property int count: Object.keys(picked).length

    // Every answer also says how the window looks.
    function say(what) {
        dialog.answer(Object.assign({ filter: question.filter, hidden: question.hidden, name: name.text, choices: decided }, what));
    }
    function show(folder) { say({ open: folder }); }
    function accept() {
        if (question.save) {
            if (name.text !== "") say({ save: name.text, replace: question.exists !== "" && question.exists === name.text });
        } else if (count > 0) {
            say({ pick: Object.keys(picked) });
        } else if (question.folders) {
            say({ pick: [current ? current.path : question.folder] });
        } else if (current) {
            if (current.directory) show(current.path); else say({ pick: [current.path] });
        }
    }
    function activate(entry) {
        if (entry.directory) show(entry.path);
        else if (question.save) name.text = entry.name;
        else say({ pick: [entry.path] });
    }
    function mark(entry) {
        if (!question.multiple || entry.directory !== question.folders) return;
        const next = Object.assign({}, picked);
        if (next[entry.path]) delete next[entry.path]; else next[entry.path] = true;
        picked = next;
    }
    function size(bytes) {
        const units = ["B", "KB", "MB", "GB", "TB"];
        let i = 0;
        while (bytes >= 1000 && i < units.length - 1) { bytes /= 1000; i++; }
        return (i === 0 || bytes >= 100 ? Math.round(bytes) : bytes.toFixed(1)) + " " + units[i];
    }

    property string folder: question.folder
    onFolderChanged: { picked = ({}); naming = false; list.currentIndex = question.save || question.folders ? -1 : 0; list.positionViewAtBeginning(); }
    Component.onCompleted: {
        name.text = question.name;
        if (!question.save) { list.forceActiveFocus(); return; }
        name.input.forceActiveFocus();
        const dot = name.text.lastIndexOf(".");
        name.input.select(0, dot > 0 ? dot : name.text.length);
    }
    Keys.onEscapePressed: { if (naming) naming = false; else Qt.quit(); }

    Rectangle {
        id: side
        width: 190
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
        color: Theme.frame
        Column {
            anchors { fill: parent; margins: 12; topMargin: 20 }
            spacing: 2
            Repeater {
                model: root.question.places
                delegate: Rectangle {
                    id: place
                    required property var modelData
                    readonly property bool here: modelData.path === root.question.folder
                    width: parent.width; height: 36; radius: 10
                    color: here ? Theme.alpha("#7aa2f7", 0.2) : over.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent"
                    Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; name: place.modelData.icon; fill: place.here ? 1 : 0; size: 18; color: place.here ? "#7aa2f7" : Theme.muted }
                    Text {
                        x: 38; anchors.verticalCenter: parent.verticalCenter
                        text: place.modelData.name
                        color: Theme.fg
                        font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
                    }
                    MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; onClicked: root.show(place.modelData.path) }
                }
            }
        }
    }

    Item {
        id: head
        anchors { top: parent.top; left: side.right; right: parent.right; margins: 18 }
        height: 62
        Text {
            id: title
            width: parent.width
            text: (root.question.application === "" ? "" : root.question.application + " · ") + (root.question.title || (root.question.save ? "Save" : "Open"))
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.fg
            font { family: Theme.font; pixelSize: 16; weight: Font.DemiBold }
        }
        IconButton { id: up; anchors { left: parent.left; bottom: parent.bottom }
            icon: "arrow_upward"; size: 28; enabled: root.question.folder !== "/"; onClicked: root.show(root.question.parent) }
        Text {
            anchors { left: up.right; leftMargin: 8; right: tools.left; rightMargin: 8; verticalCenter: up.verticalCenter }
            text: root.question.folder
            textFormat: Text.PlainText
            elide: Text.ElideLeft
            color: Theme.muted
            font { family: Theme.font; pixelSize: 13 }
        }
        Row {
            id: tools
            anchors { right: parent.right; verticalCenter: up.verticalCenter }
            spacing: 4
            IconButton { icon: root.question.hidden ? "visibility" : "visibility_off"; size: 28; onClicked: root.say({ hidden: !root.question.hidden }) }
            IconButton {
                visible: root.question.save || root.question.folders
                icon: "create_new_folder"; size: 28
                onClicked: { root.naming = true; folderName.text = ""; folderName.input.forceActiveFocus(); }
            }
        }
    }

    DialogField {
        id: folderName
        visible: root.naming
        anchors { top: head.bottom; left: side.right; right: parent.right; margins: 18; topMargin: 8 }
        height: visible ? 36 : 0
        hint: "Name of the new folder"
        onAccepted: if (text !== "") { root.naming = false; root.say({ create: text }); }
    }

    ListView {
        id: list
        anchors { top: folderName.visible ? folderName.bottom : head.bottom; bottom: foot.top; left: side.right; right: parent.right; margins: 12; topMargin: 8 }
        clip: true
        model: root.question.entries
        currentIndex: root.question.save || root.question.folders ? -1 : 0
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: true
        Keys.onReturnPressed: root.accept()
        Keys.onEnterPressed: root.accept()
        Keys.onSpacePressed: if (root.current) root.mark(root.current)
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Backspace) { root.show(root.question.parent); event.accepted = true; }
            else if (event.key === Qt.Key_Right && root.current && root.current.directory) { root.show(root.current.path); event.accepted = true; }
            else if (/^[\w]$/.test(event.text)) {
                // The next entry that begins with this letter.
                const all = root.question.entries, letter = event.text.toLowerCase();
                for (let i = 1; i <= all.length; i++) {
                    const at = (list.currentIndex + i) % all.length;
                    if (all[at].name.toLowerCase().startsWith(letter)) { list.currentIndex = at; break; }
                }
                event.accepted = true;
            }
        }
        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool marked: root.picked[modelData.path] === true
            width: list.width; height: 34; radius: 9
            color: marked ? Theme.alpha("#7aa2f7", 0.35) : ListView.isCurrentItem ? Theme.alpha("#7aa2f7", 0.2) : area.containsMouse ? Qt.rgba(1, 1, 1, 0.04) : "transparent"
            Icon {
                x: 10; anchors.verticalCenter: parent.verticalCenter
                name: row.marked ? "check_circle" : row.modelData.directory ? "folder" : "draft"
                fill: row.modelData.directory || row.marked ? 1 : 0
                size: 19
                color: row.modelData.directory || row.marked ? "#7aa2f7" : Theme.muted
            }
            Text {
                anchors { left: parent.left; leftMargin: 40; right: bytes.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                text: row.modelData.name
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
                color: Theme.fg
                font { family: Theme.font; pixelSize: 13 }
            }
            Text {
                id: bytes
                anchors { right: date.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                text: row.modelData.directory ? "" : root.size(row.modelData.size)
                color: Theme.muted
                font { family: Theme.font; pixelSize: 12 }
            }
            Text {
                id: date
                width: 92
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                horizontalAlignment: Text.AlignRight
                text: Qt.formatDate(new Date(row.modelData.modified), "MMM d, yyyy")
                color: Theme.muted
                font { family: Theme.font; pixelSize: 12 }
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                onClicked: event => {
                    list.currentIndex = row.index;
                    if (root.question.save) { if (!row.modelData.directory) name.text = row.modelData.name; }
                    else list.forceActiveFocus();
                    if (event.modifiers & Qt.ControlModifier || root.count > 0) root.mark(row.modelData);
                }
                onDoubleClicked: root.activate(row.modelData)
            }
        }
        Text {
            anchors.centerIn: parent
            visible: list.count === 0
            text: "Nothing here"
            color: Theme.muted
            font { family: Theme.font; pixelSize: 14 }
        }
    }

    Column {
        id: foot
        anchors { bottom: parent.bottom; left: side.right; right: parent.right; margins: 18 }
        spacing: 12
        Text {
            visible: text !== ""
            width: parent.width
            text: root.question.exists !== "" ? "“" + root.question.exists + "” is there already. Replace it?" : root.question.problem
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.danger
            font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
        }
        DialogField { id: name; visible: root.question.save; width: parent.width; hint: "Name"; onAccepted: root.accept() }
        Flow {
            visible: (root.question.choices || []).length > 0
            width: parent.width
            spacing: 16
            Repeater {
                model: root.question.choices
                delegate: Row {
                    id: choice
                    required property var modelData
                    readonly property var options: modelData.options
                    property string value: root.decided[modelData.id] || modelData.selected
                    spacing: 8
                    function next() {
                        const at = options.findIndex(o => o.id === value);
                        const change = {};
                        change[modelData.id] = options.length === 0 ? (value === "true" ? "false" : "true") : options[(at + 1) % options.length].id;
                        root.decided = Object.assign({}, root.decided, change);
                    }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: choice.modelData.label; textFormat: Text.PlainText; color: Theme.fg; font { family: Theme.font; pixelSize: 13 } }
                    DialogButton {
                        text: choice.options.length === 0 ? (choice.value === "true" ? "Yes" : "No") : (choice.options.find(o => o.id === choice.value) || { label: "" }).label
                        onClicked: choice.next()
                    }
                }
            }
        }
        Item {
            width: parent.width; height: 36
            DialogButton {
                // Each click shows the next filter.
                visible: (root.question.filters || []).length > 0
                text: visible ? root.question.filters[root.question.filter] : ""
                onClicked: root.say({ filter: (root.question.filter + 1) % root.question.filters.length })
            }
            Row {
                anchors.right: parent.right
                spacing: 10
                DialogButton { text: "Cancel"; onClicked: Qt.quit() }
                DialogButton {
                    main: true
                    tint: root.question.exists !== "" && root.question.exists === name.text ? Theme.danger : "#7aa2f7"
                    enabled: root.question.save ? name.text !== "" : root.question.folders || root.count > 0 || root.current !== undefined
                    text: root.question.exists !== "" && root.question.exists === name.text ? "Replace"
                          : root.count > 0 ? (root.question.accept || "Open") + " " + root.count : root.question.accept || (root.question.save ? "Save" : root.question.folders ? "Choose" : "Open")
                    onClicked: root.accept()
                }
            }
        }
    }
}
