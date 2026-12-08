import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland

Scope {
    id: root

    property bool sleeping
    property string password
    property string error

    function unlock() {
        if (!password || pam.active)
            return;
        error = "";
        pam.start();
    }

    SystemClock {
        id: clock
        enabled: lock.locked
        precision: SystemClock.Minutes
    }

    PamContext {
        id: pam
        config: "quickshell"
        onPamMessage: if (responseRequired)
            respond(root.password)
        onCompleted: result => {
            if (result === PamResult.Success)
                Ui.locked = false;
            else
                root.error = "Wrong password";
            root.password = "";
        }
    }

    Process {
        command: ["gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1", "--object-path", "/org/freedesktop/login1"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (line.includes("PrepareForSleep (true")) {
                    root.sleeping = true;
                    Ui.locked = true;
                } else if (line.includes("PrepareForSleep (false")) {
                    root.sleeping = false;
                }
            }
        }
    }

    Process {
        command: ["systemd-inhibit", "--what=sleep", "--mode=delay", "--who=Quickshell", "--why=Lock the screen", "cat"]
        running: !(root.sleeping && lock.secure)
        stdinEnabled: true
    }

    WlSessionLock {
        id: lock
        locked: Ui.locked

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
                anchors.centerIn: parent
                width: 320
                height: column.height + 4 * Theme.pad
                color: Theme.bg
                border.color: Theme.accent
                border.width: Theme.border

                Column {
                    id: column
                    anchors.centerIn: parent
                    width: parent.width - 4 * Theme.pad
                    spacing: Theme.pad / 2

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: clock.date.toLocaleTimeString(Qt.locale(), "HH:mm")
                        font.pixelSize: 56
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: clock.date.toLocaleDateString(Qt.locale(), "dddd, MMMM d")
                        color: Theme.dim
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        bottomPadding: Theme.pad
                        text: Weather.text
                        color: Theme.dim
                    }

                    Input {
                        width: parent.width
                        framed: true
                        prompt: "󰌾  "
                        placeholder: pam.active ? "Checking…" : "Password"
                        echoMode: TextInput.Password
                        font.letterSpacing: 4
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
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        topPadding: Theme.pad / 2
                        spacing: Theme.pad

                        Repeater {
                            model: Ui.power.filter(o => o.command.length)

                            Action {
                                required property var modelData

                                flat: true
                                text: modelData.icon
                                onClicked: Ui.run(modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
