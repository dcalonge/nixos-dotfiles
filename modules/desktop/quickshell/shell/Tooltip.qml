import QtQuick
import Quickshell

// Hover tooltip under a bar item, framed like every other popup.
PopupWindow {
    id: root

    required property Item target
    property string text
    property bool shown

    anchor.item: target
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    visible: shown && text !== ""
    implicitWidth: label.implicitWidth + 2 * Theme.pad
    implicitHeight: label.implicitHeight + Theme.pad
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.color: Theme.accent
        border.width: Theme.border

        Label {
            id: label
            anchors.centerIn: parent
            text: root.text
        }
    }
}
