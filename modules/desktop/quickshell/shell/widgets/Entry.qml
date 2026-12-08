import QtQuick
import Quickshell.Widgets
import qs.services

Rectangle {
    id: root

    property alias text: label.text
    property string icon
    property int iconSize: 16
    property int fontSize: Theme.fontSize
    property string detail
    property bool selected
    property bool active
    readonly property alias hovered: area.containsMouse

    signal clicked

    implicitHeight: Theme.row
    color: selected ? Theme.sel : "transparent"

    IconImage {
        id: iconImage

        visible: !!root.icon
        anchors {
            left: parent.left
            leftMargin: Theme.pad
            verticalCenter: parent.verticalCenter
        }
        implicitSize: root.iconSize
        source: root.icon
    }

    Label {
        id: label
        anchors {
            left: parent.left
            right: side.left
            leftMargin: Theme.pad + (iconImage.visible ? iconImage.width + Theme.pad / 2 : 0)
            rightMargin: Theme.pad
            top: parent.top
            bottom: parent.bottom
        }
        font.pixelSize: root.fontSize
        elide: Text.ElideRight
        color: root.active ? Theme.accent : Theme.fg
    }

    Row {
        id: side
        anchors {
            right: parent.right
            rightMargin: Theme.pad
            verticalCenter: parent.verticalCenter
        }

        Label {
            text: root.detail
            font.pixelSize: root.fontSize
            color: root.active ? Theme.accent : Theme.dim
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
