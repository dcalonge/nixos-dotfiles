import QtQuick
import qs.services

Rectangle {
    id: root

    property string text: ""
    property string icon: ""
    property bool primary: false
    property bool active: false
    property bool urgent: false
    property int fontSize: Theme.smallSize
    readonly property bool hot: area.containsMouse && enabled
    readonly property color tone: urgent ? Theme.error : primary ? Theme.accent : Theme.fg

    signal clicked

    implicitWidth: Math.max(height, contentRow.implicitWidth + 20)
    implicitHeight: 28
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
    scale: area.pressed ? 0.97 : 1

    Behavior on color {
        ColorAnimation {
            duration: Theme.animNormal
        }
    }

    Behavior on scale {
        NumberAnimation {
            duration: Theme.animNormal
            easing.type: Easing.Bezier
            easing.bezierCurve: Theme.easeOut
        }
    }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6

        Label {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.icon
            font.pixelSize: root.fontSize + 2
            color: root.urgent ? Theme.error : root.primary ? Theme.accent : Theme.fg
        }

        Label {
            visible: root.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            font.pixelSize: root.fontSize
            font.bold: root.active || root.primary || root.urgent
            color: root.urgent ? Theme.error : root.primary ? Theme.accent : Theme.fg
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
