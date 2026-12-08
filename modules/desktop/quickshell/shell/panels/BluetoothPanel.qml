pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.services
import qs.widgets

Panel {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    property var expanded: null
    property var chosen: null
    readonly property var devices: Array.from(adapter?.devices.values ?? []).sort((a, b) => b.paired - a.paired || b.connected - a.connected || (a.name || a.deviceName || a.address).localeCompare(b.name || b.deviceName || b.address))
    // The selection follows the device, not its row, as the list re-sorts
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

    function glyph(d) {
        return glyphs[d.icon] ?? "󰂯";
    }

    function status(d) {
        if (d.pairing)
            return "Pairing…";
        if (!d.paired)
            return "";
        return (d.connected ? "Connected" : "Disconnected") + (d.batteryAvailable ? " · " + Theme.batteryIcon(d.battery, false, false) + " " + Math.round(d.battery * 100) + "%" : "");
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
        Spinner {
            anchors.verticalCenter: parent.verticalCenter
            running: (root.adapter?.enabled ?? false) && root.adapter.discovering
            stoppable: true
            onStop: root.adapter.discovering = false
        },
        Action {
            visible: (root.adapter?.enabled ?? false) && !root.adapter.discovering
            flat: true
            text: "󰑓"
            onClicked: root.adapter.discovering = true
        },
        Toggle {
            visible: !!root.adapter
            anchors.verticalCenter: parent.verticalCenter
            checked: root.adapter?.enabled ?? false
            onToggled: root.adapter.enabled = !checked
        }
    ]

    Component.onCompleted: if (adapter?.enabled)
        adapter.discovering = true
    Component.onDestruction: if (adapter?.discovering)
        adapter.discovering = false

    Timer {
        running: root.adapter?.discovering ?? false
        interval: 15000
        onTriggered: root.adapter.discovering = false
    }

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
                    text: entry.d.name || entry.d.deviceName || entry.d.address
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
