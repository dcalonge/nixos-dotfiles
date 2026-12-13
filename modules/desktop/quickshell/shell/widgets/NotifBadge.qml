import QtQuick
import qs.services

Item {
    id: root

    property string image: ""
    property string icon: ""
    property string fallbackText: ""
    property bool critical: false
    property bool allowMonogram: true
    property int size: 40
    property int letterSize: Theme.fontHeading

    readonly property bool hasImage: image !== ""
    readonly property bool hasIcon: !hasImage && icon !== ""
    readonly property bool hasMonogram: !hasImage && !hasIcon && allowMonogram

    visible: hasImage || hasIcon || hasMonogram
    width: visible ? size : 0
    height: size

    Image {
        visible: root.hasImage
        anchors.fill: parent
        source: root.image
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    Image {
        visible: root.hasIcon
        anchors.fill: parent
        source: root.icon
        sourceSize: Qt.size(root.size * 2, root.size * 2)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
    }

    Rectangle {
        visible: root.hasMonogram
        anchors.fill: parent
        color: Theme.normalFill
        border.width: 1
        border.color: Theme.normalBorder

        Label {
            anchors.centerIn: parent
            text: (root.fallbackText || "?").slice(0, 1).toUpperCase()
            font.pixelSize: root.letterSize
            font.bold: true
            color: root.critical ? Theme.error : Theme.accent
        }
    }
}
