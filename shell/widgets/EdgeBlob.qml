import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import "../services"

// A surface that grows out of the frame's inner edge: a rounded slab whose
// sides meet the frame in concave fillets, so it reads as one piece with it.
// Fill it with Theme.frame and it fuses with the frame drawn by another window.
//
// Coordinates are this item's (usually the whole window):
//   edge   which frame edge it grows from: "top", "bottom", "left" or "right"
//   line   where that edge's inner side is (x for left/right, y for top/bottom)
//   start  where its face begins along the edge, and `length` how long it is
//   depth  how far it reaches out from the edge (animate this to open it)
// The fillets sit outside [start, start + length]. A side that runs into the
// frame's perpendicular arm is "flush": give `start` or `start + length` as
// that arm's inner line and the slab merges into the frame's corner instead.
Item {
    id: blob
    property string edge: "top"
    property real line: 0
    property real start: 0
    property real length: 100
    property real depth: 0
    property real radius: Theme.frameRadius
    property real fillet: Theme.frameRadius
    property bool flushStart: false
    property bool flushEnd: false
    property real bleed: Theme.frameThickness + 1   // overlap into the frame
    property color color: Theme.frame
    // The soft light it casts on the screen, like the frame's inner glow.
    property color glow: "transparent"

    visible: depth > 0.5

    // Radii shrink with depth so a blob just starting to open is a soft bump.
    readonly property real f: Math.max(0, Math.min(fillet, depth / 2))
    readonly property real ff: Math.max(0, Math.min(fillet, length / 2))
    readonly property real c: Math.max(0, Math.min(radius, depth - f, length / 2))

    // Build the outline in (u, v) — u away from the edge, v along it — then
    // map it onto the edge. Mirrored edges flip the arcs' sweep.
    readonly property bool swap: edge === "top" || edge === "bottom"
    readonly property real sgn: edge === "right" || edge === "bottom" ? -1 : 1
    readonly property bool flip: edge === "right" || edge === "top"
    function pt(u, v) {
        const x = swap ? v : line + sgn * u, y = swap ? line + sgn * u : v;
        return x.toFixed(2) + " " + y.toFixed(2);
    }
    function arc(r, cw, u, v) {
        return "A " + r.toFixed(2) + " " + r.toFixed(2) + " 0 0 " + ((cw !== flip) ? 1 : 0) + " " + pt(u, v);
    }
    readonly property string outline: {
        const a = start, b = start + length, d = Math.max(0, depth), g = bleed, cc = c;
        let p = [];
        if (flushStart) {
            p.push("M " + pt(d + ff, a - g), "L " + pt(d + ff, a), arc(ff, false, d, a + ff));
        } else {
            p.push("M " + pt(-g, a - f), "L " + pt(0, a - f), arc(f, false, f, a),
                   "L " + pt(d - cc, a), arc(cc, true, d, a + cc));
        }
        if (flushEnd) {
            p.push("L " + pt(d, b - ff), arc(ff, false, d + ff, b), "L " + pt(d + ff, b + g),
                   "L " + pt(-g, b + g));
        } else {
            p.push("L " + pt(d, b - cc), arc(cc, true, d - cc, b), "L " + pt(f, b),
                   arc(f, false, 0, b + f), "L " + pt(-g, b + f));
        }
        p.push("L " + pt(-g, flushStart ? a - g : a - f), "Z");
        return p.join(" ");
    }

    // Only what lies inside the frame line is drawn, so the glow falls on the
    // screen and never back onto the frame (or the bar) it grows from.
    Item {
        id: inside
        clip: true
        x: blob.edge === "left" ? blob.line : 0
        y: blob.edge === "top" ? blob.line : 0
        width: blob.edge === "left" ? blob.width - blob.line : blob.edge === "right" ? blob.line : blob.width
        height: blob.edge === "top" ? blob.height - blob.line : blob.edge === "bottom" ? blob.line : blob.height

        Shape {
            x: -inside.x
            y: -inside.y
            width: blob.width
            height: blob.height
            preferredRendererType: Shape.CurveRenderer
            layer.enabled: blob.glow.a > 0
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowBlur: 1.0
                blurMax: 28
                shadowColor: blob.glow
            }
            ShapePath {
                fillColor: blob.color
                strokeColor: "transparent"
                strokeWidth: 0
                PathSvg { path: blob.outline }
            }
        }
    }
}
