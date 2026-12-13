pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

Singleton {
    id: root

    property var entries: []
    property bool stale: false
    property real checkedAt: 0
    readonly property bool busy: proc.running
    readonly property bool online: Networking.devices.values.some(d => d.connected)

    function refresh() {
        if (proc.running)
            stale = true;
        else
            proc.running = true;
    }

    onOnlineChanged: if (online && Date.now() - checkedAt >= 15 * 60 * 1000)
        refresh()

    Process {
        id: proc
        command: ["updates"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.entries = text.split("\n").filter(line => line);
                root.checkedAt = Date.now();
            }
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
