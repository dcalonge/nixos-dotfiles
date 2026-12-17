pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import qs.services
import qs.widgets

Panel {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    property var chosen: null
    property var pendingAudioDevice: null
    property int pendingAudioAttempts: 0

    readonly property var allDevices: Array.from(adapter?.devices.values ?? [])
    readonly property var connectedDevices: allDevices.filter(d => d.connected).sort(byName)
    readonly property var pairedDevices: allDevices.filter(d => !d.connected && (d.paired || d.bonded)).sort(byName)
    readonly property var availableDevices: allDevices.filter(d => !d.connected && !d.paired && !d.bonded && (d.name || d.deviceName)).sort(byName)
    readonly property var devices: connectedDevices.concat(pairedDevices, availableDevices)
    readonly property var current: devices.includes(chosen) ? chosen : devices[0] ?? null

    readonly property var glyphs: ({
            "audio-headset": "󰋎",
            "audio-headphones": "󰋋",
            "audio-card": "󰓃",
            "input-keyboard": "󰌌",
            "input-mouse": "󰍽",
            "input-gaming": "󰊗",
            "input-tablet": "󰓶",
            "phone": "󰏲",
            "computer": "󰟀",
            "video-display": "󰍹",
            "camera-video": "󰄀",
            "camera-photo": "󰄀",
            "printer": "󰐪",
            "multimedia-player": "󰎆"
        })

    function byName(a, b) {
        return (a.name || a.deviceName || a.address).localeCompare(b.name || b.deviceName || b.address);
    }

    function activate(d) {
        if (!d)
            return;
        chosen = d;
        if (d.connected) {
            d.disconnect();
        } else if (d.paired || d.bonded) {
            scheduleAudioSwitch(d);
            d.connect();
        } else {
            scheduleAudioSwitch(d);
            d.trusted = true;
            d.pair();
        }
    }

    function scheduleAudioSwitch(d) {
        pendingAudioDevice = {
            addr: (d.address || "").replace(/:/g, "_").toLowerCase(),
            name: (d.name || d.deviceName || "").toLowerCase()
        };
        pendingAudioAttempts = 0;
        audioSwitchTimer.restart();
    }

    function trySwitchAudio() {
        if (!pendingAudioDevice)
            return;
        const sinks = Pipewire.nodes.values.filter(n => n && n.isSink && !n.isStream);
        for (let i = 0; i < sinks.length; i++) {
            const s = sinks[i];
            const n = ((s.name || "") + " " + (s.description || "")).toLowerCase();
            if (n.includes("bluez") && ((pendingAudioDevice.addr && n.includes(pendingAudioDevice.addr)) || (pendingAudioDevice.name && n.includes(pendingAudioDevice.name)))) {
                Pipewire.preferredDefaultAudioSink = s;
                pendingAudioDevice = null;
                audioSwitchTimer.stop();
                return;
            }
        }
        pendingAudioAttempts++;
        if (pendingAudioAttempts >= 10)
            pendingAudioDevice = null;
        else
            audioSwitchTimer.restart();
    }

    function glyph(d) {
        return glyphs[d.icon] ?? (d.connected ? "󰂱" : "󰂯");
    }

    function status(d) {
        if (d.pairing)
            return "Pairing…";
        if (d.state === BluetoothDeviceState.Connecting)
            return "Connecting…";
        if (d.state === BluetoothDeviceState.Disconnecting)
            return "Disconnecting…";
        if (d.connected) {
            const bat = d.batteryAvailable ? Theme.batteryIcon(d.battery, false, false) + " " + Math.round(d.battery * 100) + "%" : "";
            return bat ? "Connected · " + bat : "Connected";
        }
        if (d.paired || d.bonded)
            return d.trusted ? "Paired · Trusted" : "Paired";
        return d.address || "";
    }

    icon: !adapter?.enabled ? "󰂲" : connectedDevices.length > 0 ? "󰂱" : "󰂯"
    iconOpacity: adapter?.enabled ? 1.0 : 0.5
    title: "Bluetooth"
    meta: !adapter ? "No adapter" : !adapter.enabled ? "Turned off" : adapter.discovering ? "Scanning for devices" : connectedDevices.length > 0 ? connectedDevices.length + " connected" : "Ready"
    width: 390
    keys: [["↑↓ / j k", "select"], ["Space / Enter", "connect / disconnect / pair"], ["u / Del", "forget device"], ["t", "toggle trust"], ["s", "scan"], ["o", "Bluetooth on/off"]]
    Keys.onPressed: event => event.accepted = handleKey(event)

    function handleKey(event) {
        const [, dy] = Theme.direction(event);
        if (event.key === Qt.Key_O && adapter)
            adapter.enabled = !adapter.enabled;
        else if (!adapter?.enabled)
            return false;
        else if (dy)
            chosen = Theme.pick(devices, current, dy);
        else if (Theme.activates(event))
            activate(current);
        else if ((event.key === Qt.Key_U || event.key === Qt.Key_Delete) && current && (current.paired || current.bonded))
            current.forget();
        else if (event.key === Qt.Key_T && current)
            current.trusted = !current.trusted;
        else if (event.key === Qt.Key_S)
            adapter.discovering = !adapter.discovering;
        else
            return false;
        return true;
    }

    actions: [
        Spinner {
            anchors.verticalCenter: parent.verticalCenter
            running: (root.adapter?.enabled ?? false) && root.adapter.discovering
            stoppable: true
            onStop: root.adapter.discovering = false
        },
        IconButton {
            visible: (root.adapter?.enabled ?? false) && !root.adapter.discovering
            anchors.verticalCenter: parent.verticalCenter
            icon: "󰑐"
            fontSize: Theme.fontIconLarge
            tip: "Scan for devices"
            onClicked: root.adapter.discovering = true
        },
        Toggle {
            visible: !!root.adapter
            anchors.verticalCenter: parent.verticalCenter
            checked: root.adapter?.enabled ?? false
            tip: root.adapter?.enabled ? "Turn Bluetooth off" : "Turn Bluetooth on"
            onToggled: root.adapter.enabled = !checked
        }
    ]

    Component.onCompleted: if (adapter?.enabled)
        adapter.discovering = true
    Component.onDestruction: if (adapter?.discovering)
        adapter.discovering = false

    Timer {
        running: root.adapter?.discovering ?? false
        interval: 20000
        onTriggered: if (root.adapter)
            root.adapter.discovering = false
    }

    Timer {
        id: audioSwitchTimer
        interval: 750
        onTriggered: root.trySwitchAudio()
    }

    Label {
        visible: !root.adapter?.enabled
        text: !root.adapter ? "No Bluetooth adapter found" : "Turn Bluetooth on to connect to nearby devices"
        color: Theme.dim
        font.pixelSize: Theme.smallSize
        wrapMode: Text.Wrap
        width: parent.width
    }

    ScrollList {
        visible: root.adapter?.enabled ?? false
        maxHeight: 420

        Column {
            width: parent.width
            spacing: 10

            Column {
                visible: root.connectedDevices.length > 0
                width: parent.width
                spacing: 4

                Heading {
                    text: "Connected"
                }

                Repeater {
                    model: ScriptModel {
                        values: root.connectedDevices
                    }

                    DeviceRow {
                        width: parent.width
                    }
                }
            }

            Separator {
                visible: root.connectedDevices.length > 0 && (root.pairedDevices.length > 0 || root.availableDevices.length > 0)
            }

            Column {
                visible: root.pairedDevices.length > 0
                width: parent.width
                spacing: 4

                Heading {
                    text: "Paired"
                }

                Repeater {
                    model: ScriptModel {
                        values: root.pairedDevices
                    }

                    DeviceRow {
                        width: parent.width
                    }
                }
            }

            Separator {
                visible: root.pairedDevices.length > 0 && root.availableDevices.length > 0
            }

            Column {
                visible: root.availableDevices.length > 0
                width: parent.width
                spacing: 4

                Heading {
                    text: "Available"
                }

                Repeater {
                    model: ScriptModel {
                        values: root.availableDevices
                    }

                    DeviceRow {
                        width: parent.width
                    }
                }
            }

            Label {
                visible: root.devices.length === 0
                text: root.adapter?.discovering ? "Scanning for nearby devices…" : "No devices found"
                color: Theme.dim
                font.pixelSize: Theme.smallSize
            }
        }
    }

    component DeviceRow: Tile {
        id: row

        required property var modelData
        readonly property var d: modelData
        readonly property bool isKnown: d.paired || d.bonded

        icon: root.glyph(d)
        text: d.name || d.deviceName || d.address
        detail: root.status(d)
        active: d.connected
        selected: d === root.current
        onClicked: mouse => {
            root.chosen = d;
            if (mouse.button === Qt.RightButton && isKnown)
                d.forget();
            else
                root.activate(d);
        }

        IconButton {
            visible: row.isKnown && (row.hovered || row.selected)
            icon: row.d.trusted ? "󰒃" : "󰦞"
            size: 24
            fontSize: Theme.fontSubtitle
            active: row.d.trusted
            tip: row.d.trusted ? "Trusted (click to untrust)" : "Trust device"
            onClicked: row.d.trusted = !row.d.trusted
        }

        IconButton {
            visible: row.isKnown && (row.hovered || row.selected)
            icon: "󰅙"
            size: 24
            fontSize: Theme.fontSubtitle
            urgent: true
            tip: "Forget device"
            onClicked: row.d.forget()
        }
    }
}
