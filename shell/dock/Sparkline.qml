import QtQuick
import QtQuick.Shapes

// A filled sparkline of values in 0..1, newest on the right.
Item {
    id: spark
    property var values: []
    property int capacity: 60
    property color color: "white"

    function pts() {
        const v = values, n = v.length, out = [];
        if (n < 2) return out;
        const step = width / (capacity - 1), x0 = width - (n - 1) * step;
        for (let i = 0; i < n; i++)
            out.push(Qt.point(x0 + i * step, height - Math.max(0, Math.min(1, v[i])) * (height - 2) - 1));
        return out;
    }
    readonly property var points: width > 0 ? pts() : []

    Shape {
        anchors.fill: parent
        visible: spark.points.length > 1
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: 0
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: 0; y2: spark.height
                GradientStop { position: 0; color: Qt.alpha(spark.color, 0.35) }
                GradientStop { position: 1; color: Qt.alpha(spark.color, 0.0) }
            }
            startX: spark.points.length ? spark.points[0].x : 0
            startY: spark.height
            PathPolyline { path: spark.points }
            PathLine { x: spark.width; y: spark.height }
        }
        ShapePath {
            strokeWidth: 1.5
            strokeColor: spark.color
            fillColor: "transparent"
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.RoundCap
            startX: spark.points.length ? spark.points[0].x : 0
            startY: spark.points.length ? spark.points[0].y : 0
            PathPolyline { path: spark.points }
        }
    }
}
