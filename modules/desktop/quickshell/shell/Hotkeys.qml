pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland
import qs.services
import qs.widgets

Scope {
    id: root

    property bool opened: false
    property string osdIcon: ""
    property real osdValue: -1
    property string osdText: ""

    readonly property bool hasProgress: osdValue >= 0

    function show(icon, value, text) {
        osdIcon = icon ?? "";
        osdValue = value !== undefined && value !== null ? value : -1;
        osdText = text ?? "";
        opened = true;
        hide.restart();
    }

    Connections {
        target: Ui

        function onOsdRequested(icon, value, text) {
            root.show(icon, value, text);
        }
    }

    Timer {
        id: hide
        interval: 1200
        onTriggered: root.opened = false
    }

    LazyLoader {
        active: root.opened
        onActiveChanged: if (!active)
            Ui.collectGarbage()

        PanelWindow {
            id: osdWindow

            readonly property real dpr: devicePixelRatio || 1
            readonly property real borderPx: Theme.px(Theme.border, dpr)

            anchors {
                bottom: true
                left: true
                right: true
            }
            margins.bottom: Theme.surfacePos(52, dpr)
            exclusiveZone: 0
            implicitHeight: Theme.surfaceExtent(Theme.scale(44), dpr)
            color: "transparent"
            mask: Region {}
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.namespace: "qs-osd"

            Rectangle {
                id: card

                width: Theme.pxCeil(Math.min(parent.width, Theme.scale(256), Math.max(Theme.scale(104), 2 * osdWindow.borderPx + Theme.scale(28) + osdRow.implicitWidth)), osdWindow.dpr)
                height: Theme.px(Theme.scale(44), osdWindow.dpr)
                x: Theme.center(parent.width, width, osdWindow.dpr)
                y: Theme.px(parent.height - height, osdWindow.dpr)
                color: Theme.alpha(Theme.bg, 0.97)
                border.color: Theme.accent
                border.width: Theme.border

                Row {
                    id: osdRow
                    x: Theme.center(parent.width, width, osdWindow.dpr)
                    y: Theme.center(parent.height, height, osdWindow.dpr)
                    spacing: Theme.px(10, osdWindow.dpr)

                    Glyph {
                        width: Theme.scale(22)
                        height: Theme.scale(22)
                        text: root.osdIcon
                        pixelSize: Theme.fontIconLarge
                        color: Theme.fg
                    }

                    Rectangle {
                        visible: root.hasProgress
                        anchors.verticalCenter: parent.verticalCenter
                        width: 124
                        height: 5
                        radius: 2.5
                        color: Theme.alpha(Theme.fg, 0.25)

                        Rectangle {
                            width: parent.width * Theme.clamp(root.osdValue / 100, 0, 1)
                            height: parent.height
                            radius: parent.radius
                            color: root.osdValue > 100 ? Theme.warning : Theme.accent

                            Behavior on width {
                                NumberAnimation {
                                    duration: Theme.animNormal
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                    }

                    Label {
                        visible: root.hasProgress
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(Theme.scale(38), implicitWidth)
                        height: Theme.scale(22)
                        horizontalAlignment: Text.AlignRight
                        text: Math.round(root.osdValue) + "%"
                        font.pixelSize: Theme.fontSubtitle
                        font.bold: true
                    }

                    Label {
                        visible: !root.hasProgress && root.osdText !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        height: Theme.scale(22)
                        width: Math.min(implicitWidth, Theme.scale(192))
                        elide: Text.ElideRight
                        text: root.osdText
                        font.pixelSize: Theme.fontSubtitle
                        font.bold: true
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "keys"

        function volume(action: string): void {
            const audio = Ui.sink?.audio;
            if (!audio)
                return;
            if (action === "mute")
                audio.muted = !audio.muted;
            else
                Theme.nudgeVolume(audio, action === "up" ? 1 : -1);
            root.show(Theme.volumeIcon(audio, Ui.sink), audio.muted ? -1 : audio.volume * 100, audio.muted ? "Muted" : "");
        }

        function mic(): void {
            const audio = Ui.source?.audio;
            if (!audio)
                return;
            audio.muted = !audio.muted;
            root.show(audio.muted ? "󰍭" : "󰍬", -1, audio.muted ? "Mic muted" : "Mic on");
        }

        function brightness(action: string): void {
            if (!Brightness.available)
                return;
            Brightness.change(action === "up" ? 1 : -1);
            root.show(Theme.brightnessIcon(Brightness.percent), Brightness.percent, "");
        }

        function keyboardBacklight(action: string): void {
            Ui.exec(["brightnessctl", "-m", "--device=*::kbd_backlight", "set", action === "up" ? "+1" : "1-"], text => {
                const percent = parseInt(text.split(",")[3]);
                if (!isNaN(percent))
                    root.show("󰥻", percent, "");
            });
        }

        function capsLock(): void {
            Ui.exec(["bash", "-c", "sleep 0.2; cat /sys/class/leds/input*::capslock/brightness 2>/dev/null"], text => {
                const on = text.includes("1");
                root.show(on ? "󰬈" : "󰯫", -1, on ? "Caps Lock on" : "Caps Lock off");
            });
        }

        function numLock(): void {
            Ui.exec(["bash", "-c", "sleep 0.2; cat /sys/class/leds/input*::numlock/brightness 2>/dev/null"], text => {
                const on = text.includes("1");
                root.show(on ? "󰎤" : "󰎦", -1, on ? "Num Lock on" : "Num Lock off");
            });
        }

        function layout(): void {
            Ui.exec(["bash", "-c", "umbriel msg keyboard-layout-next >/dev/null && umbriel keyboard-layouts --json"], text => {
                try {
                    const data = JSON.parse(text);
                    const name = data.names?.[data.current_index] || "";
                    if (name)
                        root.show("󰌌", -1, name);
                } catch (e) {}
            });
        }

        function media(action: string): void {
            const player = Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null;
            if (!player)
                return;
            if (action === "next" && player.canGoNext) {
                player.next();
                root.show("󰒭", -1, "Next track");
            } else if (action === "previous" && player.canGoPrevious) {
                player.previous();
                root.show("󰒮", -1, "Previous track");
            } else if (action === "play-pause" && player.canTogglePlaying) {
                const willPlay = !player.isPlaying;
                player.togglePlaying();
                root.show(willPlay ? "󰐊" : "󰏤", -1, player.trackTitle || (willPlay ? "Playing" : "Paused"));
            }
        }
    }
}
