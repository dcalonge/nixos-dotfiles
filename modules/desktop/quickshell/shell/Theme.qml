pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The one design language: sharp corners, a 2px accent border on every popup,
// one font and size, one row height. Colours come from matugen and reload live.
Singleton {
    readonly property color bg: colors.bg
    readonly property color fg: colors.fg
    readonly property color dim: colors.dim
    readonly property color sel: colors.sel
    readonly property color accent: colors.accent
    readonly property color error: colors.error

    readonly property string font: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 13
    readonly property int border: 2
    readonly property int pad: 12
    readonly property int row: 32
    readonly property int menuWidth: 500

    readonly property var wifiIcons: ["󰤯", "󰤟", "󰤢", "󰤥", "󰤨"]

    // Picks the icon for a 0..1 level from an ordered list.
    function level(icons, fraction) {
        return icons[Math.max(0, Math.min(icons.length - 1, Math.floor(fraction * icons.length)))];
    }

    // +1/-1 for a wheel or touchpad scroll (following natural scrolling), 0 for none
    function wheelStep(wheel) {
        if (wheel.angleDelta.y === 0)
            return 0;
        return (wheel.angleDelta.y > 0) !== wheel.inverted ? 1 : -1;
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
