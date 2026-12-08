import QtQuick
import qs.services

Rectangle {
    id: root

    property string icon
    property alias text: title.text
    property string detail
    property bool active
    property bool clickable: true
    property bool selected
    default property alias trailing: side.data

    signal clicked(var mouse)

    implicitHeight: 40
    color: selected || clickable && area.containsMouse ? Theme.sel : "transparent"

    onSelectedChanged: {
        for (let p = parent; selected && p; p = p.parent) {
            if (p.ensureVisible) {
                p.ensureVisible(this);
                break;
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: mouse => root.clicked(mouse)
    }

    Label {
        id: glyph
        x: Theme.pad / 2
        width: 24
        height: parent.height
        text: root.icon
        color: root.active ? Theme.accent : Theme.fg
        horizontalAlignment: Text.AlignHCenter
    }

    Column {
        anchors {
            left: glyph.right
            leftMargin: Theme.pad / 2
            right: side.left
            rightMargin: Theme.pad / 2
            verticalCenter: parent.verticalCenter
        }

        Label {
            id: title
            width: parent.width
            elide: Text.ElideRight
            color: root.active ? Theme.accent : Theme.fg
        }

        Label {
            visible: !!text
            width: parent.width
            text: root.detail
            elide: Text.ElideRight
            color: Theme.dim
            font.pixelSize: Theme.smallSize
        }
    }

    Row {
        id: side
        anchors {
            right: parent.right
            rightMargin: Theme.pad / 2
            verticalCenter: parent.verticalCenter
        }
        spacing: Theme.pad / 2
    }
}
