import QtQuick
import Quickshell.Bluetooth

// bluetui replacement. Enter pairs, connects or disconnects a device;
// Shift+Enter forgets it.
Menu {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter

    closeOnPick: false
    placeholder: "bluetooth"
    items: !adapter ? [
        {
            text: "No Bluetooth adapter"
        }
    ] : [
        {
            text: "Power: " + (adapter.enabled ? "on" : "off"),
            act: () => adapter.enabled = !adapter.enabled
        },
        {
            text: "Scan: " + (adapter.discovering ? "on" : "off"),
            act: () => adapter.discovering = !adapter.discovering
        }
    ].concat(!adapter.enabled ? [] : Array.from(adapter.devices.values).sort((a, b) => b.connected - a.connected || b.paired - a.paired || a.name.localeCompare(b.name)).map(d => ({
                text: d.name,
                detail: d.pairing ? "pairing…" : d.connected ? (d.batteryAvailable ? Math.round(d.battery * 100) + "%  " : "") + "connected" : d.paired ? "paired" : "",
                act: () => {
                    if (d.connected) {
                        d.disconnect();
                    } else if (d.paired) {
                        d.connect();
                    } else {
                        // ponytail: no pairing agent, so devices that need a PIN won't pair
                        d.trusted = true;
                        d.pair();
                    }
                },
                alt: () => d.forget()
            })))

    Component.onDestruction: if (adapter?.discovering)
        adapter.discovering = false
}
