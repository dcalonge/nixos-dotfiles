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
            monitor: ["panels/SystemMonitorPanel.qml", "right"],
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

    function popupBackdrop(place) {
        return place === "overlay" ? Qt.rgba(0, 0, 0, 0.72) : place === "middle" ? Theme.alpha(Theme.bg, 0.55) : "transparent";
    }

    Component.onCompleted: void Wallpaper.path

    Variants {
        model: Quickshell.screens

        Bar {
            required property var modelData

            screen: modelData
        }
    }

    Notifications {}

    ReloadPopup {}

    Lock {}

    Hotkeys {}

    NightLight {}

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
            Ui.collectGarbage()

        PanelWindow {
            id: popup

            readonly property real dpr: devicePixelRatio || 1
            readonly property real topInset: Theme.barExtent(dpr)
            readonly property real borderPx: Theme.px(Theme.border, dpr)
            readonly property real gapPx: Theme.px(Theme.gapsOut, dpr)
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
            exclusionMode: ExclusionMode.Ignore
            color: root.popupBackdrop(popup.place)
            mask: Region {
                y: popup.topInset
                width: popup.width
                height: popup.height - popup.topInset
            }
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.namespace: "qs-popup"

            MouseArea {
                anchors.fill: parent
                onClicked: Ui.close()
            }

            Item {
                x: popup.isOverlay ? 0
                    : !popup.isCentered && popup.activeAnchorX >= 0 ? Theme.px(Theme.clamp(popup.activeAnchorX - width / 2, popup.gapPx, parent.width - width - popup.gapPx), popup.dpr)
                    : popup.isRight ? Theme.px(parent.width - width - popup.gapPx, popup.dpr)
                    : Theme.center(parent.width, width, popup.dpr)
                y: popup.isOverlay ? popup.topInset : Theme.px(popup.topInset + (popup.isCentered ? Math.max(popup.gapPx, (parent.height - popup.topInset - height) / 2) : popup.gapPx), popup.dpr)
                width: popup.isOverlay ? parent.width : Theme.pxCeil(Math.min(parent.width - 2 * popup.gapPx, content.width + (popup.hasFrame ? 2 * popup.borderPx : 0)), popup.dpr)
                height: popup.isOverlay ? parent.height - popup.topInset : Theme.pxCeil(Math.min(parent.height - popup.topInset - 2 * popup.gapPx, content.height + (popup.hasFrame ? 2 * popup.borderPx : 0)), popup.dpr)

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
                    x: popup.hasFrame ? popup.borderPx : 0
                    y: popup.hasFrame ? popup.borderPx : 0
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
            Ui.collectGarbage()

        PanelWindow {
            id: polkitWindow

            readonly property real dpr: devicePixelRatio || 1
            readonly property real topInset: Theme.barExtent(dpr)
            readonly property real borderPx: Theme.px(Theme.border, dpr)

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: root.popupBackdrop("middle")
            mask: Region {
                y: polkitWindow.topInset
                width: polkitWindow.width
                height: polkitWindow.height - polkitWindow.topInset
            }
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.namespace: "qs-polkit"

            MouseArea {
                anchors.fill: parent
                onClicked: if (Ui.polkitFlow && !Ui.polkitFlow.isCompleted)
                    Ui.polkitFlow.cancelAuthenticationRequest()
            }

            Rectangle {
                x: Theme.center(parent.width, width, polkitWindow.dpr)
                y: Theme.px(polkitWindow.topInset + Theme.center(parent.height - polkitWindow.topInset, height, polkitWindow.dpr), polkitWindow.dpr)
                width: Theme.pxCeil(polkitLoader.width + 2 * polkitWindow.borderPx, polkitWindow.dpr)
                height: Theme.pxCeil(polkitLoader.height + 2 * polkitWindow.borderPx, polkitWindow.dpr)
                color: Theme.bg
                border.color: Theme.accent
                border.width: Theme.border

                MouseArea {
                    anchors.fill: parent
                }

                Loader {
                    id: polkitLoader
                    x: polkitWindow.borderPx
                    y: polkitWindow.borderPx
                    focus: true
                    source: "panels/PolkitPanel.qml"
                    Keys.onEscapePressed: if (Ui.polkitFlow && !Ui.polkitFlow.isCompleted)
                        Ui.polkitFlow.cancelAuthenticationRequest()
                }
            }
        }
    }
}
