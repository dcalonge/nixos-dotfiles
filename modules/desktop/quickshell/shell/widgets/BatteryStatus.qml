import QtQuick
import Quickshell.Services.UPower
import qs.services

Row {
    id: root

    readonly property var battery: UPower.displayDevice
    readonly property bool charging: battery.state === UPowerDeviceState.Charging
    readonly property bool discharging: battery.state === UPowerDeviceState.Discharging

    function duration(seconds) {
        const h = Math.floor(seconds / 3600);
        const m = Math.round(seconds % 3600 / 60);
        return h ? `${h} h ${m} min` : `${m} min`;
    }

    function status() {
        const rate = Math.abs(battery.changeRate).toFixed(1) + " W";
        if (battery.state === UPowerDeviceState.FullyCharged)
            return "Fully charged";
        if (charging)
            return `Charging · ${rate}` + (battery.timeToFull ? ` · ${duration(battery.timeToFull)} to full` : "");
        if (discharging)
            return `Discharging · ${rate}` + (battery.timeToEmpty ? ` · ${duration(battery.timeToEmpty)} left` : "");
        return "Plugged in, not charging";
    }

    visible: battery.isLaptopBattery
    spacing: Theme.pad

    Label {
        text: Theme.batteryIcon(root.battery.percentage, root.charging, !root.discharging)
        font.pixelSize: 44
        height: 60
        color: root.battery.percentage <= 0.1 && !root.charging ? Theme.error : Theme.fg
    }

    Column {
        anchors.verticalCenter: parent.verticalCenter

        Label {
            text: Math.round(root.battery.percentage * 100) + "%"
            font.pixelSize: 30
            font.bold: true
        }

        Label {
            text: root.status()
            color: Theme.dim
        }
    }
}
