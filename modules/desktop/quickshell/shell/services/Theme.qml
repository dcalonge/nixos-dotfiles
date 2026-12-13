pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

Singleton {
    id: root

    readonly property color bg: colors.bg
    readonly property color fg: colors.fg
    readonly property color dim: colors.dim
    readonly property color accent: colors.accent
    readonly property color error: colors.error
    readonly property color warning: colors.warning

    readonly property color normalFill: alpha(fg, 0.04)
    readonly property color hoverFill: alpha(fg, 0.08)
    readonly property color selectedFill: alpha(fg, 0.16)
    readonly property color errorFill: alpha(error, 0.16)
    readonly property color normalBorder: alpha(fg, 0.32)
    readonly property color hoverBorder: alpha(fg, 0.25)
    readonly property color separator: alpha(fg, 0.12)

    readonly property string font: "JetBrainsMono Nerd Font"
    readonly property int fontCaption: 10
    readonly property int smallSize: 11
    readonly property int fontSize: 12
    readonly property int fontSubtitle: 13
    readonly property int fontTitle: 14
    readonly property int fontHeading: 16
    readonly property int fontDisplay: 24

    readonly property int border: 2
    readonly property int gapsOut: 6
    readonly property int pad: 14
    readonly property int row: 34
    readonly property int heroIconSlot: 28

    readonly property int animFast: 80
    readonly property int animNormal: 140
    readonly property int animSlow: 180
    readonly property var easeOut: [0.23, 1.0, 0.32, 1.0, 1.0, 1.0]

    readonly property real maxVolume: 1.5

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, Math.max(0, Math.min(1, a)));
    }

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

    function wifiIcon(n, showLock) {
        const s = Math.round((n.signalStrength ?? 0) * 100);
        const idx = s >= 60 ? 4 : s >= 50 ? 3 : s >= 40 ? 2 : s >= 15 ? 1 : 0;
        const icons = (!showLock || wifiOpen(n)) ? ["󰤯", "󰤟", "󰤢", "󰤥", "󰤨"] : ["󰤬", "󰤡", "󰤤", "󰤧", "󰤪"];
        return icons[idx];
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

    function isHeadphones(node) {
        if (!node)
            return false;
        const text = ((node.description || "") + " " + (node.name || "")).toLowerCase();
        return /headphone|headset|earbud|airpod|bluez_output|buds/.test(text);
    }

    function volumeIcon(audio, node) {
        if (!audio || audio.muted)
            return "󰖁";
        if (node && isHeadphones(node))
            return "󰋋";
        if (audio.volume >= 0.67)
            return "󰕾";
        if (audio.volume >= 0.34)
            return "󰖀";
        if (audio.volume > 0)
            return "󰕿";
        return "󰖁";
    }

    function brightnessIcon(percent) {
        return level(["󰃞", "󰃝", "󰃟", "󰃠"], percent / 100);
    }

    function nudgeVolume(audio, step) {
        if (!audio)
            return;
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

    function copyText(value) {
        if (!value)
            return;
        Quickshell.execDetached(["wl-copy", "--", String(value)]);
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
            property string accent: "#ffb68d"
            property string error: "#ffb4ab"
            property string warning: "#d6c68e"
        }
    }
}
