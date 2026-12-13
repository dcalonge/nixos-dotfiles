import QtQuick
import qs.services

Item {
    id: root

    property bool expanded: false
    property string title: ""
    property string summary: ""
    property string trailingText: ""
    default property alias trailing: extra.data

    signal toggled

    width: parent ? parent.width : 200
    height: Math.max(24, extra.implicitHeight)

    Row {
        id: headerRow
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            width: 14
            height: 14
            text: root.expanded ? "󰅀" : "󰅂"
            pixelSize: 13
            color: area.containsMouse ? Theme.fg : Theme.dim
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: root.title.toUpperCase()
            color: area.containsMouse ? Theme.fg : Theme.dim
            font.pixelSize: Theme.fontCaption
            font.bold: true
            font.letterSpacing: 1.0
        }

        Label {
            visible: root.summary !== ""
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.alpha(Theme.dim, 0.75)
            font.pixelSize: Theme.fontCaption
            text: root.summary
        }
    }

    MouseArea {
        id: area
        x: 0
        y: 0
        width: extra.width > 0 ? parent.width - extra.width - 8 : parent.width
        height: parent.height
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }

    Row {
        id: extra
        anchors {
            right: parent.right
            verticalCenter: parent.verticalCenter
        }
        spacing: 4

        Label {
            visible: root.trailingText !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.trailingText
            color: Theme.alpha(Theme.dim, 0.75)
            font.pixelSize: Theme.fontCaption
        }
    }
}
