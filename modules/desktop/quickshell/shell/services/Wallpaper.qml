pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string dir: Quickshell.env("HOME") + "/Pictures/walls"
    readonly property string link: Quickshell.env("HOME") + "/Pictures/wallpaper"
    readonly property string daily: dir + "/bing_daily.jpg"
    property string path: link
    property string current
    property bool useA: true

    function showBg(file) {
        const hex = String(Theme.bg).replace(/^#/, "");
        const cmd = file ? ["swaybg", "-c", hex, "-m", "fill", "-i", file] : ["swaybg", "-c", hex];
        const next = useA ? bgA : bgB;
        useA = !useA;
        next.exec(cmd);
        retireOld.restart();
    }

    function set(file) {
        path = "";
        path = file;
        current = file;
        showBg(file);
        Quickshell.execDetached(["ln", "-sfn", file, link]);
        if (Preferences.data.theme === "wallpaper")
            Quickshell.execDetached(["matugen", "image", file]);
    }

    function fetchDaily() {
        download.running = true;
    }

    Process {
        id: bgA
    }

    Process {
        id: bgB
    }

    Timer {
        id: retireOld
        interval: 350
        onTriggered: {
            const prev = root.useA ? bgA : bgB;
            prev.running = false;
        }
    }

    Process {
        command: ["readlink", "-e", root.link]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const resolved = text.trim();
                root.current = resolved;
                root.showBg(resolved);
            }
        }
    }

    Process {
        id: download
        command: ["bash", "-c", 'url=$(curl -sf https://bing.npanuhin.me/US/en.json | jq -r "max_by(.date) | .bing_url") && curl -sfo "$1" "$url"', "bash", root.daily]
        onExited: code => {
            if (code === 0)
                root.set(root.daily);
        }
    }
}
