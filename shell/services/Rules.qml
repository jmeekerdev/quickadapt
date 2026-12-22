pragma Singleton
// The user's activity rules: which apps, sites or window titles count as which
// activity. Stored in ~/.config/quickadapt/rules.json and applied by the daemon
// (daemon/src/rules.rs), which checks them in order before its built-in list:
//   [ { "match": "app" | "site" | "title", "pattern": "...", "kind": "video",
//       "label": "optional bar label" } ]
// Edited from the settings window; hand edits are picked up live.
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property var list: []
    // Activities a rule can choose (Desktop means "nothing focused").
    readonly property var kinds: Prefs.kinds.filter(k => k !== "idle")
    readonly property var matchTypes: [
        { value: "app", label: "App", icon: "apps" },
        { value: "site", label: "Site", icon: "language" },
        { value: "title", label: "Title", icon: "title" }
    ]

    function save(l) {
        list = l;
        Quickshell.execDetached(["mkdir", "-p", Prefs.dir]);
        file.setText(JSON.stringify(l, null, 2) + "\n");
    }
    function add(rule) {
        save(list.concat([Object.assign({ match: "app", pattern: "", kind: "coding" }, rule || {})]));
        return list.length - 1;
    }
    function update(i, patch) {
        const l = list.slice();
        const r = Object.assign({}, l[i], patch);
        if (!r.label) delete r.label;
        l[i] = r;
        save(l);
    }
    function remove(i) { const l = list.slice(); l.splice(i, 1); save(l); }
    function move(i, by) {
        const j = i + by;
        if (j < 0 || j >= list.length) return;
        const l = list.slice();
        [l[i], l[j]] = [l[j], l[i]];
        save(l);
    }

    // What's in front now, for "add a rule for this".
    function host(url) {
        const m = /^[a-z][a-z0-9+.-]*:\/\/(?:[^@\/]*@)?([^\/:?#]+)/i.exec(url || "");
        return m ? m[1].toLowerCase().replace(/^www\./, "") : "";
    }
    readonly property string currentApp: Activity.focused ? (Activity.focused.app_id || "") : ""
    readonly property bool inBrowser: ["firefox", "org.mozilla.firefox", "firefox-esr", "librewolf"]
                                          .indexOf(currentApp.toLowerCase()) !== -1
    readonly property string currentSite: inBrowser && Activity.browser ? host(Activity.browser.url) : ""

    IpcHandler {
        target: "rules"
        function get(): string { return JSON.stringify(root.list); }
        // Add a rule: match is app, site or title.
        function add(match: string, pattern: string, kind: string): string {
            root.add({ match: match, pattern: pattern, kind: kind });
            return JSON.stringify(root.list);
        }
        function remove(index: int): void { root.remove(index); }
    }

    FileView {
        id: file
        path: Prefs.dir + "/rules.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { const l = JSON.parse(text()); root.list = Array.isArray(l) ? l : []; }
            catch (e) { console.warn("rules.json:", e); root.list = []; }
        }
        onLoadFailed: root.list = []
    }
}
