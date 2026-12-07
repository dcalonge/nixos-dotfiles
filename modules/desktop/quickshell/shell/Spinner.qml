import QtQuick

Label {
    id: root

    property bool running

    visible: running
    text: "\uf110"
    color: Theme.dim

    RotationAnimator on rotation {
        running: root.running
        from: 0
        to: 360
        duration: 1000
        loops: Animation.Infinite
    }
}
