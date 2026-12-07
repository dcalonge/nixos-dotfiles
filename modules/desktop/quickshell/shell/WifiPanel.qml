import QtQuick
import Quickshell
import Quickshell.Networking

Panel {
    id: root

    readonly property var device: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    property var expanded: null
    property var chosen: null
    property var failure: null
    // Hidden networks have no name and can't be joined from here
    readonly property var networks: Array.from(device?.networks.values ?? []).filter(n => n.name).sort((a, b) => b.connected - a.connected || b.known - a.known || b.signalStrength - a.signalStrength)
    // The selection follows the network, not its row, as the list re-sorts
    readonly property var current: networks.includes(chosen) ? chosen : networks[0] ?? null

    function isOpen(n) {
        return n.security === WifiSecurityType.Open || n.security === WifiSecurityType.Owe;
    }

    // ponytail: open and PSK networks only; enterprise (EAP) and WEP need nmtui
    function needsPassword(n) {
        return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(n.security);
    }

    function wantsPassword(n) {
        return needsPassword(n) && !n.connected && (!n.known || failure?.network === n && failure.reason === ConnectionFailReason.NoSecrets);
    }

    function status(n) {
        if (n.stateChanging)
            return "Connecting…";
        if (n.connected)
            return "Connected";
        if (failure?.network === n)
            return failure.reason === ConnectionFailReason.NoSecrets ? "Wrong password" : "Failed: " + ConnectionFailReason.toString(failure.reason);
        if (n.known)
            return "Saved";
        if (isOpen(n))
            return "Open";
        return needsPassword(n) ? "Secured" : "Unsupported, use nmtui";
    }

    function activate(n) {
        if (!n)
            return;
        chosen = n;
        if (n.connected)
            n.disconnect();
        else if (wantsPassword(n))
            expanded = n;
        else if (n.known || isOpen(n))
            n.connect();
    }

    icon: "󰤨"
    title: "Wi-Fi"
    keys: [["↑↓ / j k", "select"], ["Space / Enter", "connect or disconnect"], ["d", "forget"], ["s", "scan"], ["o", "Wi-Fi on/off"]]
    Keys.onPressed: event => event.accepted = handleKey(event)

    function handleKey(event) {
        const [, dy] = Theme.direction(event);
        if (dy)
            chosen = Theme.pick(networks, current, dy);
        else if (Theme.activates(event))
            activate(current);
        else if (event.key === Qt.Key_D && current?.known)
            current.forget();
        else if (event.key === Qt.Key_S && device)
            device.scannerEnabled = !device.scannerEnabled;
        else if (event.key === Qt.Key_O)
            Networking.wifiEnabled = !Networking.wifiEnabled;
        else
            return false;
        return true;
    }
    actions: [
        Spinner {
            anchors.verticalCenter: parent.verticalCenter
            running: Networking.wifiEnabled && (root.device?.scannerEnabled ?? false)
        },
        Action {
            visible: Networking.wifiEnabled && !!root.device
            text: "Scan"
            active: root.device?.scannerEnabled ?? false
            onClicked: root.device.scannerEnabled = !root.device.scannerEnabled
        },
        Toggle {
            anchors.verticalCenter: parent.verticalCenter
            checked: Networking.wifiEnabled
            onToggled: Networking.wifiEnabled = !checked
        }
    ]

    onDeviceChanged: if (device)
        device.scannerEnabled = true
    Component.onCompleted: if (device)
        device.scannerEnabled = true
    Component.onDestruction: if (device)
        device.scannerEnabled = false

    Label {
        visible: !Networking.wifiEnabled || !root.device
        text: !root.device ? "No Wi-Fi device" : "Wi-Fi is off"
        color: Theme.dim
    }

    ScrollList {
        visible: Networking.wifiEnabled && !!root.device

        Repeater {
            model: ScriptModel {
                values: root.networks
            }

            Column {
                id: entry

                required property var modelData
                readonly property var n: modelData
                readonly property bool open: root.expanded === n
                readonly property bool askPassword: root.wantsPassword(n)

                width: parent.width

                Connections {
                    target: entry.n

                    function onConnectionFailed(reason) {
                        root.failure = {
                            network: entry.n,
                            reason
                        };
                        if (root.wantsPassword(entry.n))
                            root.expanded = entry.n;
                    }

                    function onConnectedChanged() {
                        if (entry.n.connected && root.failure?.network === entry.n)
                            root.failure = null;
                    }
                }

                Tile {
                    width: parent.width
                    icon: Theme.level(Theme.wifiIcons, entry.n.signalStrength)
                    text: entry.n.name
                    detail: root.status(entry.n)
                    active: entry.n.connected
                    selected: entry.n === root.current
                    onClicked: {
                        root.chosen = entry.n;
                        root.expanded = entry.open ? null : entry.n;
                    }

                    Label {
                        visible: !root.isOpen(entry.n)
                        text: "󰌾"
                        color: Theme.dim
                    }
                }

                Row {
                    visible: entry.open
                    x: 36
                    height: visible ? 36 : 0
                    spacing: Theme.pad / 2

                    Input {
                        id: password
                        visible: entry.askPassword
                        anchors.verticalCenter: parent.verticalCenter
                        width: 180
                        height: 26
                        framed: true
                        prompt: ""
                        placeholder: "Password"
                        echoMode: TextInput.Password
                        onVisibleChanged: visible ? forceActiveFocus() : root.forceActiveFocus()
                        onAccepted: connect.clicked()
                        Keys.onEscapePressed: root.expanded = null
                    }

                    Action {
                        id: connect
                        visible: entry.n.connected || entry.n.known || root.isOpen(entry.n) || entry.askPassword
                        anchors.verticalCenter: parent.verticalCenter
                        primary: !entry.n.connected
                        text: entry.n.connected ? "Disconnect" : "Connect"
                        onClicked: {
                            if (entry.n.connected)
                                entry.n.disconnect();
                            else if (entry.askPassword)
                                entry.n.connectWithPsk(password.text);
                            else
                                entry.n.connect();
                            password.text = "";
                            root.expanded = null;
                        }
                    }

                    Action {
                        visible: entry.n.known
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Forget"
                        onClicked: {
                            entry.n.forget();
                            root.expanded = null;
                        }
                    }
                }
            }
        }
    }
}
