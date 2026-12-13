pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Services.UPower
import Quickshell.Wayland
import qs.services
import qs.widgets

Scope {
    id: root

    property bool locked
    property bool sleeping
    property var afterLock: []
    property string password
    readonly property bool onBattery: UPower.displayDevice.state === UPowerDeviceState.Discharging
    readonly property var prefs: Preferences.data
    readonly property int lockAfter: onBattery ? prefs.batteryLock : prefs.acLock
    readonly property int suspendAfter: onBattery ? prefs.batterySuspend : prefs.acSuspend
    property string error

    function lock(then) {
        if (session.secure) {
            if (then.length)
                Ui.launch(then);
            return;
        }
        if (then.length)
            afterLock = then;
        locked = true;
    }

    function unlock() {
        if (!password || pam.active)
            return;
        error = "";
        pam.start();
    }

    onLockedChanged: {
        lockedFile.setText(locked ? "1" : "0");
        if (locked)
            Ui.close();
        else
            afterLock = [];
    }

    Connections {
        target: Ui

        function onLockRequested(then) {
            root.lock(then);
        }
    }

    SystemClock {
        id: clock
        enabled: root.locked
        precision: SystemClock.Minutes
    }

    PamContext {
        id: pam
        config: "quickshell"
        onPamMessage: if (responseRequired)
            respond(root.password)
        onCompleted: result => {
            if (result === PamResult.Success)
                root.locked = false;
            else
                root.error = "Wrong password";
            root.password = "";
        }
    }

    IpcHandler {
        target: "lock"

        function lock(): void {
            root.lock([]);
        }

        function suspend(): void {
            root.lock(["systemctl", "suspend"]);
        }
    }

    FileView {
        id: lockedFile
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/quickshell-locked"
        printErrors: false
        onLoaded: if (text().trim() === "1")
            root.lock([])
    }

    Process {
        command: ["stdbuf", "-oL", "busctl", "--system", "wait", "--json=short", "--limit-messages=infinity", "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "PrepareForSleep"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                root.sleeping = JSON.parse(line).data[0];
                if (root.sleeping)
                    root.lock([]);
            }
        }
    }

    Process {
        command: ["systemd-inhibit", "--what=sleep", "--mode=delay", "--who=Quickshell", "--why=Lock the screen", "cat"]
        running: !(root.sleeping && session.secure)
        stdinEnabled: true
    }

    IdleMonitor {
        enabled: root.lockAfter > 0
        timeout: root.lockAfter * 60
        onIsIdleChanged: if (isIdle)
            root.lock([])
    }

    IdleMonitor {
        enabled: root.locked
        timeout: 60
        onIsIdleChanged: Quickshell.execDetached(["wlopm", isIdle ? "--off" : "--on", "*"])
    }

    IdleMonitor {
        enabled: root.suspendAfter > 0
        timeout: root.suspendAfter * 60
        onIsIdleChanged: if (isIdle)
            root.lock(["systemctl", "suspend"])
    }

    WlSessionLock {
        id: session
        locked: root.locked
        onSecureChanged: if (secure && root.afterLock.length) {
            Ui.launch(root.afterLock);
            root.afterLock = [];
        }

        WlSessionLockSurface {
            id: surface

            color: Theme.bg

            Image {
                anchors.fill: parent
                source: Wallpaper.path ? "file://" + Wallpaper.path : ""
                sourceSize: Qt.size(width * (surface.screen?.devicePixelRatio ?? 1), height * (surface.screen?.devicePixelRatio ?? 1))
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }

            Rectangle {
                anchors.fill: parent
                color: Theme.alpha(Theme.bg, 0.45)
            }

            Rectangle {
                id: lockCard
                anchors.centerIn: parent
                width: 340
                height: column.height + 4 * Theme.pad
                color: Theme.alpha(Theme.bg, 0.92)
                border.color: root.error ? Theme.error : Theme.accent
                border.width: Theme.border

                Behavior on border.color {
                    ColorAnimation {
                        duration: Theme.animNormal
                    }
                }

                Column {
                    id: column
                    anchors.centerIn: parent
                    width: parent.width - 4 * Theme.pad
                    spacing: 10

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: clock.date.toLocaleTimeString(Qt.locale(), "HH:mm")
                        font.pixelSize: 56
                        font.bold: true
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: clock.date.toLocaleDateString(Qt.locale(), "dddd, MMMM d").toUpperCase()
                        color: Theme.dim
                        font.pixelSize: Theme.fontCaption
                        font.bold: true
                        font.letterSpacing: 1.4
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        bottomPadding: 8
                        text: Weather.text
                        color: Theme.dim
                        font.pixelSize: Theme.smallSize
                    }

                    Input {
                        width: parent.width
                        height: 38
                        framed: true
                        prompt: "󰌾  "
                        password: true
                        revealable: true
                        placeholder: pam.active ? "Checking…" : "Password"
                        readOnly: pam.active
                        text: root.password
                        onTextChanged: root.password = text
                        onAccepted: root.unlock()
                        Component.onCompleted: forceActiveFocus()
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: !!root.error
                        text: root.error
                        color: Theme.error
                        font.pixelSize: Theme.smallSize
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        topPadding: 6
                        spacing: 10

                        Repeater {
                            model: Ui.power.filter(o => o.command.length)

                            IconButton {
                                required property var modelData

                                size: 32
                                fontSize: Theme.fontHeading
                                icon: modelData.icon
                                onClicked: Ui.run(modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
