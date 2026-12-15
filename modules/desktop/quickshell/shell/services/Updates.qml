pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var entries: []
    property bool stale: false
    property real checkedAt: 0
    property string status: "idle"
    property string stage: ""
    property int exitCode: 0
    property var lines: []
    property var pendingLines: []
    property real startedAt: 0
    property int elapsedSec: 0
    readonly property int maxLines: 5000
    readonly property bool busy: proc.running
    readonly property bool updating: status === "authenticating" || status === "updating"
    readonly property bool online: Ui.hasActiveNetwork

    signal linesAppended(var batch)
    signal logCleared

    function refresh() {
        if (updating)
            return;
        if (proc.running)
            stale = true;
        else
            proc.running = true;
    }

    function startUpdate() {
        if (updating)
            return;
        dismiss();
        stage = "Waiting for authentication…";
        status = "authenticating";
        updateProc.running = true;
    }

    function dismiss() {
        if (updating)
            return;
        pendingLines = [];
        lines = [];
        logCleared();
        exitCode = 0;
        elapsedSec = 0;
        startedAt = 0;
        stage = "";
        status = "idle";
    }

    function formatDuration(secs) {
        const s = Math.max(0, Math.floor(secs));
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const r = s % 60;
        const pad = n => n < 10 ? "0" + n : String(n);
        return h > 0 ? `${h}:${pad(m)}:${pad(r)}` : `${pad(m)}:${pad(r)}`;
    }

    function pushLine(line) {
        if (line === "__QS_AUTH_OK__") {
            status = "updating";
            startedAt = Date.now();
            elapsedSec = 0;
            stage = "Starting update…";
            return;
        }
        if (line.startsWith("==> "))
            stage = line.slice(4).trim();
        pendingLines.push(line);
        if (!flushTimer.running)
            flushTimer.start();
    }

    function flushPending() {
        if (!pendingLines.length)
            return;
        const batch = pendingLines;
        pendingLines = [];
        let next = lines.concat(batch);
        if (next.length > maxLines)
            next = next.slice(next.length - maxLines);
        lines = next;
        linesAppended(batch);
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
        onExited: if (root.stale && !root.updating) {
            root.stale = false;
            running = true;
        }
    }

    Process {
        id: updateProc
        command: ["systemd-run", "--user", "--scope", "--collect", "--quiet", "updater"]
        stdout: SplitParser {
            onRead: line => root.pushLine(line)
        }
        stderr: SplitParser {
            onRead: line => root.pushLine(line)
        }
        onExited: code => {
            root.flushPending();
            if (root.startedAt > 0)
                root.elapsedSec = Math.max(0, Math.floor((Date.now() - root.startedAt) / 1000));
            if (root.status === "authenticating" && code === 126) {
                root.status = "idle";
                root.stage = "";
                return;
            }
            root.exitCode = code;
            if (code === 0) {
                root.status = "success";
                root.stage = "Update complete";
                root.refresh();
            } else {
                root.status = "error";
                root.stage = "Update failed (exit " + code + ")";
            }
        }
    }

    Timer {
        id: flushTimer
        interval: 50
        onTriggered: root.flushPending()
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.status === "updating"
        onTriggered: if (root.startedAt > 0)
            root.elapsedSec = Math.max(0, Math.floor((Date.now() - root.startedAt) / 1000))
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
