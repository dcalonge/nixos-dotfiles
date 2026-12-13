import QtQuick
import qs.services

Item {
    id: root

    property bool checked: false
    property bool compact: false
    property string tip: ""

    readonly property int trackHeight: compact ? 15 : 20
    readonly property int trackWidth: Math.round(trackHeight * 1.9)
    readonly property int knobInset: 3
    readonly property int knobSize: Math.max(6, trackHeight - knobInset * 2)

    signal toggled

    implicitWidth: trackWidth + 6
    implicitHeight: trackHeight + 6

    Rectangle {
        anchors.fill: parent
        visible: area.containsMouse
        color: "transparent"
        border.width: 1
        border.color: Theme.hoverBorder
    }

    Rectangle {
        id: track
        width: root.trackWidth
        height: root.trackHeight
        anchors.centerIn: parent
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
