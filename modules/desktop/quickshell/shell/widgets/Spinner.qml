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
    implicitWidth: 24
    implicitHeight: 24

    Shape {
        id: ring

        anchors.centerIn: parent
        width: 12
        height: 12
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.stoppable && area.containsMouse ? Theme.accent : root.color
            strokeWidth: 1.6
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: ring.width / 2
                centerY: ring.height / 2
                radiusX: (ring.width - 2) / 2
                radiusY: (ring.height - 2) / 2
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
