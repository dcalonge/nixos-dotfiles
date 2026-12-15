pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.widgets

Panel {
    id: root

    property int selected: 0
    readonly property var options: Ui.power

    function run(index) {
        Ui.close();
        Ui.run(options[index]);
    }

    icon: "󰐥"
    title: "Session"
    meta: "Power & lock"
    width: Theme.scale(420)
    keys: [["←→ / h l", "select"], ["Enter / Space", "run"]].concat(Ui.back ? [["Backspace", "back"]] : [])
    actions: IconButton {
        visible: !!Ui.back
        icon: "←"
        tip: "Back"
        onClicked: Ui.pop()
    }
    Keys.onPressed: event => event.accepted = handleKey(event)

    function handleKey(event) {
        const [dx] = Theme.direction(event);
        if (dx)
            selected = (selected + dx + options.length) % options.length;
        else if (Theme.activates(event))
            run(selected);
        else if (event.key === Qt.Key_Backspace && Ui.back)
            Ui.pop();
        else
            return false;
        return true;
    }

    Row {
        width: parent.width
        spacing: 6

        Repeater {
            model: root.options

            Rectangle {
                id: option

                required property var modelData
                required property int index
                readonly property bool selected: root.selected === index
                readonly property bool destructive: index >= 3

                width: (parent.width - 4 * 6) / 5
                height: Theme.scale(76)
                color: selected ? (destructive ? Theme.errorFill : Theme.selectedFill) : Theme.normalFill
                border.color: selected ? (destructive ? Theme.error : Theme.accent) : Theme.normalBorder
                border.width: 1

                Behavior on color {
                    ColorAnimation {
                        duration: Theme.animFast
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 6
                    scale: area.pressed ? 0.95 : 1

                    Behavior on scale {
                        NumberAnimation {
                            duration: Theme.animNormal
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Theme.easeOut
                        }
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: option.modelData.icon
                        font.pixelSize: Theme.scale(22)
                        color: option.selected ? (option.destructive ? Theme.error : Theme.accent) : Theme.fg
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: option.modelData.text
                        font.pixelSize: Theme.fontCaption
                        font.bold: option.selected
                        color: option.selected ? Theme.fg : Theme.dim
                    }
                }

                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.selected = option.index
                    onClicked: root.run(option.index)
                }
            }
        }
    }
}
