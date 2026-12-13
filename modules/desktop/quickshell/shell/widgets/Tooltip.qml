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

    onTargetChanged: anchor.updateAnchor()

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
            const pt = root.hostWindow.contentItem.mapFromItem(root.target, root.target.width / 2, root.target.height);
            const x = Math.max(4, Math.min(root.hostWindow.width - root.implicitWidth - 4, pt.x - root.implicitWidth / 2));
            root.anchor.rect.x = Math.round(x / 4) * 4;
            root.anchor.rect.y = Math.ceil((pt.y + 4) / 4) * 4;
        }
    }

    visible: shown && text !== "" && (inPopup || Ui.open === "")
    implicitWidth: Math.ceil((label.implicitWidth + 16) / 4) * 4
    implicitHeight: Math.ceil((label.implicitHeight + 8) / 4) * 4
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.color: Theme.normalBorder
        border.width: 1

        Label {
            id: label
            x: 8
            y: 4
            text: root.text
            textFormat: Text.PlainText
            font.pixelSize: Theme.smallSize
        }
    }
}
