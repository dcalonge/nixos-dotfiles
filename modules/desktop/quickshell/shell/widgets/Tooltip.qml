import QtQuick
import Quickshell
import qs.services

PopupWindow {
    id: root

    required property Item target
    property string text
    property bool shown: true
    property bool inPopup: false

    readonly property var hostWindow: target ? target.QsWindow.window : null
    readonly property real dpr: hostWindow?.devicePixelRatio || devicePixelRatio || 1

    onTargetChanged: anchor.updateAnchor()
    onDprChanged: anchor.updateAnchor()

    anchor {
        window: root.hostWindow
        edges: Edges.Top | Edges.Left
        gravity: Edges.Bottom | Edges.Right
        adjustment: PopupAdjustment.Slide
        rect.width: 1
        rect.height: 1
        onAnchoring: {
            if (!root.target || !root.hostWindow)
                return;
            const step = Theme.deviceStep(root.dpr);
            const pt = root.hostWindow.contentItem.mapFromItem(root.target, root.target.width / 2, root.target.height);
            const rawX = Theme.clamp(pt.x - box.width / 2, 4, root.hostWindow.width - box.width - 4);
            const maxX = Math.max(0, Math.floor((root.hostWindow.width - root.implicitWidth) / step) * step);
            root.anchor.rect.x = Theme.clamp(Theme.surfacePos(rawX, root.dpr), 0, maxX);
            root.anchor.rect.y = step <= 8 ? Math.ceil((pt.y + 4) / step) * step : Math.round(pt.y + 4);
        }
    }

    visible: shown && text !== "" && (inPopup || Ui.open === "")
    implicitWidth: Theme.surfaceExtent(box.width, root.dpr)
    implicitHeight: Theme.surfaceExtent(box.height, root.dpr)
    color: "transparent"
    mask: Region {}

    Rectangle {
        id: box
        width: Theme.pxCeil(label.implicitWidth + 16, root.dpr)
        height: Theme.pxCeil(label.implicitHeight + 8, root.dpr)
        color: Theme.bg
        border.color: Theme.normalBorder
        border.width: 1

        Label {
            id: label
            x: Theme.center(parent.width, width, root.dpr)
            y: Theme.center(parent.height, height, root.dpr)
            text: root.text
            textFormat: Text.PlainText
            font.pixelSize: Theme.smallSize
        }
    }
}
