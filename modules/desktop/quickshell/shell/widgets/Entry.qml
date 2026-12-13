import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services

Rectangle {
    id: root

    property alias text: label.text
    property string subtitle: ""
    property string icon: ""
    property string glyph: ""
    property int iconSize: 18
    property int fontSize: Theme.fontSize
    property string detail: ""
    property bool selected: false
    property bool active: false
    property bool clickable: true
    readonly property alias hovered: hover.hovered
    readonly property real dpr: QsWindow.window?.devicePixelRatio ?? 1
    default property alias trailing: extra.data

    signal clicked

    implicitHeight: Theme.px(subtitle !== "" ? 50 : Theme.row, dpr)
    color: selected ? Theme.hoverFill : active ? Theme.selectedFill : "transparent"
    border.width: selected ? 1 : 0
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
        anchors.fill: parent
        enabled: root.clickable
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }

    IconImage {
        id: iconImage

        readonly property int loadSize: Theme.imageLoadSize(source, root.iconSize, root.dpr)

        visible: root.icon !== ""
        anchors {
            left: parent.left
            leftMargin: 12
            verticalCenter: parent.verticalCenter
        }
        implicitSize: root.iconSize
        source: root.icon
        asynchronous: true
        mipmap: true
        backer.smooth: true
        backer.sourceSize: Qt.size(loadSize, loadSize)
    }

    Glyph {
        id: glyphLabel

        visible: root.icon === "" && root.glyph !== ""
        anchors {
            left: parent.left
            leftMargin: 10
            verticalCenter: parent.verticalCenter
        }
        width: 26
        height: parent.height
        text: root.glyph
        pixelSize: root.iconSize
        color: root.selected || root.active ? Theme.accent : Theme.fg
    }

    Column {
        anchors {
            left: iconImage.visible ? iconImage.right : glyphLabel.visible ? glyphLabel.right : parent.left
            leftMargin: (iconImage.visible || glyphLabel.visible) ? 10 : 12
            right: side.left
            rightMargin: 10
            verticalCenter: parent.verticalCenter
        }
        spacing: 2

        Label {
            id: label
            width: parent.width
            font.pixelSize: root.fontSize
            font.bold: root.selected || root.active
            elide: Text.ElideRight
            color: root.selected || root.active ? Theme.accent : Theme.fg
        }

        Label {
            visible: root.subtitle !== ""
            width: parent.width
            text: root.subtitle
            font.pixelSize: Theme.fontCaption
            elide: Text.ElideRight
            color: Theme.dim
        }
    }

    Row {
        id: side
        anchors {
            right: parent.right
            rightMargin: 10
            verticalCenter: parent.verticalCenter
        }
        spacing: 6

        Label {
            visible: root.detail !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.detail
            font.pixelSize: Theme.smallSize
            color: root.active ? Theme.accent : Theme.dim
        }

        Row {
            id: extra
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
        }
    }
}
