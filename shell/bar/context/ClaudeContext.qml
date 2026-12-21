import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../widgets"

// Working with Claude: spinning spark, a state pill, and the task title
// (or, when it's blocked, what it's asking for).
Item {
    readonly property var session: Activity.focusedClaude
    readonly property string cstate: session ? session.state : ""
    readonly property color tint: cstate === "waiting" ? Theme.danger : Theme.accent("claude")

    RowLayout {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width)
        spacing: 9

        Icon {
            id: spark
            name: "asterisk"
            size: 18
            weight: 700
            color: tint
            RotationAnimation on rotation {
                running: cstate === "working"
                from: 0; to: 360; duration: 2400
                loops: Animation.Infinite
                onRunningChanged: if (!running) spark.rotation = 0
            }
        }
        Rectangle {
            visible: cstate !== ""
            implicitWidth: pill.implicitWidth + 14
            implicitHeight: 18
            radius: 9
            color: Theme.alpha(tint, 0.18)
            border.width: 1
            border.color: Theme.alpha(tint, 0.45)
            Text {
                id: pill
                anchors.centerIn: parent
                text: cstate === "working" ? "working" : cstate === "waiting" ? "needs you" : "ready"
                color: tint
                font { family: Theme.font; pixelSize: 9; weight: Font.Black; capitalization: Font.AllUppercase; letterSpacing: 1.2 }
                SequentialAnimation on opacity {
                    running: cstate === "working"
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.45; duration: 900; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
                    onRunningChanged: if (!running) pill.opacity = 1
                }
            }
        }
        Text {
            Layout.fillWidth: true
            Layout.maximumWidth: 600
            elide: Text.ElideRight
            text: cstate === "waiting" && session.message ? session.message
                                                         : Activity.detail.replace(/^\S*[✳✶✻✽✢·]\s*/, "")
            color: Theme.fg
            font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
        }
        Text {
            visible: session !== null && !!session.project
            text: session ? session.project : ""
            color: Theme.muted
            font { family: Theme.font; pixelSize: 11; weight: Font.Medium }
        }
    }
}
