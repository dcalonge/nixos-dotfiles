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
    title: "Updates"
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
        Action {
            visible: !Updates.busy
            flat: true
            text: "󰑓"
            onClicked: Updates.refresh()
        }
    ]

    Component.onCompleted: Updates.refresh()

    Label {
        visible: Updates.entries.length === 0
        text: Updates.busy ? "Checking…" : "Everything is up to date"
        color: Theme.dim
    }

    ScrollList {
        maxHeight: 240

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

    Action {
        visible: Updates.entries.length > 0
        width: parent.width
        primary: true
        text: "Update"
        onClicked: root.update()
    }
}
