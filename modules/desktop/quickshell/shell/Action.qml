import QtQuick

// A button: text or icon, outlined; `primary` fills it with the accent.
Rectangle {
    id: root

    property alias text: label.text
    property bool primary
    property bool active

    signal clicked

    implicitWidth: Math.max(height, label.implicitWidth + Theme.pad * 1.5)
    implicitHeight: 26
    color: primary ? Theme.accent : area.containsMouse || active ? Theme.sel : "transparent"
    border.color: primary || active ? Theme.accent : Theme.sel
    border.width: 1
    opacity: primary && area.containsMouse ? 0.85 : 1

    Label {
        id: label
        anchors.centerIn: parent
        color: root.primary ? Theme.bg : Theme.fg
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
