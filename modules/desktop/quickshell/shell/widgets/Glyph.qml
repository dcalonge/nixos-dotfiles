import QtQuick
import qs.services

Item {
    id: root

    property string text: ""
    property int pixelSize: Theme.fontTitle
    property color color: Theme.fg
    property real glyphOpacity: 1.0

    readonly property real inkWidth: Math.max(0, metrics.tightBoundingRect.width)
    readonly property real inkHeight: Math.max(0, metrics.tightBoundingRect.height)

    implicitWidth: Math.max(pixelSize, Math.ceil(inkWidth))
    implicitHeight: Math.max(pixelSize, Math.ceil(inkHeight))

    TextMetrics {
        id: metrics
        font.family: Theme.font
        font.pixelSize: root.pixelSize
        text: root.text
    }

    Text {
        text: root.text
        color: root.color
        opacity: root.glyphOpacity
        font.family: Theme.font
        font.pixelSize: root.pixelSize
        renderType: Text.NativeRendering
        x: Math.round(root.width / 2 - (metrics.tightBoundingRect.x + metrics.tightBoundingRect.width / 2))
        y: Math.round(root.height / 2 - (baselineOffset + metrics.tightBoundingRect.y + metrics.tightBoundingRect.height / 2))
    }
}
