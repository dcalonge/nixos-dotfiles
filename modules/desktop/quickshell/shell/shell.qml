pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.settings

ShellRoot {
    id: root

    readonly property var popups: ({
            wifi: ["panels/WifiPanel.qml", "right"],
            bluetooth: ["panels/BluetoothPanel.qml", "right"],
            audio: ["panels/AudioPanel.qml", "right"],
            power: ["panels/PowerPanel.qml", "right"],
            system: ["panels/SystemPanel.qml", "right"],
            weather: ["panels/WeatherPanel.qml", "top"],
            updates: ["panels/UpdatesPanel.qml", "top"],
            wallpaper: ["panels/WallpaperPanel.qml", "top"],
            displays: ["panels/DisplaysPanel.qml", "right"],
            apps: ["panels/AppsMenu.qml", "middle"],
            clipboard: ["panels/ClipboardMenu.qml", "middle"],
            emoji: ["panels/EmojiMenu.qml", "middle"],
            polkit: ["panels/PolkitPanel.qml", "middle"]
        })

    Variants {
        model: Quickshell.screens

        Scope {
            id: output

            required property var modelData

            Bar {
                screen: output.modelData
            }

            PanelWindow {
                screen: output.modelData
                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }
                exclusionMode: ExclusionMode.Ignore
                color: Theme.bg
                WlrLayershell.layer: WlrLayer.Background
                WlrLayershell.namespace: "qs-wallpaper"

                Image {
                    anchors.fill: parent
                    source: Wallpaper.path ? "file://" + Wallpaper.path : ""
                    sourceSize: Qt.size(width * output.modelData.devicePixelRatio, height * output.modelData.devicePixelRatio)
                    fillMode: Image.PreserveAspectCrop
                    cache: false
                    asynchronous: true
                }
            }
        }
    }

    Notifications {}

    Lock {}

    Hotkeys {}

    NightLight {}

    Timer {
        id: collect
        interval: 1000
        onTriggered: gc()
    }

    // `qs ipc call ui toggle <name>`, bound to keys in mango.nix
    IpcHandler {
        target: "ui"

        function toggle(name: string): void {
            Ui.toggle(name);
        }
    }

    IpcHandler {
        target: "settings"

        function open(): void {
            Ui.settings = Ui.settings || "wifi";
        }

        function page(name: string): void {
            Ui.settings = name;
        }
    }

    LazyLoader {
        active: Ui.settings !== ""
        onActiveChanged: if (!active)
            collect.restart()

        SettingsWindow {}
    }

    // Leaves the bar uncovered, so its buttons keep switching popups
    PanelWindow {
        id: popup

        readonly property var current: root.popups[Ui.open] ?? null

        visible: current !== null
        onVisibleChanged: if (!visible)
            collect.restart()
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "qs-popup"

        MouseArea {
            anchors.fill: parent
            onClicked: Ui.close()
        }

        Rectangle {
            readonly property string place: popup.current?.[1] ?? "middle"

            x: place === "right" ? parent.width - width - Theme.pad / 2 : (parent.width - width) / 2
            y: place === "middle" ? (parent.height - height) / 2 : Theme.pad / 2
            width: content.width + 2 * Theme.border
            height: content.height + 2 * Theme.border
            color: Theme.bg
            border.color: Theme.accent
            border.width: Theme.border

            // Clicks inside mustn't close it
            MouseArea {
                anchors.fill: parent
            }

            Loader {
                id: content
                x: Theme.border
                y: Theme.border
                focus: true
                source: popup.current?.[0] ?? ""
                Keys.onPressed: event => {
                    if (event.text === "?" && item?.keys?.length)
                        item.toggleHelp();
                    else if (event.key === Qt.Key_Escape)
                        Ui.close();
                    else
                        return;
                    event.accepted = true;
                }
            }
        }
    }
}
