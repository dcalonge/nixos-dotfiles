pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Re-read on every backlight uevent, so nothing polls.
Singleton {
    id: root

    property int percent: 0
    property bool available: false
    property bool stale: false

    function change(step) {
        Quickshell.execDetached(["brightnessctl", "--class=backlight", "set", step > 0 ? "5%+" : "5%-"]);
    }

    function set(percent) {
        Quickshell.execDetached(["brightnessctl", "--class=backlight", "set", Math.round(Math.max(1, Math.min(100, percent))) + "%"]);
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
        // -m prints "device,class,current,percent%,max"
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
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (line.includes("(backlight)"))
                    root.refresh();
            }
        }
    }
}
