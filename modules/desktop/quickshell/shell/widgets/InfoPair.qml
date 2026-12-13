import QtQuick
import qs.services

Item {
    id: root

    property string label: ""
    property string value: ""
    property color valueColor: Theme.fg
    property bool copyable: false
    property bool copied: false

    width: parent ? parent.width : 160
    implicitHeight: Math.max(labelText.implicitHeight, valueText.implicitHeight)

    Timer {
        id: resetCopied
        interval: 1200
        onTriggered: root.copied = false
    }

    Label {
        id: labelText
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        color: Theme.dim
        font.pixelSize: Theme.smallSize
    }

    Label {
        id: valueText
        anchors.right: parent.right
        anchors.left: labelText.right
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideRight
        text: root.copied ? "Copied" : (root.value || "--")
        color: root.copied ? Theme.accent : (area.containsMouse && root.copyable ? Theme.accent : root.valueColor)
        font.pixelSize: Theme.smallSize
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.copyable && root.value !== "" && root.value !== "--"
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            Theme.copyText(root.value);
            root.copied = true;
            resetCopied.restart();
        }
    }
}
