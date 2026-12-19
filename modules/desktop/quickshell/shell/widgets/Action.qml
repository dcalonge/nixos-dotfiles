import QtQuick
import Quickshell
import qs.services

Rectangle {
    id: root

    property string text: ""
    property string icon: ""
    property bool primary: false
    property bool active: false
    property bool urgent: false
    property int fontSize: Theme.smallSize
    readonly property real dpr: QsWindow.window?.devicePixelRatio || 1
    readonly property bool hot: area.containsMouse && enabled
    readonly property color tone: urgent ? Theme.error : primary ? Theme.accent : Theme.fg
    readonly property bool showIcon: icon !== ""
    readonly property bool showText: text !== ""
    readonly property real iconWidth: showIcon ? iconLabel.implicitWidth : 0
    readonly property real naturalWidth: iconWidth
        + (showIcon && showText ? contentRow.spacing : 0)
        + (showText ? textMetrics.advanceWidth : 0)

    signal clicked

    implicitWidth: Theme.pxCeil(Math.max(height, naturalWidth + Theme.px(20, dpr)), dpr)
    implicitHeight: Theme.px(Theme.scale(28), dpr)

    TextMetrics {
        id: textMetrics
        font.family: Theme.font
        font.pixelSize: root.fontSize
        font.bold: root.active || root.primary || root.urgent
        text: root.text
    }
    color: area.pressed ? Theme.alpha(tone, 0.24)
        : hot ? Theme.alpha(tone, 0.14)
        : primary ? Theme.alpha(Theme.accent, 0.18)
        : urgent ? Theme.alpha(Theme.error, 0.14)
        : active ? Theme.selectedFill
        : Theme.normalFill
    border.width: 1
    border.color: primary ? Theme.accent
        : urgent ? Theme.error
        : hot ? Theme.alpha(tone, 0.45)
        : active ? Theme.alpha(Theme.fg, 0.45)
        : Theme.normalBorder

    Behavior on color {
        ColorAnimation {
            duration: Theme.animNormal
        }
    }

    Row {
        id: contentRow
        x: Theme.center(parent.width, width, root.dpr)
        y: Theme.center(parent.height, height, root.dpr)
        width: Math.min(naturalWidth, Math.max(0, root.width - Theme.px(20, root.dpr)))
        spacing: Theme.px(6, dpr)

        Label {
            id: iconLabel
            visible: root.showIcon
            anchors.verticalCenter: parent.verticalCenter
            text: root.icon
            font.pixelSize: root.fontSize + 2
            color: root.tone
        }

        Label {
            visible: root.showText
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(textMetrics.advanceWidth, Math.max(0, contentRow.width - root.iconWidth - (root.showIcon ? contentRow.spacing : 0)))
            text: root.text
            elide: Text.ElideRight
            font.pixelSize: root.fontSize
            font.bold: root.active || root.primary || root.urgent
            color: root.tone
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}
