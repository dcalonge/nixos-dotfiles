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

    signal clicked

    implicitWidth: Theme.pxCeil(Math.max(height, contentRow.implicitWidth + 20), dpr)
    implicitHeight: Theme.px(Theme.scale(28), dpr)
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
        spacing: Theme.px(6, root.dpr)
        scale: area.pressed ? 0.96 : 1

        Behavior on scale {
            NumberAnimation {
                duration: Theme.animNormal
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.easeOut
            }
        }

        Label {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.icon
            font.pixelSize: root.fontSize + 2
            color: root.tone
        }

        Label {
            visible: root.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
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
