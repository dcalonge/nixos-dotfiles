import QtQuick
import Quickshell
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

    readonly property real dpr: QsWindow.window?.devicePixelRatio || 1
    readonly property bool hasImage: image !== "" && imageItem.status !== Image.Error
    readonly property bool hasIcon: !hasImage && icon !== "" && iconItem.status !== Image.Error
    readonly property bool hasMonogram: !hasImage && !hasIcon && allowMonogram

    visible: hasImage || hasIcon || hasMonogram
    width: visible ? size : 0
    height: size

    Image {
        id: imageItem
        visible: root.hasImage
        anchors.fill: parent
        source: root.image
        sourceSize: Theme.sourceSize(source, root.size, root.size, root.dpr)
        fillMode: Image.PreserveAspectCrop
        smooth: true
        mipmap: true
        asynchronous: true
    }

    Image {
        id: iconItem
        visible: root.hasIcon
        anchors.fill: parent
        source: root.hasImage ? "" : root.icon
        sourceSize: Theme.sourceSize(source, root.size, root.size, root.dpr)
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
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
