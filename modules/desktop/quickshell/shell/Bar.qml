pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Wayland
import Quickshell.WindowManager
import qs.services
import qs.widgets

PanelWindow {
    id: bar

    property bool trayOpen: false
    property Item tipTarget: null
    property string tipText: ""

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var recorders: Pipewire.nodes.values.filter(n => n.isStream && !n.isSink)
    readonly property var untyped: Pipewire.nodes.values.filter(n => n.type === PwNodeType.Untracked)
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var network: wifi?.networks.values.find(n => n.connected) ?? null
    readonly property bool wired: Networking.devices.values.some(d => d.type === DeviceType.Wired && d.connected)
    readonly property var battery: UPower.displayDevice
    readonly property var sharing: untyped.filter(n => n.properties["media.class"] === "Stream/Input/Video")
    readonly property var workspaces: Array.from(WindowManager.screenProjection(bar.screen).windowsets).filter(w => w.shouldDisplay).sort(bar.workspaceOrder)
    readonly property bool screenHasBacklight: Brightness.available && /^(eDP|LVDS|DSI)-/.test(bar.screen?.name ?? "")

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

    function scrollWorkspaces(step) {
        if (!workspaces.length)
            return;
        const idx = workspaces.findIndex(w => w.active);
        if (idx < 0)
            return;
        const next = Math.max(0, Math.min(workspaces.length - 1, idx - step));
        if (next !== idx)
            workspaces[next].activate();
    }

    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: 28
    color: Theme.bg
    WlrLayershell.namespace: "qs-bar"

    PwObjectTracker {
        objects: [bar.sink, bar.source].concat(bar.recorders, bar.untyped)
    }

    HoverHandler {
        id: hover
        onHoveredChanged: if (!hovered && Ui.open !== "tray")
            bar.trayOpen = false
    }

    Connections {
        target: Ui
        function onOpenChanged() {
            if (Ui.open !== "tray" && !hover.hovered)
                bar.trayOpen = false;
        }
    }

    IdleInhibitor {
        window: bar
        enabled: Ui.awake && !Ui.locked
    }

    LazyLoader {
        active: bar.tipTarget !== null && bar.tipText !== "" && Ui.open === ""

        Tooltip {
            target: bar.tipTarget
            text: bar.tipText
            shown: true
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    component BarButton: Item {
        id: button

        property string icon: ""
        property string text: ""
        property string trailingIcon: ""
        property color trailingColor: fgColor
        property string tip: ""
        property string panelName: ""
        property color color: Theme.fg
        property int fontSize: Theme.fontSize
        property int fontWeight: Font.Normal
        property int iconSize: Theme.fontTitle
        property bool clickable: true
        property bool active: false
        property bool urgent: false
        property bool underlined: false
        property real itemOpacity: 1.0
        property int horizontalPadding: 8
        property int minWidth: 28

        readonly property bool isOpen: panelName !== "" && Ui.open === panelName
        readonly property color fgColor: urgent ? Theme.error : isOpen || active ? Theme.accent : color

        onTipChanged: if (area.containsMouse && bar.tipTarget === button)
            bar.tipText = tip

        signal clicked(var mouse)
        signal scrolled(int step)

        implicitWidth: Math.max(minWidth, contentRow.implicitWidth + 2 * horizontalPadding)
        height: bar.height

        Rectangle {
            anchors {
                fill: parent
                topMargin: 2
                bottomMargin: 2
            }
            color: button.clickable && area.pressed ? Theme.alpha(Theme.fg, 0.22)
                : button.clickable && area.containsMouse ? Theme.hoverFill
                : button.isOpen ? Theme.normalFill : "transparent"

            Behavior on color {
                ColorAnimation {
                    duration: Theme.animFast
                }
            }
        }

        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: 6
            scale: button.clickable && area.pressed ? 0.94 : 1.0

            Behavior on scale {
                NumberAnimation {
                    duration: Theme.animNormal
                    easing.type: Easing.Bezier
                    easing.bezierCurve: Theme.easeOut
                }
            }

            Glyph {
                visible: button.icon !== ""
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(16, Math.ceil(inkWidth))
                height: bar.height
                text: button.icon
                pixelSize: button.iconSize
                color: button.fgColor
                glyphOpacity: button.itemOpacity
            }

            Label {
                visible: button.text !== ""
                anchors.verticalCenter: parent.verticalCenter
                height: bar.height
                text: button.text
                font.pixelSize: button.fontSize
                font.weight: button.fontWeight
                color: button.fgColor
                opacity: button.itemOpacity

                Behavior on color {
                    ColorAnimation {
                        duration: Theme.animFast
                    }
                }
            }

            Glyph {
                visible: button.trailingIcon !== ""
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(16, Math.ceil(inkWidth))
                height: bar.height
                text: button.trailingIcon
                pixelSize: button.iconSize
                color: button.trailingColor
                glyphOpacity: button.itemOpacity
            }
        }

        Rectangle {
            anchors {
                bottom: parent.bottom
                horizontalCenter: parent.horizontalCenter
            }
            width: Math.max(18, contentRow.implicitWidth)
            height: 2
            color: button.urgent ? Theme.error : Theme.accent
            opacity: button.isOpen || button.underlined ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.animNormal
                    easing.type: Easing.OutCubic
                }
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: button.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onContainsMouseChanged: {
                if (containsMouse && button.tip !== "") {
                    bar.tipTarget = button;
                    bar.tipText = button.tip;
                } else if (bar.tipTarget === button) {
                    bar.tipTarget = null;
                    bar.tipText = "";
                }
            }
            onClicked: mouse => {
                if (button.clickable)
                    button.clicked(mouse);
            }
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
            leftMargin: 6
            top: parent.top
            bottom: parent.bottom
        }
        spacing: 2

        Repeater {
            model: bar.workspaces

            BarButton {
                required property var modelData

                minWidth: 22
                horizontalPadding: 4
                fontWeight: modelData.active || modelData.urgent ? Font.Bold : Font.DemiBold
                text: modelData.name
                active: modelData.active
                urgent: modelData.urgent
                underlined: modelData.active
                itemOpacity: modelData.active || modelData.urgent ? 1.0 : 0.68
                onClicked: modelData.activate()
                onScrolled: step => bar.scrollWorkspaces(step)
            }
        }
    }

    Row {
        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            bottom: parent.bottom
        }
        spacing: 4

        BarButton {
            readonly property int unread: NotificationHistory.unreadCount
            readonly property bool dnd: Preferences.data.dnd

            panelName: "clock"
            horizontalPadding: 10
            text: clock.date.toLocaleString(Qt.locale(), "ddd, MMM d  HH:mm")
            trailingIcon: dnd ? "󰂛" : unread > 0 ? "󱅫" : ""
            trailingColor: dnd ? Theme.dim : Theme.accent
            tip: clock.date.toLocaleDateString(Qt.locale(), "dddd, MMMM d, yyyy") + (dnd ? "\nDo Not Disturb" : unread > 0 ? "\n" + unread + (unread === 1 ? " unread notification" : " unread notifications") : "") + "\nRight-click toggles DND"
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    Preferences.data.dnd = !Preferences.data.dnd;
                else
                    Ui.toggle("clock");
            }
        }

        BarButton {
            readonly property var now: Weather.now

            panelName: "weather"
            horizontalPadding: 8
            icon: now ? Weather.icon(now.weather_code, now.is_day) : "󰖐"
            text: now ? Math.round(now.temperature_2m) + "°C" : "--°C"
            tip: now ? `${Weather.city ? Weather.city + "\n" : ""}${Weather.describe(now.weather_code)}\nFeels ${Math.round(now.apparent_temperature)}°  Hum ${now.relative_humidity_2m}%  Wind ${Math.round(now.wind_speed_10m)} km/h ${Weather.compass(now.wind_direction_10m)}` : Weather.error
            onClicked: Ui.toggle("weather")
        }

        BarButton {
            visible: Updates.entries.length > 0 || Ui.open === "updates"
            panelName: "updates"
            horizontalPadding: 8
            icon: "󰏕"
            text: String(Updates.entries.length)
            active: Updates.entries.length > 0
            tip: Updates.entries.join("\n") || "Up to date"
            onClicked: Ui.toggle("updates")
        }

        BarButton {
            visible: Preferences.data.nightLight
            minWidth: 26
            horizontalPadding: 5
            icon: "󰖔"
            active: true
            tip: `Night light (${Preferences.data.nightTemperature} K) — click to turn off`
            onClicked: Preferences.data.nightLight = false
        }

        BarButton {
            visible: Ui.awake
            minWidth: 26
            horizontalPadding: 5
            icon: "󰅶"
            active: true
            tip: "Keeping awake — click to allow sleep"
            onClicked: Ui.awake = false
        }

        BarButton {
            readonly property var mics: bar.recorders.filter(n => n.type & PwNodeType.Audio)

            visible: mics.length > 0
            clickable: false
            minWidth: 26
            horizontalPadding: 5
            icon: "󰍬"
            active: true
            tip: bar.users("Microphone", mics)
        }

        BarButton {
            visible: bar.sharing.length > 0
            clickable: false
            minWidth: 26
            horizontalPadding: 5
            icon: "󰹑"
            urgent: true
            tip: bar.users("Screen sharing", bar.sharing)
        }
    }

    Row {
        anchors {
            right: parent.right
            rightMargin: 6
            top: parent.top
            bottom: parent.bottom
        }
        spacing: 4

        Row {
            visible: bar.trayOpen
            height: parent.height
            spacing: 2
            rightPadding: 2

            Repeater {
                model: SystemTray.items

                Item {
                    id: trayItem

                    required property var modelData
                    readonly property bool isOpen: Ui.open === "tray" && Ui.trayItem === modelData

                    visible: modelData.status !== Status.Passive
                    width: 26
                    height: parent.height

                    Rectangle {
                        anchors {
                            fill: parent
                            topMargin: 2
                            bottomMargin: 2
                        }
                        color: trayArea.pressed ? Theme.alpha(Theme.fg, 0.22)
                            : trayArea.containsMouse ? Theme.hoverFill
                            : trayItem.isOpen ? Theme.normalFill : "transparent"

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.animFast
                            }
                        }
                    }

                    Item {
                        readonly property bool symbolic: String(trayItem.modelData.icon || "").split("?")[0].endsWith("-symbolic")

                        anchors.centerIn: parent
                        width: 15
                        height: 15
                        scale: trayArea.pressed ? 0.94 : 1.0

                        Behavior on scale {
                            NumberAnimation {
                                duration: Theme.animNormal
                                easing.type: Easing.Bezier
                                easing.bezierCurve: Theme.easeOut
                            }
                        }

                        Image {
                            id: trayImg
                            anchors.fill: parent
                            fillMode: Image.PreserveAspectFit
                            sourceSize.width: Math.round(width * Screen.devicePixelRatio)
                            sourceSize.height: Math.round(height * Screen.devicePixelRatio)
                            source: trayItem.modelData.icon
                            visible: !parent.symbolic
                            layer.enabled: parent.symbolic
                        }

                        Rectangle {
                            anchors.fill: trayImg
                            color: trayItem.isOpen ? Theme.accent : Theme.fg
                            visible: parent.symbolic
                            layer.enabled: parent.symbolic
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: trayImg
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1.0
                            }
                        }
                    }

                    Rectangle {
                        anchors {
                            bottom: parent.bottom
                            horizontalCenter: parent.horizontalCenter
                        }
                        width: 14
                        height: 2
                        color: Theme.accent
                        opacity: trayItem.isOpen ? 1 : 0

                        Behavior on opacity {
                            NumberAnimation {
                                duration: Theme.animNormal
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    MouseArea {
                        id: trayArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onContainsMouseChanged: {
                            const tip = trayItem.modelData.tooltipTitle || trayItem.modelData.title || "";
                            if (containsMouse && tip !== "") {
                                bar.tipTarget = trayItem;
                                bar.tipText = tip;
                            } else if (bar.tipTarget === trayItem) {
                                bar.tipTarget = null;
                                bar.tipText = "";
                            }
                        }
                        onClicked: mouse => {
                            if (mouse.button === Qt.MiddleButton) {
                                trayItem.modelData.secondaryActivate();
                            } else if (mouse.button === Qt.LeftButton && !trayItem.modelData.onlyMenu) {
                                trayItem.modelData.activate();
                            } else if (trayItem.modelData.hasMenu) {
                                Ui.openTray(trayItem.modelData);
                            }
                        }
                    }
                }
            }
        }

        BarButton {
            visible: SystemTray.items.values.some(i => i.status !== Status.Passive)
            horizontalPadding: 5
            icon: bar.trayOpen ? "󰅂" : "󰅁"
            tip: bar.trayOpen ? "Hide system tray" : "Show system tray"
            onClicked: bar.trayOpen = !bar.trayOpen
        }

        BarButton {
            readonly property var audio: bar.sink?.audio ?? null

            panelName: "audio"
            horizontalPadding: 5
            icon: Theme.volumeIcon(audio, bar.sink)
            tip: audio ? (bar.sink.description || "Audio") + ": " + Math.round(audio.volume * 100) + "%" + (audio.muted ? " (muted)" : "") : "Audio"
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton && audio) {
                    audio.muted = !audio.muted;
                    Ui.showOsd(Theme.volumeIcon(audio, bar.sink), audio.muted ? -1 : audio.volume * 100, audio.muted ? "Muted" : "");
                } else {
                    Ui.toggle("audio");
                }
            }
            onScrolled: step => {
                if (!audio)
                    return;
                Theme.nudgeVolume(audio, step);
                Ui.showOsd(Theme.volumeIcon(audio, bar.sink), audio.muted ? -1 : audio.volume * 100, audio.muted ? "Muted" : "");
            }
        }

        BarButton {
            panelName: "displays"
            horizontalPadding: 5
            icon: Quickshell.screens.length > 1 ? "󰍺" : (bar.screenHasBacklight ? Theme.brightnessIcon(Brightness.percent) : "󰍹")
            tip: bar.screenHasBacklight ? "Brightness: " + Brightness.percent + "% · Displays" : "Displays"
            onClicked: Ui.toggle("displays")
            onScrolled: step => {
                if (!bar.screenHasBacklight)
                    return;
                Brightness.change(step);
                Ui.showOsd(Theme.brightnessIcon(Brightness.percent), Brightness.percent, "");
            }
        }

        BarButton {
            readonly property var connected: bar.adapter?.devices.values.filter(d => d.connected) ?? []

            visible: !!bar.adapter
            panelName: "bluetooth"
            horizontalPadding: 5
            icon: !bar.adapter?.enabled ? "󰂲" : connected.length ? "󰂱" : "󰂯"
            itemOpacity: bar.adapter?.enabled ? 1.0 : 0.65
            tip: !bar.adapter?.enabled ? "Bluetooth off" : connected.map(d => d.name + (d.batteryAvailable ? " · " + Math.round(d.battery * 100) + "%" : "")).join("\n") || "Bluetooth on"
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton && bar.adapter)
                    bar.adapter.enabled = !bar.adapter.enabled;
                else
                    Ui.toggle("bluetooth");
            }
        }

        BarButton {
            panelName: "wifi"
            horizontalPadding: 5
            urgent: Ui.networkRestricted
            icon: bar.wired ? (Ui.networkRestricted ? "󰈂" : "󰈀") : !Networking.wifiEnabled ? "󰤮" : bar.network ? (Ui.networkRestricted ? "󰤩" : Theme.wifiIcon(bar.network, false)) : (bar.wifi?.connected ? (Ui.networkRestricted ? "󰤩" : "󰤨") : "󰤫")
            tip: Ui.hasCaptivePortal ? "Sign in to network (captive portal)" : Ui.limitedAccess ? "Limited internet access" : bar.wired ? "Ethernet" : !Networking.wifiEnabled ? "Wi-Fi disabled" : bar.network ? bar.network.name + " · " + Math.round(bar.network.signalStrength * 100) + "%" : "Disconnected"
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    Networking.wifiEnabled = !Networking.wifiEnabled;
                else
                    Ui.toggle("wifi");
            }
        }

        BarButton {
            readonly property real charge: bar.battery.percentage
            readonly property bool charging: bar.battery.state === UPowerDeviceState.Charging
            readonly property bool critical: charge <= 0.1 && !charging
            readonly property bool plugged: bar.battery.state !== UPowerDeviceState.Discharging && !charging
            readonly property bool showPct: Preferences.data.showBatteryPercent && !plugged

            visible: bar.battery.isLaptopBattery
            panelName: "system"
            horizontalPadding: showPct ? 8 : 5
            urgent: critical
            tip: (charging ? "Charging: " : "Battery: ") + Math.round(charge * 100) + "% (right-click toggles %)"
            text: showPct ? Math.round(charge * 100) + "%" : ""
            trailingIcon: Theme.batteryIcon(charge, charging, plugged)
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    Preferences.data.showBatteryPercent = !Preferences.data.showBatteryPercent;
                else
                    Ui.toggle("system");
            }
        }

        BarButton {
            visible: !bar.battery.isLaptopBattery
            panelName: "system"
            horizontalPadding: 5
            icon: "󰍛"
            tip: "System & Power"
            onClicked: Ui.toggle("system")
        }
    }
}
