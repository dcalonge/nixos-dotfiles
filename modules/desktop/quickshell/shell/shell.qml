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

    PanelWindow {
        id: popup

        readonly property var current: root.popups[Ui.open] ?? null
        readonly property string place: current?.[1] ?? "middle"
        readonly property bool isOverlay: place === "overlay"
        readonly property bool isCentered: place === "middle"

        visible: current !== null
        onVisibleChanged: {
            if (!visible) {
                card.shown = 0;
                collect.restart();
            }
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
            id: card

            property real shown: 0

            NumberAnimation {
                id: enterAnim
                target: card
                property: "shown"
                from: 0
                to: 1
                duration: Theme.animSlow
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.easeOut
            }

            x: popup.isOverlay ? 0 : popup.place === "right" ? parent.width - width - Theme.gapsOut : Math.round((parent.width - width) / 2)
            y: popup.isOverlay ? 0 : popup.isCentered ? Math.max(Theme.gapsOut, Math.round((parent.height - height) / 2)) : Theme.gapsOut
            width: popup.isOverlay ? parent.width : Math.min(parent.width - 2 * Theme.gapsOut, content.width + 2 * Theme.border)
            height: popup.isOverlay ? parent.height : Math.min(parent.height - 2 * Theme.gapsOut, content.height + 2 * Theme.border)
            opacity: shown
            scale: popup.isOverlay ? 1 : (0.97 + 0.03 * shown)
            transformOrigin: popup.isCentered ? Item.Center : Item.Top

            Rectangle {
                visible: !popup.isOverlay
                anchors.fill: parent
                color: Theme.bg
                border.color: Theme.accent
                border.width: Theme.border
            }

            MouseArea {
                visible: !popup.isOverlay
                anchors.fill: parent
            }

            Loader {
                id: content
                x: popup.isOverlay ? 0 : Theme.border
                y: popup.isOverlay ? 0 : Theme.border
                width: popup.isOverlay ? parent.width : undefined
                height: popup.isOverlay ? parent.height : undefined
                focus: true
                source: popup.current?.[0] ?? ""
                onLoaded: enterAnim.restart()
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

    PanelWindow {
        visible: Ui.polkitActive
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
                active: Ui.polkitActive
                source: "panels/PolkitPanel.qml"
                Keys.onEscapePressed: if (Ui.polkitFlow && !Ui.polkitFlow.isCompleted)
                    Ui.polkitFlow.cancelAuthenticationRequest()
            }
        }
    }
}
