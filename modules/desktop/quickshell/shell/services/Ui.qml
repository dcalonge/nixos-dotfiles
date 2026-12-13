pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Polkit

Singleton {
    id: root

    property string open: ""
    property string back: ""
    property var trayItem: null
    property bool awake: false
    property bool locked: false
    readonly property bool connectivityChecksEnabled: Networking.backend === NetworkBackendType.NetworkManager
        && Networking.canCheckConnectivity && Networking.connectivityCheckEnabled
    readonly property bool hasActiveNetwork: Networking.devices.values.some(d => d.connected)
    readonly property bool nativeLimited: Networking.connectivity === NetworkConnectivity.Limited
    property bool limitedSettled: false
    onNativeLimitedChanged: if (!nativeLimited)
        limitedSettled = false
    readonly property bool hasCaptivePortal: hasActiveNetwork && connectivityChecksEnabled && Networking.connectivity === NetworkConnectivity.Portal
    readonly property bool limitedAccess: hasActiveNetwork && connectivityChecksEnabled && limitedSettled && Networking.connectivity === NetworkConnectivity.Limited
    readonly property bool networkRestricted: hasCaptivePortal || limitedAccess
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
    readonly property bool polkitActive: polkit.isActive

    signal lockRequested(var then)
    signal osdRequested(string icon, real value, string text)

    function showOsd(icon, value, text) {
        osdRequested(icon, value ?? -1, text ?? "");
    }

    Timer {
        interval: 3000
        running: root.nativeLimited
        onTriggered: root.limitedSettled = true
    }

    function toggle(name) {
        if (open === name) {
            close();
            return;
        }
        trayItem = null;
        open = name;
        back = "";
    }

    function openTray(item) {
        if (open === "tray" && trayItem === item) {
            close();
            return;
        }
        trayItem = item;
        back = "";
        open = "tray";
    }

    function close() {
        open = "";
        back = "";
        trayItem = null;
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
    }
}
