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

    property var osd: null

    function show(icon, value, text) {
        osd = {
            icon,
            value: value ?? -1,
            text: text ?? ""
        };
        hide.restart();
    }

    PwObjectTracker {
        objects: [root.sink, root.source]
    }

    Timer {
        id: hide
        interval: 1000
        onTriggered: root.osd = null
    }

    PanelWindow {
        visible: root.osd !== null
        anchors.bottom: true
        margins.bottom: 80
        exclusiveZone: 0
        implicitWidth: 300
        implicitHeight: 48
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-osd"

        Rectangle {
            anchors.fill: parent
            color: Theme.bg
            border.color: Theme.accent
            border.width: Theme.border

            Row {
                readonly property real value: root.osd?.value ?? -1

                anchors {
                    fill: parent
                    leftMargin: Theme.pad
                    rightMargin: Theme.pad
                }
                spacing: Theme.pad

                Label {
                    width: 28
                    height: parent.height
                    horizontalAlignment: Text.AlignHCenter
                    text: root.osd?.icon ?? ""
                    font.pixelSize: 22
                    color: Theme.accent
                }

                Rectangle {
                    visible: parent.value >= 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 28 - 44 - 2 * parent.spacing
                    height: 4
                    color: Theme.sel

                    Rectangle {
                        width: parent.width * Math.min((root.osd?.value ?? 0) / 100, 1)
                        height: parent.height
                        color: Theme.accent
                    }
                }

                Label {
                    visible: parent.value >= 0
                    width: 44
                    height: parent.height
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(parent.value) + "%"
                }

                Label {
                    visible: parent.value < 0
                    height: parent.height
                    text: root.osd?.text ?? ""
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
            root.show(Theme.volumeIcon(audio), audio.muted ? -1 : audio.volume * 100, audio.muted ? "Muted" : "");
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
            root.show(Theme.brightnessIcon(Brightness.percent), Brightness.percent);
        }

        function keyboardBacklight(action: string): void {
            Ui.exec(["brightnessctl", "-m", "--device=*::kbd_backlight", "set", action === "up" ? "+1" : "1-"], text => {
                const percent = parseInt(text.split(",")[3]);
                if (!isNaN(percent))
                    root.show("󰥻", percent);
            });
        }

        function capsLock(): void {
            Ui.exec(["bash", "-c", "sleep 0.2; cat /sys/class/leds/input*::capslock/brightness"], text => {
                const on = text.includes("1");
                root.show(on ? "󰬈" : "󰯫", -1, on ? "Caps Lock on" : "Caps Lock off");
            });
        }

        function layout(): void {
            Ui.exec(["bash", "-c", "mmsg dispatch switch_keyboard_layout && sleep 0.1 && mmsg get keyboardlayout"], text => {
                try {
                    root.show("󰌌", -1, JSON.parse(text).layout);
                } catch (e) {}
            });
        }

        function media(action: string): void {
            const player = root.player;
            if (action === "next" && player?.canGoNext)
                player.next();
            else if (action === "previous" && player?.canGoPrevious)
                player.previous();
            else if (action === "play-pause" && player?.canTogglePlaying)
                player.togglePlaying();
        }
    }
}
