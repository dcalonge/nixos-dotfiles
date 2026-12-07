import QtQuick
import Quickshell
import Quickshell.Bluetooth

// bluetui replacement. Click a device for its actions, or use bluetui's keys:
// j/k or arrows select, Space/Enter connects or disconnects (pairing first if
// needed), p pairs, u unpairs, t toggles trust, s scans, o turns it on or off.
Panel {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    property var expanded: null
    property var chosen: null
    readonly property var devices: Array.from(adapter?.devices.values ?? []).sort((a, b) => b.connected - a.connected || b.paired - a.paired || a.name.localeCompare(b.name))
    // The selection follows the device, not its row, as the list re-sorts
    readonly property var current: devices.includes(chosen) ? chosen : devices[0] ?? null

    function activate(d) {
        if (!d)
            return;
        chosen = d;
        if (d.connected) {
            d.disconnect();
        } else if (d.paired) {
            d.connect();
        } else {
            // ponytail: no pairing agent, so devices that need a PIN won't pair
            d.trusted = true;
            d.pair();
        }
    }

    function glyph(device) {
        const icon = device.icon;
        if (icon.startsWith("audio"))
            return "󰋋";
        if (icon === "input-keyboard")
            return "󰌌";
        if (icon === "input-mouse")
            return "󰍽";
        if (icon === "input-gaming")
            return "󰊗";
        if (icon.startsWith("phone"))
            return "󰏲";
        if (icon.startsWith("computer"))
            return "󰟀";
        return "󰂯";
    }

    function status(d) {
        if (d.pairing)
            return "Pairing…";
        if (d.connected)
            return "Connected" + (d.batteryAvailable ? " · " + Math.round(d.battery * 100) + "%" : "");
        return (d.paired ? "Paired" : "Available") + (d.trusted ? " · Trusted" : "");
    }

    icon: "󰂯"
    title: "Bluetooth"
    keys: [["↑↓ / j k", "select"], ["Space / Enter", "connect or disconnect"], ["p", "pair"], ["u", "unpair"], ["t", "trust"], ["s", "scan"], ["o", "Bluetooth on/off"]]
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
        else if (event.key === Qt.Key_P && current && !current.paired)
            activate(current);
        else if (event.key === Qt.Key_U && current?.paired)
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
        Action {
            visible: root.adapter?.enabled ?? false
            text: root.adapter?.discovering ? "Scanning…" : "Scan"
            active: root.adapter?.discovering ?? false
            onClicked: root.adapter.discovering = !root.adapter.discovering
        },
        Toggle {
            visible: !!root.adapter
            anchors.verticalCenter: parent.verticalCenter
            checked: root.adapter?.enabled ?? false
            onToggled: root.adapter.enabled = !checked
        }
    ]

    Component.onDestruction: if (adapter?.discovering)
        adapter.discovering = false

    Label {
        visible: !root.adapter?.enabled
        text: !root.adapter ? "No Bluetooth adapter" : "Bluetooth is off"
        color: Theme.dim
    }

    ScrollList {
        visible: root.adapter?.enabled ?? false

        Repeater {
            model: ScriptModel {
                values: root.devices
            }

            Column {
                id: entry

                required property var modelData
                readonly property var d: modelData
                readonly property bool open: root.expanded === d

                width: parent.width

                Tile {
                    width: parent.width
                    icon: root.glyph(entry.d)
                    text: entry.d.name
                    detail: root.status(entry.d)
                    active: entry.d.connected
                    selected: entry.d === root.current
                    onClicked: {
                        root.chosen = entry.d;
                        root.expanded = entry.open ? null : entry.d;
                    }
                }

                Row {
                    visible: entry.open
                    x: 36
                    height: visible ? 36 : 0
                    spacing: Theme.pad / 2

                    Action {
                        anchors.verticalCenter: parent.verticalCenter
                        primary: !entry.d.connected
                        text: entry.d.connected ? "Disconnect" : entry.d.paired ? "Connect" : "Pair"
                        onClicked: {
                            root.activate(entry.d);
                            root.expanded = null;
                        }
                    }

                    Action {
                        visible: entry.d.paired
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Forget"
                        onClicked: {
                            entry.d.forget();
                            root.expanded = null;
                        }
                    }
                }
            }
        }
    }
}
