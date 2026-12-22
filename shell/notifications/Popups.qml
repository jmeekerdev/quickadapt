import Quickshell
import Quickshell.Wayland
import QtQuick
import "../services"
import "../widgets"

// Popup stack in the top-right corner, in a blob that grows down out of the
// bar and merges into the frame's corner, sized to the cards it holds.
// Cards slide in (SlideIn on each card) and fade out to the right when they
// go; the rest close the gap, and the blob follows.
PanelWindow {
    id: win
    screen: Activity.focusedScreen
    anchors { top: true; right: true }
    margins.top: (ShellLayout.barAutohide ? Theme.frameThickness : Theme.barReserve) - lip
    // Placed from the screen edge, not below the frame's reserved space.
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickadapt-popups"
    color: "transparent"
    mask: Region { item: hit }

    // The window starts just inside the frame's top arm; `pad` leaves room
    // for the blob's fillet and glow, `gap` is the blob's inner margin.
    readonly property int lip: 10
    AnimatedAccent { id: acc }
    readonly property int pad: Theme.frameRadius + 24
    readonly property int gap: 10
    // Room below the stack for a card that is fading out after the ones
    // under it have moved up.
    readonly property int slack: 160

    // The view holds only keys, so a change to Notifs.popups inserts and
    // removes rows (which can animate) instead of rebuilding every card and
    // restarting their timers. Entries are looked up by key, and kept until
    // the stack is empty so a leaving card still has its data.
    ListModel { id: keys }
    property var byKey: ({})
    function sync() {
        const list = Notifs.popups;
        // Before the rows change, so the window never sees zero rows and no
        // linger, which would unmap it mid-fade.
        if (list.length === 0) linger.restart();
        const map = Object.assign({}, byKey);
        for (const p of list) map[p.key] = p;
        byKey = map;
        for (let i = keys.count - 1; i >= 0; i--)
            if (!list.some(p => p.key === keys.get(i).key)) keys.remove(i);
        list.forEach((p, i) => {
            let j = -1;
            for (let k = 0; k < keys.count; k++) if (keys.get(k).key === p.key) { j = k; break; }
            if (j < 0) keys.insert(i, { key: p.key });
            else if (j !== i) keys.move(j, i, 1);
        });
    }
    Connections {
        target: Notifs
        function onPopupsChanged() { win.sync(); }
    }
    Component.onCompleted: sync()

    // Stay mapped while the last card fades out.
    Timer { id: linger; interval: Theme.spatialMs + 60; onTriggered: if (keys.count === 0) win.byKey = ({}) }
    visible: keys.count > 0 || linger.running
    implicitWidth: pad + 380 + 2 * gap + Theme.frameThickness
    implicitHeight: lip + list.contentHeight + 2 * gap + pad + slack

    EdgeBlob {
        id: blob
        anchors.fill: parent
        edge: "top"
        line: win.lip
        length: 380 + 2 * win.gap
        start: parent.width - Theme.frameThickness - length
        flushEnd: true
        depth: keys.count > 0 ? list.contentHeight + 2 * win.gap : 0
        Behavior on depth { NumberAnimation { duration: Theme.spatialMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.spatial } }
        // The same light as the frame: the current activity's colour.
        glow: Theme.alpha(acc.a1, 0.3)
    }

    // The blob's face; input only here.
    Item {
        id: hit
        x: blob.start
        y: blob.line
        width: blob.length
        height: Math.max(0, blob.depth)
        clip: true

        ListView {
            id: list
            x: win.gap; y: win.gap
            width: 380
            // Taller than the cards: a ListView drops rows outside its height at
            // once, which would skip the fade of the last card.
            height: win.height - win.lip - y
            interactive: false
            spacing: 10
            model: keys

            remove: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "opacity"; to: 0; duration: 220; easing.type: Easing.InCubic }
                    NumberAnimation { property: "x"; to: 60; duration: 260; easing.type: Easing.InCubic }
                }
            }
            displaced: Transition {
                NumberAnimation { property: "y"; duration: 240; easing.type: Easing.OutCubic }
            }

            delegate: Loader {
                id: row
                required property var key
                readonly property var entry: win.byKey[key] || null
                width: ListView.view.width
                // The type is fixed by what the entry was, not by whether its
                // notification object still exists: a closed notification is
                // destroyed, and its card goes at once (timed-out ones fade).
                readonly property string type: !entry ? "" : entry.alert ? "alert"
                                             : entry.summary !== undefined ? "summary" : "notif"
                active: type !== "" && (type !== "notif" || !!entry.notif)
                sourceComponent: type === "alert" ? alertC : type === "summary" ? summaryC : cardC

                Component {
                    id: alertC
                    AlertCard {
                        alert: row.entry.alert
                        onTimedOut: Notifs.hidePopup(row.key)
                    }
                }
                Component {
                    id: cardC
                    NotificationCard {
                        notif: row.entry.notif
                        popup: true
                        more: row.entry.more || 0
                        onTimedOut: Notifs.hidePopup(row.key)
                    }
                }
                Component {
                    id: summaryC
                    SummaryCard {
                        count: row.entry.summary
                        during: row.entry.during
                        apps: row.entry.apps || ""
                        onTimedOut: Notifs.hidePopup(row.key)
                    }
                }
            }
        }
    }
}
