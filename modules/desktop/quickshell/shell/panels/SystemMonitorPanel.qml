pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.widgets

Panel {
    id: root

    property int tab: 0
    property var info: ({})
    property var gpus: []
    property real uptimeSeconds: 0
    property real loadOne: -1
    property real loadFive: -1
    property real loadFifteen: -1

    property real cpuPercent: -1
    property var perCore: []
    property var cpuSnapshot: ({})
    property var cpuHistory: []

    property real memoryPercent: -1
    property real memoryUsed: 0
    property real memoryTotal: 0
    property real swapUsed: 0
    property real swapTotal: 0
    property var memoryHistory: []

    property real temperature: -1
    property string tempPath: ""

    property string netInterface: ""
    property var netSnapshot: null
    property real netDown: -1
    property real netUp: -1
    property var netDownHistory: []
    property var netUpHistory: []

    property var diskDevices: []
    property var diskSnapshot: null
    property real diskRead: -1
    property real diskWrite: -1

    property var rootFilesystem: null
    property var extraFilesystems: []
    property real fsLast: 0

    property var processes: []
    property bool processesLoaded: false
    property string processError: ""
    property var processSnapshot: ({})
    property real processSampleTime: 0
    property string query: ""
    property string sortKey: "cpu"
    property bool sortDesc: true
    property string selectedKey: ""
    property var pendingAction: null
    property string statusKind: ""
    property string statusText: ""

    // Leave room for the panel header, tabs, footer and popup margins.
    readonly property real viewportHeight: {
        const height = QsWindow.window?.height || 1080;
        return Math.max(Theme.scale(80), height - Theme.scale(300));
    }
    readonly property color secondary: Theme.alpha(Theme.accent, 0.55)
    readonly property var byteUnits: ["B", "KiB", "MiB", "GiB", "TiB"]
    readonly property real tabCellWidth: Math.max(0, (tabRow.width - tabRow.spacing * 2) / 3)
    readonly property real colGap: Theme.scale(6)
    readonly property real colPid: Theme.scale(54)
    readonly property real colCpu: Theme.scale(48)
    readonly property real colMem: Theme.scale(42)
    readonly property int threadCount: root.perCore.length || Number(root.info.threads) || 0
    readonly property real corePeak: root.perCore.reduce((peak, core) => Math.max(peak, core.percent || 0), 0)
    readonly property real networkPeak: Math.max(historyPeak(root.netDownHistory), historyPeak(root.netUpHistory))
    readonly property var selectedProcess: root.selectedKey === "" ? null : (root.visibleProcesses.find(p => p.key === root.selectedKey) || null)

    readonly property var matchedProcesses: {
        const words = root.query.trim().toLowerCase().split(/\s+/).filter(Boolean);
        return root.processes.filter(p => words.every(w => p.search.includes(w)));
    }

    readonly property var visibleProcesses: {
        const key = root.sortKey;
        const dir = root.sortDesc ? -1 : 1;
        return root.matchedProcesses.slice().sort((a, b) => {
            const d = key === "name" ? a.name.localeCompare(b.name)
                : key === "pid" ? a.pid - b.pid
                : key === "mem" ? a.mem - b.mem
                : a.cpu - b.cpu;
            return d === 0 ? a.pid - b.pid : d * dir;
        });
    }

    function historyPeak(list) {
        return (list || []).reduce((peak, item) => {
            const value = Number(item.value);
            return isFinite(value) && value > peak ? value : peak;
        }, 0);
    }

    function appendHistory(list, value) {
        if (!isFinite(value) || value < 0)
            return list;
        const now = Date.now();
        const next = (list || []).filter(item => item.time >= now - 120000);
        next.push({ time: now, value: value });
        return next.slice(-120);
    }

    function scaleBytes(value) {
        let amount = Number(value);
        let unit = 0;
        while (isFinite(amount) && amount >= 1024 && unit < byteUnits.length - 1) {
            amount /= 1024;
            unit++;
        }
        return [amount, unit];
    }

    function formatBytes(value) {
        const [amount, unit] = scaleBytes(value);
        if (!isFinite(amount) || amount < 0)
            return "—";
        const digits = unit >= 3 ? 1 : (amount >= 100 ? 0 : 1);
        return amount.toFixed(digits) + " " + byteUnits[unit];
    }

    function formatPair(used, total) {
        const totalBytes = Number(total);
        if (!isFinite(totalBytes) || totalBytes <= 0)
            return "—";
        const [scaled, unit] = scaleBytes(totalBytes);
        const digits = unit >= 3 ? 1 : 0;
        return (Number(used) / (totalBytes / scaled)).toFixed(digits) + " / " + scaled.toFixed(digits) + " " + byteUnits[unit];
    }

    function formatRate(value) {
        return isFinite(value) && value >= 0 ? formatBytes(value) + "/s" : "—";
    }

    function formatElapsed(seconds) {
        const total = Number(seconds);
        if (!isFinite(total) || total < 0)
            return "—";
        if (total < 60)
            return Math.round(total) + "s";
        const minutes = Math.floor(total / 60);
        const hours = Math.floor(minutes / 60);
        if (hours >= 24)
            return Math.floor(hours / 24) + "d " + (hours % 24) + "h";
        return hours > 0 ? hours + "h " + (minutes % 60) + "m" : minutes + "m";
    }

    function loadText() {
        const one = value => isFinite(value) && value >= 0 ? value.toFixed(2) : "—";
        return one(root.loadOne) + " / " + one(root.loadFive) + " / " + one(root.loadFifteen);
    }

    function percentText(value) {
        return isFinite(value) && value >= 0 ? Math.round(value) + "%" : "—";
    }

    function levelColor(value, warn, crit) {
        if (!isFinite(value) || value < 0)
            return Theme.accent;
        return value >= crit ? Theme.error : value >= warn ? Theme.warning : Theme.accent;
    }

    function tempStatus() {
        if (!(root.temperature >= 0))
            return "Unavailable";
        return root.temperature >= 95 ? "Hot" : root.temperature >= 85 ? "Warm" : "Normal";
    }

    function tempMeter() {
        return root.temperature >= 0 ? Theme.clamp((root.temperature - 30) / 70, 0, 1) : -1;
    }

    function shortDiskName(name) {
        const text = String(name || "");
        let match = text.match(/^nvme(\d+)n\d+$/);
        if (match)
            return "nvme" + match[1];
        match = text.match(/^mmcblk(\d+)$/);
        if (match)
            return "mmc" + match[1];
        return text;
    }

    function diskLabel() {
        const devices = root.diskDevices;
        if (!devices || devices.length === 0)
            return "Disk";
        if (devices.length === 1)
            return "Disk · " + shortDiskName(devices[0]);
        return "Disk · " + shortDiskName(devices[0]) + " +" + (devices.length - 1);
    }

    function mountBasename(mount) {
        const segments = String(mount).split("/");
        return segments[segments.length - 1] || String(mount);
    }

    function mountLabel(mount) {
        const target = String(mount);
        const base = mountBasename(target);
        for (let i = 0; i < root.extraFilesystems.length; i++) {
            const other = String(root.extraFilesystems[i].mount);
            if (other !== target && mountBasename(other) === base)
                return target;
        }
        return base;
    }

    function topologyText() {
        const cores = Number(root.info.cores);
        const threads = root.threadCount;
        return [
            cores > 0 ? cores + (cores === 1 ? " core" : " cores") : "",
            threads > 0 ? threads + (threads === 1 ? " thread" : " threads") : ""
        ].filter(Boolean).join(" · ") || "—";
    }

    function boardText() {
        return [root.info.board_vendor, root.info.board_name].filter(Boolean).join(" ")
            || [root.info.sys_vendor, root.info.product_name].filter(Boolean).join(" ")
            || "—";
    }

    function firmwareText() {
        return [root.info.bios_version, root.info.bios_date].filter(Boolean).join(" · ") || "—";
    }

    function parseTabs(text) {
        const pairs = [];
        for (const line of String(text || "").split("\n")) {
            const tab = line.indexOf("\t");
            if (tab > 0)
                pairs.push([line.slice(0, tab), line.slice(tab + 1).trim()]);
        }
        return pairs;
    }

    function setStatus(kind, text) {
        root.statusKind = text !== "" ? kind : "";
        root.statusText = text;
        if (text !== "")
            statusTimer.restart();
    }

    function setTab(index) {
        if (root.tab === index)
            return;
        root.pendingAction = null;
        if (index !== 1) {
            root.processSnapshot = ({});
            root.processSampleTime = 0;
        }
        root.tab = index;
        root.forceActiveFocus();
        if (index === 0)
            root.sampleMetrics();
        else if (index === 1)
            root.refreshProcesses();
        else if (!infoProc.running)
            infoProc.running = true;
    }

    function handleCpu(raw) {
        const previous = root.cpuSnapshot || {};
        const snapshot = {};
        const usages = {};
        for (const line of String(raw || "").split("\n")) {
            const fields = line.trim().split(/\s+/);
            if (!/^cpu\d*$/.test(fields[0] || ""))
                continue;
            const values = fields.slice(1, 9).map(value => Number(value) || 0);
            const total = values.reduce((a, b) => a + b, 0);
            const idle = values[3] + values[4];
            snapshot[fields[0]] = { total: total, idle: idle };
            const before = previous[fields[0]];
            if (before && total > before.total && idle >= before.idle) {
                const totalDelta = total - before.total;
                usages[fields[0]] = Theme.clamp((totalDelta - idle + before.idle) * 100 / totalDelta, 0, 100);
            }
        }
        root.cpuSnapshot = snapshot;
        if (usages.cpu !== undefined) {
            root.cpuPercent = usages.cpu;
            root.cpuHistory = root.appendHistory(root.cpuHistory, root.cpuPercent);
        }
        const cores = Object.keys(usages).filter(key => key !== "cpu").sort((a, b) => Number(a.slice(3)) - Number(b.slice(3)));
        if (cores.length > 0)
            root.perCore = cores.map(key => ({ name: key, percent: usages[key] }));
    }

    function handleMemory(raw) {
        const map = {};
        const regex = /^(\w+):\s+(\d+)/gm;
        let match;
        while ((match = regex.exec(String(raw || ""))) !== null)
            map[match[1]] = Number(match[2]) * 1024;
        const total = map.MemTotal || 0;
        const swapTotal = map.SwapTotal || 0;
        root.memoryTotal = total;
        root.memoryUsed = total > 0 ? Math.max(0, total - (map.MemAvailable || 0)) : 0;
        root.memoryPercent = total > 0 ? Theme.clamp(root.memoryUsed * 100 / total, 0, 100) : -1;
        root.swapTotal = swapTotal;
        root.swapUsed = Math.max(0, swapTotal - (map.SwapFree || 0));
        root.memoryHistory = root.appendHistory(root.memoryHistory, root.memoryPercent);
    }

    function handleLoad(raw) {
        const fields = String(raw || "").trim().split(/\s+/);
        root.loadOne = isFinite(Number(fields[0])) ? Number(fields[0]) : -1;
        root.loadFive = isFinite(Number(fields[1])) ? Number(fields[1]) : -1;
        root.loadFifteen = isFinite(Number(fields[2])) ? Number(fields[2]) : -1;
    }

    function handleUptime(raw) {
        const value = Number(String(raw || "").trim().split(/\s+/)[0]);
        root.uptimeSeconds = isFinite(value) && value > 0 ? value : 0;
    }

    function handleRoute(raw) {
        const lines = String(raw || "").split("\n");
        let name = "";
        for (let i = 1; i < lines.length; i++) {
            const fields = lines[i].trim().split(/\s+/);
            if (fields.length >= 4 && fields[1] === "00000000" && (parseInt(fields[3], 16) & 2)) {
                name = fields[0];
                break;
            }
        }
        if (name === root.netInterface)
            return;
        root.netInterface = name;
        root.netSnapshot = null;
        root.netDown = -1;
        root.netUp = -1;
        root.netDownHistory = [];
        root.netUpHistory = [];
        if (name !== "")
            networkFile.reload();
    }

    function handleNetwork(raw) {
        const iface = root.netInterface;
        if (!iface)
            return;
        let current = null;
        for (const line of String(raw || "").split("\n")) {
            const separator = line.indexOf(":");
            if (separator <= 0 || line.slice(0, separator).trim() !== iface)
                continue;
            const fields = line.slice(separator + 1).trim().split(/\s+/);
            if (fields.length >= 9)
                current = { rx: Number(fields[0]) || 0, tx: Number(fields[8]) || 0 };
            break;
        }
        const now = Date.now();
        if (!current) {
            root.netSnapshot = null;
            root.netDown = -1;
            root.netUp = -1;
            return;
        }
        const before = root.netSnapshot;
        if (before && before.iface === iface) {
            const elapsed = (now - before.time) / 1000;
            const rxDelta = current.rx - before.rx;
            const txDelta = current.tx - before.tx;
            if (elapsed > 0 && elapsed < 30 && rxDelta >= 0 && txDelta >= 0) {
                root.netDown = rxDelta / elapsed;
                root.netUp = txDelta / elapsed;
                root.netDownHistory = root.appendHistory(root.netDownHistory, root.netDown);
                root.netUpHistory = root.appendHistory(root.netUpHistory, root.netUp);
            }
        }
        root.netSnapshot = { iface: iface, rx: current.rx, tx: current.tx, time: now };
    }

    function handleDisk(raw) {
        if (!root.diskDevices.length) {
            root.diskRead = -1;
            root.diskWrite = -1;
            root.diskSnapshot = null;
            return;
        }
        const wanted = {};
        for (const device of root.diskDevices)
            wanted[device] = true;
        let readSectors = 0;
        let writeSectors = 0;
        let matched = 0;
        for (const line of String(raw || "").split("\n")) {
            const fields = line.trim().split(/\s+/);
            if (fields.length < 10 || !wanted[fields[2]])
                continue;
            matched++;
            readSectors += Number(fields[5]) || 0;
            writeSectors += Number(fields[9]) || 0;
        }
        if (!matched) {
            root.diskRead = -1;
            root.diskWrite = -1;
            root.diskSnapshot = null;
            return;
        }
        const now = Date.now();
        const read = readSectors * 512;
        const write = writeSectors * 512;
        const before = root.diskSnapshot;
        if (before) {
            const elapsed = (now - before.time) / 1000;
            if (elapsed > 0 && elapsed < 30 && read >= before.read && write >= before.write) {
                root.diskRead = (read - before.read) / elapsed;
                root.diskWrite = (write - before.write) / elapsed;
            }
        }
        root.diskSnapshot = { read: read, write: write, time: now };
    }

    function applyFilesystems(raw) {
        const allowed = /^(ext[234]|btrfs|xfs|f2fs|zfs|jfs|reiserfs|nilfs2|bcachefs|vfat|exfat|ntfs3?|hfsplus|ufs)$/;
        const byDevice = {};
        const order = [];
        const lines = String(raw || "").trim().split("\n");
        for (let i = 1; i < lines.length; i++) {
            const fields = lines[i].trim().split(/\s+/);
            if (fields.length < 7)
                continue;
            const device = fields[0];
            const mount = fields.slice(6).join(" ");
            if (mount !== "/" && !allowed.test(fields[1]))
                continue;
            const total = (Number(fields[2]) || 0) * 1024;
            const used = (Number(fields[3]) || 0) * 1024;
            const entry = {
                mount: mount,
                total: total,
                used: used,
                percent: total > 0 ? Theme.clamp(used * 100 / total, 0, 100) : -1
            };
            if (!byDevice[device]) {
                byDevice[device] = entry;
                order.push(device);
            } else if (mount.length < byDevice[device].mount.length) {
                byDevice[device] = entry;
            }
        }
        const filesystems = order.map(device => byDevice[device]);
        root.rootFilesystem = filesystems.find(f => f.mount === "/") ?? null;
        root.extraFilesystems = filesystems.filter(f => f.mount !== "/");
    }

    function applyProcesses(raw) {
        const previous = root.processSnapshot || {};
        const elapsed = root.processSampleTime > 0 ? (Date.now() - root.processSampleTime) / 1000 : 0;
        const snapshot = {};
        const rows = [];
        for (const line of String(raw || "").split("\n")) {
            const match = line.match(/^(\d+)\t([0-9.]+)\t(\S+)\t(\d+)\t(\d+)\t(.*)$/);
            if (!match)
                continue;
            const pid = Number(match[1]);
            if (!(pid > 0))
                continue;
            const args = match[6].trim();
            const name = (args.split(/\s+/)[0] || "").replace(/^.*\//, "") || "(unknown)";
            const ticks = Number(match[4]) || 0;
            const start = match[5];
            const key = pid + ":" + start;
            const before = previous[key];
            let cpu = before ? before.cpu : 0;
            if (before && elapsed >= 0.2) {
                const delta = ticks - before.ticks;
                // Linux /proc/<pid>/stat counts CPU ticks at 100 Hz: ticks / seconds = % of one core.
                if (delta >= 0)
                    cpu = delta / elapsed;
            }
            snapshot[key] = { ticks: ticks, cpu: cpu };
            rows.push({
                key: key, pid: pid, cpu: cpu, mem: Number(match[2]) || 0, user: match[3],
                start: start, name: name, args: args,
                search: (name + " " + args + " " + pid + " " + match[3]).toLowerCase()
            });
        }
        root.processSnapshot = snapshot;
        root.processSampleTime = Date.now();
        root.processes = rows;
        root.processesLoaded = true;
        root.processError = "";
        if (root.selectedKey !== "" && !rows.some(p => p.key === root.selectedKey))
            root.selectedKey = "";
        if (root.pendingAction && !rows.some(p => p.pid === root.pendingAction.pid && p.start === root.pendingAction.start))
            root.pendingAction = null;
    }

    function refreshProcesses() {
        if (processProc.running)
            return;
        processProc.command = ["env", "LC_ALL=C", "bash", "-c", `
set -o pipefail
ps -eo pid=,pmem=,user=,args= | awk '
BEGIN { OFS = "\\t" }
{
  stat = "/proc/" $1 "/stat"
  if ((getline s < stat) <= 0) { close(stat); next }
  close(stat)
  sub(/^.*\\) /, "", s)
  split(s, f, " ")
  cmd = $4
  for (i = 5; i <= NF; i++) cmd = cmd " " $i
  print $1, $2, $3, f[12] + f[13], f[20], cmd
}
'
`];
        processProc.running = true;
    }

    function sampleMetrics() {
        [statFile, memoryFile, loadFile, uptimeFile, routeFile, networkFile, diskFile].forEach(file => file.reload());
        if (root.tempPath !== "")
            tempFile.reload();
        const now = Date.now();
        if (!dfProc.running && now - root.fsLast >= 30000) {
            root.fsLast = now;
            dfProc.running = true;
        }
    }

    function refreshAll() {
        root.sampleMetrics();
        if (!infoProc.running)
            infoProc.running = true;
        if (!discoverProc.running)
            discoverProc.running = true;
        if (root.tab === 1)
            root.refreshProcesses();
    }

    function sortBy(key) {
        if (root.sortKey === key) {
            root.sortDesc = !root.sortDesc;
            return;
        }
        root.sortKey = key;
        root.sortDesc = key !== "name";
    }

    function selectProcess(proc) {
        if (!proc)
            return;
        root.pendingAction = null;
        root.selectedKey = proc.key;
        root.forceActiveFocus();
    }

    function moveSelection(step) {
        const list = root.visibleProcesses;
        if (!list.length)
            return;
        const current = list.findIndex(p => p.key === root.selectedKey);
        const next = current < 0 ? (step > 0 ? 0 : list.length - 1) : Theme.clamp(current + step, 0, list.length - 1);
        root.selectedKey = list[next].key;
        root.pendingAction = null;
        processList.positionViewAtIndex(next, ListView.Contain);
    }

    function askSignal(kind) {
        const proc = root.selectedProcess;
        if (!proc) {
            root.setStatus("info", "Select a process first");
            return;
        }
        root.pendingAction = {
            kind: kind,
            pid: proc.pid,
            start: proc.start,
            name: proc.name,
            args: proc.args || ""
        };
        root.forceActiveFocus();
    }

    function confirmSignal(kindOverride) {
        const action = root.pendingAction;
        root.pendingAction = null;
        if (!action || signalProc.running)
            return;
        const kind = (kindOverride || action.kind) === "KILL" ? "KILL" : "TERM";
        signalProc.target = {
            pid: action.pid,
            name: action.name,
            kind: kind
        };
        signalProc.errText = "";
        signalProc.command = ["bash", "-c", `
pid=$1
expected=$2
kind=$3
line=$(<"/proc/$pid/stat") || { printf 'Process is no longer running\\n' >&2; exit 1; }
rest=\${line##*) }
read -ra fields <<< "$rest"
if [ "\${fields[19]:-}" != "$expected" ]; then
  printf 'Process ID was reused by another process\\n' >&2
  exit 1
fi
kill -s "$kind" "$pid"
`, "signal", String(action.pid), String(action.start), kind];
        signalProc.running = true;
        root.setStatus("info", (kind === "KILL" ? "Killing " : "Terminating ") + action.name + " (" + action.pid + ")…");
    }

    function processSummary() {
        if (!root.processesLoaded)
            return "Loading processes…";
        const matched = root.matchedProcesses.length;
        const total = root.processes.length;
        if (root.query.trim() === "")
            return total + (total === 1 ? " process" : " processes");
        if (matched === 0)
            return "No matches";
        return matched + (matched === 1 ? " match" : " matches") + " (" + total + " total)";
    }

    function openBtop() {
        Ui.close();
        Ui.launch(["foot", "-e", "btop"]);
    }

    function focusSearch() {
        searchInput.forceActiveFocus();
    }

    function handleProcessKey(event) {
        if (event.text === "/") {
            root.focusSearch();
            return true;
        }
        const [, dy] = Theme.direction(event);
        if (dy) {
            root.moveSelection(dy);
            return true;
        }
        if (event.key === Qt.Key_S) {
            if (event.modifiers & Qt.ShiftModifier) {
                root.sortDesc = !root.sortDesc;
            } else {
                const keys = ["cpu", "mem", "pid", "name"];
                root.sortBy(keys[(keys.indexOf(root.sortKey) + 1) % keys.length]);
            }
            return true;
        }
        if (event.key === Qt.Key_Delete) {
            root.askSignal("TERM");
            return true;
        }
        if (event.text === "x" || event.text === "X") {
            root.askSignal(event.text === "X" ? "KILL" : "TERM");
            return true;
        }
        return false;
    }

    function handleKey(event) {
        if (root.pendingAction) {
            if (event.key === Qt.Key_Escape)
                root.pendingAction = null;
            else if (Theme.activates(event))
                root.confirmSignal();
            return true;
        }
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            root.setTab((root.tab + (event.key === Qt.Key_Tab ? 1 : 2)) % 3);
            return true;
        }
        if (event.key >= Qt.Key_1 && event.key <= Qt.Key_3) {
            root.setTab(event.key - Qt.Key_1);
            return true;
        }
        if (event.key === Qt.Key_R) {
            root.refreshAll();
            return true;
        }
        if (event.key === Qt.Key_B) {
            root.openBtop();
            return true;
        }
        if (event.key === Qt.Key_Backspace && Ui.back) {
            Ui.pop();
            return true;
        }
        if (root.tab === 1)
            return root.handleProcessKey(event);
        return false;
    }

    icon: ""
    title: root.info.host || "System Monitor"
    meta: root.uptimeSeconds > 0 || root.loadOne >= 0
        ? "Up " + root.formatElapsed(root.uptimeSeconds) + " · Load " + root.loadText()
        : "Live system resources"
    width: 430
    keys: {
        const list = [["Tab", "next view"], ["1 / 2 / 3", "performance / processes / info"], ["r", "refresh"], ["b", "open btop"]];
        if (Ui.back)
            list.push(["Backspace", "back to system"]);
        if (root.tab === 1)
            return [["/", "search"], ["↑↓ / j k", "select process"], ["s / Shift+S", "cycle / reverse sort"], ["x / Delete", "terminate selected"], ["Shift+X", "force kill selected"]].concat(list);
        return list;
    }
    actions: [
        IconButton {
            visible: !!Ui.back
            anchors.verticalCenter: parent.verticalCenter
            icon: "←"
            tip: "Back to system (Backspace)"
            onClicked: Ui.pop()
        },
        IconButton {
            anchors.verticalCenter: parent.verticalCenter
            icon: "󰑐"
            tip: "Refresh (r)"
            onClicked: root.refreshAll()
        }
    ]
    Keys.onPressed: event => event.accepted = root.handleKey(event)

    Component.onCompleted: {
        root.forceActiveFocus();
        infoProc.running = true;
        discoverProc.running = true;
        root.sampleMetrics();
    }

    Timer {
        id: warmup
        interval: 450
        running: true
        onTriggered: root.sampleMetrics()
    }

    Timer {
        id: metricsTimer
        interval: 1500
        repeat: true
        running: true
        onTriggered: root.sampleMetrics()
    }

    Timer {
        id: processTimer
        interval: 2000
        repeat: true
        running: root.tab === 1
        triggeredOnStart: true
        onTriggered: root.refreshProcesses()
    }

    Timer {
        id: statusTimer
        interval: 5000
        onTriggered: {
            root.statusKind = "";
            root.statusText = "";
        }
    }

    MonitorFile { id: statFile; path: "/proc/stat"; handler: root.handleCpu }
    MonitorFile { id: memoryFile; path: "/proc/meminfo"; handler: root.handleMemory }
    MonitorFile { id: loadFile; path: "/proc/loadavg"; handler: root.handleLoad }
    MonitorFile { id: uptimeFile; path: "/proc/uptime"; handler: root.handleUptime }
    MonitorFile { id: routeFile; path: "/proc/net/route"; handler: root.handleRoute }
    MonitorFile { id: networkFile; path: "/proc/net/dev"; handler: root.handleNetwork }
    MonitorFile { id: diskFile; path: "/proc/diskstats"; handler: root.handleDisk }

    MonitorFile {
        id: tempFile
        path: root.tempPath
        handler: raw => {
            const value = Number(String(raw).trim()) / 1000;
            root.temperature = isFinite(value) && value > 0 ? value : -1;
        }
        onLoadFailed: root.temperature = -1
    }

    MonitorProcess {
        id: discoverProc
        command: ["bash", "-c", `
t=""
for h in /sys/class/hwmon/hwmon*; do
  [ -d "$h" ] || continue
  name=$(cat "$h/name" 2>/dev/null)
  for f in "$h"/temp*_input; do
    [ -r "$f" ] || continue
    val=$(cat "$f" 2>/dev/null)
    case "$val" in ""|*[!0-9]*) continue;; esac
    [ "$val" -gt 0 ] 2>/dev/null || continue
    label=$(cat "\${f%_input}_label" 2>/dev/null)
    if [ -z "$t" ]; then
      case "$name:$label" in
        coretemp:Package*|k10temp:Tctl|k10temp:Tdie|zenpower:Tdie) t="$f";;
      esac
    fi
  done
done
[ -n "$t" ] && printf 'temp\\t%s\\n' "$t"
for d in /sys/block/*; do
  n=\${d##*/}
  case "$n" in loop*|ram*|zram*|sr*|fd*|dm-*) continue;; esac
  [ -e "$d/device" ] && printf 'disk\\t%s\\n' "$n"
done
`]
        handler: text => {
            let temp = "";
            const devices = [];
            for (const [key, value] of root.parseTabs(text)) {
                if (key === "temp" && temp === "")
                    temp = value;
                else if (key === "disk" && value !== "" && !devices.includes(value))
                    devices.push(value);
            }
            const oldKey = root.diskDevices.join(",");
            const oldTemp = root.tempPath;
            root.tempPath = temp;
            root.diskDevices = devices;
            if (oldKey !== devices.join(",")) {
                root.diskSnapshot = null;
                root.diskRead = -1;
                root.diskWrite = -1;
            }
            if (temp === "" || temp !== oldTemp)
                root.temperature = -1;
            if (temp !== "")
                Qt.callLater(() => {
                    if (root.tempPath)
                        tempFile.reload();
                });
            root.sampleMetrics();
        }
    }

    MonitorProcess {
        id: dfProc
        command: ["df", "-P", "-k", "-l", "-T"]
        handler: root.applyFilesystems
    }

    MonitorProcess {
        id: infoProc
        command: ["bash", "-c", `
[ -r /etc/os-release ] && . /etc/os-release 2>/dev/null
printf 'os\\t%s\\n' "\${PRETTY_NAME:-\${NAME:-Unknown}}"
printf 'kernel\\t%s\\n' "$(uname -srm)"
printf 'host\\t%s\\n' "$(hostname 2>/dev/null || cat /etc/hostname 2>/dev/null)"
awk -F: '/^model name/{sub(/^ +/,"",$2); print "cpu\\t" $2; exit}' /proc/cpuinfo
awk -F: '/^cpu cores/{gsub(/ /,"",$2); print "cores\\t" $2; exit}' /proc/cpuinfo
printf 'threads\\t%s\\n' "$(grep -c '^processor' /proc/cpuinfo 2>/dev/null)"
for k in sys_vendor product_name board_vendor board_name bios_vendor bios_version bios_date; do
  printf '%s\\t%s\\n' "$k" "$(cat /sys/class/dmi/id/$k 2>/dev/null)"
done
declare -A seen
for card in /sys/class/drm/card[0-9] /sys/class/drm/card[0-9][0-9]; do
  dev=$(readlink -f "$card/device" 2>/dev/null) || continue
  [ -n "$dev" ] && [ -z "\${seen[$dev]:-}" ] || continue
  seen[$dev]=1
  props=$(udevadm info --query=property --path="$dev" 2>/dev/null)
  field() { printf '%s\\n' "$props" | sed -n "s/^$1=//p" | head -n1; }
  model=$(field ID_MODEL_FROM_DATABASE)
  vendor=$(field ID_VENDOR_FROM_DATABASE)
  id=$(field PCI_ID)
  driver=$(field DRIVER)
  [ -z "$driver" ] && [ -e "$card/device/driver" ] && driver=$(basename "$(readlink -f "$card/device/driver")")
  desc=$model
  if [ -z "$desc" ]; then
    desc=$vendor
    [ -n "$desc" ] && [ -n "$id" ] && desc="$desc [$id]"
  fi
  if [ -z "$desc" ]; then
    desc="PCI GPU"
    [ -n "$id" ] && desc="$desc [$id]"
  fi
  [ -n "$driver" ] && desc="$desc · $driver"
  printf 'gpu\\t%s\\n' "$desc"
done
`]
        handler: text => {
            const map = {};
            const gpus = [];
            for (const [key, value] of root.parseTabs(text)) {
                if (value === "")
                    continue;
                if (key === "gpu")
                    gpus.push(value);
                else
                    map[key] = value;
            }
            root.info = map;
            root.gpus = gpus;
        }
    }

    MonitorProcess {
        id: processProc
        handler: root.applyProcesses
        exitHandler: code => {
            root.processesLoaded = true;
            root.processError = code !== 0 ? "Could not list processes (ps exited " + code + ")" : "";
        }
    }

    Process {
        id: signalProc
        property var target: null
        property string errText: ""
        stdout: StdioCollector {
            waitForEnd: true
        }
        stderr: StdioCollector {
            id: signalErr
            waitForEnd: true
            onStreamFinished: signalProc.errText = text
        }
        onExited: function (code, status) {
            const target = signalProc.target;
            signalProc.target = null;
            if (!target)
                return;
            if (code === 0) {
                root.setStatus("success", "Sent SIG" + target.kind + " to " + target.name + " (PID " + target.pid + ")");
            } else {
                const detail = String(signalErr.text || signalProc.errText || "").trim();
                root.setStatus("error", "Could not signal " + target.name + " (PID " + target.pid + ")" + (detail !== "" ? " — " + detail : " (exit " + code + ")"));
            }
            signalProc.errText = "";
            root.refreshProcesses();
        }
    }

    Row {
        id: tabRow
        width: parent.width
        spacing: Theme.scale(6)

        Repeater {
            model: [
                { text: "Performance", icon: "󰓅" },
                { text: "Processes", icon: "󰒋" },
                { text: "Info", icon: "󰋼" }
            ]

            Action {
                required property var modelData
                required property int index

                width: root.tabCellWidth
                height: Theme.scale(30)
                icon: modelData.icon
                text: modelData.text
                active: root.tab === index
                fontSize: Theme.smallSize
                onClicked: root.setTab(index)
            }
        }
    }

    ScrollList {
        visible: root.tab === 0
        maxHeight: Math.min(Theme.scale(510), root.viewportHeight)

        Column {
            width: parent.width
            spacing: Theme.scale(10)

            Row {
                id: tileRow
                width: parent.width
                spacing: Theme.scale(8)
                readonly property real cellWidth: (width - spacing * 2) / 3

                StatTile {
                    width: tileRow.cellWidth
                    title: "CPU"
                    value: root.percentText(root.cpuPercent)
                    detail: root.threadCount > 0 ? root.threadCount + (root.threadCount === 1 ? " thread" : " threads") : "—"
                    meter: root.cpuPercent >= 0 ? root.cpuPercent / 100 : 0
                    meterColor: root.levelColor(root.cpuPercent, 80, 90)
                    alarming: root.cpuPercent >= 90
                }

                StatTile {
                    width: tileRow.cellWidth
                    title: "Memory"
                    value: root.percentText(root.memoryPercent)
                    detail: root.formatPair(root.memoryUsed, root.memoryTotal)
                    meter: root.memoryPercent >= 0 ? root.memoryPercent / 100 : 0
                    meterColor: root.levelColor(root.memoryPercent, 80, 90)
                    alarming: root.memoryPercent >= 90
                }

                StatTile {
                    width: tileRow.cellWidth
                    title: "Temp"
                    value: root.temperature >= 0 ? Math.round(root.temperature) + "°C" : "—"
                    detail: root.tempStatus()
                    meter: root.tempMeter()
                    meterColor: root.levelColor(root.temperature, 85, 95)
                    alarming: root.temperature >= 95
                }
            }

            Separator {}

            Column {
                width: parent.width
                spacing: Theme.scale(6)

                Heading {
                    text: "CPU & Memory"
                    detail: "2 MIN"
                }

                Item {
                    width: parent.width
                    height: Theme.scale(74)

                    Sparkline {
                        anchors.fill: parent
                        points: root.cpuHistory
                        lineColor: Theme.accent
                        fillColor: Theme.alpha(Theme.accent, 0.16)
                        gridColor: Theme.separator
                        gridLevels: [0.25, 0.5, 0.75]
                        fixedMaximum: 100
                    }

                    Sparkline {
                        anchors.fill: parent
                        points: root.memoryHistory
                        lineColor: root.secondary
                        fillColor: "transparent"
                        gridColor: "transparent"
                        dashed: true
                        lineWidth: 1.2
                        fixedMaximum: 100
                    }

                    Label {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        text: "100%"
                        color: Theme.dim
                        font.pixelSize: Theme.fontCaption
                    }

                    Row {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        spacing: Theme.scale(8)

                        Repeater {
                            model: [
                                { label: "CPU", color: Theme.accent },
                                { label: "RAM", color: root.secondary }
                            ]

                            Row {
                                required property var modelData
                                spacing: Theme.scale(4)

                                Rectangle {
                                    width: Theme.scale(6)
                                    height: width
                                    radius: width / 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: parent.modelData.color
                                }

                                Label {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: parent.modelData.label
                                    color: Theme.dim
                                    font.pixelSize: Theme.fontCaption
                                }
                            }
                        }
                    }
                }
            }

            Separator {
                visible: root.perCore.length > 0
            }

            Column {
                visible: root.perCore.length > 0
                width: parent.width
                spacing: Theme.scale(6)

                Heading {
                    text: "Cores"
                    detail: root.perCore.length + " threads · peak " + root.percentText(root.corePeak)
                }

                Row {
                    id: coreRow
                    width: parent.width
                    height: Theme.scale(22)
                    spacing: Theme.scale(3)

                    readonly property real cellWidth: root.perCore.length > 0
                        ? (width - spacing * (root.perCore.length - 1)) / root.perCore.length
                        : 0
                    readonly property bool showValues: cellWidth >= Theme.scale(28)

                    Repeater {
                        model: root.perCore

                        Rectangle {
                            required property var modelData

                            readonly property real load: Theme.clamp(modelData.percent, 0, 100) / 100

                            width: coreRow.cellWidth
                            height: coreRow.height
                            color: Theme.separator

                            Rectangle {
                                anchors.fill: parent
                                color: root.levelColor(modelData.percent, 80, 90)
                                opacity: 0.12 + 0.68 * parent.load
                            }

                            Label {
                                visible: coreRow.showValues
                                anchors.centerIn: parent
                                text: Math.round(modelData.percent) + "%"
                                color: Theme.fg
                                font.pixelSize: Theme.fontCaption
                            }
                        }
                    }
                }
            }

            Separator {}

            Column {
                width: parent.width
                spacing: Theme.scale(8)

                Column {
                    width: parent.width
                    spacing: Theme.scale(5)

                    Heading {
                        text: root.netInterface !== "" ? "Net · " + root.netInterface : "Net"
                        detail: root.networkPeak > 0 ? "±" + root.formatRate(root.networkPeak) : ""
                    }

                    Item {
                        width: parent.width
                        height: Math.max(upRate.implicitHeight, downRate.implicitHeight)

                        RateTag {
                            id: upRate
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            glyph: "↑"
                            value: root.formatRate(root.netUp)
                            tagColor: Theme.accent
                        }

                        RateTag {
                            id: downRate
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            glyph: "↓"
                            value: root.formatRate(root.netDown)
                            tagColor: root.secondary
                        }
                    }

                    Sparkline {
                        width: parent.width
                        height: Theme.scale(36)
                        points: root.netUpHistory
                        mirrorPoints: root.netDownHistory
                        lineColor: Theme.accent
                        mirrorLineColor: root.secondary
                        fillColor: Theme.alpha(Theme.accent, 0.14)
                        mirrorFillColor: Theme.alpha(root.secondary, 0.18)
                        gridColor: Theme.separator
                        fixedMaximum: root.networkPeak > 0 ? root.networkPeak : -1
                    }
                }

                Item {
                    width: parent.width
                    implicitHeight: Math.max(diskHeading.implicitHeight, diskRates.implicitHeight)

                    Heading {
                        id: diskHeading
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - diskRates.width - Theme.scale(8)
                        text: root.diskLabel()
                        detail: ""
                    }

                    Row {
                        id: diskRates
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.scale(12)

                        RateTag {
                            glyph: "W"
                            value: root.formatRate(root.diskWrite)
                            tagColor: Theme.accent
                        }

                        RateTag {
                            glyph: "R"
                            value: root.formatRate(root.diskRead)
                            tagColor: root.secondary
                        }
                    }
                }
            }

            Separator {}

            Column {
                width: parent.width
                spacing: Theme.scale(6)

                Heading {
                    text: "Capacity"
                }

                Repeater {
                    model: {
                        const rows = [];
                        const rootFs = root.rootFilesystem;
                        if (rootFs)
                            rows.push({ label: "Root filesystem", used: rootFs.used, total: rootFs.total, percent: rootFs.percent });
                        if (root.swapTotal > 0)
                            rows.push({ label: "Swap", used: root.swapUsed, total: root.swapTotal, percent: root.swapUsed * 100 / root.swapTotal });
                        for (const fs of root.extraFilesystems)
                            rows.push({ label: root.mountLabel(fs.mount), used: fs.used, total: fs.total, percent: fs.percent });
                        return rows;
                    }

                    CapacityRow {
                        required property var modelData
                        label: modelData.label
                        value: root.formatPair(modelData.used, modelData.total)
                        percent: modelData.percent
                    }
                }
            }
        }
    }

    Action {
        visible: root.tab === 0
        width: parent.width
        height: Theme.scale(32)
        icon: "󰆍"
        text: "Open btop"
        fontSize: Theme.smallSize
        onClicked: root.openBtop()
    }

    Item {
        visible: root.tab === 1
        width: parent.width
        implicitHeight: processContent.implicitHeight

        Column {
            id: processContent
            width: parent.width
            spacing: Theme.scale(7)

            Row {
                width: parent.width
                spacing: Theme.scale(6)

                Input {
                    id: searchInput
                    width: parent.width - (clearSearch.visible ? clearSearch.width + parent.spacing : 0) - refreshProcessesBtn.width - parent.spacing
                    height: Theme.scale(30)
                    framed: false
                    placeholder: "Search process or PID…"
                    font.pixelSize: Theme.smallSize
                    onTextChanged: {
                        root.query = text;
                        root.pendingAction = null;
                        root.selectedKey = "";
                    }
                    Keys.onEscapePressed: {
                        text = "";
                        root.forceActiveFocus();
                    }
                    Keys.onUpPressed: event => {
                        root.moveSelection(-1);
                        root.forceActiveFocus();
                        event.accepted = true;
                    }
                    Keys.onDownPressed: event => {
                        root.moveSelection(1);
                        root.forceActiveFocus();
                        event.accepted = true;
                    }
                }

                IconButton {
                    id: clearSearch
                    visible: searchInput.text !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "󰅖"
                    tip: "Clear search"
                    onClicked: {
                        searchInput.text = "";
                        searchInput.forceActiveFocus();
                    }
                }

                IconButton {
                    id: refreshProcessesBtn
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "󰑐"
                    tip: "Refresh processes (r)"
                    onClicked: root.refreshProcesses()
                }
            }

            Item {
                id: processHeader
                width: parent.width
                height: Theme.scale(22)

                Row {
                    x: root.colGap
                    width: parent.width - root.colGap * 2
                    height: parent.height
                    spacing: root.colGap

                    SortColumn {
                        width: parent.width - root.colPid - root.colCpu - root.colMem - parent.spacing * 3
                        title: "PROCESS"
                        sortKey: "name"
                        leftAligned: true
                    }
                    SortColumn { width: root.colPid; title: "PID"; sortKey: "pid" }
                    SortColumn { width: root.colCpu; title: "CPU%"; sortKey: "cpu" }
                    SortColumn { width: root.colMem; title: "MEM%"; sortKey: "mem" }
                }

                Separator {
                    anchors.bottom: parent.bottom
                    width: parent.width
                }
            }

            Item {
                width: parent.width
                height: Math.min(Theme.scale(420), root.viewportHeight)

                ListView {
                    id: processList
                    anchors.fill: parent
                    visible: root.visibleProcesses.length > 0
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.visibleProcesses

                    delegate: Rectangle {
                        id: procRow

                        required property var modelData
                        required property int index

                        readonly property bool selected: modelData.key === root.selectedKey
                        readonly property real nameW: width - root.colGap * 2 - root.colPid - root.colCpu - root.colMem - root.colGap * 3

                        width: processList.width
                        height: Theme.scale(26)
                        color: selected ? Theme.selectedFill
                            : procHover.hovered ? Theme.hoverFill
                            : index % 2 === 1 ? Theme.normalFill
                            : "transparent"

                        HoverHandler {
                            id: procHover
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectProcess(procRow.modelData)
                        }

                        Row {
                            x: root.colGap
                            width: procRow.width - root.colGap * 2
                            height: procRow.height
                            spacing: root.colGap

                            Repeater {
                                model: [
                                    { text: procRow.modelData.name, width: procRow.nameW, align: Text.AlignLeft, color: Theme.fg, elide: Text.ElideRight },
                                    { text: procRow.modelData.pid, width: root.colPid, align: Text.AlignRight, color: Theme.dim, elide: Text.ElideNone },
                                    { text: procRow.modelData.cpu.toFixed(1), width: root.colCpu, align: Text.AlignRight, color: Theme.accent, elide: Text.ElideNone },
                                    { text: procRow.modelData.mem.toFixed(1), width: root.colMem, align: Text.AlignRight, color: Theme.fg, elide: Text.ElideNone }
                                ]

                                Label {
                                    required property var modelData
                                    width: modelData.width
                                    height: procRow.height
                                    horizontalAlignment: modelData.align
                                    text: modelData.text
                                    color: modelData.color
                                    font.pixelSize: Theme.smallSize
                                    elide: modelData.elide
                                }
                            }
                        }
                    }
                }

                Label {
                    visible: root.visibleProcesses.length === 0
                    anchors.centerIn: parent
                    width: parent.width - Theme.scale(24)
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: root.processError !== ""
                        ? root.processError
                        : !root.processesLoaded
                            ? "Collecting processes…"
                            : root.query.trim() !== ""
                                ? "No processes match \"" + root.query.trim() + "\""
                                : "No processes found"
                    color: root.processError !== "" ? Theme.error : Theme.dim
                    font.pixelSize: Theme.smallSize
                }
            }

            Item {
                x: Theme.scale(6)
                width: parent.width - Theme.scale(12)
                height: Theme.scale(22)

                Label {
                    anchors.left: parent.left
                    anchors.right: endProcessAction.left
                    anchors.rightMargin: Theme.scale(8)
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.statusText !== "" ? root.statusText : root.processSummary()
                    color: root.statusText === "" ? Theme.dim
                        : root.statusKind === "error" ? Theme.error
                        : root.statusKind === "success" ? Theme.accent
                        : Theme.dim
                    font.pixelSize: Theme.fontCaption
                    elide: Text.ElideRight
                }

                TextAction {
                    id: endProcessAction
                    anchors.right: btopAction.left
                    anchors.rightMargin: Theme.scale(8)
                    anchors.verticalCenter: parent.verticalCenter
                    text: "End Process"
                    tone: Theme.error
                    enabled: root.selectedProcess !== null && !signalProc.running
                    onClicked: root.askSignal("TERM")
                }

                TextAction {
                    id: btopAction
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Open btop"
                    tone: Theme.fg
                    onClicked: root.openBtop()
                }
            }
        }

        Rectangle {
            id: confirmScrim
            visible: root.pendingAction !== null
            anchors.fill: parent
            z: 10
            color: Theme.alpha(Theme.bg, 0.82)

            MouseArea {
                anchors.fill: parent
                onClicked: root.pendingAction = null
            }

            Rectangle {
                id: confirmDialog
                width: Math.min(parent.width - Theme.scale(32), Theme.scale(330))
                implicitHeight: confirmColumn.implicitHeight + Theme.scale(24)
                anchors.centerIn: parent
                color: Theme.bg
                border.width: 1
                border.color: Theme.error

                MouseArea {
                    anchors.fill: parent
                }

                Column {
                    id: confirmColumn
                    x: Theme.scale(12)
                    y: Theme.scale(12)
                    width: parent.width - Theme.scale(24)
                    spacing: Theme.scale(6)

                    Label {
                        width: parent.width
                        text: root.pendingAction && root.pendingAction.kind === "KILL" ? "Force kill process?" : "End process?"
                        color: Theme.error
                        font.pixelSize: Theme.fontSubtitle
                        font.bold: true
                    }

                    Label {
                        width: parent.width
                        text: root.pendingAction
                            ? (root.pendingAction.name + " · PID " + root.pendingAction.pid)
                            : ""
                        color: Theme.fg
                        font.pixelSize: Theme.fontTitle
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    Label {
                        width: parent.width
                        text: root.pendingAction ? root.pendingAction.args || "" : ""
                        color: Theme.dim
                        font.pixelSize: Theme.smallSize
                        elide: Text.ElideRight
                    }

                    Label {
                        width: parent.width
                        text: "Unsaved work in this process will be lost."
                        color: Theme.dim
                        font.pixelSize: Theme.smallSize
                        wrapMode: Text.Wrap
                    }

                    Column {
                        width: parent.width
                        spacing: Theme.scale(6)

                        Action {
                            width: parent.width
                            fontSize: Theme.fontSubtitle
                            text: "Cancel"
                            onClicked: root.pendingAction = null
                        }

                        Action {
                            width: parent.width
                            fontSize: Theme.fontSubtitle
                            urgent: true
                            text: "Force kill"
                            onClicked: root.confirmSignal("KILL")
                        }

                        Action {
                            width: parent.width
                            fontSize: Theme.fontSubtitle
                            urgent: true
                            text: "End Process"
                            onClicked: root.confirmSignal("TERM")
                        }
                    }
                }
            }
        }
    }

    ScrollList {
        visible: root.tab === 2
        maxHeight: Math.min(Theme.scale(510), root.viewportHeight)

        Column {
            width: parent.width
            spacing: Theme.scale(7)

            Heading {
                text: "System"
                detail: root.info.host ? root.info.host.toUpperCase() : ""
            }

            Repeater {
                model: [
                    { label: "Hostname", value: root.info.host || "—", copy: true },
                    { label: "OS", value: root.info.os || "—", copy: true },
                    { label: "Kernel", value: root.info.kernel || "—", copy: true },
                    { label: "Uptime", value: root.formatElapsed(root.uptimeSeconds), copy: false }
                ]

                InfoPair {
                    required property var modelData
                    label: modelData.label
                    value: modelData.value
                    copyable: modelData.copy
                }
            }

            Separator {}

            Heading {
                text: "Hardware"
            }

            Repeater {
                model: {
                    const rows = [
                        { label: "CPU", value: root.info.cpu || "—", copy: true },
                        { label: "Topology", value: root.topologyText(), copy: true }
                    ];
                    if (root.gpus.length)
                        root.gpus.forEach((gpu, index) => rows.push({ label: root.gpus.length > 1 ? "GPU " + (index + 1) : "GPU", value: gpu, copy: true }));
                    else
                        rows.push({ label: "GPU", value: "—", copy: false });
                    rows.push(
                        { label: "Memory", value: root.memoryTotal > 0 ? root.formatBytes(root.memoryTotal) : "—", copy: false },
                        { label: "Swap", value: root.swapTotal > 0 ? root.formatBytes(root.swapTotal) : "None", copy: false },
                        { label: "Board", value: root.boardText(), copy: true },
                        { label: "Firmware", value: root.firmwareText(), copy: true }
                    );
                    return rows;
                }

                InfoPair {
                    required property var modelData
                    label: modelData.label
                    value: modelData.value
                    copyable: modelData.copy
                }
            }
        }
    }

    component MonitorProcess: Process {
        id: proc
        property var handler
        property var exitHandler
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: if (proc.handler)
                proc.handler(text)
        }
        onExited: (code, status) => {
            if (proc.exitHandler)
                proc.exitHandler(code, status);
        }
    }

    component MonitorFile: FileView {
        property var handler
        watchChanges: false
        printErrors: false
        onLoaded: if (handler)
            handler(text())
    }

    component SortColumn: Item {
        id: cell
        property string title: ""
        property string sortKey: "name"
        property bool leftAligned: false
        readonly property bool activeSort: root.sortKey === sortKey
        height: parent ? parent.height : Theme.scale(22)

        Label {
            anchors.fill: parent
            horizontalAlignment: cell.leftAligned ? Text.AlignLeft : Text.AlignRight
            text: cell.title + (cell.activeSort ? (root.sortDesc ? " ▼" : " ▲") : "")
            color: cell.activeSort ? Theme.accent : Theme.dim
            font.pixelSize: Theme.fontCaption
            font.bold: true
            font.letterSpacing: 1.0
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.sortBy(cell.sortKey)
        }
    }

    component TextAction: Item {
        id: action
        property string text: ""
        property color tone: Theme.fg
        readonly property bool hot: area.containsMouse && action.enabled
        signal clicked
        implicitWidth: actionLabel.implicitWidth + Theme.scale(10)
        implicitHeight: Theme.scale(22)

        Rectangle {
            anchors.fill: parent
            color: action.hot ? Theme.alpha(action.tone, 0.14) : "transparent"
        }
        Label {
            id: actionLabel
            anchors.centerIn: parent
            text: action.text
            color: action.enabled ? action.tone : Theme.alpha(action.tone, 0.35)
            font.pixelSize: Theme.smallSize
            font.bold: true
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            enabled: action.enabled
            cursorShape: action.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: action.clicked()
        }
    }

    component StatTile: Item {
        id: tile
        property string title: ""
        property string value: ""
        property string detail: ""
        property real meter: -1
        property color meterColor: Theme.accent
        property bool alarming: false
        height: Theme.scale(82)

        Column {
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: Theme.scale(9)
            }
            spacing: Theme.scale(2)
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: tile.title.toUpperCase()
                color: Theme.dim
                font.pixelSize: Theme.fontCaption
                font.bold: true
                font.letterSpacing: 1.0
            }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: tile.value
                color: tile.alarming ? Theme.error : Theme.fg
                font.pixelSize: Theme.fontTitle
                font.bold: true
            }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: tile.detail
                color: Theme.dim
                font.pixelSize: Theme.fontCaption
                elide: Text.ElideRight
            }
        }
        MeterBar {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                leftMargin: Theme.scale(9)
                rightMargin: Theme.scale(9)
                bottomMargin: Theme.scale(8)
            }
            height: Theme.scale(4)
            visible: tile.meter >= 0
            value: tile.meter >= 0 ? tile.meter : 0
            fillColor: tile.meterColor
        }
    }

    component MeterBar: Rectangle {
        id: meter
        property real value: 0
        property color fillColor: Theme.accent
        height: Theme.scale(4)
        radius: height / 2
        color: Theme.separator

        Rectangle {
            width: parent.width * Theme.clamp(meter.value, 0, 1)
            height: parent.height
            radius: parent.radius
            color: meter.fillColor
            Behavior on width {
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }
            }
        }
    }

    component RateTag: Row {
        id: rate
        property string glyph: ""
        property string value: "—"
        property color tagColor: Theme.accent
        spacing: Theme.scale(4)

        Label {
            text: rate.glyph
            color: rate.tagColor
            font.pixelSize: Theme.smallSize
            font.bold: true
            anchors.verticalCenter: parent.verticalCenter
        }
        Label {
            text: rate.value
            color: Theme.fg
            font.pixelSize: Theme.smallSize
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    component CapacityRow: Column {
        id: capacity
        property string label: ""
        property string value: ""
        property real percent: 0
        width: parent ? parent.width : 100
        spacing: Theme.scale(4)

        Item {
            width: parent.width
            height: Math.max(capacityLabel.implicitHeight, capacityValue.implicitHeight)
            Label {
                id: capacityLabel
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: capacity.label
                color: Theme.fg
                font.pixelSize: Theme.smallSize
            }
            Label {
                id: capacityValue
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: capacity.value
                color: Theme.dim
                font.pixelSize: Theme.smallSize
            }
        }
        MeterBar {
            width: parent.width
            height: Theme.scale(4)
            value: capacity.percent > 0 ? capacity.percent / 100 : 0
            fillColor: root.levelColor(capacity.percent, 80, 90)
        }
    }
}
