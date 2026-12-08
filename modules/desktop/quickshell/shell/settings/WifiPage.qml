pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import Quickshell.Networking
import qs.panels
import qs.services
import qs.widgets

Column {
    id: root

    readonly property var device: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var network: device?.networks.values.find(n => n.connected) ?? null
    readonly property string known: Array.from(device?.networks.values ?? []).filter(n => n.known).map(n => n.name).join("\n")
    readonly property var labels: ({
            "GENERAL.HWADDR": "MAC address",
            "IP4.ADDRESS": "IP address",
            "IP4.GATEWAY": "Gateway",
            "IP4.DNS": "DNS"
        })
    property var details: []
    property var saved: []
    property var revealed: null
    property string error
    property string qr
    readonly property alias keys: panel.keys

    function toggleHelp() {
        panel.toggleHelp();
    }

    function split(line) {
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

    function lines(text) {
        return text.split("\n").filter(l => l).map(split);
    }

    function refresh() {
        list.running = true;
        if (device && network) {
            show.command = ["nmcli", "-t", "-f", Object.keys(labels).join(","), "device", "show", device.name];
            show.running = true;
        } else {
            details = [];
        }
    }

    function run(command) {
        change.command = command;
        change.running = true;
    }

    function reveal(connection) {
        hide();
        error = "";
        secrets.connection = connection;
        secrets.running = true;
    }

    function hide() {
        revealed = null;
        qr = "";
    }

    function wifiUri(ssid, password) {
        const escape = s => s.replace(/([\\;,:"])/g, "\\$1");
        return `WIFI:T:${password ? "WPA" : "nopass"};S:${escape(ssid)};P:${escape(password)};;`;
    }

    spacing: Theme.pad
    onNetworkChanged: refresh()
    onKnownChanged: list.running = true
    Component.onCompleted: refresh()

    Process {
        id: show
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {};
                for (const [key, value] of root.lines(text)) {
                    const label = root.labels[key.replace(/\[\d+\]$/, "")];
                    if (label && value)
                        found[label] = (found[label] ? found[label] + ", " : "") + value;
                }
                root.details = Object.entries(found);
            }
        }
    }

    Process {
        id: list
        command: ["nmcli", "-t", "-f", "NAME,UUID,TYPE,AUTOCONNECT", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: root.saved = root.lines(text).filter(f => f[2] === "802-11-wireless").map(f => ({
                        name: f[0],
                        uuid: f[1],
                        auto: f[3] === "yes"
                    })).sort((a, b) => a.name.localeCompare(b.name))
        }
    }

    Process {
        id: change
        onExited: root.refresh()
    }

    Process {
        id: secrets

        property var connection

        command: ["pkexec", "nmcli", "-s", "-g", "802-11-wireless.ssid,802-11-wireless-security.psk", "connection", "show", "uuid", connection?.uuid ?? ""]
        stdout: StdioCollector {
            onStreamFinished: {
                const [ssid, password] = [].concat(...root.lines(text));
                if (!ssid)
                    return;
                root.revealed = {
                    uuid: secrets.connection.uuid,
                    password: password ?? ""
                };
                encode.command = ["qrencode", "-t", "SVG", "-m", "2", "-o", "-", root.wifiUri(ssid, password ?? "")];
                encode.running = true;
            }
        }
        onExited: code => {
            if (code !== 0)
                root.error = "Authentication failed or cancelled";
        }
    }

    Process {
        id: encode
        stdout: StdioCollector {
            onStreamFinished: root.qr = "data:image/svg+xml;base64," + Qt.btoa(text)
        }
    }

    WifiPanel {
        id: panel
        width: parent.width
        page: true
    }

    Column {
        x: Theme.pad
        width: parent.width - 2 * Theme.pad
        spacing: Theme.pad

        Section {
            visible: root.details.length > 0
            title: "Connection"

            Grid {
                columns: 2
                columnSpacing: Theme.pad * 2
                rowSpacing: 4

                Repeater {
                    model: [].concat(...root.details)

                    Label {
                        required property string modelData
                        required property int index

                        text: modelData
                        color: index % 2 ? Theme.fg : Theme.dim
                    }
                }
            }
        }

        Section {
            visible: root.saved.length > 0
            title: "Saved networks"

            Label {
                visible: !!root.error
                text: root.error
                color: Theme.error
            }

            Repeater {
                model: root.saved

                Column {
                    id: entry

                    required property var modelData
                    readonly property bool shown: root.revealed?.uuid === modelData.uuid

                    width: parent.width

                    Tile {
                        width: parent.width
                        clickable: false
                        icon: "󰤨"
                        text: entry.modelData.name
                        active: entry.modelData.name === root.network?.name

                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Connect automatically"
                            color: Theme.dim
                        }

                        Toggle {
                            anchors.verticalCenter: parent.verticalCenter
                            checked: entry.modelData.auto
                            onToggled: root.run(["nmcli", "connection", "modify", "uuid", entry.modelData.uuid, "connection.autoconnect", checked ? "no" : "yes"])
                        }

                        Action {
                            anchors.verticalCenter: parent.verticalCenter
                            text: entry.shown ? "Hide" : "Password"
                            onClicked: entry.shown ? root.hide() : root.reveal(entry.modelData)
                        }

                        Action {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Forget"
                            onClicked: root.run(["nmcli", "connection", "delete", "uuid", entry.modelData.uuid])
                        }
                    }

                    Row {
                        visible: entry.shown
                        x: 36
                        height: visible ? implicitHeight + Theme.pad : 0
                        spacing: Theme.pad

                        Image {
                            width: 160
                            height: 160
                            source: entry.shown ? root.qr : ""
                            sourceSize: Qt.size(width, height)
                            fillMode: Image.PreserveAspectFit
                        }

                        Column {
                            spacing: 4

                            Label {
                                text: "Password"
                                color: Theme.dim
                            }

                            TextEdit {
                                readOnly: true
                                selectByMouse: true
                                text: entry.shown ? root.revealed.password || "None (open network)" : ""
                                color: Theme.fg
                                selectionColor: Theme.sel
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize
                            }

                            Label {
                                text: "Scan the code to join"
                                color: Theme.dim
                                font.pixelSize: Theme.smallSize
                            }
                        }
                    }
                }
            }
        }
    }
}
