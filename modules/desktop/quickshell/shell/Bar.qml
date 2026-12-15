pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Wayland
import Quickshell.WindowManager
import qs.services
import qs.widgets

PanelWindow {
    id: bar

    readonly property real dpr: devicePixelRatio || 1
    readonly property int barStep: Theme.deviceStep(dpr)
    readonly property var workspaces: Array.from(WindowManager.screenProjection(bar.screen).windowsets).filter(w => w.shouldDisplay).sort(bar.workspaceOrder)
    readonly property bool screenHasBacklight: Brightness.available && Displays.isBuiltIn(bar.screen?.name)

    Component.onCompleted: Ui.setScreenScale(bar.screen?.name, bar.devicePixelRatio)
    onDevicePixelRatioChanged: Ui.setScreenScale(bar.screen?.name, bar.devicePixelRatio)
    onScreenChanged: Ui.setScreenScale(bar.screen?.name, bar.devicePixelRatio)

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
        const next = Theme.clamp(idx - step, 0, workspaces.length - 1);
        if (next !== idx)
            workspaces[next].activate();
    }

    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: barStep <= 5 ? Theme.surfaceExtent(Theme.barHeight, dpr) : Theme.barHeight
    color: Theme.bg
    WlrLayershell.namespace: "qs-bar"

    IdleInhibitor {
        window: bar
        enabled: Ui.awake && !Ui.locked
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
        property bool spinning: false
        property bool underlined: false
        property real itemOpacity: 1.0
        property int horizontalPadding: 8
        property int minWidth: Theme.scale(28)

        readonly property bool isOpen: panelName !== "" && Ui.open === panelName
        readonly property color fgColor: urgent ? Theme.error : isOpen || active ? Theme.accent : color

        function openPanel() {
            if (panelName !== "")
                Ui.toggle(panelName, button.mapToItem(null, button.width / 2, 0).x);
        }

        signal clicked(var mouse)
        signal scrolled(int step)

        implicitWidth: Theme.pxCeil(Math.max(minWidth, contentRow.implicitWidth + 2 * horizontalPadding), bar.dpr)
        height: bar.height

        Rectangle {
            width: parent.width
            y: Theme.px(2, bar.dpr)
            height: Theme.px(parent.height - 4, bar.dpr)
            color: button.urgent
                ? (button.clickable && area.pressed ? Theme.alpha(Theme.error, 0.32)
                    : button.clickable && area.containsMouse ? Theme.alpha(Theme.error, 0.24)
                    : Theme.errorFill)
                : button.clickable && area.pressed ? Theme.alpha(Theme.fg, 0.22)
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
            x: Theme.center(parent.width, width, bar.dpr)
            y: Theme.center(parent.height, height, bar.dpr)
            spacing: Theme.px(6, bar.dpr)
            scale: button.clickable && area.pressed ? 0.94 : 1.0

            Behavior on scale {
                NumberAnimation {
                    duration: Theme.animNormal
                    easing.type: Easing.Bezier
                    easing.bezierCurve: Theme.easeOut
                }
            }

            Loader {
                active: button.icon !== ""
                visible: active
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: Glyph {
                    width: Theme.pxCeil(Math.max(Theme.scale(16), inkWidth), bar.dpr)
                    height: bar.height
                    text: button.icon
                    pixelSize: button.iconSize
                    color: button.fgColor
                    glyphOpacity: button.itemOpacity
                }
            }

            Label {
                visible: button.text !== ""
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.pxCeil(implicitWidth, bar.dpr)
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

            Loader {
                active: button.spinning
                visible: active
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: Spinner {
                    implicitWidth: Theme.pxCeil(Theme.scale(14), bar.dpr)
                    implicitHeight: bar.height
                    running: true
                    color: button.fgColor
                }
            }

            Loader {
                active: button.trailingIcon !== ""
                visible: active
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: Glyph {
                    width: Theme.pxCeil(Math.max(Theme.scale(16), inkWidth), bar.dpr)
                    height: bar.height
                    text: button.trailingIcon
                    pixelSize: button.iconSize
                    color: button.trailingColor
                    glyphOpacity: button.itemOpacity
                }
            }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            x: Theme.center(parent.width, width, bar.dpr)
            width: Theme.px(Math.max(18, contentRow.implicitWidth), bar.dpr)
            height: Theme.px(2, bar.dpr)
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
            property int wheelAccum: 0
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: button.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (button.clickable)
                    button.clicked(mouse);
            }
            onWheel: wheel => {
                if (wheel.angleDelta.y === 0)
                    return;
                if (Math.sign(wheel.angleDelta.y) !== Math.sign(wheelAccum))
                    wheelAccum = 0;
                wheelAccum += wheel.angleDelta.y;
                if (Math.abs(wheelAccum) >= 120) {
                    wheelAccum = 0;
                    button.scrolled(Theme.wheelStep(wheel));
                }
            }
        }

        Loader {
            active: button.tip !== "" && area.containsMouse && Ui.open === ""

            sourceComponent: Tooltip {
                target: button
                text: button.tip
                shown: true
            }
        }
    }

    Row {
        x: Theme.px(6, bar.dpr)
        anchors {
            top: parent.top
            bottom: parent.bottom
        }
        spacing: Theme.px(2, bar.dpr)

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
        x: Theme.center(parent.width, width, bar.dpr)
        anchors {
            top: parent.top
            bottom: parent.bottom
        }
        spacing: Theme.px(4, bar.dpr)

        BarButton {
            readonly property int unread: NotificationHistory.unreadCount
            readonly property bool dnd: Preferences.data.dnd

            panelName: "clock"
            horizontalPadding: 10
            text: Ui.now.toLocaleString(Qt.locale(), "ddd, MMM d  HH:mm")
            trailingIcon: dnd ? "󰂛" : unread > 0 ? "󱅫" : ""
            trailingColor: dnd ? Theme.dim : Theme.accent
            tip: Ui.now.toLocaleDateString(Qt.locale(), "dddd, MMMM d, yyyy") + (dnd ? "\nDo Not Disturb" : unread > 0 ? "\n" + unread + (unread === 1 ? " unread notification" : " unread notifications") : "") + "\nRight-click toggles DND"
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    Preferences.data.dnd = !Preferences.data.dnd;
                else
                    openPanel();
            }
        }

        BarButton {
            readonly property var now: Weather.now

            panelName: "weather"
            horizontalPadding: 8
            icon: now ? Weather.icon(now.weather_code, now.is_day) : "󰖐"
            text: now ? Math.round(now.temperature_2m) + "°C" : "--°C"
            tip: now ? `${Weather.city ? Weather.city + "\n" : ""}${Weather.describe(now.weather_code)}\nFeels ${Math.round(now.apparent_temperature)}°  Hum ${now.relative_humidity_2m}%  Wind ${Math.round(now.wind_speed_10m)} km/h ${Weather.compass(now.wind_direction_10m)}` : Weather.error
            onClicked: openPanel()
        }

        BarButton {
            readonly property string status: Updates.status
            readonly property bool done: status === "success" || status === "error"

            visible: Updates.entries.length > 0 || status !== "idle" || Ui.open === "updates"
            panelName: "updates"
            horizontalPadding: 8
            icon: "󰏕"
            spinning: status === "updating"
            text: (status === "idle" || status === "authenticating") && Updates.entries.length > 0 ? String(Updates.entries.length) : ""
            trailingIcon: status === "success" ? "󰄬" : status === "error" ? "󰅖" : ""
            active: status === "updating" || status === "success" || ((status === "idle" || status === "authenticating") && Updates.entries.length > 0)
            urgent: status === "error"
            tip: status === "authenticating" ? "Waiting for authentication…"
                : status === "updating" ? (Updates.stage || "Updating system…") + "\nClick to view output"
                : status === "success" ? "Update complete\nClick to view output · Right-click to dismiss"
                : status === "error" ? "Update failed" + (Updates.exitCode ? " (exit " + Updates.exitCode + ")" : "") + "\nClick to view output · Right-click to dismiss"
                : Updates.entries.join("\n") || "Up to date"
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton && done)
                    Updates.dismiss();
                else
                    openPanel();
            }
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
            visible: Ui.mics.length > 0
            clickable: false
            minWidth: 26
            horizontalPadding: 5
            icon: "󰍬"
            active: true
            tip: bar.users("Microphone", Ui.mics)
        }

        BarButton {
            visible: Ui.sharing.length > 0
            clickable: false
            minWidth: 26
            horizontalPadding: 5
            icon: "󰹑"
            urgent: true
            tip: bar.users("Screen sharing", Ui.sharing)
        }
    }

    Row {
        x: Theme.px(parent.width - width - 6, bar.dpr)
        anchors {
            top: parent.top
            bottom: parent.bottom
        }
        spacing: Theme.px(4, bar.dpr)

        BarButton {
            visible: SystemTray.items.values.some(i => i.status !== Status.Passive)
            panelName: "tray"
            horizontalPadding: 5
            icon: Ui.open === "tray" ? "󰅃" : "󰅀"
            tip: "System tray"
            onClicked: openPanel()
        }

        BarButton {
            readonly property var audio: Ui.sink?.audio ?? null

            panelName: "audio"
            horizontalPadding: 5
            icon: Theme.volumeIcon(audio, Ui.sink)
            tip: audio ? (Ui.sink.description || "Audio") + ": " + Math.round(audio.volume * 100) + "%" + (audio.muted ? " (muted)" : "") : "Audio"
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton && audio) {
                    audio.muted = !audio.muted;
                    Ui.showOsd(Theme.volumeIcon(audio, Ui.sink), audio.muted ? -1 : audio.volume * 100, audio.muted ? "Muted" : "");
                } else {
                    openPanel();
                }
            }
            onScrolled: step => {
                if (!audio)
                    return;
                Theme.nudgeVolume(audio, step);
                Ui.showOsd(Theme.volumeIcon(audio, Ui.sink), audio.muted ? -1 : audio.volume * 100, audio.muted ? "Muted" : "");
            }
        }

        BarButton {
            panelName: "displays"
            horizontalPadding: 5
            icon: Quickshell.screens.length > 1 ? "󰍺" : (bar.screenHasBacklight ? Theme.brightnessIcon(Brightness.percent) : "󰍹")
            tip: bar.screenHasBacklight ? "Brightness: " + Brightness.percent + "% · Displays" : "Displays"
            onClicked: openPanel()
            onScrolled: step => {
                if (!bar.screenHasBacklight)
                    return;
                Brightness.change(step);
                Ui.showOsd(Theme.brightnessIcon(Brightness.percent), Brightness.percent, "");
            }
        }

        BarButton {
            readonly property var connected: Ui.adapter?.devices.values.filter(d => d.connected) ?? []

            visible: !!Ui.adapter
            panelName: "bluetooth"
            horizontalPadding: 5
            icon: !Ui.adapter?.enabled ? "󰂲" : connected.length ? "󰂱" : "󰂯"
            itemOpacity: Ui.adapter?.enabled ? 1.0 : 0.65
            tip: !Ui.adapter?.enabled ? "Bluetooth off" : connected.map(d => d.name + (d.batteryAvailable ? " · " + Math.round(d.battery * 100) + "%" : "")).join("\n") || "Bluetooth on"
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton && Ui.adapter)
                    Ui.adapter.enabled = !Ui.adapter.enabled;
                else
                    openPanel();
            }
        }

        BarButton {
            panelName: "wifi"
            horizontalPadding: 5
            urgent: Ui.networkRestricted
            icon: Ui.wired ? (Ui.networkRestricted ? "󰈂" : "󰈀") : !Networking.wifiEnabled ? "󰤮" : Ui.network ? (Ui.networkRestricted ? "󰤩" : Theme.wifiIcon(Ui.network, false)) : (Ui.wifi?.connected ? (Ui.networkRestricted ? "󰤩" : "󰤨") : "󰤫")
            tip: Ui.hasCaptivePortal ? "Sign in to network (captive portal)" : Ui.limitedAccess ? "Limited internet access" : Ui.wired ? "Ethernet" : !Networking.wifiEnabled ? "Wi-Fi disabled" : Ui.network ? Ui.network.name + " · " + Math.round(Ui.network.signalStrength * 100) + "%" : "Disconnected"
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    Networking.wifiEnabled = !Networking.wifiEnabled;
                else
                    openPanel();
            }
        }

        BarButton {
            readonly property real charge: Ui.battery.percentage
            readonly property bool charging: Ui.battery.state === UPowerDeviceState.Charging
            readonly property bool critical: charge <= 0.1 && !charging
            readonly property bool plugged: Ui.battery.state !== UPowerDeviceState.Discharging && !charging
            readonly property bool showPct: Preferences.data.showBatteryPercent && !plugged

            visible: Ui.battery.isLaptopBattery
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
                    openPanel();
            }
        }

        BarButton {
            visible: !Ui.battery.isLaptopBattery
            panelName: "system"
            horizontalPadding: 5
            icon: "󰍛"
            tip: "System & Power"
            onClicked: openPanel()
        }
    }
}
