pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property int percent: 0
    property bool available: false
    property bool stale: false

    function change(step) {
        set(percent + 5 * step);
    }

    function set(value) {
        percent = Math.round(Math.max(1, Math.min(100, value)));
        Quickshell.execDetached(["brightnessctl", "--class=backlight", "set", percent + "%"]);
    }

    function refresh() {
        if (read.running)
            stale = true;
        else
            read.running = true;
    }

    Process {
        id: read
        command: ["brightnessctl", "--class=backlight", "-m"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const percent = parseInt(text.split(",")[3]);
                root.available = !isNaN(percent);
                if (root.available)
                    root.percent = percent;
            }
        }
        onExited: if (root.stale) {
            root.stale = false;
            running = true;
        }
    }

    Process {
        command: ["udevadm", "monitor", "--udev", "--subsystem-match=backlight"]
        running: root.available
        stdout: SplitParser {
            onRead: line => {
                if (line.includes("(backlight)"))
                    root.refresh();
            }
        }
    }
}
