import QtQuick
import qs.services

Item {
    id: root

    property real value
    property real from: 0
    property real to: 1
    property real stepSize: 0
    readonly property real fraction: Math.max(0, Math.min(1, (value - from) / (to - from)))
    property color track: Theme.sel

    signal moved(real value)

    implicitHeight: 20

    function set(value) {
        const snapped = stepSize ? Math.round(value / stepSize) * stepSize : value;
        moved(Math.max(from, Math.min(to, Number(snapped.toFixed(6)))));
    }

    function setAt(x) {
        set(from + x / width * (to - from));
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 4
        color: root.track

        Rectangle {
            width: parent.width * root.fraction
            height: parent.height
            color: Theme.accent
        }
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: (root.width - width) * root.fraction
        width: 6
        height: 14
        color: Theme.accent
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => root.setAt(mouse.x)
        onPositionChanged: mouse => root.setAt(mouse.x)
        onWheel: wheel => root.set(root.value + Theme.wheelStep(wheel) * (root.stepSize || 0.05))
    }
}
