pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import qs.services
import qs.widgets

Scope {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null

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

    PwObjectTracker {
        objects: [root.sink, root.source]
    }

    Timer {
        id: hide
        interval: 1200
        onTriggered: root.opened = false
    }

    PanelWindow {
        id: osdWindow

        visible: root.opened || card.opacity > 0.01
        anchors.bottom: true
        margins.bottom: 68
        exclusiveZone: 0
        implicitWidth: Math.max(120, Math.ceil(card.width))
        implicitHeight: Math.max(56, Math.ceil(card.height))
        color: "transparent"
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "qs-osd"

        Rectangle {
            id: card

            readonly property int pad: 16
            readonly property int gap: 14
            readonly property int barWidth: 148

            anchors.centerIn: parent
            width: 2 * Theme.border + 2 * pad + osdRow.implicitWidth
            height: 2 * Theme.border + 2 * pad + 28
            color: Theme.alpha(Theme.bg, 0.97)
            border.color: Theme.accent
            border.width: Theme.border
            opacity: root.opened ? 1 : 0
            scale: root.opened ? 1 : 0.96

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.animNormal
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on scale {
                NumberAnimation {
                    duration: Theme.animNormal
                    easing.type: Easing.Bezier
                    easing.bezierCurve: Theme.easeOut
                }
            }

            Row {
                id: osdRow
                anchors.centerIn: parent
                spacing: root.hasProgress ? card.gap : 10

                Glyph {
                    width: 28
                    height: 28
                    text: root.osdIcon
                    pixelSize: Theme.fontDisplay
                    color: Theme.fg
                }

                Rectangle {
                    visible: root.hasProgress
                    anchors.verticalCenter: parent.verticalCenter
                    width: card.barWidth
                    height: 6
                    radius: 3
                    color: Theme.alpha(Theme.fg, 0.25)

                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, root.osdValue / 100))
                        height: parent.height
                        radius: parent.radius
                        color: root.osdValue > 100 ? Theme.warning : Theme.accent

                        Behavior on width {
                            enabled: root.opened
                            NumberAnimation {
                                duration: Theme.animNormal
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                Label {
                    visible: root.hasProgress
                    width: 44
                    height: 28
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(root.osdValue) + "%"
                    font.pixelSize: Theme.fontTitle
                    font.bold: true
                }

                Label {
                    visible: !root.hasProgress && root.osdText !== ""
                    height: 28
                    width: Math.min(implicitWidth, 240)
                    elide: Text.ElideRight
                    text: root.osdText
                    font.pixelSize: Theme.fontTitle
                    font.bold: true
                }
            }
        }
    }

    IpcHandler {
        target: "keys"

        function volume(action: string): void {
            const audio = root.sink?.audio;
            if (!audio)
                return;
            if (action === "mute")
                audio.muted = !audio.muted;
            else
                Theme.nudgeVolume(audio, action === "up" ? 1 : -1);
            root.show(Theme.volumeIcon(audio, root.sink), audio.muted ? -1 : audio.volume * 100, audio.muted ? "Muted" : "");
        }

        function mic(): void {
            const audio = root.source?.audio;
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
            Ui.exec(["bash", "-c", "mmsg dispatch switch_keyboard_layout >/dev/null && sleep 0.1 && mmsg get keyboardlayout"], text => {
                const lines = text.trim().split("\n").filter(l => l);
                const last = lines[lines.length - 1] ?? "";
                try {
                    const data = JSON.parse(last);
                    const name = data.layout || data.keyboardlayout || "";
                    if (name)
                        root.show("󰌌", -1, name);
                } catch (e) {
                    if (last)
                        root.show("󰌌", -1, last);
                }
            });
        }

        function media(action: string): void {
            const player = root.player;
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
