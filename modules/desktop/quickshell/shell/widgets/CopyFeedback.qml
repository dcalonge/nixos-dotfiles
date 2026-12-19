import QtQuick
import qs.services

Rectangle {
    id: root

    property string label: ""
    property string value: ""
    property bool copied: false

    color: area.containsMouse ? Theme.hoverFill : "transparent"

    Timer {
        id: timer
        interval: 1400
        onTriggered: root.copied = false
    }

    Label {
        anchors.centerIn: parent
        text: root.copied ? "󰄬  Copied" : root.label
        font.pixelSize: Theme.smallSize
        font.bold: true
        color: root.copied ? Theme.accent : Theme.fg
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            Theme.copyText(root.value);
            root.copied = true;
            timer.restart();
        }
    }
}
