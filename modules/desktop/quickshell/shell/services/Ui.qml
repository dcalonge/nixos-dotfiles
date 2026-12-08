pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Polkit

Singleton {
    id: root

    property string open: ""
    property string back: ""
    property string settings: ""
    property bool awake: false
    readonly property var power: [
        {
            icon: "󰌾",
            text: "Lock",
            lock: true,
            command: []
        },
        {
            icon: "󰍃",
            text: "Log out",
            command: ["loginctl", "terminate-user", ""]
        },
        {
            icon: "󰒲",
            text: "Suspend",
            lock: true,
            command: ["systemctl", "suspend"]
        },
        {
            icon: "󰜉",
            text: "Reboot",
            command: ["systemctl", "reboot"]
        },
        {
            icon: "󰐥",
            text: "Power off",
            command: ["systemctl", "poweroff"]
        }
    ]
    readonly property var polkitFlow: polkit.flow

    signal lockRequested(var then)

    function toggle(name) {
        open = open === name ? "" : name;
        back = "";
    }

    function close() {
        open = "";
        back = "";
    }

    function push(name) {
        back = open;
        open = name;
    }

    function pop() {
        open = back;
        back = "";
    }

    function run(option) {
        if (option.lock)
            lock(option.command);
        else
            launch(option.command);
    }

    function lock(then) {
        lockRequested(then);
    }

    function exec(command, done) {
        const process = runner.createObject(root, {
            command
        });
        process.done = done;
        process.running = true;
    }

    // Own systemd scope, so restarting Quickshell doesn't kill what it started
    function launch(command) {
        Quickshell.execDetached(["systemd-run", "--user", "--scope", "--collect", "--quiet"].concat(Array.from(command)));
    }

    Component {
        id: runner

        Process {
            id: process

            property var done

            stdout: StdioCollector {
                onStreamFinished: {
                    process.done(text);
                    process.destroy();
                }
            }
        }
    }

    PolkitAgent {
        id: polkit
        onAuthenticationRequestStarted: root.open = "polkit"
        onIsActiveChanged: if (!isActive && root.open === "polkit")
            root.close()
    }
}
