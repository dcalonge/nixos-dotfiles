pragma Singleton

import Quickshell
import Quickshell.Services.Polkit

Singleton {
    id: root

    property string open: ""
    property bool locked: false
    readonly property var power: [
        {
            icon: "󰌾",
            text: "Lock",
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

    function toggle(name) {
        open = open === name ? "" : name;
    }

    function close() {
        open = "";
    }

    onLockedChanged: if (locked)
        close()

    function run(option) {
        if (option.command.length)
            launch(option.command);
        else
            locked = true;
    }

    // Own systemd scope, so restarting Quickshell doesn't kill what it started
    function launch(command) {
        Quickshell.execDetached(["systemd-run", "--user", "--scope", "--collect", "--quiet"].concat(Array.from(command)));
    }

    PolkitAgent {
        id: polkit
        onAuthenticationRequestStarted: root.open = "polkit"
        onIsActiveChanged: if (!isActive && root.open === "polkit")
            root.close()
    }
}
