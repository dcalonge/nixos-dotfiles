import QtQuick

// Lock, log out, suspend, reboot, power off. Click one, or move with
// Left/Right or h/l and press Space or Enter.
Panel {
    id: root

    property int selected: 0
    readonly property var options: [
        {
            icon: "󰌾",
            text: "Lock",
            command: ["gtklock", "-d"]
        },
        {
            icon: "󰍃",
            text: "Log out",
            command: ["loginctl", "terminate-user", ""]
        },
        {
            icon: "󰒲",
            text: "Suspend",
            command: ["systemctl", "suspend"]
        },
        {
            icon: "󰜉",
            text: "Reboot",
            command: ["systemctl", "reboot"]
        },
        {
            icon: "󰐥",
            text: "Power off",
            command: ["systemctl", "poweroff"]
        }
    ]

    function run(index) {
        Ui.close();
        Ui.launch(options[index].command);
    }

    icon: "󰐥"
    title: "Power"
    keys: [["←→ / h l", "select"], ["Enter / Space", "run"]]
    Keys.onPressed: event => event.accepted = handleKey(event)

    function handleKey(event) {
        const [dx] = Theme.direction(event);
        if (dx)
            selected = (selected + dx + options.length) % options.length;
        else if (Theme.activates(event))
            run(selected);
        else
            return false;
        return true;
    }

    Row {
        spacing: Theme.pad / 2

        Repeater {
            model: root.options

            Rectangle {
                id: option

                required property var modelData
                required property int index
                readonly property bool selected: root.selected === index

                width: (root.width - 2 * Theme.pad - 4 * Theme.pad / 2) / 5
                height: 72
                color: selected ? Theme.sel : "transparent"
                border.color: selected ? Theme.accent : Theme.sel
                border.width: 1

                Column {
                    anchors.centerIn: parent
                    spacing: 4

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: option.modelData.icon
                        font.pixelSize: 22
                        color: option.selected ? Theme.accent : Theme.fg
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: option.modelData.text
                        font.pixelSize: Theme.smallSize
                    }
                }

                MouseArea {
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
