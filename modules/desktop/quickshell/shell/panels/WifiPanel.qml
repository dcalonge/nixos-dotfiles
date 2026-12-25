pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import qs.services
import qs.widgets

Panel {
    id: root

    readonly property var wifiDevice: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wiredDevice: Networking.devices.values.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var connectedNet: wifiDevice?.networks.values.find(n => n.connected) ?? null
    readonly property string kind: wiredDevice ? "ethernet" : (connectedNet || wifiDevice?.connected) ? "wifi" : "disconnected"

    property var info: ({})
    property real prevRx: 0
    property real prevTx: 0
    property real prevTime: 0
    property string prevIface: ""
    property real downRate: 0
    property real upRate: 0
    property var pingSamples: []
    property real pingLatency: -1
    property int packetLoss: 0
    property string activeUuid: ""

    property var expanded: null
    property var chosen: null
    property var failure: null
    property bool showSaved: false
    property var savedConnections: []
    property var revealed: null
    property string qrSvg: ""
    property string qrError: ""

    readonly property var networks: Array.from(wifiDevice?.networks.values ?? []).filter(n => n.name).sort((a, b) => b.connected - a.connected || b.known - a.known || b.signalStrength - a.signalStrength)
    readonly property var current: networks.includes(chosen) ? chosen : networks[0] ?? null
    readonly property string knownKey: networks.filter(n => n.known).map(n => n.name).join("\n")

    function isPsk(n) {
        return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(n.security);
    }

    function isEap(n) {
        return [WifiSecurityType.WpaEap, WifiSecurityType.Wpa2Eap].includes(n.security);
    }

    function needsCredentials(n) {
        return isPsk(n) || isEap(n);
    }

    function wantsCredentials(n) {
        return needsCredentials(n) && !n.connected && (!n.known || (failure?.network === n && failure.reason === ConnectionFailReason.NoSecrets));
    }

    function statusText(n) {
        if (n.stateChanging)
            return "Connecting…";
        if (n.connected)
            return Ui.hasCaptivePortal ? "Sign-in required" : "Connected";
        if (failure?.network === n)
            return failure.reason === ConnectionFailReason.NoSecrets ? "Wrong password" : "Failed: " + ConnectionFailReason.toString(failure.reason);
        if (n.known)
            return "Saved";
        if (Theme.wifiOpen(n))
            return "Open";
        if (isEap(n))
            return "Enterprise";
        return isPsk(n) ? "Secured" : "Unsupported";
    }

    function formatRate(bps) {
        if (!bps || bps < 1024)
            return Math.round(bps || 0) + " B/s";
        if (bps < 1024 * 1024)
            return (bps / 1024).toFixed(1) + " KB/s";
        return (bps / (1024 * 1024)).toFixed(1) + " MB/s";
    }

    function formatBytes(b) {
        const v = Number(b || 0);
        if (v < 1024 * 1024)
            return (v / 1024).toFixed(0) + " KB";
        if (v < 1024 * 1024 * 1024)
            return (v / (1024 * 1024)).toFixed(1) + " MB";
        return (v / (1024 * 1024 * 1024)).toFixed(2) + " GB";
    }

    function splitNmcli(line) {
        const fields = [""];
        for (let i = 0; i < line.length; i++) {
            if (line[i] === "\\" && i + 1 < line.length)
                fields[fields.length - 1] += line[++i];
            else if (line[i] === ":")
                fields.push("");
            else
                fields[fields.length - 1] += line[i];
        }
        return fields;
    }

    function wifiUri(ssid, password) {
        const esc = s => s.replace(/([\\;,:"])/g, "\\$1");
        return `WIFI:T:${password ? "WPA" : "nopass"};S:${esc(ssid)};P:${esc(password)};;`;
    }

    function openCaptivePortal() {
        Ui.launch(["xdg-open", "http://nmcheck.gnome.org/check_network_status.txt"]);
        portalRecheck.restart();
        Ui.close();
    }

    function connectEap(ssid, identity, password) {
        if (!wifiDevice || !identity || !password)
            return;
        eapProc.command = [
            "bash", "-c",
            `
set -o pipefail
ssid=$1
ifname=$2
IFS= read -r identity || exit 1
IFS= read -r password || exit 1
tmp="__qs_eap_$$_$RANDOM"
{
  printf 'set connection.interface-name\\n%s\\n' "$ifname"
  printf 'set 802-11-wireless.ssid\\n%s\\n' "$ssid"
  printf 'set 802-11-wireless-security.key-mgmt\\n%s\\n' 'wpa-eap'
  printf 'set 802-1x.eap\\n%s\\n' 'peap'
  printf 'set 802-1x.phase2-auth\\n%s\\n' 'mschapv2'
  printf 'set 802-1x.identity\\n%s\\n' "$identity"
  printf 'set 802-1x.password\\n%s\\n' "$password"
  printf 'set connection.autoconnect\\n%s\\n' 'no'
  printf '%s\\n' 'verify' 'save persistent' 'quit'
} | nmcli connection edit type wifi con-name "$tmp" || exit 1
nmcli connection up id "$tmp" || {
  nmcli connection delete id "$tmp" >/dev/null 2>&1
  exit 1
}
nmcli connection delete id "$ssid" >/dev/null 2>&1 || true
nmcli connection modify id "$tmp" connection.id "$ssid" connection.autoconnect yes
`,
            "bash", ssid, wifiDevice.name
        ];
        eapProc.credentials = identity + "\n" + password + "\n";
        eapProc.running = true;
    }

    function revealSecrets(conn) {
        if (!conn)
            return;
        const key = conn.uuid || conn.name;
        if (!key)
            return;
        if (revealed && (revealed.uuid === key || revealed.ssid === key)) {
            hideSecrets();
            return;
        }
        hideSecrets();
        qrError = "";
        secretsProc.connection = conn;
        secretsProc.usedPkexec = false;
        const target = conn.uuid ? ["uuid", conn.uuid] : ["id", conn.name];
        secretsProc.command = ["nmcli", "-s", "-g", "802-11-wireless.ssid,802-11-wireless-security.psk", "connection", "show"].concat(target);
        secretsProc.running = true;
    }

    function revealCurrentWifi() {
        if (!connectedNet)
            return;
        const match = savedConnections.find(c => c.name === connectedNet.name)
            ?? { name: connectedNet.name, uuid: activeUuid || "" };
        revealSecrets(match);
    }

    function hideSecrets() {
        revealed = null;
        qrSvg = "";
        qrError = "";
    }

    function activate(n) {
        if (!n)
            return;
        chosen = n;
        if (n.connected)
            n.disconnect();
        else if (wantsCredentials(n))
            expanded = n;
        else if (n.known || Theme.wifiOpen(n))
            n.connect();
    }

    function refreshAll() {
        if (Ui.connectivityChecksEnabled && kind !== "disconnected")
            Networking.checkConnectivity();
        if (!statsProc.running)
            statsProc.running = true;
        if (!savedProc.running)
            savedProc.running = true;
    }

    icon: kind === "ethernet" ? (Ui.networkRestricted ? "󰈂" : "󰈀") : !Networking.wifiEnabled ? "󰤮" : connectedNet ? (Ui.networkRestricted ? "󰤩" : Theme.wifiIcon(connectedNet, true)) : "󰤫"
    iconColor: Ui.networkRestricted ? Theme.error : Theme.fg
    iconOpacity: Networking.wifiEnabled || kind === "ethernet" ? 1.0 : 0.55
    title: kind === "ethernet" ? "Ethernet" : connectedNet ? connectedNet.name : kind === "wifi" ? (info.ssid || "Wi-Fi") : !Networking.wifiEnabled ? "Wi-Fi" : "Disconnected"
    meta: Ui.hasCaptivePortal ? "Sign-in required" : Ui.limitedAccess ? "Limited internet access" : kind === "ethernet" ? [info.iface || "Connected", info.speed ? info.speed + " Mbps" : ""].filter(s => s).join(" · ") : connectedNet ? `${Math.round(connectedNet.signalStrength * 100)}% signal` : !Networking.wifiEnabled ? "Turned off" : "Not connected"
    width: 410
    keys: [["↑↓ / j k", "select network"], ["Space / Enter", "connect / disconnect"], ["d", "forget selected"], ["s", "scan"], ["o", "Wi-Fi on/off"], ["q", "share Wi-Fi QR"]]
    Keys.onPressed: event => event.accepted = handleKey(event)

    function handleKey(event) {
        const [, dy] = Theme.direction(event);
        if (dy)
            chosen = Theme.pick(networks, current, dy);
        else if (Theme.activates(event))
            activate(current);
        else if (event.key === Qt.Key_D && current?.known)
            current.forget();
        else if (event.key === Qt.Key_S && wifiDevice)
            wifiDevice.scannerEnabled = !wifiDevice.scannerEnabled;
        else if (event.key === Qt.Key_O)
            Networking.wifiEnabled = !Networking.wifiEnabled;
        else if (event.key === Qt.Key_Q && connectedNet)
            revealCurrentWifi();
        else
            return false;
        return true;
    }

    actions: [
        IconButton {
            visible: !!root.connectedNet && !root.isEap(root.connectedNet)
            anchors.verticalCenter: parent.verticalCenter
            icon: "󰐲"
            active: root.revealed?.uuid === root.activeUuid && !!root.revealed
            tip: "Share Wi-Fi QR & password"
            onClicked: root.revealCurrentWifi()
        },
        Spinner {
            anchors.verticalCenter: parent.verticalCenter
            running: Networking.wifiEnabled && (root.wifiDevice?.scannerEnabled ?? false)
            stoppable: true
            onStop: root.wifiDevice.scannerEnabled = false
        },
        IconButton {
            visible: Networking.wifiEnabled && !!root.wifiDevice && !root.wifiDevice.scannerEnabled
            anchors.verticalCenter: parent.verticalCenter
            icon: "󰑐"
            fontSize: Theme.fontIconLarge
            tip: "Scan for Wi-Fi networks"
            onClicked: {
                root.wifiDevice.scannerEnabled = true;
                root.refreshAll();
            }
        },
        Toggle {
            visible: !!root.wifiDevice
            anchors.verticalCenter: parent.verticalCenter
            checked: Networking.wifiEnabled
            tip: Networking.wifiEnabled ? "Turn Wi-Fi off" : "Turn Wi-Fi on"
            onToggled: Networking.wifiEnabled = !checked
        }
    ]

    onKnownKeyChanged: if (!savedProc.running)
        savedProc.running = true
    onKindChanged: refreshAll()
    Component.onCompleted: {
        if (wifiDevice)
            wifiDevice.scannerEnabled = true;
        refreshAll();
    }
    Component.onDestruction: if (wifiDevice)
        wifiDevice.scannerEnabled = false

    Timer {
        running: root.wifiDevice?.scannerEnabled ?? false
        interval: 15000
        onTriggered: if (root.wifiDevice)
            root.wifiDevice.scannerEnabled = false
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: if (!statsProc.running)
            statsProc.running = true
    }

    Timer {
        id: portalRecheck
        interval: 5000
        repeat: true
        running: Ui.networkRestricted && Ui.connectivityChecksEnabled
        onTriggered: Networking.checkConnectivity()
    }

    Process {
        id: statsProc
        command: [
            "bash", "-c",
            `route=$(ip -4 route show default 2>/dev/null | head -n1)
iface=$(printf '%s' "$route" | awk '{for(i=1;i<=NF;i++) if($i=="dev"){print $(i+1); exit}}')
gw=$(printf '%s' "$route" | awk '{for(i=1;i<=NF;i++) if($i=="via"){print $(i+1); exit}}')
[ -z "$iface" ] && exit 0
ip=$(ip -4 -o addr show dev "$iface" 2>/dev/null | awk '{print $4; exit}' | cut -d/ -f1)
mac=$(cat "/sys/class/net/$iface/address" 2>/dev/null)
rx=$(cat "/sys/class/net/$iface/statistics/rx_bytes" 2>/dev/null)
tx=$(cat "/sys/class/net/$iface/statistics/tx_bytes" 2>/dev/null)
spd=$(cat "/sys/class/net/$iface/speed" 2>/dev/null)
[ "$spd" = "-1" ] && spd=""
uuid=$(nmcli -t -f UUID,DEVICE connection show --active 2>/dev/null | awk -F: -v d="$iface" '$2==d{print $1; exit}')
dns=$(nmcli -t -f IP4.DNS device show "$iface" 2>/dev/null | cut -d: -f2- | paste -sd ", " -)
ping_ms=$(ping -n -c 1 -W 1 1.1.1.1 2>/dev/null | sed -n 's/.*time=\\([0-9.]*\\).*/\\1/p')
printf 'iface\\t%s\\ngw\\t%s\\nip\\t%s\\nmac\\t%s\\nrx\\t%s\\ntx\\t%s\\nspeed\\t%s\\nuuid\\t%s\\ndns\\t%s\\nping\\t%s\\n' "$iface" "$gw" "$ip" "$mac" "$rx" "$tx" "$spd" "$uuid" "$dns" "$ping_ms"`
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const next = {};
                for (const line of text.split("\n")) {
                    const idx = line.indexOf("\t");
                    if (idx > 0)
                        next[line.slice(0, idx)] = line.slice(idx + 1).trim();
                }
                root.info = next;
                root.activeUuid = next.uuid || "";

                const now = Date.now() / 1000;
                const rx = parseFloat(next.rx || "0");
                const tx = parseFloat(next.tx || "0");
                if (next.iface && next.iface === root.prevIface && root.prevTime > 0 && now > root.prevTime) {
                    const dt = now - root.prevTime;
                    root.downRate = Math.max(0, (rx - root.prevRx) / dt);
                    root.upRate = Math.max(0, (tx - root.prevTx) / dt);
                } else {
                    root.downRate = 0;
                    root.upRate = 0;
                }
                root.prevIface = next.iface || "";
                root.prevRx = rx;
                root.prevTx = tx;
                root.prevTime = now;

                if (next.iface && !Ui.networkRestricted) {
                    const p = parseFloat(next.ping);
                    const samples = root.pingSamples.slice(-19);
                    samples.push(isNaN(p) ? null : p);
                    root.pingSamples = samples;
                    const good = samples.filter(v => v !== null);
                    root.pingLatency = good.length ? good.slice(-5).reduce((a, b) => a + b, 0) / Math.min(5, good.length) : -1;
                    root.packetLoss = Math.round(((samples.length - good.length) / samples.length) * 100);
                } else {
                    root.pingSamples = [];
                    root.pingLatency = -1;
                    root.packetLoss = 0;
                }
            }
        }
    }

    Process {
        id: eapProc

        property string credentials: ""
        stdinEnabled: true
        onStarted: {
            write(credentials);
            credentials = "";
        }
        onExited: {
            root.expanded = null;
            root.refreshAll();
        }
    }

    Process {
        id: savedProc
        command: ["nmcli", "-t", "-f", "NAME,UUID,TYPE,AUTOCONNECT", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.savedConnections = text.split("\n").filter(l => l).map(root.splitNmcli).filter(f => f[2] === "802-11-wireless").map(f => ({
                            name: f[0],
                            uuid: f[1],
                            auto: f[3] === "yes"
                        })).sort((a, b) => a.name.localeCompare(b.name));
            }
        }
    }

    Process {
        id: nmModifyProc
        onExited: if (!savedProc.running)
            savedProc.running = true
    }

    Process {
        id: secretsProc

        property var connection
        property bool usedPkexec: false

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                const unesc = s => (s || "").replace(/\\:/g, ":").trim();
                const ssid = unesc(lines[0]) || secretsProc.connection?.name || "";
                const password = unesc(lines[1]);
                if (!ssid)
                    return;
                root.revealed = {
                    uuid: secretsProc.connection?.uuid || ssid,
                    ssid,
                    password
                };
                qrProc.command = ["qrencode", "-t", "SVG", "-m", "2", "-o", "-", root.wifiUri(ssid, password)];
                qrProc.running = true;
            }
        }
        onExited: code => {
            if (code === 0)
                return;
            if (!usedPkexec && connection) {
                usedPkexec = true;
                const target = connection.uuid ? ["uuid", connection.uuid] : ["id", connection.name];
                command = ["pkexec", "nmcli", "-s", "-g", "802-11-wireless.ssid,802-11-wireless-security.psk", "connection", "show"].concat(target);
                running = true;
            } else {
                root.qrError = "Could not read Wi-Fi credentials";
            }
        }
    }

    Process {
        id: qrProc
        stdout: StdioCollector {
            onStreamFinished: root.qrSvg = "data:image/svg+xml;base64," + Qt.btoa(text)
        }
    }

    Action {
        visible: Ui.networkRestricted
        width: parent.width
        height: 36
        urgent: true
        icon: "󰏌"
        text: Ui.hasCaptivePortal ? "Sign in to network" : "Limited access — open portal login"
        onClicked: root.openCaptivePortal()
    }

    Rectangle {
        visible: !!root.revealed || root.qrError !== ""
        width: parent.width
        implicitHeight: qrCol.implicitHeight + 20
        color: Theme.normalFill
        border.width: 1
        border.color: root.qrError ? Theme.error : Theme.normalBorder

        Column {
            id: qrCol
            x: 10
            y: 10
            width: parent.width - 20
            spacing: 8

            Item {
                width: parent.width
                height: 20

                Heading {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.revealed ? "Share · " + root.revealed.ssid : "Wi-Fi Credentials"
                }

                IconButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    size: 20
                    fontSize: Theme.smallSize
                    icon: "✕"
                    tip: "Close"
                    onClicked: root.hideSecrets()
                }
            }

            Label {
                visible: root.qrError !== ""
                text: root.qrError
                color: Theme.error
                font.pixelSize: Theme.smallSize
            }

            Row {
                visible: !!root.revealed
                width: parent.width
                spacing: 12

                Rectangle {
                    width: 124
                    height: 124
                    color: "#ffffff"

                    Image {
                        anchors.fill: parent
                        anchors.margins: 4
                        source: root.qrSvg
                        sourceSize: Theme.sourceSize(source, 116, 116, root.dpr)
                        fillMode: Image.PreserveAspectFit
                        smooth: false
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 136
                    spacing: 6

                    Label {
                        text: "PASSWORD"
                        color: Theme.dim
                        font.pixelSize: Theme.fontCaption
                        font.bold: true
                        font.letterSpacing: 1
                    }

                    Label {
                        width: parent.width
                        text: root.revealed?.password || "None (open network)"
                        wrapMode: Text.WrapAnywhere
                        font.pixelSize: Theme.smallSize
                    }

                    Action {
                        visible: !!(root.revealed?.password)
                        icon: "󰆏"
                        text: "Copy password"
                        onClicked: Theme.copyText(root.revealed.password)
                    }
                }
            }
        }
    }

    Column {
        visible: root.kind !== "disconnected" || !!root.info.iface
        width: parent.width
        spacing: 4

        GridLayout {
            width: parent.width
            columns: 2
            columnSpacing: 16
            rowSpacing: 4

            InfoPair {
                Layout.fillWidth: true
                label: "Ping"
                value: root.pingLatency >= 0 ? Math.round(root.pingLatency) + " ms" : "--"
                valueColor: root.packetLoss > 0 ? Theme.error : Theme.fg
            }
            InfoPair {
                Layout.fillWidth: true
                label: "Loss"
                value: root.pingSamples.length > 0 ? root.packetLoss + "%" : "--"
                valueColor: root.packetLoss > 0 ? Theme.error : Theme.fg
            }
            InfoPair {
                Layout.fillWidth: true
                label: "Receiving"
                value: root.info.rx !== undefined ? root.formatRate(root.downRate) : "--"
            }
            InfoPair {
                Layout.fillWidth: true
                label: "Sending"
                value: root.info.tx !== undefined ? root.formatRate(root.upRate) : "--"
            }
            InfoPair {
                Layout.fillWidth: true
                label: "Downloaded"
                value: root.info.rx !== undefined ? root.formatBytes(root.info.rx) : "--"
            }
            InfoPair {
                Layout.fillWidth: true
                label: "Uploaded"
                value: root.info.tx !== undefined ? root.formatBytes(root.info.tx) : "--"
            }
            InfoPair {
                Layout.fillWidth: true
                label: "IP"
                value: root.info.ip || "--"
                copyable: true
            }
            InfoPair {
                Layout.fillWidth: true
                label: "Gateway"
                value: root.info.gw || "--"
                copyable: true
            }
            InfoPair {
                Layout.fillWidth: true
                label: "DNS"
                value: root.info.dns || "--"
                copyable: true
            }
            InfoPair {
                Layout.fillWidth: true
                label: "MAC"
                value: root.info.mac || "--"
                copyable: true
            }
        }
    }

    Separator {
        visible: !!root.wifiDevice
    }

    Label {
        visible: !Networking.wifiEnabled || !root.wifiDevice
        text: !root.wifiDevice ? "No Wi-Fi adapter detected" : "Turn Wi-Fi on to see nearby networks"
        color: Theme.dim
        font.pixelSize: Theme.smallSize
    }

    ScrollList {
        visible: Networking.wifiEnabled && !!root.wifiDevice
        maxHeight: 240

        Column {
            width: parent.width
            spacing: 3

            Heading {
                visible: root.networks.length > 0
                text: "Wi-Fi Networks"
                detail: root.wifiDevice?.scannerEnabled ? "Scanning…" : ""
            }

            Repeater {
                model: ScriptModel {
                    values: root.networks
                }

                Column {
                    id: entry

                    required property var modelData
                    readonly property var n: modelData
                    readonly property bool open: root.expanded === n
                    readonly property bool askCreds: root.wantsCredentials(n)
                    readonly property bool isEnterprise: root.isEap(n)

                    width: parent.width
                    spacing: 4

                    Connections {
                        target: entry.n

                        function onConnectionFailed(reason) {
                            root.failure = {
                                network: entry.n,
                                reason
                            };
                            if (root.wantsCredentials(entry.n))
                                root.expanded = entry.n;
                        }

                        function onConnectedChanged() {
                            if (entry.n.connected && root.failure?.network === entry.n)
                                root.failure = null;
                        }
                    }

                    Tile {
                        id: netTile
                        width: parent.width
                        icon: entry.n.connected && Ui.networkRestricted ? "󰤩" : Theme.wifiIcon(entry.n, true)
                        text: entry.n.name
                        detail: root.statusText(entry.n)
                        detailColor: (root.failure?.network === entry.n || (entry.n.connected && Ui.hasCaptivePortal)) ? Theme.error : Theme.dim
                        active: entry.n.connected
                        selected: entry.n === root.current
                        onClicked: {
                            root.chosen = entry.n;
                            if (entry.n.connected)
                                entry.n.disconnect();
                            else if (entry.askCreds)
                                root.expanded = entry.open ? null : entry.n;
                            else if (entry.n.known || Theme.wifiOpen(entry.n))
                                entry.n.connect();
                        }

                        Label {
                            visible: !entry.n.known && root.needsCredentials(entry.n) && !netTile.hovered
                            anchors.verticalCenter: parent.verticalCenter
                            width: 24
                            horizontalAlignment: Text.AlignHCenter
                            text: "󰌾"
                            color: Theme.dim
                            font.pixelSize: Theme.smallSize
                        }

                        IconButton {
                            visible: entry.n.known && (netTile.hovered || netTile.selected)
                            icon: "󰅙"
                            size: 24
                            fontSize: Theme.fontSubtitle
                            urgent: true
                            tip: "Forget network"
                            onClicked: entry.n.forget()
                        }
                    }

                    Column {
                        visible: entry.open && entry.askCreds
                        x: 12
                        width: parent.width - 24
                        spacing: 6
                        bottomPadding: 6

                        Input {
                            id: identityInput
                            visible: entry.isEnterprise
                            width: parent.width
                            height: 30
                            framed: true
                            placeholder: "Username / Identity"
                            onAccepted: passwordInput.forceActiveFocus()
                            Keys.onEscapePressed: root.expanded = null
                        }

                        Row {
                            width: parent.width
                            spacing: 6

                            Input {
                                id: passwordInput
                                width: parent.width - connectBtn.width - 6
                                height: 30
                                framed: true
                                password: true
                                revealable: true
                                placeholder: "Passphrase"
                                onVisibleChanged: {
                                    if (visible) {
                                        if (entry.isEnterprise)
                                            identityInput.forceActiveFocus();
                                        else
                                            forceActiveFocus();
                                    } else {
                                        root.forceActiveFocus();
                                    }
                                }
                                onAccepted: connectBtn.clicked()
                                Keys.onEscapePressed: root.expanded = null
                            }

                            Action {
                                id: connectBtn
                                primary: true
                                height: 30
                                text: "Join"
                                onClicked: {
                                    if (entry.isEnterprise)
                                        root.connectEap(entry.n.name, identityInput.text, passwordInput.text);
                                    else
                                        entry.n.connectWithPsk(passwordInput.text);
                                    identityInput.text = "";
                                    passwordInput.text = "";
                                    root.expanded = null;
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Separator {
        visible: root.savedConnections.length > 0
    }

    FoldHeader {
        visible: root.savedConnections.length > 0
        expanded: root.showSaved
        title: "Saved networks (" + root.savedConnections.length + ")"
        onToggled: root.showSaved = !root.showSaved
    }

    ScrollList {
        visible: root.showSaved && root.savedConnections.length > 0
        maxHeight: 160

        Column {
            width: parent.width
            spacing: 2

            Repeater {
                model: root.savedConnections

                Tile {
                    id: savedTile

                    required property var modelData

                    width: parent.width
                    clickable: false
                    icon: "󰤨"
                    text: modelData.name
                    detail: modelData.auto ? "Auto-connect" : "Manual"
                    active: modelData.name === root.connectedNet?.name

                    Toggle {
                        anchors.verticalCenter: parent.verticalCenter
                        compact: true
                        checked: savedTile.modelData.auto
                        tip: "Connect automatically"
                        onToggled: {
                            nmModifyProc.command = ["nmcli", "connection", "modify", "uuid", savedTile.modelData.uuid, "connection.autoconnect", checked ? "no" : "yes"];
                            nmModifyProc.running = true;
                        }
                    }

                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "󰐲"
                        size: 24
                        active: root.revealed?.uuid === savedTile.modelData.uuid
                        tip: "Show password & QR"
                        onClicked: root.revealSecrets(savedTile.modelData)
                    }

                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "󰅙"
                        size: 24
                        urgent: true
                        tip: "Forget saved network"
                        onClicked: {
                            if (root.revealed?.uuid === savedTile.modelData.uuid)
                                root.hideSecrets();
                            nmModifyProc.command = ["nmcli", "connection", "delete", "uuid", savedTile.modelData.uuid];
                            nmModifyProc.running = true;
                        }
                    }
                }
            }
        }
    }
}
