pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var outputs: []
    property string applied
    property var profiles: []
    property string error
    property string mirrorSource: ""
    property string mirrorTarget: ""
    property bool mirrorFrozen: false
    property string mirrorScaling: "fit"
    property bool stoppingMirror: false
    property var pendingMirror: null
    property var postApplyMirror: undefined
    property var pendingRestore: null
    property string mirrorErrLine: ""
    readonly property bool mirroring: mirrorProc.running && mirrorSource !== "" && mirrorTarget !== ""
    readonly property bool dirty: JSON.stringify(outputs) !== applied
    readonly property var enabled: outputs.filter(o => o.enabled)
    readonly property string activeProfile: profiles.find(p => matches(p, JSON.parse(applied || "[]")))?.name ?? ""
    readonly property var transforms: ["normal", "90", "180", "270", "flipped", "flipped-90", "flipped-180", "flipped-270"]
    readonly property real minScale: 0.5
    readonly property real maxScale: 3
    readonly property real scaleStep: 0.05

    function reload() {
        read.running = true;
    }

    function settings(o) {
        return o.enabled ? {
            enabled: true,
            mode: o.mode,
            x: o.x,
            y: o.y,
            scale: o.scale,
            transform: o.transform
        } : {
            enabled: false
        };
    }

    function currentMirror() {
        return mirroring ? {
            source: mirrorSource,
            target: mirrorTarget,
            scaling: mirrorScaling
        } : null;
    }

    function saveMirrorState() {
        mirrorState.setText(JSON.stringify(currentMirror()));
    }

    function matches(profile, live) {
        const known = live.filter(o => profile.outputs[o.name]);
        const key = value => JSON.stringify(value, (k, v) => typeof v === "number" ? Math.round(v * 100) / 100 : v);
        if (known.length === 0 || !known.every(o => key(profile.outputs[o.name]) === key(settings(o))))
            return false;
        const pm = profile.mirror ?? null;
        const cm = currentMirror();
        return (!pm && !cm) || (!!pm && !!cm && pm.source === cm.source && pm.target === cm.target && (pm.scaling || "fit") === cm.scaling);
    }

    function saveProfile(name) {
        const profile = {
            name,
            outputs: outputs.reduce((all, o) => Object.assign(all, {
                    [o.name]: settings(o)
                }), {}),
            mirror: currentMirror()
        };
        const exists = profiles.some(p => p.name === name);
        storeProfiles(exists ? profiles.map(p => p.name === name ? profile : p) : profiles.concat([profile]));
    }

    function deleteProfile(name) {
        storeProfiles(profiles.filter(p => p.name !== name));
    }

    function storeProfiles(list) {
        profiles = list;
        store.setText(JSON.stringify(list, null, 2));
    }

    function rule(o) {
        const match = `monitor_rule=name:^${o.name}$`;
        if (!o.enabled)
            return match + ",disable:1";
        return `${match},width:${o.mode.width},height:${o.mode.height},refresh:${format(o.mode.refresh)},x:${o.x},y:${o.y},scale:${format(o.scale)},rr:${Math.max(0, transforms.indexOf(o.transform))}`;
    }

    function saveRules() {
        const kept = rules.text().split("\n").filter(line => line && !outputs.some(o => line.startsWith(`monitor_rule=name:^${o.name}$,`)));
        rules.setText(kept.concat(outputs.map(rule)).join("\n") + "\n");
    }

    function revert() {
        if (applied)
            outputs = JSON.parse(applied);
    }

    function get(name) {
        return outputs.find(o => o.name === name) ?? null;
    }

    function edit(name, change) {
        outputs = outputs.map(o => o.name === name ? Object.assign({}, o, change) : o);
    }

    function format(value) {
        return String(Number(value.toFixed(6)));
    }

    function size(o) {
        const w = o.mode.width / o.scale;
        const h = o.mode.height / o.scale;
        return /90|270/.test(o.transform) ? {
            w: h,
            h: w
        } : {
            w,
            h
        };
    }

    function setScale(name, scale) {
        const snapped = Math.round(scale / scaleStep) * scaleStep;
        edit(name, {
            scale: Math.max(minScale, Math.min(maxScale, Number(snapped.toFixed(2))))
        });
    }

    function rotate(name) {
        const turns = ["normal", "90", "180", "270"];
        edit(name, {
            transform: turns[(turns.indexOf(get(name).transform) + 1) % turns.length]
        });
    }

    function toggle(name) {
        const o = get(name);
        if (!o.enabled)
            edit(name, {
                enabled: true,
                x: Math.max(0, ...enabled.map(e => e.x + size(e).w)),
                y: 0
            });
        else if (enabled.length > 1) {
            if (mirroring && (name === mirrorSource || name === mirrorTarget))
                stopMirror();
            edit(name, {
                enabled: false
            });
        }
    }

    function launchMirror(source, target) {
        error = "";
        mirrorSource = source;
        mirrorTarget = target;
        mirrorFrozen = false;
        stoppingMirror = false;
        mirrorErrLine = "";
        mirrorProc.command = ["wl-mirror", "-S", "--fullscreen-output", target, "--scaling", mirrorScaling, "--title", `Mirror ${source} → ${target}`, source];
        mirrorProc.running = true;
    }

    function startMirror(source, target) {
        if (!source || !target || source === target)
            return;
        if (!get(source)?.enabled || !get(target)?.enabled)
            return;
        if (mirrorProc.running) {
            if (mirrorTarget === target) {
                mirrorSource = source;
                mirrorProc.write(`${source}\n--scaling ${mirrorScaling}\n`);
                saveMirrorState();
                return;
            }
            pendingMirror = {
                source,
                target
            };
            stoppingMirror = true;
            mirrorProc.running = false;
            return;
        }
        launchMirror(source, target);
    }

    function stopMirror() {
        pendingMirror = null;
        if (mirrorProc.running) {
            stoppingMirror = true;
            mirrorProc.running = false;
        }
        mirrorSource = "";
        mirrorTarget = "";
        mirrorFrozen = false;
        saveMirrorState();
    }

    function swapMirror() {
        if (!mirroring)
            return;
        startMirror(mirrorTarget, mirrorSource);
    }

    function toggleMirrorFreeze() {
        if (!mirroring)
            return;
        mirrorFrozen = !mirrorFrozen;
        mirrorProc.write(mirrorFrozen ? "--freeze\n" : "--unfreeze\n");
    }

    function setMirrorScaling(mode) {
        if (mode !== "fit" && mode !== "cover")
            return;
        mirrorScaling = mode;
        if (mirroring) {
            mirrorProc.write("--scaling " + mode + "\n");
            saveMirrorState();
        }
    }

    function overlaps(ax, ay, aw, ah, bx, by, bw, bh) {
        return ax < bx + bw - 0.5 && ax + aw > bx + 0.5 && ay < by + bh - 0.5 && ay + ah > by + 0.5;
    }

    function resolvePosition(name, x, y, snapping) {
        const target = get(name);
        if (!target)
            return {
                x: Math.round(x),
                y: Math.round(y)
            };
        const s = size(target);
        const others = enabled.filter(o => o.name !== name);
        if (!others.length)
            return {
                x: Math.round(x),
                y: Math.round(y)
            };

        const free = (cx, cy) => !others.some(o => {
            const os = size(o);
            return overlaps(cx, cy, s.w, s.h, o.x, o.y, os.w, os.h);
        });

        const xEdges = [];
        const yEdges = [];
        for (const o of others) {
            const os = size(o);
            xEdges.push(Math.floor(o.x - s.w), Math.round(o.x), Math.round(o.x + os.w - s.w), Math.ceil(o.x + os.w));
            yEdges.push(Math.floor(o.y - s.h), Math.round(o.y), Math.round(o.y + os.h - s.h), Math.ceil(o.y + os.h));
        }

        let rx = x;
        let ry = y;

        if (!free(rx, ry)) {
            const candidates = [];
            for (const o of others) {
                const os = size(o);
                candidates.push([Math.floor(o.x - s.w), ry], [Math.ceil(o.x + os.w), ry], [rx, Math.floor(o.y - s.h)], [rx, Math.ceil(o.y + os.h)]);
            }
            for (const cx of xEdges)
                for (const cy of yEdges)
                    candidates.push([cx, cy]);

            let best = null;
            let bestDist = Infinity;
            for (const c of candidates) {
                if (!free(c[0], c[1]))
                    continue;
                const d = (c[0] - x) * (c[0] - x) + (c[1] - y) * (c[1] - y);
                if (d < bestDist) {
                    bestDist = d;
                    best = c;
                }
            }
            if (best) {
                rx = best[0];
                ry = best[1];
            } else {
                rx = target.x;
                ry = target.y;
            }
        }

        if (snapping) {
            const snapAxis = (val, edges, test) => {
                let best = val;
                let bestD = 64;
                for (const e of edges) {
                    const d = Math.abs(e - val);
                    if (d < bestD && test(e)) {
                        bestD = d;
                        best = e;
                    }
                }
                return best;
            };
            rx = snapAxis(rx, xEdges, e => free(e, ry));
            ry = snapAxis(ry, yEdges, e => free(rx, e));
        }

        rx = Math.round(rx);
        ry = Math.round(ry);
        if (!free(rx, ry)) {
            rx = target.x;
            ry = target.y;
        }
        return {
            x: rx,
            y: ry
        };
    }

    function move(name, x, y, snapping) {
        const pos = resolvePosition(name, x, y, snapping);
        edit(name, {
            x: pos.x,
            y: pos.y
        });
        const minX = Math.min(...enabled.map(o => o.x));
        const minY = Math.min(...enabled.map(o => o.y));
        outputs = outputs.map(o => o.enabled ? Object.assign({}, o, {
                x: o.x - minX,
                y: o.y - minY
            }) : o);
    }

    function apply() {
        const args = [].concat(...outputs.map(o => !o.enabled ? ["--output", o.name, "--off"] : ["--output", o.name, "--on", "--mode", `${o.mode.width}x${o.mode.height}` + (o.mode.refresh ? `@${format(o.mode.refresh)}Hz` : ""), "--pos", `${o.x},${o.y}`, "--scale", format(o.scale), "--transform", o.transform]));
        error = "";
        change.command = ["wlr-randr", ...args];
        change.running = true;
    }

    function applyMirrorSpec(spec) {
        if (spec && spec.source && spec.target && spec.source !== spec.target && get(spec.source)?.enabled && get(spec.target)?.enabled) {
            mirrorScaling = spec.scaling === "cover" ? "cover" : "fit";
            startMirror(spec.source, spec.target);
        } else {
            stopMirror();
        }
    }

    function applyProfile(name) {
        const profile = profiles.find(p => p.name === name);
        if (!profile)
            return;
        postApplyMirror = profile.mirror ?? null;
        outputs = outputs.map(o => profile.outputs[o.name] ? Object.assign({}, o, profile.outputs[o.name]) : o);
        apply();
    }

    Process {
        id: read
        command: ["wlr-randr", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                let data = [];
                try {
                    data = JSON.parse(text);
                } catch (e) {
                    root.error = "Could not read the outputs";
                    root.postApplyMirror = undefined;
                    root.pendingRestore = null;
                    return;
                }
                root.outputs = data.filter(o => o.modes.length).map(o => {
                    const modes = o.modes.map(m => ({
                                width: m.width,
                                height: m.height,
                                refresh: m.refresh
                            }));
                    const current = o.modes.findIndex(m => m.current);
                    const preferred = o.modes.findIndex(m => m.preferred);
                    return {
                        name: o.name,
                        title: [o.make, o.model].filter(s => s).join(" ") || o.description || o.name,
                        enabled: o.enabled,
                        modes,
                        mode: modes[current >= 0 ? current : Math.max(0, preferred)],
                        x: o.position?.x ?? 0,
                        y: o.position?.y ?? 0,
                        scale: o.scale ?? 1,
                        transform: o.transform ?? "normal"
                    };
                });
                root.applied = JSON.stringify(root.outputs);
                if (root.postApplyMirror !== undefined) {
                    const spec = root.postApplyMirror;
                    root.postApplyMirror = undefined;
                    root.applyMirrorSpec(spec);
                } else if (root.pendingRestore !== null) {
                    const saved = root.pendingRestore;
                    root.pendingRestore = null;
                    root.applyMirrorSpec(saved);
                } else if (root.mirroring && (!root.get(root.mirrorSource)?.enabled || !root.get(root.mirrorTarget)?.enabled)) {
                    root.stopMirror();
                }
            }
        }
    }

    Process {
        id: mirrorProc

        stdinEnabled: true
        onStarted: root.saveMirrorState()
        onRunningChanged: if (!running && root.mirrorSource !== "" && !root.stoppingMirror && !root.pendingMirror) {
            root.mirrorSource = "";
            root.mirrorTarget = "";
            root.mirrorFrozen = false;
            root.error = "Could not start wl-mirror";
        }
        stderr: SplitParser {
            onRead: data => {
                const line = data.trim();
                if (line)
                    root.mirrorErrLine = line;
            }
        }
        onExited: code => {
            const wasStopping = root.stoppingMirror;
            const next = root.pendingMirror;
            root.stoppingMirror = false;
            root.pendingMirror = null;
            if (next) {
                root.launchMirror(next.source, next.target);
                return;
            }
            root.mirrorSource = "";
            root.mirrorTarget = "";
            root.mirrorFrozen = false;
            if (!wasStopping && code === 0)
                root.saveMirrorState();
            else if (!wasStopping && code !== 0)
                root.error = root.mirrorErrLine || "Could not start screen mirroring";
        }
    }

    FileView {
        id: mirrorState
        path: Quickshell.statePath("display-mirror.json")
        printErrors: false
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (parsed && parsed.source && parsed.target) {
                    root.pendingRestore = parsed;
                    if (root.outputs.length > 0) {
                        const saved = root.pendingRestore;
                        root.pendingRestore = null;
                        root.applyMirrorSpec(saved);
                    } else {
                        root.reload();
                    }
                }
            } catch (e) {}
        }
    }

    FileView {
        id: store
        path: Quickshell.statePath("display-profiles.json")
        printErrors: false
        onLoaded: {
            try {
                root.profiles = JSON.parse(text());
            } catch (e) {
                root.profiles = [];
            }
        }
    }

    FileView {
        id: rules
        path: Quickshell.env("HOME") + "/.config/mango/monitors.conf"
        printErrors: false
        onSaveFailed: root.error = "Applied, but could not save it for the next start"
    }

    Process {
        id: change
        onExited: code => {
            if (code === 0) {
                root.saveRules();
            } else {
                root.error = "Could not apply the layout";
                root.postApplyMirror = undefined;
            }
            root.reload();
        }
    }
}
