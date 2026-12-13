pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services

ShellRoot {
    id: root

    readonly property var popups: ({
            wifi: ["panels/WifiPanel.qml", "right"],
            bluetooth: ["panels/BluetoothPanel.qml", "right"],
            audio: ["panels/AudioPanel.qml", "right"],
            power: ["panels/PowerPanel.qml", "right"],
            system: ["panels/SystemPanel.qml", "right"],
            displays: ["panels/DisplaysPanel.qml", "right"],
            tray: ["panels/TrayPanel.qml", "right-bare"],
            clock: ["panels/ClockPanel.qml", "top"],
            weather: ["panels/WeatherPanel.qml", "top"],
            updates: ["panels/UpdatesPanel.qml", "top"],
            wallpaper: ["panels/WallpaperPanel.qml", "overlay"],
            apps: ["panels/AppsMenu.qml", "middle"],
            clipboard: ["panels/ClipboardMenu.qml", "middle"],
            emoji: ["panels/EmojiMenu.qml", "middle"]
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

    IpcHandler {
        target: "ui"

        function toggle(name: string): void {
            Ui.toggle(name);
        }

        function close(): void {
            Ui.close();
        }
    }

    LazyLoader {
        active: (root.popups[Ui.open] ?? null) !== null
        onActiveChanged: if (!active)
            collect.restart()

        PanelWindow {
            id: popup

            readonly property var current: root.popups[Ui.open] ?? null
            property var activePopup: null
            property real activeAnchorX: -1
            readonly property string place: activePopup?.[1] ?? ""
            readonly property bool isOverlay: place === "overlay"
            readonly property bool isCentered: place === "middle"
            readonly property bool isRight: place === "right" || place === "right-bare"
            readonly property bool hasFrame: !isOverlay && place !== "right-bare"

            Component.onCompleted: if (current) {
                activePopup = current;
                activeAnchorX = Ui.anchorX;
            }
            onCurrentChanged: if (current) {
                activePopup = current;
                activeAnchorX = Ui.anchorX;
            }

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusiveZone: 0
            color: isOverlay ? Qt.rgba(0, 0, 0, 0.72) : isCentered ? Theme.alpha(Theme.bg, 0.55) : "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.namespace: "qs-popup"

            MouseArea {
                anchors.fill: parent
                onClicked: Ui.close()
            }

            Item {
                x: popup.isOverlay ? 0
                    : !popup.isCentered && popup.activeAnchorX >= 0 ? Math.max(Theme.gapsOut, Math.min(parent.width - width - Theme.gapsOut, Math.round(popup.activeAnchorX - width / 2)))
                    : popup.isRight ? parent.width - width - Theme.gapsOut
                    : Math.round((parent.width - width) / 2)
                y: popup.isOverlay ? 0 : popup.isCentered ? Math.max(Theme.gapsOut, Math.round((parent.height - height) / 2)) : Theme.gapsOut
                width: popup.isOverlay ? parent.width : Math.min(parent.width - 2 * Theme.gapsOut, content.width + (popup.hasFrame ? 2 * Theme.border : 0))
                height: popup.isOverlay ? parent.height : Math.min(parent.height - 2 * Theme.gapsOut, content.height + (popup.hasFrame ? 2 * Theme.border : 0))

                Rectangle {
                    visible: popup.hasFrame
                    anchors.fill: parent
                    color: Theme.bg
                    border.color: Theme.accent
                    border.width: Theme.border
                }

                MouseArea {
                    visible: popup.hasFrame
                    anchors.fill: parent
                }

                Loader {
                    id: content
                    x: popup.hasFrame ? Theme.border : 0
                    y: popup.hasFrame ? Theme.border : 0
                    width: popup.isOverlay ? parent.width : undefined
                    height: popup.isOverlay ? parent.height : undefined
                    focus: true
                    source: popup.activePopup?.[0] ?? ""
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

    LazyLoader {
        active: Ui.polkitActive
        onActiveChanged: if (!active)
            collect.restart()

        PanelWindow {
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusiveZone: 0
            color: Theme.alpha(Theme.bg, 0.55)
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.namespace: "qs-polkit"

            MouseArea {
                anchors.fill: parent
                onClicked: if (Ui.polkitFlow && !Ui.polkitFlow.isCompleted)
                    Ui.polkitFlow.cancelAuthenticationRequest()
            }

            Rectangle {
                anchors.centerIn: parent
                width: polkitLoader.width + 2 * Theme.border
                height: polkitLoader.height + 2 * Theme.border
                color: Theme.bg
                border.color: Theme.accent
                border.width: Theme.border

                MouseArea {
                    anchors.fill: parent
                }

                Loader {
                    id: polkitLoader
                    x: Theme.border
                    y: Theme.border
                    focus: true
                    source: "panels/PolkitPanel.qml"
                    Keys.onEscapePressed: if (Ui.polkitFlow && !Ui.polkitFlow.isCompleted)
                        Ui.polkitFlow.cancelAuthenticationRequest()
                }
            }
        }
    }
}
