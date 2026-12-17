import QtQuick
import QtQuick.Shapes
import qs.services

Item {
    id: root

    property bool running: false
    property bool stoppable: false
    property color color: Theme.dim

    signal stop

    visible: running
    implicitWidth: Theme.scale(24)
    implicitHeight: Theme.scale(24)

    Shape {
        id: ring

        anchors.centerIn: parent
        width: Theme.scale(12)
        height: Theme.scale(12)
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            id: arcPath
            fillColor: "transparent"
            strokeColor: root.stoppable && area.containsMouse ? Theme.accent : root.color
            strokeWidth: Math.max(1.2, 1.6 * Theme.fontScale)
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: ring.width / 2
                centerY: ring.height / 2
                radiusX: (ring.width - arcPath.strokeWidth) / 2
                radiusY: (ring.height - arcPath.strokeWidth) / 2
                startAngle: -90
                sweepAngle: 270
            }
        }

        RotationAnimator on rotation {
            running: root.running
            from: 0
            to: 360
            duration: 900
            loops: Animation.Infinite
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.stoppable
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.stop()
    }
}
