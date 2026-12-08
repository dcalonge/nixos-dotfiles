import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Usage is sampled only while the panel is open.
Panel {
    id: root

    readonly property var battery: UPower.displayDevice
    readonly property bool charging: battery.state === UPowerDeviceState.Charging
    readonly property bool discharging: battery.state === UPowerDeviceState.Discharging
    property real cpu: 0
    property var memory: ({ used: 0, total: 1 }) // MiB
    property var disk: ({ used: 0, total: 1 }) // bytes
    property var processes: [] // [{ name, cpu, mem }], mem in MiB
    property bool byMemory: false
    property bool showProcesses: false
    readonly property var profiles: [
        { profile: PowerProfile.PowerSaver, icon: "󰾆", text: "Saver" },
        { profile: PowerProfile.Balanced, icon: "󰾅", text: "Balanced" },
        { profile: PowerProfile.Performance, icon: "󰓅", text: "Performance" }
    ].filter(p => p.profile !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)

    function duration(seconds) {
        const h = Math.floor(seconds / 3600);
        const m = Math.round(seconds % 3600 / 60);
        return h ? `${h} h ${m} min` : `${m} min`;
    }

    function gb(value, unit) {
        return (value / unit).toFixed(1);
    }

    function batteryStatus() {
        const rate = Math.abs(battery.changeRate).toFixed(1) + " W";
        if (battery.state === UPowerDeviceState.FullyCharged)
            return "Fully charged";
        if (charging)
            return `Charging · ${rate}` + (battery.timeToFull ? ` · ${duration(battery.timeToFull)} to full` : "");
        if (discharging)
            return `Discharging · ${rate}` + (battery.timeToEmpty ? ` · ${duration(battery.timeToEmpty)} left` : "");
        return "Plugged in, not charging";
    }

    function cycleProfile(step) {
        const i = profiles.findIndex(p => p.profile === PowerProfiles.profile);
        PowerProfiles.profile = profiles[(i + step + profiles.length) % profiles.length].profile;
    }

    icon: "󰍛"
    title: "System"
    width: 420
    keys: [["←→ / h l", "power profile"], ["p", "show / hide processes"], ["s", "sort processes by CPU / RAM"], ["o", "session (lock, log out, power off…)"]]
    Keys.onPressed: event => event.accepted = handleKey(event)
    actions: Action {
        flat: true
        text: "󰐥"
        onClicked: Ui.toggle("power")
    }

    function handleKey(event) {
        const [dx] = Theme.direction(event);
        if (dx)
            cycleProfile(dx);
        else if (event.key === Qt.Key_P)
            showProcesses = !showProcesses;
        else if (event.key === Qt.Key_S)
            byMemory = !byMemory;
        else if (event.key === Qt.Key_O)
            Ui.toggle("power");
        else
            return false;
        return true;
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            top.running = true;
            df.running = true;
        }
    }

    // The second of two samples a second apart, for current CPU use
    Process {
        id: top
        command: ["env", "LC_ALL=C", "top", "-b", "-n", "2", "-d", "1", "-E", "m", "-e", "m", "-w", "512"]
        stdout: StdioCollector {
            onStreamFinished: {
                const sample = text.split(/^top - /m).pop();
                const idle = sample.match(/%Cpu\(s\):.*?([\d.]+)\s*id/);
                const mem = sample.match(/MiB Mem\s*:\s*([\d.]+)\s*total,\s*[\d.]+\s*free,\s*([\d.]+)\s*used/);
                if (idle)
                    root.cpu = (100 - parseFloat(idle[1])) / 100;
                if (mem)
                    root.memory = {
                        total: parseFloat(mem[1]),
                        used: parseFloat(mem[2])
                    };
                const lines = sample.split("\n");
                const header = lines.findIndex(l => /^\s*PID\s/.test(l));
                // PID USER PR NI VIRT RES SHR S %CPU %MEM TIME+ COMMAND
                root.processes = lines.slice(header + 1).map(l => l.trim().split(/\s+/)).filter(f => f.length >= 12).map(f => ({
                            name: f.slice(11).join(" "),
                            cpu: parseFloat(f[8]),
                            mem: parseFloat(f[5])
                        }));
            }
        }
    }

    Process {
        id: df
        command: ["df", "-B1", "--output=size,used", "/"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [total, used] = text.trim().split("\n").pop().trim().split(/\s+/).map(Number);
                if (total)
                    root.disk = {
                        total,
                        used
                    };
            }
        }
    }

    Row {
        visible: root.battery.isLaptopBattery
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
                text: root.batteryStatus()
                color: Theme.dim
            }
        }
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Theme.pad / 2

        Repeater {
            model: root.profiles

            Action {
                required property var modelData

                text: modelData.icon + "  " + modelData.text
                active: PowerProfiles.profile === modelData.profile
                onClicked: PowerProfiles.profile = modelData.profile
            }
        }
    }

    Label {
        topPadding: Theme.pad / 2
        text: "Usage"
        color: Theme.dim
        font.pixelSize: Theme.fontSize + 1
    }

    Meter {
        label: "CPU"
        value: root.cpu
        detail: Math.round(root.cpu * 100) + "%"
    }

    Meter {
        label: "RAM"
        value: root.memory.used / root.memory.total
        detail: `${root.gb(root.memory.used, 1024)} / ${root.gb(root.memory.total, 1024)} GB`
    }

    Meter {
        label: "Disk"
        value: root.disk.used / root.disk.total
        detail: `${root.gb(root.disk.used, 1e9)} / ${root.gb(root.disk.total, 1e9)} GB`
    }

    Item {
        width: parent.width
        height: 30

        Label {
            height: parent.height
            text: (root.showProcesses ? "\uf107  " : "\uf105  ") + "Processes"
            color: Theme.dim

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.showProcesses = !root.showProcesses
            }
        }

        Row {
            visible: root.showProcesses
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            spacing: Theme.pad / 2

            Action {
                text: "CPU"
                active: !root.byMemory
                onClicked: root.byMemory = false
            }

            Action {
                text: "RAM"
                active: root.byMemory
                onClicked: root.byMemory = true
            }
        }
    }

    Repeater {
        model: !root.showProcesses ? [] : root.processes.slice().sort((a, b) => root.byMemory ? b.mem - a.mem : b.cpu - a.cpu).slice(0, 8)

        Row {
            required property var modelData

            width: parent.width
            height: 22

            Label {
                width: parent.width - 140
                height: parent.height
                text: parent.modelData.name
                elide: Text.ElideRight
            }

            Label {
                width: 60
                height: parent.height
                horizontalAlignment: Text.AlignRight
                text: parent.modelData.cpu.toFixed(1) + "%"
                color: root.byMemory ? Theme.dim : Theme.fg
            }

            Label {
                width: 80
                height: parent.height
                horizontalAlignment: Text.AlignRight
                text: Math.round(parent.modelData.mem) + " MB"
                color: root.byMemory ? Theme.fg : Theme.dim
            }
        }
    }

    component Meter: Row {
        property string label
        property real value
        property string detail

        width: parent.width
        height: 22
        spacing: Theme.pad / 2

        Label {
            width: 40
            height: parent.height
            text: parent.label
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 40 - 130 - 2 * parent.spacing
            height: 4
            color: Theme.sel

            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, parent.parent.value))
                height: parent.height
                color: Theme.accent
            }
        }

        Label {
            width: 130
            height: parent.height
            horizontalAlignment: Text.AlignRight
            text: parent.detail
            color: Theme.dim
        }
    }
}
