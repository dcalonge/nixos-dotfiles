import QtQuick
import Quickshell
import qs.services

Item {
    id: root

    property bool checked: false
    property bool compact: false
    property string tip: ""

    readonly property real dpr: QsWindow.window?.devicePixelRatio ?? 1
    readonly property int trackHeight: compact ? 15 : 20
    readonly property int trackWidth: Math.round(trackHeight * 1.9)
    readonly property real trackWidthPx: Theme.px(trackWidth, dpr)
    readonly property real trackHeightPx: Theme.px(trackHeight, dpr)
    readonly property real knobInset: Theme.px(3, dpr)
    readonly property real knobSize: Math.max(Theme.px(6, dpr), trackHeightPx - knobInset * 2)

    signal toggled

    implicitWidth: Theme.px(trackWidth + 6, dpr)
    implicitHeight: Theme.px(trackHeight + 6, dpr)

    Rectangle {
        anchors.fill: parent
        visible: area.containsMouse
        color: "transparent"
        border.width: 1
        border.color: Theme.hoverBorder
    }

    Rectangle {
        id: track
        width: root.trackWidthPx
        height: root.trackHeightPx
        x: Theme.px((parent.width - width) / 2, root.dpr)
        y: Theme.px((parent.height - height) / 2, root.dpr)
        color: root.checked ? Theme.selectedFill : Theme.normalFill
        border.width: 1
        border.color: root.checked ? Theme.accent : Theme.normalBorder

        Behavior on color {
            ColorAnimation {
                duration: Theme.animNormal
            }
        }

        Behavior on border.color {
            ColorAnimation {
                duration: Theme.animNormal
            }
        }

        Rectangle {
            width: root.knobSize
            height: root.knobSize
            x: root.checked ? track.width - width - root.knobInset : root.knobInset
            y: root.knobInset
            color: root.checked ? Theme.accent : Theme.dim

            Behavior on x {
                NumberAnimation {
                    duration: Theme.animNormal
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on color {
                ColorAnimation {
                    duration: Theme.animNormal
                }
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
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
