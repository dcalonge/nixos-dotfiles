pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Screen brightness through brightnessctl, re-read on every backlight uevent
// (the kernel sends one for each change, whoever makes it).
Singleton {
    id: root

    property int percent: 0
    property bool stale: false

    function change(step) {
        Quickshell.execDetached(["brightnessctl", "set", step > 0 ? "5%+" : "5%-"]);
    }

    function refresh() {
        if (read.running)
            stale = true;
        else
            read.running = true;
    }

    Process {
        id: read
        command: ["brightnessctl", "-m"]
        running: true
        // -m prints "device,class,current,percent%,max"
        stdout: StdioCollector {
            onStreamFinished: {
                const percent = parseInt(text.split(",")[3]);
                if (!isNaN(percent))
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
