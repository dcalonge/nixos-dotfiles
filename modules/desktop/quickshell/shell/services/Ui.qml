pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.Polkit
import Quickshell.Services.UPower

Singleton {
    id: root

    property string open: ""
    property string back: ""
    property real anchorX: -1
    property bool awake: false
    property bool locked: false
    property var screenScales: ({})
    readonly property alias now: clock.date
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var recorders: Pipewire.nodes.values.filter(n => n.isStream && !n.isSink)
    readonly property var playback: Pipewire.nodes.values.filter(n => n.isStream && n.isSink)
    readonly property var mics: recorders.filter(n => n.type & PwNodeType.Audio)
    readonly property var untyped: Pipewire.nodes.values.filter(n => n.type === PwNodeType.Untracked)
    readonly property var sharing: untyped.filter(n => n.properties["media.class"] === "Stream/Input/Video")
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var network: wifi?.networks.values.find(n => n.connected) ?? null
    readonly property bool wired: Networking.devices.values.some(d => d.type === DeviceType.Wired && d.connected)
    readonly property var battery: UPower.displayDevice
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
            command: ["loginctl", "terminate-user", Quickshell.env("USER") || Quickshell.env("LOGNAME")]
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

    function setScreenScale(name, dpr) {
        if (!name || !(dpr > 0) || screenScales[name] === dpr)
            return;
        const next = Object.assign({}, screenScales);
        next[name] = dpr;
        screenScales = next;
    }

    function scaleFor(screenName, fallback) {
        const known = screenName ? screenScales[screenName] : undefined;
        return known > 0 ? known : (fallback > 0 ? fallback : 1);
    }

    function collectGarbage() {
        gcTimer.restart();
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    PwObjectTracker {
        objects: [root.sink, root.source].concat(root.recorders, root.playback, root.untyped)
    }

    Timer {
        id: gcTimer
        interval: 1000
        onTriggered: gc()
    }

    Timer {
        interval: 3000
        running: root.nativeLimited
        onTriggered: root.limitedSettled = true
    }

    function toggle(name, x) {
        if (open === name) {
            close();
            return;
        }
        anchorX = x !== undefined ? x : -1;
        open = name;
        back = "";
    }

    function close() {
        open = "";
        back = "";
        anchorX = -1;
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
