import QtQuick
import qs.services

Item {
    id: root

    property string text: ""
    property string detail: ""
    property color detailColor: Theme.dim
    property int topPadding: 0

    width: parent ? parent.width : titleLabel.implicitWidth
    implicitHeight: Math.max(titleLabel.implicitHeight, detailLabel.implicitHeight) + topPadding

    Label {
        id: titleLabel
        y: root.topPadding
        anchors.left: parent.left
        text: root.text.toUpperCase()
        color: Theme.dim
        font.pixelSize: Theme.fontCaption
        font.bold: true
        font.letterSpacing: 1.0
        topPadding: 2
    }

    Label {
        id: detailLabel
        visible: root.detail !== ""
        y: root.topPadding
        anchors.right: parent.right
        text: root.detail
        color: root.detailColor
        font.pixelSize: Theme.fontCaption
        font.bold: true
        topPadding: 2
    }
}
