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
    property int processSerial: 0
    property string query: ""
    property string sortKey: "cpu"
    property bool sortDesc: true
    property int selectedPid: -1
    property var pendingAction: null
    property string statusKind: ""
    property string statusText: ""

    readonly property real processLimit: 250
    // Leave room for the panel header, tabs, footer and popup margins.
    readonly property real viewportHeight: {
        const height = QsWindow.window?.height || 1080;
        return Math.max(Theme.scale(80), height - Theme.scale(300));
    }
    readonly property color secondary: Theme.alpha(Theme.accent, 0.55)
    readonly property int threadCount: root.perCore.length || Number(root.info.threads) || 0
    readonly property real corePeak: {
        let peak = 0;
        for (let i = 0; i < root.perCore.length; i++) {
            if (root.perCore[i].percent > peak)
                peak = root.perCore[i].percent;
        }
        return peak;
    }
    readonly property real networkPeak: Math.max(historyPeak(root.netDownHistory), historyPeak(root.netUpHistory))
    readonly property var networkScope: root.networkPeak > 0 ? root.networkPeak : -1

    readonly property var selectedProcess: {
        if (root.selectedPid <= 0)
            return null;
        for (let i = 0; i < root.visibleProcesses.length; i++) {
            if (root.visibleProcesses[i].pid === root.selectedPid)
                return root.visibleProcesses[i];
        }
        return null;
    }

    readonly property var matchedProcesses: {
        const text = root.query.trim().toLowerCase();
        const words = text === "" ? [] : text.split(/\s+/).filter(w => w);
        return root.processes.filter(p => words.every(w => p.search.includes(w)));
    }

    readonly property var visibleProcesses: {
        const list = root.matchedProcesses.slice();
        const key = root.sortKey;
        const dir = root.sortDesc ? -1 : 1;
        list.sort((a, b) => {
            let d = 0;
            if (key === "name")
                d = a.name.localeCompare(b.name);
            else if (key === "pid")
                d = a.pid - b.pid;
            else if (key === "mem")
                d = a.mem - b.mem;
            else
                d = a.cpu - b.cpu;
            if (d === 0)
                return a.pid - b.pid;
            return d * dir;
        });
        return list.slice(0, root.processLimit);
    }

    function historyPeak(list) {
        let peak = 0;
        for (let i = 0; i < (list ? list.length : 0); i++) {
            const value = Number(list[i].value);
            if (isFinite(value) && value > peak)
                peak = value;
        }
        return peak;
    }

    function appendHistory(list, value) {
        if (!isFinite(value) || value < 0)
            return list;
        const now = Date.now();
        const cutoff = now - 120000;
        const next = [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].time >= cutoff)
                next.push(list[i]);
        }
        next.push({
            time: now,
            value: value
        });
        if (next.length > 120)
            next.splice(0, next.length - 120);
        return next;
    }

    function formatBytes(value) {
        let amount = Number(value);
        if (!isFinite(amount) || amount < 0)
            return "—";
        const units = ["B", "KiB", "MiB", "GiB", "TiB"];
        let index = 0;
        while (amount >= 1024 && index < units.length - 1) {
            amount /= 1024;
            index++;
        }
        const digits = index >= 3 ? 1 : (amount >= 100 ? 0 : 1);
        return amount.toFixed(digits) + " " + units[index];
    }

    function formatPair(used, total) {
        const totalBytes = Number(total);
        if (!isFinite(totalBytes) || totalBytes <= 0)
            return "—";
        const units = ["B", "KiB", "MiB", "GiB", "TiB"];
        let index = 0;
        let scale = 1;
        while (totalBytes / scale >= 1024 && index < units.length - 1) {
            scale *= 1024;
            index++;
        }
        const digits = index >= 3 ? 1 : 0;
        return (Number(used) / scale).toFixed(digits) + " / " + (totalBytes / scale).toFixed(digits) + " " + units[index];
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
        const days = Math.floor(hours / 24);
        if (days > 0)
            return days + "d " + (hours % 24) + "h";
        if (hours > 0)
            return hours + "h " + (minutes % 60) + "m";
        return minutes + "m";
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
        if (value >= crit)
            return Theme.error;
        if (value >= warn)
            return Theme.warning;
        return Theme.accent;
    }

    function tempStatus() {
        if (!(root.temperature >= 0))
            return "Unavailable";
        if (root.temperature >= 95)
            return "Hot";
        if (root.temperature >= 85)
            return "Warm";
        return "Normal";
    }

    function tempMeter() {
        if (!(root.temperature >= 0))
            return -1;
        return Theme.clamp((root.temperature - 30) / 70, 0, 1);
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
        const parts = [];
        const cores = Number(root.info.cores);
        const threads = root.threadCount;
        if (isFinite(cores) && cores > 0)
            parts.push(cores + (cores === 1 ? " core" : " cores"));
        if (threads > 0)
            parts.push(threads + (threads === 1 ? " thread" : " threads"));
        return parts.length ? parts.join(" · ") : "—";
    }

    function boardText() {
        return [root.info.board_vendor, root.info.board_name].filter(s => s).join(" ")
            || [root.info.sys_vendor, root.info.product_name].filter(s => s).join(" ")
            || "—";
    }

    function firmwareText() {
        return [root.info.bios_version, root.info.bios_date].filter(s => s).join(" · ") || "—";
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
        const lines = String(raw || "").split("\n");
        for (let i = 0; i < lines.length; i++) {
            const fields = lines[i].trim().split(/\s+/);
            if (!/^cpu\d*$/.test(fields[0] || ""))
                continue;
            const values = [];
            for (let field = 1; field <= 8; field++)
                values.push(Number(fields[field]) || 0);
            const total = values.reduce((a, b) => a + b, 0);
            const idle = values[3] + values[4];
            snapshot[fields[0]] = {
                total: total,
                idle: idle
            };
            const before = previous[fields[0]];
            if (before && total > before.total && idle >= before.idle) {
                const totalDelta = total - before.total;
                const idleDelta = idle - before.idle;
                usages[fields[0]] = Theme.clamp((totalDelta - idleDelta) * 100 / totalDelta, 0, 100);
            }
        }
        root.cpuSnapshot = snapshot;
        if (usages.cpu !== undefined) {
            root.cpuPercent = usages.cpu;
            root.cpuHistory = root.appendHistory(root.cpuHistory, root.cpuPercent);
        }
        const cores = Object.keys(usages).filter(key => key !== "cpu").sort((a, b) => Number(a.slice(3)) - Number(b.slice(3)));
        if (cores.length > 0) {
            root.perCore = cores.map(key => ({
                        name: key,
                        percent: usages[key]
                    }));
        }
    }

    function handleMemory(raw) {
        const map = {};
        const regex = /^(\w+):\s+(\d+)/gm;
        let match;
        while ((match = regex.exec(String(raw || ""))) !== null)
            map[match[1]] = Number(match[2]) * 1024;
        const total = map.MemTotal || 0;
        const available = map.MemAvailable || 0;
        const swapTotal = map.SwapTotal || 0;
        const swapFree = map.SwapFree || 0;
        root.memoryTotal = total;
        root.memoryUsed = total > 0 ? Math.max(0, total - available) : 0;
        root.memoryPercent = total > 0 ? Theme.clamp(root.memoryUsed * 100 / total, 0, 100) : -1;
        root.swapTotal = swapTotal;
        root.swapUsed = Math.max(0, swapTotal - swapFree);
        root.memoryHistory = root.appendHistory(root.memoryHistory, root.memoryPercent);
    }

    function handleLoad(raw) {
        const fields = String(raw || "").trim().split(/\s+/);
        const one = Number(fields[0]);
        const five = Number(fields[1]);
        const fifteen = Number(fields[2]);
        root.loadOne = isFinite(one) ? one : -1;
        root.loadFive = isFinite(five) ? five : -1;
        root.loadFifteen = isFinite(fifteen) ? fifteen : -1;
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
            if (fields.length < 4 || fields[1] !== "00000000")
                continue;
            const flags = parseInt(fields[3], 16);
            if (isFinite(flags) && (flags & 2) !== 0) {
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
        const lines = String(raw || "").split("\n");
        for (let i = 0; i < lines.length; i++) {
            const separator = lines[i].indexOf(":");
            if (separator < 0 || lines[i].slice(0, separator).trim() !== iface)
                continue;
            const fields = lines[i].slice(separator + 1).trim().split(/\s+/);
            if (fields.length < 9)
                break;
            current = {
                rx: Number(fields[0]) || 0,
                tx: Number(fields[8]) || 0
            };
            break;
        }
        const now = Date.now();
        if (!current) {
            root.netSnapshot = null;
            root.netDown = -1;
            root.netUp = -1;
            return;
        }
        if (root.netSnapshot && root.netSnapshot.iface === iface) {
            const elapsed = (now - root.netSnapshot.time) / 1000;
            const rxDelta = current.rx - root.netSnapshot.rx;
            const txDelta = current.tx - root.netSnapshot.tx;
            if (elapsed > 0 && elapsed < 30 && rxDelta >= 0 && txDelta >= 0) {
                root.netDown = rxDelta / elapsed;
                root.netUp = txDelta / elapsed;
                root.netDownHistory = root.appendHistory(root.netDownHistory, root.netDown);
                root.netUpHistory = root.appendHistory(root.netUpHistory, root.netUp);
            }
        }
        root.netSnapshot = {
            iface: iface,
            rx: current.rx,
            tx: current.tx,
            time: now
        };
    }

    function handleDisk(raw) {
        if (!root.diskDevices.length) {
            root.diskRead = -1;
            root.diskWrite = -1;
            root.diskSnapshot = null;
            return;
        }
        const wanted = {};
        for (let i = 0; i < root.diskDevices.length; i++)
            wanted[root.diskDevices[i]] = true;
        let readSectors = 0;
        let writeSectors = 0;
        let matched = 0;
        const lines = String(raw || "").split("\n");
        for (let i = 0; i < lines.length; i++) {
            const fields = lines[i].trim().split(/\s+/);
            if (fields.length < 10 || !wanted[fields[2]])
                continue;
            matched++;
            readSectors += Number(fields[5]) || 0;
            writeSectors += Number(fields[9]) || 0;
        }
        if (matched === 0) {
            root.diskRead = -1;
            root.diskWrite = -1;
            root.diskSnapshot = null;
            return;
        }
        const now = Date.now();
        const current = {
            read: readSectors * 512,
            write: writeSectors * 512
        };
        if (root.diskSnapshot) {
            const elapsed = (now - root.diskSnapshot.time) / 1000;
            const readDelta = current.read - root.diskSnapshot.read;
            const writeDelta = current.write - root.diskSnapshot.write;
            if (elapsed > 0 && elapsed < 30 && readDelta >= 0 && writeDelta >= 0) {
                root.diskRead = readDelta / elapsed;
                root.diskWrite = writeDelta / elapsed;
            }
        }
        root.diskSnapshot = {
            read: current.read,
            write: current.write,
            time: now
        };
    }

    function applyFilesystems(raw) {
        const allow = {
            ext2: true,
            ext3: true,
            ext4: true,
            btrfs: true,
            xfs: true,
            f2fs: true,
            zfs: true,
            jfs: true,
            reiserfs: true,
            nilfs2: true,
            bcachefs: true,
            vfat: true,
            exfat: true,
            ntfs: true,
            ntfs3: true,
            hfsplus: true,
            ufs: true
        };
        const byDevice = {};
        const order = [];
        const lines = String(raw || "").trim().split("\n");
        for (let i = 1; i < lines.length; i++) {
            const fields = lines[i].trim().split(/\s+/);
            if (fields.length < 7)
                continue;
            const device = fields[0];
            const type = fields[1];
            const mount = fields.slice(6).join(" ");
            if (mount !== "/" && !allow[type])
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

    function parseProcesses(raw) {
        const rows = [];
        const lines = String(raw || "").split("\n");
        for (let i = 0; i < lines.length; i++) {
            const match = lines[i].match(/^\s*(\d+)\s+([0-9.]+)\s+([0-9.]+)\s+(\d+)\s+(\d+)\s+(\S+)\s+(.+)$/);
            if (!match)
                continue;
            const pid = Number(match[1]);
            if (!(pid > 0))
                continue;
            const args = match[7].trim();
            const first = args.split(/\s+/)[0] || "";
            let name = first;
            if (name.startsWith("/"))
                name = name.slice(name.lastIndexOf("/") + 1);
            if (name === "")
                name = "(unknown)";
            rows.push({
                pid: pid,
                cpu: Number(match[2]) || 0,
                mem: Number(match[3]) || 0,
                rss: (Number(match[4]) || 0) * 1024,
                etimes: Number(match[5]) || 0,
                user: match[6],
                name: name,
                args: args,
                search: (name + " " + args + " " + pid + " " + match[6]).toLowerCase()
            });
        }
        return rows;
    }

    function applyProcesses(raw) {
        const parsed = root.parseProcesses(raw);
        root.processes = parsed;
        root.processesLoaded = true;
        root.processError = "";
        if (root.selectedPid > 0 && !parsed.some(p => p.pid === root.selectedPid))
            root.selectedPid = -1;
        if (root.pendingAction && !parsed.some(p => p.pid === root.pendingAction.pid))
            root.pendingAction = null;
    }

    function refreshProcesses() {
        if (processProc.running)
            return;
        root.processSerial++;
        processProc.serial = root.processSerial;
        processProc.command = ["env", "LC_ALL=C", "ps", "-eo", "pid=,pcpu=,pmem=,rss=,etimes=,user=,args="];
        processProc.running = true;
    }

    function sampleMetrics() {
        statFile.reload();
        memoryFile.reload();
        loadFile.reload();
        uptimeFile.reload();
        routeFile.reload();
        networkFile.reload();
        diskFile.reload();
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

    function cycleSort(toggleDirection) {
        if (toggleDirection) {
            root.sortDesc = !root.sortDesc;
            return;
        }
        const keys = ["cpu", "mem", "pid", "name"];
        const index = (keys.indexOf(root.sortKey) + 1) % keys.length;
        root.sortKey = keys[index];
        root.sortDesc = keys[index] !== "name";
    }

    function selectProcess(proc) {
        if (!proc)
            return;
        root.pendingAction = null;
        root.selectedPid = proc.pid;
        root.forceActiveFocus();
    }

    function moveSelection(step) {
        const list = root.visibleProcesses;
        if (!list.length)
            return;
        const current = list.findIndex(p => p.pid === root.selectedPid);
        const next = current < 0 ? (step > 0 ? 0 : list.length - 1) : Theme.clamp(current + step, 0, list.length - 1);
        root.selectedPid = list[next].pid;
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
        signalProc.command = ["kill", "-s", kind, String(action.pid)];
        signalProc.running = true;
        root.setStatus("info", (kind === "KILL" ? "Killing " : "Terminating ") + action.name + " (" + action.pid + ")…");
    }

    function processSummary() {
        if (!root.processesLoaded)
            return "Loading processes…";
        const shown = root.visibleProcesses.length;
        const matched = root.matchedProcesses.length;
        const total = root.processes.length;
        const searching = root.query.trim() !== "";
        if (shown === total)
            return shown + (shown === 1 ? " process" : " processes");
        if (shown < matched && searching)
            return shown + " of " + matched + " matches (" + total + " total)";
        return shown + " of " + total + " processes";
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
            root.cycleSort((event.modifiers & Qt.ShiftModifier) !== 0);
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
        if (event.key === Qt.Key_Tab) {
            root.setTab((root.tab + 1) % 3);
            return true;
        }
        if (event.key === Qt.Key_Backtab) {
            root.setTab((root.tab + 2) % 3);
            return true;
        }
        if (event.key === Qt.Key_1) {
            root.setTab(0);
            return true;
        }
        if (event.key === Qt.Key_2) {
            root.setTab(1);
            return true;
        }
        if (event.key === Qt.Key_3) {
            root.setTab(2);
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

    FileView {
        id: statFile
        path: "/proc/stat"
        watchChanges: false
        printErrors: false
        onLoaded: root.handleCpu(text())
    }

    FileView {
        id: memoryFile
        path: "/proc/meminfo"
        watchChanges: false
        printErrors: false
        onLoaded: root.handleMemory(text())
    }

    FileView {
        id: loadFile
        path: "/proc/loadavg"
        watchChanges: false
        printErrors: false
        onLoaded: root.handleLoad(text())
    }

    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        watchChanges: false
        printErrors: false
        onLoaded: root.handleUptime(text())
    }

    FileView {
        id: routeFile
        path: "/proc/net/route"
        watchChanges: false
        printErrors: false
        onLoaded: root.handleRoute(text())
    }

    FileView {
        id: networkFile
        path: "/proc/net/dev"
        watchChanges: false
        printErrors: false
        onLoaded: root.handleNetwork(text())
    }

    FileView {
        id: diskFile
        path: "/proc/diskstats"
        watchChanges: false
        printErrors: false
        onLoaded: root.handleDisk(text())
    }

    FileView {
        id: tempFile
        path: root.tempPath
        watchChanges: false
        printErrors: false
        onLoaded: {
            const value = Number(String(text()).trim()) / 1000;
            root.temperature = isFinite(value) && value > 0 ? value : -1;
        }
        onLoadFailed: root.temperature = -1
    }

    Process {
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
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                let temp = "";
                const devices = [];
                const lines = text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const separator = lines[i].indexOf("\t");
                    if (separator <= 0)
                        continue;
                    const key = lines[i].slice(0, separator);
                    const value = lines[i].slice(separator + 1).trim();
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
    }

    Process {
        id: dfProc
        command: ["df", "-P", "-k", "-l", "-T"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.applyFilesystems(text)
        }
    }

    Process {
        id: infoProc
        command: ["bash", "-c", `
[ -r /etc/os-release ] && . /etc/os-release 2>/dev/null
printf 'os\\t%s\\n' "\${PRETTY_NAME:-\${NAME:-Unknown}}"
printf 'kernel\\t%s\\n' "$(uname -srm)"
printf 'host\\t%s\\n' "$(hostname 2>/dev/null || cat /etc/hostname 2>/dev/null)"
printf 'cpu\\t%s\\n' "$(awk -F: '/^model name/{gsub(/^ +/,"",$2); print $2; exit}' /proc/cpuinfo 2>/dev/null)"
printf 'cores\\t%s\\n' "$(awk -F: '/^cpu cores/{gsub(/ /,"",$2); print $2; exit}' /proc/cpuinfo 2>/dev/null)"
printf 'threads\\t%s\\n' "$(grep -c '^processor' /proc/cpuinfo 2>/dev/null)"
for k in sys_vendor product_name board_vendor board_name bios_vendor bios_version bios_date; do
  printf '%s\\t%s\\n' "$k" "$(cat /sys/class/dmi/id/$k 2>/dev/null)"
done
seen=""
for card in /sys/class/drm/card[0-9]*; do
  [ -e "$card/device" ] || continue
  n=$(basename "$card")
  case "$n" in card[0-9]|card[0-9][0-9]) ;; *) continue;; esac
  dev=$(readlink -f "$card/device" 2>/dev/null)
  [ -n "$dev" ] || continue
  case " $seen " in *" $dev "*) continue;; esac
  seen="$seen $dev"
  props=$(udevadm info --query=property --path="$dev" 2>/dev/null)
  model=$(printf '%s\\n' "$props" | awk -F= '$1=="ID_MODEL_FROM_DATABASE"{sub(/^[^=]*=/,""); print; exit}')
  vendor=$(printf '%s\\n' "$props" | awk -F= '$1=="ID_VENDOR_FROM_DATABASE"{sub(/^[^=]*=/,""); print; exit}')
  id=$(printf '%s\\n' "$props" | awk -F= '$1=="PCI_ID"{sub(/^[^=]*=/,""); print; exit}')
  driver=$(printf '%s\\n' "$props" | awk -F= '$1=="DRIVER"{sub(/^[^=]*=/,""); print; exit}')
  if [ -z "$driver" ] && [ -e "$card/device/driver" ]; then
    link=$(readlink -f "$card/device/driver" 2>/dev/null)
    [ -n "$link" ] && driver=$(basename "$link")
  fi
  desc=$model
  if [ -z "$desc" ]; then
    desc=$vendor
    if [ -n "$desc" ] && [ -n "$id" ]; then
      desc="$desc [$id]"
    fi
  fi
  if [ -z "$desc" ]; then
    desc="PCI GPU"
    [ -n "$id" ] && desc="$desc [$id]"
  fi
  [ -n "$driver" ] && desc="$desc · $driver"
  printf 'gpu\\t%s\\n' "$desc"
done
`]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const map = {};
                const gpus = [];
                const lines = text.split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const separator = lines[i].indexOf("\t");
                    if (separator <= 0)
                        continue;
                    const key = lines[i].slice(0, separator);
                    const value = lines[i].slice(separator + 1).trim();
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
    }

    Process {
        id: processProc
        property int serial: 0
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                if (processProc.serial !== root.processSerial)
                    return;
                root.applyProcesses(text);
            }
        }
        onExited: code => {
            if (serial !== root.processSerial)
                return;
            if (code !== 0) {
                root.processesLoaded = true;
                root.processError = "Could not list processes (ps exited " + code + ")";
            } else {
                root.processError = "";
            }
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
            model: [["Performance", "󰓅"], ["Processes", "󰒋"], ["Info", "󰋼"]]

            Action {
                required property var modelData
                required property int index

                width: (tabRow.width - tabRow.spacing * 2) / 3
                height: Theme.scale(30)
                icon: modelData[1]
                text: modelData[0]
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

                StatTile {
                    width: (tileRow.width - tileRow.spacing * 2) / 3
                    title: "CPU"
                    value: root.percentText(root.cpuPercent)
                    detail: root.threadCount > 0 ? root.threadCount + (root.threadCount === 1 ? " thread" : " threads") : "—"
                    meter: root.cpuPercent >= 0 ? root.cpuPercent / 100 : 0
                    meterColor: root.levelColor(root.cpuPercent, 80, 90)
                    alarming: root.cpuPercent >= 90
                }

                StatTile {
                    width: (tileRow.width - tileRow.spacing * 2) / 3
                    title: "Memory"
                    value: root.percentText(root.memoryPercent)
                    detail: root.formatPair(root.memoryUsed, root.memoryTotal)
                    meter: root.memoryPercent >= 0 ? root.memoryPercent / 100 : 0
                    meterColor: root.levelColor(root.memoryPercent, 80, 90)
                    alarming: root.memoryPercent >= 90
                }

                StatTile {
                    width: (tileRow.width - tileRow.spacing * 2) / 3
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

                        LegendDot {
                            dotColor: Theme.accent
                            label: "CPU"
                        }

                        LegendDot {
                            dotColor: root.secondary
                            label: "RAM"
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
                        fixedMaximum: root.networkScope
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

                CapacityRow {
                    visible: root.rootFilesystem !== null
                    label: "Root filesystem"
                    value: root.rootFilesystem ? root.formatPair(root.rootFilesystem.used, root.rootFilesystem.total) : "—"
                    percent: root.rootFilesystem ? root.rootFilesystem.percent : 0
                }

                CapacityRow {
                    visible: root.swapTotal > 0
                    label: "Swap"
                    value: root.formatPair(root.swapUsed, root.swapTotal)
                    percent: root.swapTotal > 0 ? root.swapUsed * 100 / root.swapTotal : 0
                }

                Repeater {
                    model: root.extraFilesystems

                    CapacityRow {
                        required property var modelData

                        label: root.mountLabel(modelData.mount)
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
                        root.selectedPid = -1;
                    }
                    Keys.onEscapePressed: {
                        if (text !== "")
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

                readonly property real pad: Theme.scale(6)
                readonly property real gap: Theme.scale(6)
                readonly property real pidW: Theme.scale(54)
                readonly property real cpuW: Theme.scale(48)
                readonly property real memW: Theme.scale(42)

                Row {
                    x: processHeader.pad
                    width: parent.width - processHeader.pad * 2
                    height: parent.height
                    spacing: processHeader.gap

                    SortColumn {
                        width: parent.width - processHeader.pidW - processHeader.cpuW - processHeader.memW - parent.spacing * 3
                        title: "PROCESS"
                        sortKey: "name"
                        leftAligned: true
                    }

                    SortColumn {
                        width: processHeader.pidW
                        title: "PID"
                        sortKey: "pid"
                    }

                    SortColumn {
                        width: processHeader.cpuW
                        title: "CPU%"
                        sortKey: "cpu"
                    }

                    SortColumn {
                        width: processHeader.memW
                        title: "MEM%"
                        sortKey: "mem"
                    }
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

                        readonly property bool selected: root.selectedPid === modelData.pid
                        readonly property real pad: Theme.scale(6)
                        readonly property real pidW: Theme.scale(54)
                        readonly property real cpuW: Theme.scale(48)
                        readonly property real memW: Theme.scale(42)
                        readonly property real gap: Theme.scale(6)
                        readonly property real nameW: width - pad * 2 - pidW - cpuW - memW - gap * 3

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
                            x: procRow.pad
                            width: procRow.width - procRow.pad * 2
                            height: procRow.height
                            spacing: procRow.gap

                            Label {
                                width: procRow.nameW
                                height: parent.height
                                text: procRow.modelData.name
                                color: Theme.fg
                                font.pixelSize: Theme.smallSize
                                elide: Text.ElideRight
                            }

                            Label {
                                width: procRow.pidW
                                height: parent.height
                                horizontalAlignment: Text.AlignRight
                                text: procRow.modelData.pid
                                color: Theme.dim
                                font.pixelSize: Theme.smallSize
                            }

                            Label {
                                width: procRow.cpuW
                                height: parent.height
                                horizontalAlignment: Text.AlignRight
                                text: procRow.modelData.cpu.toFixed(1)
                                color: Theme.accent
                                font.pixelSize: Theme.smallSize
                            }

                            Label {
                                width: procRow.memW
                                height: parent.height
                                horizontalAlignment: Text.AlignRight
                                text: procRow.modelData.mem.toFixed(1)
                                color: Theme.fg
                                font.pixelSize: Theme.smallSize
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
                        font.pixelSize: Theme.smallSize
                        font.bold: true
                    }

                    Label {
                        width: parent.width
                        text: root.pendingAction
                            ? (root.pendingAction.name + " · PID " + root.pendingAction.pid)
                            : ""
                        color: Theme.fg
                        font.pixelSize: Theme.smallSize
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    Label {
                        width: parent.width
                        text: root.pendingAction ? root.pendingAction.args || "" : ""
                        color: Theme.dim
                        font.pixelSize: Theme.fontCaption
                        elide: Text.ElideRight
                    }

                    Label {
                        width: parent.width
                        text: "Unsaved work in this process will be lost."
                        color: Theme.dim
                        font.pixelSize: Theme.fontCaption
                        wrapMode: Text.Wrap
                    }

                    Row {
                        anchors.right: parent.right
                        spacing: Theme.scale(6)

                        Action {
                            height: Theme.scale(26)
                            fontSize: Theme.smallSize
                            text: "Cancel"
                            onClicked: root.pendingAction = null
                        }

                        Action {
                            height: Theme.scale(26)
                            fontSize: Theme.smallSize
                            urgent: true
                            text: "Force kill"
                            onClicked: root.confirmSignal("KILL")
                        }

                        Action {
                            height: Theme.scale(26)
                            fontSize: Theme.smallSize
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

            InfoPair {
                label: "Hostname"
                value: root.info.host || "—"
                copyable: true
            }

            InfoPair {
                label: "OS"
                value: root.info.os || "—"
                copyable: true
            }

            InfoPair {
                label: "Kernel"
                value: root.info.kernel || "—"
                copyable: true
            }

            InfoPair {
                label: "Uptime"
                value: root.formatElapsed(root.uptimeSeconds)
            }

            Separator {}

            Heading {
                text: "Hardware"
            }

            InfoPair {
                label: "CPU"
                value: root.info.cpu || "—"
                copyable: true
            }

            InfoPair {
                label: "Topology"
                value: root.topologyText()
                copyable: true
            }

            Repeater {
                model: root.gpus

                InfoPair {
                    required property var modelData
                    required property int index

                    label: root.gpus.length > 1 ? "GPU " + (index + 1) : "GPU"
                    value: modelData
                    copyable: true
                }
            }

            InfoPair {
                visible: root.gpus.length === 0
                label: "GPU"
                value: "—"
            }

            InfoPair {
                label: "Memory"
                value: root.memoryTotal > 0 ? root.formatBytes(root.memoryTotal) : "—"
            }

            InfoPair {
                label: "Swap"
                value: root.swapTotal > 0 ? root.formatBytes(root.swapTotal) : "None"
            }

            InfoPair {
                label: "Board"
                value: root.boardText()
                copyable: true
            }

            InfoPair {
                label: "Firmware"
                value: root.firmwareText()
                copyable: true
            }
        }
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

    component LegendDot: Row {
        id: legend

        property color dotColor: Theme.accent
        property string label: ""

        spacing: Theme.scale(4)

        Rectangle {
            width: Theme.scale(6)
            height: width
            radius: width / 2
            color: legend.dotColor
            anchors.verticalCenter: parent.verticalCenter
        }

        Label {
            text: legend.label
            color: Theme.dim
            font.pixelSize: Theme.fontCaption
            anchors.verticalCenter: parent.verticalCenter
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
