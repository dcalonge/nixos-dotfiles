import QtQuick
import Quickshell
import qs.services

PopupWindow {
    id: root

    required property Item target
    property string text
    property bool shown
    property bool inPopup: false

    anchor.item: target
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    visible: shown && text !== "" && (inPopup || Ui.open === "")
    implicitWidth: Math.ceil(label.implicitWidth) + 20
    implicitHeight: Math.ceil(label.implicitHeight) + 12
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.color: Theme.accent
        border.width: 1

        Label {
            id: label
            x: 10
            y: 6
            text: root.text
            font.pixelSize: Theme.smallSize
        }
    }
}
