import Quickshell
import Quickshell.Wayland
import QtQuick

// An empty, click-through window that only reserves `size` along one edge,
// so windows tile inside the frame.
PanelWindow {
    property string edge: "top"
    property int size: 0
    anchors {
        top: edge === "top"; bottom: edge === "bottom"
        left: edge === "left"; right: edge === "right"
    }
    implicitWidth: 1
    implicitHeight: 1
    exclusiveZone: size
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "quickadapt-frame-zone"
}
