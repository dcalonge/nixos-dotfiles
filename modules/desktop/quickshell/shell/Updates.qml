pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

// Pending flake input and Flatpak updates, from the `updates` script. The remote
// side can't be watched, so it's checked hourly, and also at start, whenever we
// come online (boot, resume, another network), when the local flake.lock
// changes (after a pull) and when the updates menu opens.
Singleton {
    id: root

    property var entries: []
    property bool stale: false // asked again while a check was running
    readonly property bool busy: proc.running
    readonly property bool online: Networking.devices.values.some(d => d.connected)

    function refresh() {
        if (proc.running)
            stale = true;
        else
            proc.running = true;
    }

    onOnlineChanged: if (online)
        refresh()

    Process {
        id: proc
        command: ["updates"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.entries = text.split("\n").filter(line => line)
        }
        onExited: if (root.stale) {
            root.stale = false;
            running = true;
        }
    }

    FileView {
        path: Quickshell.env("QS_FLAKE_DIR") + "/flake.lock"
        watchChanges: true
        onFileChanged: root.refresh()
    }

    Timer {
        interval: 60 * 60 * 1000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }
}
