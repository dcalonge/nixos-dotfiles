pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.WindowManager
import qs.services
import qs.widgets

PanelWindow {
    id: bar

    property bool trayOpen: false

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var recorders: Pipewire.nodes.values.filter(n => n.isStream && !n.isSink)
    // Quickshell leaves video streams (screen sharing, webcam) untyped; their media.class needs binding
    readonly property var untyped: Pipewire.nodes.values.filter(n => n.type === PwNodeType.Untracked)
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var network: wifi?.networks.values.find(n => n.connected) ?? null
    readonly property bool wired: Networking.devices.values.some(d => d.type === DeviceType.Wired && d.connected)
    readonly property var battery: UPower.displayDevice
    readonly property var sharing: untyped.filter(n => n.properties["media.class"] === "Stream/Input/Video")

    // ext-workspace order: by the coordinates the compositor gives, then by name (numbers numerically)
    function workspaceOrder(a, b) {
        const ca = a.coordinates[0] ?? 0, cb = b.coordinates[0] ?? 0;
        if (ca !== cb)
            return ca - cb;
        const na = Number(a.name), nb = Number(b.name);
        return isNaN(na) || isNaN(nb) ? a.name.localeCompare(b.name) : na - nb;
    }

    function users(label, nodes) {
        return label + ": " + nodes.map(n => n.properties["application.name"] || n.name).join(", ");
    }

    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Theme.barHeight
    color: Theme.bg
    WlrLayershell.namespace: "qs-bar"

    PwObjectTracker {
        objects: [bar.sink, bar.source].concat(bar.recorders, bar.untyped)
    }

    HoverHandler {
        id: hover
        onHoveredChanged: if (!hovered && !trayMenu.visible)
            bar.trayOpen = false
    }

    IdleInhibitor {
        window: bar
        enabled: Ui.awake
    }

    TrayMenu {
        id: trayMenu
        onVisibleChanged: if (!visible && !hover.hovered)
            bar.trayOpen = false
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    component Button: Label {
        id: button

        property string tip
        property bool clickable: true

        signal clicked(var mouse)
        signal scrolled(int step)

        height: parent.height
        opacity: clickable && area.containsMouse ? 0.7 : 1

        Tooltip {
            target: button
            text: button.tip
            shown: area.containsMouse
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => button.clicked(mouse)
            onWheel: wheel => {
                const step = Theme.wheelStep(wheel);
                if (step)
                    button.scrolled(step);
            }
        }
    }

    Row {
        anchors {
            left: parent.left
            leftMargin: Theme.pad
            top: parent.top
            bottom: parent.bottom
        }

        Repeater {
            model: Array.from(WindowManager.screenProjection(bar.screen).windowsets).filter(w => w.shouldDisplay).sort(bar.workspaceOrder)

            Button {
                required property var modelData

                width: Math.max(24, implicitWidth + Theme.pad)
                horizontalAlignment: Text.AlignHCenter
                text: modelData.active ? "󱓻" : modelData.name
                onClicked: modelData.activate()
            }
        }
    }

    Row {
        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            bottom: parent.bottom
        }
        spacing: Theme.barSpacing

        Label {
            height: parent.height
            text: clock.date.toLocaleString(Qt.locale(), "MMMM dd HH:mm")
        }

        Button {
            readonly property var now: Weather.now

            text: Weather.text
            tip: now ? `${Weather.describe(now.weather_code)}\nFeels ${Math.round(now.apparent_temperature)}°  Hum ${now.relative_humidity_2m}%  Wind ${Math.round(now.wind_speed_10m)} km/h ${Weather.compass(now.wind_direction_10m)}` : Weather.error
            onClicked: Ui.toggle("weather")
        }

        Button {
            text: "󰏕 " + Updates.entries.length
            tip: Updates.entries.join("\n") || "Up to date"
            onClicked: Ui.toggle("updates")
        }

        Button {
            readonly property var mics: bar.recorders.filter(n => n.type & PwNodeType.Audio)

            visible: mics.length > 0
            clickable: false
            text: "󰍬"
            color: Theme.accent
            tip: bar.users("Microphone", mics)
        }

        Button {
            visible: bar.sharing.length > 0
            clickable: false
            text: "󰹑"
            color: Theme.accent
            tip: bar.users("Screen sharing", bar.sharing)
        }
    }

    Row {
        anchors {
            right: parent.right
            rightMargin: Theme.pad
            top: parent.top
            bottom: parent.bottom
        }
        spacing: Theme.barSpacing

        Row {
            visible: bar.trayOpen
            height: parent.height
            spacing: Theme.barSpacing

            Repeater {
                model: SystemTray.items

                MouseArea {
                    id: trayItem

                    required property var modelData

                    visible: modelData.status !== Status.Passive
                    width: 14
                    height: parent.height
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.LeftButton && !modelData.onlyMenu) {
                            modelData.activate();
                        } else if (modelData.hasMenu) {
                            trayMenu.show(trayItem, modelData.menu);
                        }
                    }

                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: 14
                        source: trayItem.modelData.icon
                    }

                    Tooltip {
                        target: trayItem
                        text: trayItem.modelData.tooltipTitle || trayItem.modelData.title
                        shown: trayItem.containsMouse && !trayMenu.visible
                    }
                }
            }
        }

        Button {
            visible: SystemTray.items.values.some(i => i.status !== Status.Passive)
            text: "\uf47d"
            onClicked: bar.trayOpen = !bar.trayOpen
        }

        Button {
            text: Ui.awake ? "󰅶" : "󰛊"
            tip: Ui.awake ? "Keeping awake" : "Keep awake"
            onClicked: Ui.awake = !Ui.awake
        }

        Button {
            readonly property var audio: bar.sink?.audio ?? null

            text: (bar.source?.audio && !bar.source.audio.muted ? "󰍬  " : "") + Theme.volumeIcon(audio)
            tip: audio ? "Volume: " + Math.round(audio.volume * 100) + "%" + (audio.muted ? " (muted)" : "") : ""
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    audio.muted = !audio.muted;
                else
                    Ui.toggle("audio");
            }
            onScrolled: step => Theme.nudgeVolume(audio, step)
        }

        Button {
            text: Brightness.available ? Theme.brightnessIcon(Brightness.percent) : "󰍹"
            tip: Brightness.available ? "Brightness: " + Brightness.percent + "%" : "Displays"
            onClicked: Ui.toggle("displays")
            onScrolled: step => Brightness.change(step)
        }

        Button {
            readonly property var connected: bar.adapter?.devices.values.filter(d => d.connected) ?? []

            text: !bar.adapter?.enabled ? "󰂲" : connected.length ? "󰂱" : "󰂯"
            tip: !bar.adapter?.enabled ? "Off" : connected.map(d => d.name + (d.batteryAvailable ? " | Battery: " + Math.round(d.battery * 100) + "%" : "")).join("\n") || "No devices connected"
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton && bar.adapter)
                    bar.adapter.enabled = !bar.adapter.enabled;
                else
                    Ui.toggle("bluetooth");
            }
        }

        Button {
            text: bar.wired ? "󰈀" : !Networking.wifiEnabled ? "󰤮" : bar.network ? Theme.wifiIcon(bar.network) : "󰤫"
            tip: bar.wired ? "Ethernet" : !Networking.wifiEnabled ? "Disabled" : bar.network ? bar.network.name + "  " + Math.round(bar.network.signalStrength * 100) + "%" : "Disconnected"
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    Networking.wifiEnabled = !Networking.wifiEnabled;
                else
                    Ui.toggle("wifi");
            }
        }

        Button {
            readonly property real charge: bar.battery.percentage
            readonly property bool charging: bar.battery.state === UPowerDeviceState.Charging
            readonly property bool critical: charge <= 0.1 && !charging
            readonly property bool plugged: bar.battery.state !== UPowerDeviceState.Discharging && !charging

            visible: bar.battery.isLaptopBattery
            color: critical ? Theme.error : Theme.fg
            tip: (charging ? "Charging: " : "Charge: ") + Math.round(charge * 100) + "%"
            text: Theme.batteryIcon(charge, charging, plugged) + (plugged ? "" : " " + Math.round(charge * 100) + "%")
            onClicked: Ui.toggle("system")
        }
    }
}
