pragma Singleton
// Notification server + activity-aware popup policy.
//
// While "holding" (DND, a call, or an immersive activity like video/Claude), normal and
// low urgency notifications go silently to history. When holding ends they are
// replayed: up to `replayMax` as popups, plus a summary card for the rest.
// Critical notifications always pop up.
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import QtQuick

Singleton {
    id: root

    property bool dnd: false
    readonly property var holdKinds: Prefs.hold
    readonly property bool holding: dnd || Privacy.inMeeting || holdKinds.indexOf(Activity.kind) !== -1
    readonly property int replayMax: Prefs.replayMax

    property bool centerOpen: false

    // Popup entries: { key, notif } or { key, summary: count, during: label }
    property var popups: []
    property var held: []
    property string heldDuring: ""
    property var arrived: ({})   // notif id -> Date
    property int nextKey: 1

    readonly property var history: server.trackedNotifications.values
    readonly property int count: history.length

    function timeOf(n) { return arrived[n.id] || new Date(); }

    // ── Grouping by app ─────────────────────────────────────────────
    function appKey(n) { return (n.desktopEntry || n.appName || "notification").toLowerCase(); }
    // { key, app, items } with items newest first; groups ordered by their newest item.
    readonly property var groups: {
        const map = {}, order = [];
        for (const n of history.slice().reverse()) {
            const k = appKey(n);
            if (!map[k]) order.push(map[k] = { key: k, app: n.appName || "Notification", items: [] });
            map[k].items.push(n);
        }
        return order;
    }
    property var expanded: ({})     // group key -> true while expanded
    function toggleGroup(k) {
        const e = Object.assign({}, expanded);
        if (e[k]) delete e[k]; else e[k] = true;
        expanded = e;
    }
    function dismissGroup(g) { for (const n of g.items.slice()) n.dismiss(); }

    // A new popup from an app that already has one showing takes its place and
    // counts the ones before it, so a chatty app uses one slot, not the stack.
    function isCritical(n) { return n.urgency === NotificationUrgency.Critical; }
    function popNotif(n) {
        const k = appKey(n);
        const i = isCritical(n) ? -1
                : popups.findIndex(p => p.notif && !isCritical(p.notif) && appKey(p.notif) === k);
        if (i < 0) { addPopup({ notif: n }); return; }
        const list = popups.slice();
        list[i] = { key: nextKey++, notif: n, more: (popups[i].more || 0) + 1 };
        popups = list;
    }
    // "Slack 4 · Mail 2 · +3 more"
    function breakdown(list) {
        const counts = {}, names = [];
        for (const n of list) {
            const a = n.appName || "Other";
            if (!(a in counts)) { counts[a] = 0; names.push(a); }
            counts[a]++;
        }
        names.sort((a, b) => counts[b] - counts[a]);
        const shown = names.slice(0, 3).map(a => `${a} ${counts[a]}`);
        if (names.length > 3) shown.push(`+${names.length - 3} more`);
        return shown.join("  ·  ");
    }

    function addPopup(entry) {
        entry.key = nextKey++;
        popups = popups.concat([entry]);
    }
    function hidePopup(key) {
        const e = popups.find(p => p.key === key);
        popups = popups.filter(p => p.key !== key);
        // Transient notifications don't belong in history once shown.
        if (e && e.notif && e.notif.transient) e.notif.expire();
    }
    function forget(n) {
        popups = popups.filter(p => p.notif !== n);
        held = held.filter(h => h !== n);
    }
    function clearAll() {
        for (const n of history.slice()) n.dismiss();
        popups = [];
        held = [];
    }
    // Opening the center takes keyboard focus, so niri reports nothing focused and
    // the activity drops to idle; remember what we were doing when it opened.
    property string openedKind: "idle"
    property string openedLabel: ""
    property bool openedHolding: false
    function toggleCenter() {
        if (!centerOpen) {
            openedKind = Activity.kind;
            openedLabel = Activity.label;
            openedHolding = holding && !dnd;
        }
        centerOpen = !centerOpen;
        if (centerOpen) { popups = []; held = []; }
    }

    onHoldingChanged: {
        if (holding) {
            heldDuring = dnd ? "Do Not Disturb" : Privacy.inMeeting ? Privacy.label : Activity.label;
            return;
        }
        if (held.length === 0) return;
        const recent = held.slice(-replayMax);
        const rest = held.length - recent.length;
        if (rest > 0) addPopup({ summary: rest, during: heldDuring, apps: breakdown(held.slice(0, rest)) });
        for (const n of recent) popNotif(n);
        held = [];
    }

    // Scheduled Do Not Disturb: turns DND on when the window starts and off when
    // it ends, so toggling it by hand in between still works.
    property bool inSchedule: false
    function checkSchedule() {
        const s = Prefs.inSchedule(new Date());
        if (s !== inSchedule) { inSchedule = s; dnd = s; }
    }
    Timer { interval: 20000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.checkSchedule() }
    Connections { target: Prefs; function onDndScheduleChanged() { root.checkSchedule(); } }

    // Claude Code alerts: a session you aren't looking at needs you or finished.
    // These bypass activity holding (that's the point) but respect DND.
    property var claudePrev: ({})   // session_id -> state
    Connections {
        target: Activity
        function onClaudeChanged() {
            const prev = root.claudePrev;
            const next = {};
            for (const s of Activity.claude) {
                next[s.session_id] = s.state;
                const was = prev[s.session_id];
                if (was === undefined || was === s.state) continue;
                const looking = Activity.focused && s.window_id === Activity.focused.id;
                if (looking || root.dnd || root.centerOpen) continue;
                const name = s.project || "Claude Code";
                if (s.state === "waiting")
                    root.addPopup({ alert: { title: `${name} needs you`, body: s.message || "", windowId: s.window_id, urgent: true } });
                else if (s.state === "idle" && was === "working")
                    root.addPopup({ alert: { title: `${name} is done`, body: "Ready for your next prompt", windowId: s.window_id, urgent: false } });
            }
            // Drop a stale "needs you" alert once that session moves on.
            root.popups = root.popups.filter(p => !(p.alert && p.alert.urgent
                && Activity.claude.some(s => s.window_id === p.alert.windowId && s.state !== "waiting")));
            root.claudePrev = next;
        }
    }

    // `qs -p shell ipc call notifs <fn>` — bindable from niri keybinds.
    IpcHandler {
        target: "notifs"
        function toggleCenter(): void { root.toggleCenter(); }
        function toggleDnd(): void { root.dnd = !root.dnd; }
        function clear(): void { root.clearAll(); }
        function toggleGroup(key: string): void { root.toggleGroup(key); }
        function status(): string {
            return JSON.stringify({ holding: root.holding, dnd: root.dnd, count: root.count,
                                    held: root.held.length, popups: root.popups.length });
        }
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: n => {
            n.tracked = true;
            root.arrived[n.id] = new Date();
            n.closed.connect(() => root.forget(n));
            if (root.centerOpen) return;
            if (root.isCritical(n) || !root.holding)
                root.popNotif(n);
            else
                root.held = root.held.concat([n]);
        }
    }
}
