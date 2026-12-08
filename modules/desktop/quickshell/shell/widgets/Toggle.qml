import QtQuick
import qs.services

Rectangle {
    id: root

    property bool checked

    signal toggled

    width: 34
    height: 18
    color: checked ? Theme.accent : "transparent"
    border.color: checked ? Theme.accent : Theme.dim
    border.width: 1

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: root.checked ? parent.width - width - 4 : 4
        width: 10
        height: 10
        color: root.checked ? Theme.bg : Theme.dim
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
