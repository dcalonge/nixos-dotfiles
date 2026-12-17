pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.widgets

Panel {
    id: root

    readonly property string status: Updates.status
    readonly property bool showingLog: status === "updating" || status === "success" || status === "error"
    readonly property bool done: status === "success" || status === "error"
    property bool follow: true
    property bool copied: false

    function scrollToBottom() {
        follow = true;
        logView.positionViewAtEnd();
    }

    function scrollBy(delta) {
        const maxY = Math.max(0, logView.contentHeight - logView.height);
        logView.contentY = Theme.clamp(logView.contentY + delta, 0, maxY);
        if (delta < 0 && maxY > 0)
            follow = false;
        else if (logView.atBottom)
            follow = true;
    }

    function copyLog() {
        if (!Updates.lines.length)
            return;
        Theme.copyText(Updates.lines.join("\n"));
        copied = true;
        copiedTimer.restart();
    }

    function lineColor(line) {
        if (line.startsWith("==> "))
            return Theme.accent;
        if (/^\s*(error|Error|fatal|✗|×)[:\s]|failed \(exit /i.test(line))
            return Theme.error;
        if (/^\s*(warning|Warning):/i.test(line))
            return Theme.warning;
        if (/^(<<<|>>>|Added packages|Upgraded packages|Removed packages|Closure size|Version changes)/i.test(line))
            return Theme.accent;
        return Theme.fg;
    }

    icon: status === "success" ? "󰄬" : status === "error" ? "󰅖" : "󰏕"
    iconColor: status === "error" ? Theme.error
        : (Updates.updating || status === "success" || Updates.entries.length > 0) ? Theme.accent
        : Theme.fg
    title: "Updates"
    meta: status === "authenticating" ? "Authenticating…"
        : status === "updating" ? (Updates.stage || "Updating…") + "  ·  " + Updates.formatDuration(Updates.elapsedSec)
        : status === "success" ? "Update complete  ·  " + Updates.formatDuration(Updates.elapsedSec)
        : status === "error" ? "Update failed" + (Updates.exitCode ? " (exit " + Updates.exitCode + ")" : "") + "  ·  " + Updates.formatDuration(Updates.elapsedSec)
        : Updates.busy ? "Checking…"
        : Updates.entries.length > 0 ? Updates.entries.length + " available"
        : "System up to date"
    width: showingLog ? 620 : 390
    keys: showingLog
        ? [["j / k / PgUp / PgDn", "scroll output"], ["g / G", "top / bottom"], ["c", "copy output"]].concat(done ? [["d", "dismiss"]] : []).concat(status === "error" ? [["r", "retry"]] : [])
        : [["Space / Enter / u", "update"], ["r", "check again"]]
    Keys.onPressed: event => event.accepted = handleKey(event)

    function handleKey(event) {
        if (showingLog) {
            if (event.key === Qt.Key_J || event.key === Qt.Key_Down)
                scrollBy(48);
            else if (event.key === Qt.Key_K || event.key === Qt.Key_Up)
                scrollBy(-48);
            else if (event.key === Qt.Key_PageDown)
                scrollBy(logView.height * 0.85);
            else if (event.key === Qt.Key_PageUp)
                scrollBy(-logView.height * 0.85);
            else if (event.key === Qt.Key_G && (event.modifiers & Qt.ShiftModifier))
                scrollToBottom();
            else if (event.key === Qt.Key_G) {
                if (logView.contentHeight > logView.height)
                    root.follow = false;
                logView.contentY = 0;
            }
            else if (event.key === Qt.Key_C)
                copyLog();
            else if (event.key === Qt.Key_D && done)
                Updates.dismiss();
            else if (event.key === Qt.Key_R && status === "error")
                Updates.startUpdate();
            else
                return false;
            return true;
        }
        if (status === "idle") {
            if ((Theme.activates(event) || event.key === Qt.Key_U) && Updates.entries.length)
                Updates.startUpdate();
            else if (event.key === Qt.Key_R)
                Updates.refresh();
            else
                return false;
            return true;
        }
        return false;
    }

    actions: [
        IconButton {
            visible: root.showingLog && logModel.count > 0
            anchors.verticalCenter: parent.verticalCenter
            icon: root.copied ? "󰄬" : "󰆏"
            active: root.copied
            tip: root.copied ? "Copied" : "Copy output"
            onClicked: root.copyLog()
        },
        Spinner {
            anchors.verticalCenter: parent.verticalCenter
            running: Updates.busy || Updates.updating
            color: Updates.updating ? Theme.accent : Theme.dim
        },
        IconButton {
            visible: root.status === "idle" && !Updates.busy
            anchors.verticalCenter: parent.verticalCenter
            icon: "󰑐"
            fontSize: Theme.fontIconLarge
            tip: "Check for updates"
            onClicked: Updates.refresh()
        }
    ]

    ListModel {
        id: logModel
    }

    Timer {
        id: copiedTimer
        interval: 1500
        onTriggered: root.copied = false
    }

    Connections {
        target: Updates

        function onLogCleared() {
            logModel.clear();
            root.follow = true;
        }

        function onLinesAppended(batch) {
            for (let i = 0; i < batch.length; i++)
                logModel.append({
                    line: batch[i]
                });
            if (logModel.count > Updates.maxLines)
                logModel.remove(0, logModel.count - Updates.maxLines);
            if (root.follow)
                Qt.callLater(root.scrollToBottom);
        }
    }

    Component.onCompleted: {
        if (Updates.status === "idle")
            Updates.refresh();
        for (let i = 0; i < Updates.lines.length; i++)
            logModel.append({
                line: Updates.lines[i]
            });
        if (logModel.count > 0)
            Qt.callLater(root.scrollToBottom);
    }

    Label {
        visible: root.status === "idle" && Updates.entries.length === 0
        text: Updates.busy ? "Checking flake inputs & Flatpaks…" : "Everything is up to date"
        color: Theme.dim
        font.pixelSize: Theme.smallSize
    }

    Label {
        visible: root.status === "authenticating"
        width: parent.width
        text: "Authenticate in the Polkit prompt to start updating…"
        color: Theme.dim
        font.pixelSize: Theme.smallSize
        wrapMode: Text.Wrap
    }

    ScrollList {
        visible: root.status === "idle" && Updates.entries.length > 0
        maxHeight: 260

        Column {
            width: parent.width
            spacing: 2

            Repeater {
                model: Updates.entries

                Tile {
                    required property string modelData
                    readonly property bool flatpak: modelData.startsWith("flatpak")

                    width: parent.width
                    clickable: false
                    icon: flatpak ? "󰏖" : "󱄅"
                    text: modelData.slice(modelData.indexOf(": ") + 2)
                    detail: flatpak ? "Flatpak" : "Flake input"
                }
            }
        }
    }

    Action {
        visible: root.status === "idle" && Updates.entries.length > 0
        width: parent.width
        height: 34
        primary: true
        icon: "󰏕"
        text: "Install updates"
        onClicked: Updates.startUpdate()
    }

    Rectangle {
        visible: root.showingLog
        width: parent.width
        height: visible ? 360 : 0
        color: Theme.normalFill
        border.width: 1
        border.color: root.status === "error" ? Theme.alpha(Theme.error, 0.5) : Theme.separator

        ListView {
            id: logView

            readonly property bool atBottom: contentHeight <= height || contentY + height >= contentHeight - 16

            anchors {
                fill: parent
                margins: 10
            }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: logModel
            spacing: 1
            onContentHeightChanged: if (root.follow)
                positionViewAtEnd()
            onDragStarted: root.follow = false
            onMovementEnded: if (atBottom)
                root.follow = true

            WheelHandler {
                onWheel: event => {
                    event.accepted = false;
                    const step = Theme.wheelStep(event);
                    if (step > 0 && logView.contentHeight > logView.height)
                        root.follow = false;
                    else if (step < 0)
                        Qt.callLater(() => {
                            if (logView.atBottom)
                                root.follow = true;
                        });
                }
            }

            delegate: Label {
                required property string line

                width: logView.width
                text: line
                wrapMode: Text.WrapAnywhere
                font.pixelSize: Theme.smallSize
                font.bold: line.startsWith("==> ")
                color: root.lineColor(line)
            }
        }
    }

    Row {
        visible: root.done
        anchors.right: parent.right
        spacing: 8

        Action {
            visible: root.status === "error"
            text: "Dismiss"
            onClicked: Updates.dismiss()
        }

        Action {
            visible: root.status === "error"
            primary: true
            icon: "󰑓"
            text: "Retry"
            onClicked: Updates.startUpdate()
        }

        Action {
            visible: root.status === "success"
            primary: true
            icon: "󰄬"
            text: "Done"
            onClicked: Updates.dismiss()
        }
    }
}
