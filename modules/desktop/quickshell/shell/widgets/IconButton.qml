import QtQuick
import qs.services

Item {
    id: root

    property string icon: ""
    property string tip: ""
    property bool urgent: false
    property bool active: false
    property int fontSize: Theme.fontHeading
    property int size: Theme.scale(24)
    readonly property bool hot: area.containsMouse && enabled
    readonly property color fgColor: !enabled ? Theme.alpha(Theme.dim, 0.4)
        : urgent ? (hot ? Theme.error : Theme.alpha(Theme.error, 0.72))
        : active ? Theme.accent
        : hot ? Theme.fg
        : Theme.dim

    signal clicked

    implicitWidth: size
    implicitHeight: size
    scale: area.pressed ? 0.92 : 1

    Behavior on scale {
        NumberAnimation {
            duration: Theme.animNormal
            easing.type: Easing.Bezier
            easing.bezierCurve: Theme.easeOut
        }
    }

    Glyph {
        anchors.fill: parent
        text: root.icon
        pixelSize: root.fontSize
        color: root.fgColor

        Behavior on color {
            ColorAnimation {
                duration: Theme.animFast
            }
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

    Loader {
        active: root.tip !== "" && area.containsMouse

        sourceComponent: Tooltip {
            target: root
            text: root.tip
            shown: true
            inPopup: true
        }
    }
}
