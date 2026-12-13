pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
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
    property int failedAttempts: 0

    function lock(then) {
        if (session.secure) {
            if (then.length)
                Ui.launch(then);
            return;
        }
        if (then.length)
            afterLock = then;
        error = "";
        failedAttempts = 0;
        locked = true;
    }

    function unlock() {
        if (!password || pam.active)
            return;
        error = "";
        pam.start();
    }

    onLockedChanged: {
        Ui.locked = locked;
        lockedFile.setText(locked ? "1" : "0");
        if (locked) {
            Ui.close();
        } else {
            afterLock = [];
            Quickshell.execDetached(["wlopm", "--on", "*"]);
            Ui.collectGarbage();
        }
    }

    Connections {
        target: Ui

        function onLockRequested(then) {
            root.lock(then);
        }
    }

    PamContext {
        id: pam
        config: "quickshell"
        onPamMessage: if (responseRequired)
            respond(root.password)
        onCompleted: result => {
            if (result === PamResult.Success) {
                root.locked = false;
                root.error = "";
                root.failedAttempts = 0;
            } else {
                root.error = "Wrong password";
                root.failedAttempts += 1;
            }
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
                try {
                    root.sleeping = JSON.parse(line).data[0];
                } catch (e) {
                    return;
                }
                if (root.sleeping)
                    root.lock([]);
                else
                    Quickshell.execDetached(["wlopm", "--on", "*"]);
            }
        }
    }

    Process {
        command: ["systemd-inhibit", "--what=sleep", "--mode=delay", "--who=Quickshell", "--why=Lock the screen", "cat"]
        running: !(root.sleeping && session.secure)
        stdinEnabled: true
    }

    IdleMonitor {
        enabled: root.lockAfter > 0 && !root.locked && !root.sleeping
        timeout: root.lockAfter * 60
        onIsIdleChanged: if (isIdle)
            root.lock([])
    }

    IdleMonitor {
        enabled: root.locked && !root.sleeping
        timeout: 60
        onIsIdleChanged: {
            if (isIdle)
                Quickshell.execDetached(["wlopm", "--off", "*"]);
            else if (!root.sleeping)
                Quickshell.execDetached(["wlopm", "--on", "*"]);
        }
    }

    IdleMonitor {
        enabled: root.suspendAfter > 0 && !root.sleeping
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

            readonly property real dpr: Ui.scaleFor(surface.screen?.name, surface.screen?.devicePixelRatio)

            color: Theme.bg

            Connections {
                target: root

                function onSleepingChanged() {
                    if (!root.sleeping)
                        Qt.callLater(() => passwordInput.forceActiveFocus());
                }
            }

            Image {
                id: lockWallpaper
                anchors.fill: parent
                source: Wallpaper.path ? "file://" + Wallpaper.path : ""
                sourceSize: Qt.size(Math.max(1, Math.round(width / 2)), Math.max(1, Math.round(height / 2)))
                fillMode: Image.PreserveAspectCrop
                cache: false
                asynchronous: true
            }

            MultiEffect {
                anchors.fill: lockWallpaper
                source: lockWallpaper
                autoPaddingEnabled: false
                blurEnabled: lockWallpaper.status === Image.Ready
                blur: 1.0
                blurMax: 64
                blurMultiplier: 1.2
                contrast: -0.08
            }

            Rectangle {
                anchors.fill: parent
                color: Theme.alpha(Theme.bg, 0.28)
            }

            MouseArea {
                anchors.fill: parent
                onClicked: passwordInput.forceActiveFocus()
            }

            Column {
                x: Theme.px((parent.width - width) / 2, surface.dpr)
                anchors {
                    bottom: inputBox.top
                    bottomMargin: Theme.px(44, surface.dpr)
                }
                spacing: Theme.px(8, surface.dpr)

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Ui.now.toLocaleTimeString(Qt.locale(), "HH:mm")
                    font.pixelSize: 72
                    font.bold: true
                    style: Text.Outline
                    styleColor: Theme.alpha(Theme.bg, 0.65)
                }

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Ui.now.toLocaleDateString(Qt.locale(), "dddd, MMMM d").toUpperCase()
                    color: Theme.dim
                    font.pixelSize: Theme.fontSize
                    font.bold: true
                    font.letterSpacing: 1.8
                    style: Text.Outline
                    styleColor: Theme.alpha(Theme.bg, 0.65)
                }

                Row {
                    visible: !!Weather.now
                    anchors.horizontalCenter: parent.horizontalCenter
                    topPadding: 4
                    spacing: 8

                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18
                        height: 18
                        text: Weather.now ? Weather.icon(Weather.now.weather_code, Weather.now.is_day) : ""
                        pixelSize: Theme.fontHeading
                        color: Theme.dim
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Weather.now ? Math.round(Weather.now.temperature_2m) + "°C  ·  " + Weather.describe(Weather.now.weather_code) : ""
                        color: Theme.dim
                        font.pixelSize: Theme.fontSize
                        style: Text.Outline
                        styleColor: Theme.alpha(Theme.bg, 0.65)
                    }
                }
            }

            TextMetrics {
                id: dotMetrics
                font.family: Theme.font
                font.pixelSize: 20
                font.letterSpacing: 4
                text: "●".repeat(passwordInput.text.length)
            }

            Rectangle {
                id: inputBox

                readonly property real dotScale: dotMetrics.advanceWidth > 0
                    ? Math.min(1, (passwordInput.width - 6) / dotMetrics.advanceWidth)
                    : 1

                x: Theme.px((parent.width - width) / 2, surface.dpr)
                y: Theme.px((parent.height - height) / 2 + 20, surface.dpr)
                width: Theme.px(380, surface.dpr)
                height: Theme.px(62, surface.dpr)
                color: Theme.alpha(Theme.bg, 0.82)
                border.color: root.error ? Theme.error : Theme.accent
                border.width: 3
                clip: true

                Behavior on border.color {
                    ColorAnimation {
                        duration: Theme.animNormal
                    }
                }

                Connections {
                    target: root

                    function onFailedAttemptsChanged() {
                        if (root.failedAttempts > 0)
                            shakeAnimation.restart();
                    }
                }

                transform: Translate {
                    id: shakeTransform

                    SequentialAnimation on x {
                        id: shakeAnimation
                        running: false
                        NumberAnimation {
                            to: -14
                            duration: 45
                            easing.type: Easing.OutQuad
                        }
                        NumberAnimation {
                            to: 12
                            duration: 65
                            easing.type: Easing.InOutSine
                        }
                        NumberAnimation {
                            to: -8
                            duration: 55
                            easing.type: Easing.InOutSine
                        }
                        NumberAnimation {
                            to: 4
                            duration: 45
                            easing.type: Easing.InOutSine
                        }
                        NumberAnimation {
                            to: 0
                            duration: 40
                            easing.type: Easing.OutQuad
                        }
                    }
                }

                TextInput {
                    id: passwordInput
                    anchors {
                        fill: parent
                        leftMargin: 20
                        rightMargin: 20
                    }
                    verticalAlignment: TextInput.AlignVCenter
                    horizontalAlignment: TextInput.AlignHCenter
                    renderType: TextInput.NativeRendering
                    focus: true
                    clip: true
                    readOnly: pam.active
                    echoMode: TextInput.Password
                    passwordCharacter: "\u25CF"
                    passwordMaskDelay: 0
                    color: Theme.fg
                    selectionColor: Theme.alpha(Theme.accent, 0.4)
                    selectedTextColor: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: text.length > 0 ? Math.max(10, Math.floor(20 * inputBox.dotScale)) : 16
                    font.letterSpacing: text.length > 0 ? 4 * inputBox.dotScale : 0
                    cursorVisible: activeFocus && !pam.active && text.length > 0
                    text: root.password
                    onTextChanged: {
                        root.password = text;
                        if (text.length > 0 && root.error)
                            root.error = "";
                    }
                    onAccepted: root.unlock()
                    Component.onCompleted: Qt.callLater(() => forceActiveFocus())
                    Window.onActiveFocusItemChanged: if (root.locked && !pam.active && !activeFocus)
                        Qt.callLater(() => forceActiveFocus())
                    Keys.onPressed: event => {
                        if (event.isAutoRepeat && event.key !== Qt.Key_Backspace && event.key !== Qt.Key_Delete) {
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_Escape || ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_U)) {
                            root.password = "";
                            event.accepted = true;
                        }
                    }
                }

                Label {
                    anchors.fill: passwordInput
                    visible: passwordInput.text.length === 0
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    text: pam.active ? "Checking…" : (root.error || "Enter password")
                    color: pam.active ? Theme.fg : root.error ? Theme.error : Theme.alpha(Theme.fg, 0.55)
                    font.pixelSize: 16
                    font.italic: !pam.active && !!root.error
                }
            }

            Row {
                x: Theme.px((parent.width - width) / 2, surface.dpr)
                anchors {
                    bottom: parent.bottom
                    bottomMargin: Theme.px(44, surface.dpr)
                }
                spacing: Theme.px(24, surface.dpr)

                Repeater {
                    model: Ui.power.filter(o => o.command.length)

                    IconButton {
                        required property var modelData

                        size: 36
                        fontSize: 20
                        icon: modelData.icon
                        onClicked: Ui.run(modelData)
                    }
                }
            }
        }
    }
}
