import QtQuick

// An Icon that turns while `spinning`, settling back upright when it stops.
Icon {
    id: ic
    property bool spinning: false
    property int period: 2200
    RotationAnimation on rotation {
        running: ic.spinning
        from: 0; to: 360; duration: ic.period
        loops: Animation.Infinite
        onRunningChanged: if (!running) ic.rotation = 0
    }
}
