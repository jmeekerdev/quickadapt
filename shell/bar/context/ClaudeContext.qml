import QtQuick
import QtQuick.Layouts
import "../../services"

// Working with Claude: session state + task title (or what it's waiting for).
Item {
    readonly property var session: Activity.focusedClaude
    readonly property string cstate: session ? session.state : ""

    RowLayout {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width)
        spacing: 8

        Text {
            text: "✳"
            color: Theme.accent("claude")
            font.pixelSize: 14
            RotationAnimation on rotation {
                running: cstate === "working"
                from: 0; to: 360; duration: 2400
                loops: Animation.Infinite
            }
        }
        Text {
            visible: cstate !== ""
            text: cstate === "working" ? "working" : cstate === "waiting" ? "needs you" : "ready"
            color: cstate === "waiting" ? "#f7768e" : Theme.muted
            font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
        }
        Text {
            Layout.fillWidth: true
            Layout.maximumWidth: 600
            elide: Text.ElideRight
            text: cstate === "waiting" && session.message ? session.message
                                                         : Activity.detail.replace(/^\S*[✳✶✻✽✢·]\s*/, "")
            color: Theme.fg
            font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
        }
    }
}
