pragma Singleton
// Desktop wallpaper settings. With no image the desktop is generative: soft
// light in the current activity's colours. With an image, that light is laid
// over the picture as a tint. Persisted in $XDG_STATE_HOME/quickadapt/wallpaper.json.
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property string image: ""      // absolute path, or "" for generative only
    property real tint: 0.45       // strength of the accent light over an image, 0..1
    property real dim: 0.25        // darkening of an image, 0..1

    FileView {
        id: file
        path: Launcher.stateDir + "/wallpaper.json"
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                const s = JSON.parse(text());
                root.image = s.image || "";
                if (typeof s.tint === "number") root.tint = s.tint;
                if (typeof s.dim === "number") root.dim = s.dim;
            } catch (e) {}
        }
    }
    // Sliders call saveLater, so a drag writes the file once, not per step.
    function saveLater() { saveTimer.restart(); }
    Timer { id: saveTimer; interval: 400; onTriggered: root.save() }
    function save() {
        saveTimer.stop();
        file.setText(JSON.stringify({ image: image, tint: tint, dim: dim }, null, 2));
    }

    function clamp(v) { return Math.max(0, Math.min(1, v)); }
    function expand(p) {
        if (p.startsWith("~/")) p = Quickshell.env("HOME") + p.slice(1);
        if (p.startsWith("file://")) p = p.slice(7);
        return p;
    }

    IpcHandler {
        target: "wallpaper"
        // Use an image (absolute path or ~/...) under the accent light.
        function set(path: string): string {
            const p = root.expand(path.trim());
            if (!p.startsWith("/")) return "need an absolute path";
            root.image = p;
            root.save();
            return p;
        }
        // Back to the generative wallpaper.
        function clear(): void { root.image = ""; root.save(); }
        function get(): string { return JSON.stringify({ image: root.image, tint: root.tint, dim: root.dim }); }
        // 0..1: how strongly the activity colours wash over an image.
        function setTint(v: real): void { root.tint = root.clamp(v); root.save(); }
        // 0..1: how much to darken an image.
        function setDim(v: real): void { root.dim = root.clamp(v); root.save(); }
    }
}
