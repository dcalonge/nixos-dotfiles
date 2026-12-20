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
    readonly property int baseFontSize: clamp(Preferences.data.textSize || 12, 9, 20)
    readonly property int fontSize: baseFontSize + 1
    readonly property real fontScale: baseFontSize / 12
    readonly property int fontCaption: scaleText(10)
    readonly property int smallSize: scaleText(11)
    readonly property int fontSubtitle: scaleText(13)
    readonly property int fontTitle: scaleText(14)
    readonly property int fontHeading: scaleText(16)
    readonly property int fontIconLarge: scaleText(18)
    readonly property int fontDisplay: scaleText(24)
    readonly property int fontDisplayLarge: scaleText(28)

    readonly property int border: 2
    readonly property int gapsOut: 4
    readonly property int pad: scale(14)
    readonly property int row: scale(34)
    readonly property int barHeight: scale(28)
    readonly property int heroIconSlot: scale(28)

    readonly property int animFast: 80
    readonly property int animNormal: 140
    readonly property var easeOut: [0.23, 1.0, 0.32, 1.0, 1.0, 1.0]

    readonly property real maxVolume: 1.5

    function scale(n) {
        return Math.max(1, Math.round(n * fontScale));
    }

    function scaleText(n) {
        return Math.max(1, Math.round(n * (baseFontSize + 1) / 12));
    }

    function clamp(value, min, max) {
        return Math.max(min, Math.min(max, value));
    }

    function scrollTo(item) {
        for (let p = item?.parent; p; p = p.parent) {
            if (p.ensureVisible) {
                p.ensureVisible(item);
                return;
            }
        }
    }

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, clamp(a, 0, 1));
    }

    // Smallest whole logical step that maps to an integer physical pixel under
    // Wayland wp_fractional_scale_v1 (which communicates scales in 1/120ths).
    function deviceStep(dpr) {
        const s = dpr > 0 ? dpr : 1;
        let a = Math.round(s * 120);
        let b = 120;
        while (b) {
            const t = a % b;
            a = b;
            b = t;
        }
        return a > 0 ? 120 / a : 1;
    }

    function surfaceExtent(value, dpr) {
        const step = deviceStep(dpr);
        return Math.max(step, Math.ceil(value / step - 0.001) * step);
    }

    function barExtent(dpr) {
        return deviceStep(dpr) <= 5 ? surfaceExtent(barHeight, dpr) : barHeight;
    }

    function surfacePos(value, dpr) {
        const step = deviceStep(dpr);
        return Math.round(value / step) * step;
    }

    function px(value, dpr) {
        const s = dpr > 0 ? dpr : 1;
        return Math.round(value * s) / s;
    }

    function pxCeil(value, dpr) {
        if (value <= 0)
            return 0;
        const s = dpr > 0 ? dpr : 1;
        return Math.ceil(value * s - 0.001) / s;
    }

    function center(outer, inner, dpr) {
        return px((outer - inner) / 2, dpr);
    }

    function hairline(dpr) {
        const s = dpr > 0 ? dpr : 1;
        return 1 / s;
    }

    function textureSize(width, height, dpr) {
        const s = dpr > 0 ? dpr : 1;
        return Qt.size(Math.max(1, Math.ceil(width * s)), Math.max(1, Math.ceil(height * s)));
    }

    // Matches Qt's QQuickPixmap::isScalableImageFormat: Qt multiplies sourceSize
    // by window DPR automatically for image:// providers and SVG/PDF files, but
    // not for raster file:// paths or data: URLs.
    function scalesWithWindow(url) {
        const text = String(url || "");
        if (text.startsWith("image:"))
            return true;
        if (text.startsWith("data:"))
            return false;
        const path = text.replace(/[?#].*$/, "").toLowerCase();
        return path.endsWith(".svg") || path.endsWith(".svgz") || path.endsWith(".pdf");
    }

    function sourceSize(url, width, height, dpr) {
        const s = dpr > 0 ? dpr : 1;
        const k = scalesWithWindow(url) ? 1 : s;
        return Qt.size(Math.max(1, Math.ceil(width * k)), Math.max(1, Math.ceil(height * k)));
    }

    function level(icons, fraction) {
        return icons[clamp(Math.floor(fraction * icons.length), 0, icons.length - 1)];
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
        audio.volume = clamp(audio.volume + step * 0.05, 0, maxVolume);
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
        return list[clamp(i < 0 ? 0 : i + step, 0, list.length - 1)] ?? null;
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
