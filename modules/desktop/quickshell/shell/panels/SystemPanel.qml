pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import qs.services
import qs.widgets

// Usage is sampled only while the panel is open.
Panel {
    id: root

    property real cpu: 0
    property var lastCpu: null
    property var memory: ({
            used: 0,
            total: 1
        }) // MiB
    property var disk: ({
            used: 0,
            total: 1
        }) // bytes
    property var processes: [] // [{ name, cpu, mem }], mem in MiB
    property bool byMemory: false
    property bool showProcesses: false

    function gb(value, unit) {
        return (value / unit).toFixed(1);
    }

    icon: "󰍛"
    title: "System"
    width: 420
    keys: [["←→ / h l", "power profile"], ["p", "show / hide processes"], ["s", "sort processes by CPU / RAM"], ["o", "session (lock, log out, power off…)"]]
    Keys.onPressed: event => event.accepted = handleKey(event)
    actions: Action {
        flat: true
        text: "󰐥"
        onClicked: Ui.push("power")
    }

    function handleKey(event) {
        const [dx] = Theme.direction(event);
        if (dx)
            profiles.cycle(dx);
        else if (event.key === Qt.Key_P)
            showProcesses = !showProcesses;
        else if (event.key === Qt.Key_S)
            byMemory = !byMemory;
        else if (event.key === Qt.Key_O)
            Ui.push("power");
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
            stat.running = true;
            df.running = true;
            if (root.showProcesses)
                sampler.running = true;
        }
    }

    onShowProcessesChanged: if (showProcesses)
        sampler.running = true

    Process {
        id: stat
        command: ["cat", "/proc/stat", "/proc/meminfo"]
        stdout: StdioCollector {
            onStreamFinished: {
                const ticks = text.match(/^cpu\s+(.*)$/m)[1].trim().split(/\s+/).slice(0, 8).map(Number);
                const now = {
                    idle: ticks[3] + ticks[4],
                    total: ticks.reduce((a, b) => a + b, 0)
                };
                if (root.lastCpu && now.total > root.lastCpu.total)
                    root.cpu = 1 - (now.idle - root.lastCpu.idle) / (now.total - root.lastCpu.total);
                root.lastCpu = now;
                const kib = key => parseInt(text.match(new RegExp(`^${key}:\\s+(\\d+)`, "m"))[1]);
                root.memory = {
                    total: kib("MemTotal") / 1024,
                    used: (kib("MemTotal") - kib("MemAvailable")) / 1024
                };
            }
        }
    }

    // The second of two samples a second apart, for current CPU use
    Process {
        id: sampler
        command: ["env", "LC_ALL=C", "top", "-b", "-n", "2", "-d", "1", "-E", "m", "-e", "m", "-w", "512"]
        stdout: StdioCollector {
            onStreamFinished: {
                const sample = text.split(/^top - /m).pop();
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

    BatteryStatus {}

    ProfileSwitch {
        id: profiles
        anchors.horizontalCenter: parent.horizontalCenter
    }

    Heading {
        text: "Usage"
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
        id: meter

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
                width: parent.width * Math.max(0, Math.min(1, meter.value))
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
