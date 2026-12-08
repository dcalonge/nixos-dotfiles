pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.services
import qs.widgets

FloatingWindow {
    id: root

    readonly property var pages: [
        {
            id: "wifi",
            icon: "󰤨",
            title: "Wi-Fi",
            source: "WifiPage.qml"
        },
        {
            id: "bluetooth",
            icon: "󰂯",
            title: "Bluetooth",
            source: "../panels/BluetoothPanel.qml"
        },
        {
            id: "audio",
            icon: "󰕾",
            title: "Audio",
            source: "../panels/AudioPanel.qml"
        },
        {
            id: "displays",
            icon: "󰍹",
            title: "Displays",
            source: "../panels/DisplaysPanel.qml"
        },
        {
            id: "power",
            icon: "󰂄",
            title: "Power",
            source: "PowerPage.qml"
        },
        {
            id: "theme",
            icon: "󰏘",
            title: "Theme",
            source: "ThemePage.qml"
        }
    ]
    readonly property var current: pages.find(p => p.id === Ui.settings) ?? pages[0]

    function move(step) {
        Ui.settings = pages[(pages.indexOf(current) + step + pages.length) % pages.length].id;
    }

    title: "Settings"
    implicitWidth: 960
    implicitHeight: 680
    minimumSize: Qt.size(720, 480)
    color: Theme.bg
    onClosed: Ui.settings = ""

    Shortcut {
        sequences: ["Ctrl+Tab", "Ctrl+PgDown"]
        onActivated: root.move(1)
    }

    Shortcut {
        sequences: ["Ctrl+Shift+Tab", "Ctrl+Backtab", "Ctrl+PgUp"]
        onActivated: root.move(-1)
    }

    Column {
        id: sidebar
        width: 200
        height: parent.height
        topPadding: Theme.pad

        Repeater {
            model: root.pages

            Entry {
                required property var modelData

                width: sidebar.width
                text: modelData.icon + "  " + modelData.title
                selected: modelData.id === root.current.id || hovered
                onClicked: Ui.settings = modelData.id
            }
        }
    }

    Rectangle {
        x: sidebar.width
        width: 1
        height: parent.height
        color: Theme.sel
    }

    Flickable {
        id: scroll
        x: sidebar.width + 1
        width: parent.width - x
        height: parent.height
        contentHeight: page.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Loader {
            id: page
            width: scroll.width
            focus: true
            source: root.current.source
            onLoaded: if ("page" in item)
                item.page = true
            Keys.onPressed: event => {
                if (event.text === "?" && item?.keys?.length) {
                    item.toggleHelp();
                    event.accepted = true;
                }
            }
        }
    }
}
