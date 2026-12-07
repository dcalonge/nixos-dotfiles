import QtQuick
import Quickshell.Networking

// impala replacement. Enter connects (asking for a password when needed) or
// disconnects; Shift+Enter forgets a saved network.
Item {
    id: root

    readonly property var device: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    property var asking: null

    // ponytail: only open and PSK networks; enterprise (EAP) and WEP need nmtui
    function isOpen(n) {
        return n.security === WifiSecurityType.Open || n.security === WifiSecurityType.Owe;
    }

    function needsPassword(n) {
        return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(n.security);
    }

    implicitWidth: menu.width
    implicitHeight: asking ? password.height : menu.height

    onDeviceChanged: if (device)
        device.scannerEnabled = true
    Component.onCompleted: if (device)
        device.scannerEnabled = true
    Component.onDestruction: if (device)
        device.scannerEnabled = false

    Menu {
        id: menu
        visible: !root.asking
        closeOnPick: false
        placeholder: "wifi"
        items: [
            {
                text: "Wi-Fi: " + (Networking.wifiEnabled ? "on" : "off"),
                act: () => Networking.wifiEnabled = !Networking.wifiEnabled
            }
        ].concat(Array.from(root.device?.networks.values ?? []).sort((a, b) => b.connected - a.connected || b.signalStrength - a.signalStrength).map(n => ({
                    text: Theme.level(Theme.wifiIcons, n.signalStrength) + "  " + n.name,
                    detail: n.stateChanging ? "…" : n.connected ? "connected" : n.known ? "saved" : root.isOpen(n) ? "open" : root.needsPassword(n) ? "" : "unsupported",
                    act: () => {
                        if (n.connected)
                            n.disconnect();
                        else if (n.known || root.isOpen(n))
                            n.connect();
                        else if (root.needsPassword(n))
                            root.asking = n;
                    },
                    alt: () => n.forget()
                })))
    }

    Input {
        id: password
        visible: !!root.asking
        width: menu.width
        focus: visible
        prompt: (root.asking?.name ?? "") + " password: "
        echoMode: TextInput.Password
        onVisibleChanged: if (visible)
            forceActiveFocus()
        onAccepted: {
            root.asking.connectWithPsk(text);
            root.asking = null;
            text = "";
            menu.input.forceActiveFocus();
        }
        Keys.onEscapePressed: {
            root.asking = null;
            menu.input.forceActiveFocus();
        }
    }
}
