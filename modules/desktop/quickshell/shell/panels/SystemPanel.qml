pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Services.UPower
import qs.services
import qs.widgets

Panel {
    id: root

    readonly property var battery: UPower.displayDevice
    readonly property bool laptop: battery.isLaptopBattery
    readonly property bool charging: battery.state === UPowerDeviceState.Charging
    readonly property bool discharging: battery.state === UPowerDeviceState.Discharging
    readonly property bool fullyCharged: battery.state === UPowerDeviceState.FullyCharged
    readonly property real charge: Math.max(0, Math.min(1, battery.percentage))

    property var batSys: ({})
    property real cpu: 0
    property var lastCpu: null
    property var memory: ({
            used: 0,
            total: 1
        })
    property var disk: ({
            used: 0,
            total: 1
        })
    property var processes: []
    property bool byMemory: false
    property bool showProcesses: false
    property bool showIdle: false

    readonly property var idleSteps: [0, 1, 2, 3, 5, 10, 15, 20, 30, 45, 60, 90, 120]
    readonly property var powerProfiles: [
        {
            profile: PowerProfile.PowerSaver,
            icon: "󰾆",
            text: "Saver"
        },
        {
            profile: PowerProfile.Balanced,
            icon: "󰾅",
            text: "Balanced"
        },
        {
            profile: PowerProfile.Performance,
            icon: "󰓅",
            text: "Performance"
        }
    ].filter(p => p.profile !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)

    function cycleProfile(step) {
        const i = powerProfiles.findIndex(p => p.profile === PowerProfiles.profile);
        Preferences.setProfile(powerProfiles[(i + step + powerProfiles.length) % powerProfiles.length].profile);
    }

    function gb(value, unit) {
        return (value / unit).toFixed(1);
    }

    function duration(seconds) {
        if (!seconds || seconds <= 0)
            return "—";
        const h = Math.floor(seconds / 3600);
        const m = Math.round((seconds % 3600) / 60);
        return h ? `${h}h ${m}m` : `${m}m`;
    }

    function idleLabel(minutes) {
        if (!minutes)
            return "Never";
        return minutes < 60 ? minutes + " min" : (minutes / 60) + " h";
    }

    function stepIdle(key, dir) {
        const i = Math.max(0, idleSteps.indexOf(Preferences.data[key]));
        Preferences.data[key] = idleSteps[Math.max(0, Math.min(idleSteps.length - 1, i + dir))];
    }

    function heroStatus() {
        if (!laptop)
            return `CPU ${Math.round(cpu * 100)}% · RAM ${gb(memory.used, 1024)} GB`;
        if (fullyCharged)
            return "Fully charged";
        if (charging)
            return "Charging";
        if (discharging)
            return "On battery";
        if (batSys.threshold)
            return "Holding at " + batSys.threshold + "%";
        return "Plugged in";
    }

    heroVisible: false
    width: 410
    keys: [["←→ / h l", "power profile"], ["a", "keep awake"], ["i", "show / hide idle timeouts"], ["p", "show / hide processes"], ["s", "sort processes by CPU / RAM"], ["o", "session power menu"]]
    Keys.onPressed: event => event.accepted = handleKey(event)

    function handleKey(event) {
        const [dx] = Theme.direction(event);
        if (dx)
            cycleProfile(dx);
        else if (event.key === Qt.Key_A)
            Ui.awake = !Ui.awake;
        else if (event.key === Qt.Key_I)
            showIdle = !showIdle;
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
            if (root.laptop && !batProc.running)
                batProc.running = true;
            if (root.showProcesses && !sampler.running)
                sampler.running = true;
        }
    }

    onShowProcessesChanged: if (showProcesses && !sampler.running)
        sampler.running = true

    Process {
        id: batProc
        command: [
            "bash", "-c",
            `d=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -n1)
[ -z "$d" ] && exit 0
ef=$(cat "$d/energy_full" 2>/dev/null)
ed=$(cat "$d/energy_full_design" 2>/dev/null)
if [ -z "$ef" ]; then
  cf=$(cat "$d/charge_full" 2>/dev/null)
  cd_=$(cat "$d/charge_full_design" 2>/dev/null)
  vn=$(cat "$d/voltage_now" 2>/dev/null)
  if [ -n "$cf" ] && [ -n "$vn" ]; then
    ef=$(( cf * vn / 1000000 ))
    ed=$(( cd_ * vn / 1000000 ))
  fi
fi
cyc=$(cat "$d/cycle_count" 2>/dev/null)
thr=$(cat "$d/charge_control_end_threshold" 2>/dev/null)
[ "$thr" = "100" ] && thr=""
printf 'ef\\t%s\\ned\\t%s\\ncyc\\t%s\\nthr\\t%s\\n' "$ef" "$ed" "$cyc" "$thr"`
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const map = {};
                for (const line of text.split("\n")) {
                    const idx = line.indexOf("\t");
                    if (idx > 0)
                        map[line.slice(0, idx)] = line.slice(idx + 1).trim();
                }
                const ef = Number(map.ef || 0);
                const ed = Number(map.ed || 0);
                root.batSys = {
                    size: ef > 0 ? (ef / 1e6).toFixed(1) + " Wh" : "",
                    health: ef > 0 && ed > 0 ? Math.min(100, Math.round((ef / ed) * 100)) + "%" : "",
                    cycles: map.cyc && map.cyc !== "0" ? map.cyc : "",
                    threshold: map.thr || ""
                };
            }
        }
    }

    Process {
        id: stat
        command: ["cat", "/proc/stat", "/proc/meminfo"]
        stdout: StdioCollector {
            onStreamFinished: {
                const cpuMatch = text.match(/^cpu\s+(.*)$/m);
                const totalMatch = text.match(/^MemTotal:\s+(\d+)/m);
                const availMatch = text.match(/^MemAvailable:\s+(\d+)/m);
                if (!cpuMatch || !totalMatch || !availMatch)
                    return;
                const ticks = cpuMatch[1].trim().split(/\s+/).slice(0, 8).map(Number);
                const now = {
                    idle: ticks[3] + ticks[4],
                    total: ticks.reduce((a, b) => a + b, 0)
                };
                if (root.lastCpu && now.total > root.lastCpu.total)
                    root.cpu = 1 - (now.idle - root.lastCpu.idle) / (now.total - root.lastCpu.total);
                root.lastCpu = now;
                const total = parseInt(totalMatch[1]);
                const avail = parseInt(availMatch[1]);
                root.memory = {
                    total: total / 1024,
                    used: (total - avail) / 1024
                };
            }
        }
    }

    Process {
        id: sampler
        command: ["env", "LC_ALL=C", "top", "-b", "-n", "2", "-d", "1", "-E", "m", "-e", "m", "-w", "512"]
        stdout: StdioCollector {
            onStreamFinished: {
                const sample = text.split(/^top - /m).pop();
                const lines = sample.split("\n");
                const header = lines.findIndex(l => /^\s*PID\s/.test(l));
                if (header < 0)
                    return;
                root.processes = lines.slice(header + 1).map(l => l.trim().split(/\s+/)).filter(f => f.length >= 12).map(f => ({
                            name: f.slice(11).join(" "),
                            cpu: parseFloat(f[8]) || 0,
                            mem: parseFloat(f[5]) || 0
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

    Item {
        width: parent.width
        implicitHeight: Math.max(heroIcon.implicitHeight, heroLabels.implicitHeight, heroRight.implicitHeight)

        Glyph {
            id: heroIcon
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.heroIconSlot
            height: Theme.heroIconSlot
            text: root.laptop ? Theme.batteryIcon(root.charge, root.charging, !root.discharging) : "󰍛"
            pixelSize: Theme.fontDisplay
            color: root.laptop && root.charge <= 0.1 && !root.charging ? Theme.error : Theme.fg
        }

        Column {
            id: heroLabels
            anchors {
                left: heroIcon.right
                leftMargin: 14
                right: heroRight.left
                rightMargin: 10
                verticalCenter: parent.verticalCenter
            }
            spacing: 2

            Label {
                width: parent.width
                text: root.laptop ? "Battery" : "System"
                font.pixelSize: Theme.fontTitle
                font.bold: true
                elide: Text.ElideRight
            }

            Label {
                width: parent.width
                text: root.heroStatus().toUpperCase()
                color: Theme.dim
                font.pixelSize: Theme.fontCaption
                font.bold: true
                font.letterSpacing: 1.2
                elide: Text.ElideRight
            }
        }

        Row {
            id: heroRight
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Label {
                visible: root.laptop
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(root.charge * 100) + "%"
                font.pixelSize: 28
                font.bold: true
                color: root.charge <= 0.1 && !root.charging ? Theme.error : Theme.fg
            }

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "󰐥"
                tip: "Power & session menu"
                onClicked: Ui.push("power")
            }
        }
    }

    Item {
        visible: root.laptop
        width: parent.width
        height: 12

        Rectangle {
            id: barTrack
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 8
            radius: height / 2
            color: Theme.separator
        }

        Rectangle {
            anchors.left: barTrack.left
            anchors.verticalCenter: barTrack.verticalCenter
            height: barTrack.height
            radius: barTrack.radius
            color: root.charge <= 0.1 && !root.charging ? Theme.error : Theme.fg
            width: Math.max(barTrack.height, barTrack.width * root.charge)

            Behavior on width {
                NumberAnimation {
                    duration: 300
                    easing.type: Easing.OutCubic
                }
            }

            SequentialAnimation on opacity {
                running: root.charging && !root.fullyCharged
                loops: Animation.Infinite
                alwaysRunToEnd: true
                NumberAnimation {
                    from: 1.0
                    to: 0.52
                    duration: 950
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    from: 0.52
                    to: 1.0
                    duration: 950
                    easing.type: Easing.InOutSine
                }
            }
        }

        Rectangle {
            readonly property real limitFrac: Number(root.batSys.threshold || 0) / 100

            visible: limitFrac > 0 && limitFrac < 1
            width: 2
            height: barTrack.height + 4
            radius: 1
            x: Math.round(barTrack.width * limitFrac) - 1
            anchors.verticalCenter: barTrack.verticalCenter
            color: Theme.accent
        }
    }

    GridLayout {
        visible: root.laptop
        width: parent.width
        columns: 2
        columnSpacing: 16
        rowSpacing: 4

        InfoPair {
            Layout.fillWidth: true
            label: root.discharging ? "Time left" : "Time to full"
            value: root.fullyCharged ? "Full" : root.duration(root.discharging ? root.battery.timeToEmpty : root.battery.timeToFull)
        }
        InfoPair {
            Layout.fillWidth: true
            label: root.discharging ? "Draw" : "Rate"
            value: root.fullyCharged ? "—" : Math.abs(root.battery.changeRate).toFixed(1) + " W"
        }
        InfoPair {
            visible: !!root.batSys.size
            Layout.fillWidth: true
            label: "Capacity"
            value: root.batSys.size || "—"
        }
        InfoPair {
            visible: !!root.batSys.health
            Layout.fillWidth: true
            label: "Health"
            value: (root.batSys.health || "—") + (root.batSys.cycles ? ` (${root.batSys.cycles} cyc)` : "")
        }
    }

    Separator {}

    Column {
        width: parent.width
        spacing: 8

        Heading {
            text: "Power Profile"
        }

        Row {
            width: parent.width
            spacing: 6

            Repeater {
                model: root.powerProfiles

                Action {
                    required property var modelData

                    width: (parent.width - 6 * (root.powerProfiles.length - 1)) / root.powerProfiles.length
                    icon: modelData.icon
                    text: modelData.text
                    active: PowerProfiles.profile === modelData.profile
                    onClicked: Preferences.setProfile(modelData.profile)
                }
            }
        }
    }

    Separator {}

    Column {
        width: parent.width
        spacing: 8

        Heading {
            text: "Resources"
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
    }

    Separator {}

    Column {
        width: parent.width
        spacing: 8

        FoldHeader {
            expanded: root.showIdle
            title: "Idle timeouts"
            summary: Ui.awake ? "· Keeping awake" : `· Lock ${root.idleLabel(root.discharging ? Preferences.data.batteryLock : Preferences.data.acLock)}`
            onToggled: root.showIdle = !root.showIdle

            IconButton {
                anchors.verticalCenter: parent.verticalCenter
                icon: "󰅶"
                active: Ui.awake
                tip: Ui.awake ? "Keeping awake (click to allow sleep)" : "Keep awake"
                onClicked: Ui.awake = !Ui.awake
            }
        }

        Column {
            visible: root.showIdle
            width: parent.width
            spacing: 6

            Row {
                width: parent.width
                spacing: 8

                Item {
                    width: parent.width - (root.laptop ? 216 : 108)
                    height: 1
                }

                Label {
                    width: 100
                    horizontalAlignment: Text.AlignHCenter
                    text: "AC"
                    color: Theme.dim
                    font.pixelSize: Theme.fontCaption
                    font.bold: true
                }

                Label {
                    visible: root.laptop
                    width: 100
                    horizontalAlignment: Text.AlignHCenter
                    text: "BATTERY"
                    color: Theme.dim
                    font.pixelSize: Theme.fontCaption
                    font.bold: true
                }
            }

            Repeater {
                model: [["Lock screen", "Lock"], ["Suspend", "Suspend"]]

                Row {
                    id: idleRow

                    required property var modelData

                    width: parent.width
                    spacing: 8

                    Label {
                        width: parent.width - (root.laptop ? 216 : 108)
                        height: 26
                        text: idleRow.modelData[0]
                        font.pixelSize: Theme.smallSize
                    }

                    IdleStepper {
                        key: "ac" + idleRow.modelData[1]
                    }

                    IdleStepper {
                        visible: root.laptop
                        key: "battery" + idleRow.modelData[1]
                    }
                }
            }
        }
    }

    Separator {}

    FoldHeader {
        expanded: root.showProcesses
        title: "Processes"
        onToggled: root.showProcesses = !root.showProcesses

        Action {
            visible: root.showProcesses
            height: 22
            text: "CPU"
            active: !root.byMemory
            onClicked: root.byMemory = false
        }

        Action {
            visible: root.showProcesses
            height: 22
            text: "RAM"
            active: root.byMemory
            onClicked: root.byMemory = true
        }
    }

    Column {
        visible: root.showProcesses
        width: parent.width
        spacing: 2

        Repeater {
            model: !root.showProcesses ? [] : root.processes.slice().sort((a, b) => root.byMemory ? b.mem - a.mem : b.cpu - a.cpu).slice(0, 7)

            Row {
                required property var modelData

                width: parent.width
                height: 22

                Label {
                    width: parent.width - 130
                    height: parent.height
                    text: parent.modelData.name
                    font.pixelSize: Theme.smallSize
                    elide: Text.ElideRight
                }

                Label {
                    width: 56
                    height: parent.height
                    horizontalAlignment: Text.AlignRight
                    text: parent.modelData.cpu.toFixed(1) + "%"
                    font.pixelSize: Theme.smallSize
                    color: root.byMemory ? Theme.dim : Theme.fg
                }

                Label {
                    width: 74
                    height: parent.height
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(parent.modelData.mem) + " MB"
                    font.pixelSize: Theme.smallSize
                    color: root.byMemory ? Theme.fg : Theme.dim
                }
            }
        }
    }

    component IdleStepper: Row {
        id: stepper

        required property string key

        width: 100

        IconButton {
            size: 24
            fontSize: Theme.fontSubtitle
            icon: "󰅁"
            onClicked: root.stepIdle(stepper.key, -1)
        }

        Label {
            width: stepper.width - 48
            height: 24
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Theme.smallSize
            text: root.idleLabel(Preferences.data[stepper.key])
        }

        IconButton {
            size: 24
            fontSize: Theme.fontSubtitle
            icon: "󰅂"
            onClicked: root.stepIdle(stepper.key, 1)
        }
    }

    component Meter: Row {
        id: meter

        property string label
        property real value
        property string detail

        width: parent.width
        height: 20
        spacing: 8

        Label {
            width: 38
            height: parent.height
            text: parent.label
            color: Theme.dim
            font.pixelSize: Theme.smallSize
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 38 - 118 - 16
            height: 6
            radius: 3
            color: Theme.separator

            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, meter.value))
                height: parent.height
                radius: parent.radius
                color: meter.value > 0.85 ? Theme.error : Theme.accent

                Behavior on width {
                    NumberAnimation {
                        duration: 240
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }

        Label {
            width: 118
            height: parent.height
            horizontalAlignment: Text.AlignRight
            text: parent.detail
            font.pixelSize: Theme.smallSize
            color: Theme.dim
        }
    }
}
