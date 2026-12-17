import QtQuick
import Quickshell
import qs.services

Item {
    id: root

    property string text: ""
    property int pixelSize: Theme.fontTitle
    property color color: Theme.fg
    property real glyphOpacity: 1.0

    readonly property real dpr: QsWindow.window?.devicePixelRatio || Ui.scaleFor(Screen.name, Screen.devicePixelRatio)
    readonly property real inkWidth: Math.max(0, metrics.tightBoundingRect.width)

    implicitWidth: Theme.pxCeil(Math.max(pixelSize, inkWidth), dpr)
    implicitHeight: Theme.pxCeil(Math.max(pixelSize, Math.max(0, metrics.tightBoundingRect.height)), dpr)

    TextMetrics {
        id: metrics
        font.family: Theme.font
        font.pixelSize: root.pixelSize
        renderType: Text.NativeRendering
        text: root.text
    }

    Text {
        text: root.text
        color: root.color
        opacity: root.glyphOpacity
        font.family: Theme.font
        font.pixelSize: root.pixelSize
        renderType: Text.NativeRendering
        x: Theme.px(root.width / 2 - (metrics.tightBoundingRect.x + metrics.tightBoundingRect.width / 2), root.dpr)
        y: Theme.px(root.height / 2 - (baselineOffset + metrics.tightBoundingRect.y + metrics.tightBoundingRect.height / 2), root.dpr)
    }
}
