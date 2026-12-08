import QtQuick
import qs.services

Rectangle {
    id: root

    property alias text: label.text
    property bool primary
    property bool active
    property bool flat

    signal clicked

    implicitWidth: Math.max(height, label.implicitWidth + Theme.pad * 1.5)
    implicitHeight: 26
    color: primary || active ? Theme.accent : !flat && area.containsMouse ? Theme.sel : "transparent"
    border.color: primary || active ? Theme.accent : Theme.sel
    border.width: flat ? 0 : 1
    opacity: (primary || active) && area.containsMouse ? 0.85 : 1

    Label {
        id: label
        anchors.centerIn: parent
        color: root.primary || root.active ? Theme.bg : root.flat && area.containsMouse ? Theme.accent : Theme.fg
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
