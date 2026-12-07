import QtQuick

// A 0..`to` level: drag, click or scroll to change it.
Item {
    id: root

    property real value
    property real to: 1
    readonly property real fraction: Math.min(value / to, 1)
    property color track: Theme.sel

    signal moved(real value)

    implicitHeight: 20

    function set(value) {
        moved(Math.max(0, Math.min(to, value)));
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
        onPressed: mouse => root.set(mouse.x / width * root.to)
        onPositionChanged: mouse => root.set(mouse.x / width * root.to)
        onWheel: wheel => root.set(root.value + Theme.wheelStep(wheel) * 0.05)
    }
}
