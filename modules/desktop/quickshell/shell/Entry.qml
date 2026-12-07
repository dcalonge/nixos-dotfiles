import QtQuick

Rectangle {
    id: root

    property alias text: label.text
    property string detail
    property bool selected
    property bool active
    readonly property alias hovered: area.containsMouse

    signal clicked

    implicitHeight: Theme.row
    color: selected ? Theme.sel : "transparent"

    Label {
        id: label
        anchors {
            left: parent.left
            right: side.left
            leftMargin: Theme.pad
            rightMargin: Theme.pad
            top: parent.top
            bottom: parent.bottom
        }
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
