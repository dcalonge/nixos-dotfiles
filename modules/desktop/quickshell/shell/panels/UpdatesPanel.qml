pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.widgets

Panel {
    id: root

    function update() {
        Ui.launch(["updater"]);
        Ui.close();
    }

    icon: "󰏕"
    iconColor: Updates.entries.length > 0 ? Theme.accent : Theme.fg
    title: "Updates"
    meta: Updates.busy ? "Checking…" : Updates.entries.length > 0 ? Updates.entries.length + " available" : "System up to date"
    width: 390
    keys: [["Space / Enter / u", "update"], ["r", "check again"]]
    Keys.onPressed: event => event.accepted = handleKey(event)

    function handleKey(event) {
        if ((Theme.activates(event) || event.key === Qt.Key_U) && Updates.entries.length)
            update();
        else if (event.key === Qt.Key_R)
            Updates.refresh();
        else
            return false;
        return true;
    }

    actions: [
        Spinner {
            anchors.verticalCenter: parent.verticalCenter
            running: Updates.busy
        },
        IconButton {
            visible: !Updates.busy
            anchors.verticalCenter: parent.verticalCenter
            icon: "󰑓"
            tip: "Check for updates"
            onClicked: Updates.refresh()
        }
    ]

    Component.onCompleted: Updates.refresh()

    Label {
        visible: Updates.entries.length === 0
        text: Updates.busy ? "Checking flake inputs & Flatpaks…" : "Everything is up to date"
        color: Theme.dim
        font.pixelSize: Theme.smallSize
    }

    ScrollList {
        visible: Updates.entries.length > 0
        maxHeight: 260

        Column {
            width: parent.width
            spacing: 2

            Repeater {
                model: Updates.entries

                Tile {
                    required property string modelData
                    readonly property bool flatpak: modelData.startsWith("flatpak")

                    width: parent.width
                    clickable: false
                    icon: flatpak ? "󰏖" : "󱄅"
                    text: modelData.slice(modelData.indexOf(": ") + 2)
                    detail: flatpak ? "Flatpak" : "Flake input"
                }
            }
        }
    }

    Action {
        visible: Updates.entries.length > 0
        width: parent.width
        height: 34
        primary: true
        icon: "󰏕"
        text: "Install updates"
        onClicked: root.update()
    }
}
