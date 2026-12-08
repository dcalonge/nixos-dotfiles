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

    function set(file) {
        path = ""; // reload even when the file name is the same (bing_daily.jpg)
        path = file;
        current = file;
        Quickshell.execDetached(["ln", "-sfn", file, link]);
        if (Preferences.data.theme === "wallpaper")
            Quickshell.execDetached(["matugen", "image", file]);
    }

    function fetchDaily() {
        download.running = true;
    }

    Process {
        command: ["readlink", root.link]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.current = text.trim()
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
