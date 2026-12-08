import QtQuick
import qs.services

Label {
    id: root

    property bool running
    property bool stoppable

    signal stop

    visible: running
    width: Math.max(height, implicitWidth + Theme.pad * 1.5)
    height: 26
    horizontalAlignment: Text.AlignHCenter
    text: "\uf110"
    color: stoppable && area.containsMouse ? Theme.accent : Theme.dim

    RotationAnimator on rotation {
        running: root.running
        from: 0
        to: 360
        duration: 1000
        loops: Animation.Infinite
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
