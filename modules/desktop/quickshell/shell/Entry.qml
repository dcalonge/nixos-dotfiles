import QtQuick

// One row of a Menu: text on the left; detail, or a level bar, on the right.
Rectangle {
    id: root

    property alias text: label.text
    property string detail
    property real value: -1 // 0..1.5 shows a level bar and percentage
    property bool selected
    readonly property alias hovered: area.containsMouse

    signal clicked(var mouse)
    signal scrolled(int step)

    implicitHeight: Theme.row
    color: selected ? Theme.sel : "transparent"

    Label {
        id: label
        anchors {
            left: parent.left
            right: side.left
            leftMargin: Theme.pad
            rightMargin: Theme.pad
            top: parent.top
            bottom: parent.bottom
        }
        elide: Text.ElideRight
    }

    Row {
        id: side
        anchors {
            right: parent.right
            rightMargin: Theme.pad
            verticalCenter: parent.verticalCenter
        }
        spacing: Theme.pad

        Rectangle {
            visible: root.value >= 0
            anchors.verticalCenter: parent.verticalCenter
            width: 120
            height: 4
            color: root.selected ? Theme.bg : Theme.sel

            Rectangle {
                width: parent.width * Math.min(root.value, 1)
                height: parent.height
                color: Theme.accent
            }
        }

        Label {
            text: root.value >= 0 ? Math.round(root.value * 100) + "%" : root.detail
            color: Theme.dim
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => root.clicked(mouse)
        onWheel: wheel => {
            const step = Theme.wheelStep(wheel);
            if (root.value < 0) {
                wheel.accepted = false;
                return;
            }
            if (step)
                root.scrolled(step);
        }
    }
}
