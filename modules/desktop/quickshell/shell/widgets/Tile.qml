import QtQuick
import Quickshell
import qs.services

Rectangle {
    id: root

    property string icon: ""
    property alias text: title.text
    property string detail: ""
    property color detailColor: Theme.dim
    property bool active: false
    property bool clickable: true
    property bool selected: false
    readonly property real dpr: QsWindow.window?.devicePixelRatio ?? 1
    readonly property alias hovered: hover.hovered
    readonly property bool hot: selected || (clickable && hover.hovered)
    default property alias trailing: side.data

    signal clicked(var mouse)

    implicitHeight: Theme.pxCeil(Math.max(38, textColumn.implicitHeight + 14), dpr)
    color: hot ? Theme.hoverFill : active ? Theme.selectedFill : "transparent"
    border.width: hot ? 1 : 0
    border.color: Theme.hoverBorder

    Behavior on color {
        ColorAnimation {
            duration: Theme.animFast
        }
    }

    onSelectedChanged: {
        for (let p = parent; selected && p; p = p.parent) {
            if (p.ensureVisible) {
                p.ensureVisible(this);
                break;
            }
        }
    }

    HoverHandler {
        id: hover
    }

    MouseArea {
        id: area
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: mouse => root.clicked(mouse)
    }

    Glyph {
        id: glyph
        visible: root.icon !== ""
        x: 10
        width: 24
        height: parent.height
        text: root.icon
        pixelSize: Theme.fontHeading
        color: root.active ? Theme.accent : Theme.fg
    }

    Column {
        id: textColumn
        anchors {
            left: glyph.visible ? glyph.right : parent.left
            leftMargin: glyph.visible ? 10 : 10
            right: side.left
            rightMargin: side.width > 0 ? 8 : 10
            verticalCenter: parent.verticalCenter
        }
        spacing: 2

        Label {
            id: title
            width: parent.width
            elide: Text.ElideRight
            font.pixelSize: Theme.fontSize
            font.bold: root.active
            color: root.active ? Theme.accent : Theme.fg
        }

        Label {
            visible: text !== ""
            width: parent.width
            text: root.detail
            elide: Text.ElideRight
            color: root.detailColor
            font.pixelSize: Theme.fontCaption
        }
    }

    Row {
        id: side
        anchors {
            right: parent.right
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
        spacing: 4
    }
}
