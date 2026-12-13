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
    implicitWidth: label.implicitWidth + 20
    implicitHeight: label.implicitHeight + 12
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.color: Theme.normalBorder
        border.width: 1

        Label {
            id: label
            anchors.centerIn: parent
            text: root.text
            font.pixelSize: Theme.smallSize
        }
    }
}
