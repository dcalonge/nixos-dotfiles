//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    // Every popup, by the name `Ui.toggle` takes: its file and where it opens.
    // Panels drop down under the bar (device panels on the right); pickers and
    // the polkit prompt sit in the middle.
    readonly property var popups: ({
            wifi: ["WifiPanel.qml", "right"],
            bluetooth: ["BluetoothPanel.qml", "right"],
            audio: ["AudioPanel.qml", "right"],
            power: ["PowerPanel.qml", "right"],
            weather: ["WeatherPanel.qml", "top"],
            updates: ["UpdatesPanel.qml", "top"],
            wallpaper: ["WallpaperPanel.qml", "top"],
            displays: ["DisplaysPanel.qml", "top"],
            apps: ["AppsMenu.qml", "middle"],
            clipboard: ["ClipboardMenu.qml", "middle"],
            emoji: ["EmojiMenu.qml", "middle"],
            polkit: ["PolkitPanel.qml", "middle"]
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
                    fillMode: Image.PreserveAspectCrop
                    cache: false
                    asynchronous: true
                }
            }
        }
    }

    Notifications {}

    // `qs ipc call ui toggle <name>`, bound to keys in mango.nix
    IpcHandler {
        target: "ui"

        function toggle(name: string): void {
            Ui.toggle(name);
        }
    }

    // The open popup, on the focused screen. It leaves the bar uncovered, so
    // its buttons keep switching popups. Escape or a click outside closes it.
    PanelWindow {
        id: popup

        readonly property var current: root.popups[Ui.open] ?? null

        visible: current !== null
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

            // Keeps clicks inside from closing it
            MouseArea {
                anchors.fill: parent
            }

            Loader {
                id: content
                x: Theme.border
                y: Theme.border
                focus: true
                source: popup.current?.[0] ?? ""
                // Keys the popup didn't take: ? for a panel's key list, Escape to close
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
