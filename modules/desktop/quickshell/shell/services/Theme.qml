pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

Singleton {
    readonly property color bg: colors.bg
    readonly property color fg: colors.fg
    readonly property color dim: colors.dim
    readonly property color sel: colors.sel
    readonly property color accent: colors.accent
    readonly property color error: colors.error

    readonly property string font: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 13
    readonly property int border: 1
    readonly property int pad: 12
    readonly property int row: 32
    readonly property int menuWidth: 500
    readonly property int panelWidth: 380
    readonly property int barHeight: 24
    readonly property int barSpacing: 18
    readonly property int smallSize: 11

    readonly property real maxVolume: 1.5

    function level(icons, fraction) {
        return icons[Math.max(0, Math.min(icons.length - 1, Math.floor(fraction * icons.length)))];
    }

    function iconPath(icon) {
        if (!icon)
            return "";
        if (icon.startsWith("/"))
            return "file://" + icon;
        if (icon.includes("://"))
            return icon;
        return Quickshell.iconPath(icon, true);
    }

    function wifiOpen(n) {
        return n.security === WifiSecurityType.Open || n.security === WifiSecurityType.Owe;
    }

    function wifiIcon(n) {
        return level(wifiOpen(n) ? ["󰤯", "󰤟", "󰤢", "󰤥", "󰤨"] : ["󰤬", "󰤡", "󰤤", "󰤧", "󰤪"], n.signalStrength);
    }

    function batteryIcon(charge, charging, pluggedIn) {
        if (pluggedIn && !charging)
            return "󰚥";
        if (charge <= 0.1 && !charging)
            return "󰂃";
        return level(charging ? ["󰢟", "󰢜", "󰂆", "󰂇", "󰂈", "󰢝", "󰂉", "󰢞", "󰂊", "󰂋", "󰂅"] : ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"], charge);
    }

    function wheelStep(wheel) {
        if (wheel.angleDelta.y === 0)
            return 0;
        return (wheel.angleDelta.y > 0) !== wheel.inverted ? 1 : -1;
    }

    function volumeIcon(audio) {
        return !audio || audio.muted ? "󰖁" : level(["󰕿", "󰖀", "󰕾"], audio.volume);
    }

    function brightnessIcon(percent) {
        return level(["󰃞", "󰃝", "󰃟", "󰃠"], percent / 100);
    }

    function nudgeVolume(audio, step) {
        audio.volume = Math.max(0, Math.min(maxVolume, audio.volume + step * 0.05));
    }

    function direction(event) {
        return ({
                [Qt.Key_Left]: [-1, 0],
                [Qt.Key_H]: [-1, 0],
                [Qt.Key_Right]: [1, 0],
                [Qt.Key_L]: [1, 0],
                [Qt.Key_Up]: [0, -1],
                [Qt.Key_K]: [0, -1],
                [Qt.Key_Down]: [0, 1],
                [Qt.Key_J]: [0, 1]
            })[event.key] ?? [0, 0];
    }

    function activates(event) {
        return [Qt.Key_Space, Qt.Key_Return, Qt.Key_Enter].includes(event.key);
    }

    function pick(list, current, step) {
        const i = list.indexOf(current);
        return list[Math.max(0, Math.min(list.length - 1, i < 0 ? 0 : i + step))] ?? null;
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/colors.json"
        watchChanges: true
        onFileChanged: reload()

        JsonAdapter {
            id: colors
            property string bg: "#1a120d"
            property string fg: "#f0dfd7"
            property string dim: "#d7c2b8"
            property string sel: "#52443c"
            property string accent: "#ffb68d"
            property string error: "#ffb4ab"
        }
    }
}
