import QtQuick

Label {
    id: root

    property bool running
    property bool stoppable

    signal stop

    visible: running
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
