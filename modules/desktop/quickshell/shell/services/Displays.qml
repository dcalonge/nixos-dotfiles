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
    readonly property bool dirty: JSON.stringify(outputs) !== applied
    readonly property var enabled: outputs.filter(o => o.enabled)
    readonly property string activeProfile: profiles.find(p => matches(p, JSON.parse(applied || "[]")))?.name ?? ""
    readonly property var transforms: ["normal", "90", "180", "270", "flipped", "flipped-90", "flipped-180", "flipped-270"]
    readonly property real minScale: 0.5
    readonly property real maxScale: 3
    readonly property real scaleStep: 0.05

    function isBuiltIn(name) {
        return /^(eDP|LVDS|DSI)-/.test(name ?? "");
    }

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

    function matches(profile, live) {
        const known = live.filter(o => profile.outputs[o.name]);
        const key = value => JSON.stringify(value, (k, v) => typeof v === "number" ? Math.round(v * 100) / 100 : v);
        return known.length > 0 && known.every(o => key(profile.outputs[o.name]) === key(settings(o)));
    }

    function saveProfile(name) {
        const profile = {
            name,
            outputs: outputs.reduce((all, o) => Object.assign(all, {
                    [o.name]: settings(o)
                }), {})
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
        const header = `[output.${JSON.stringify(o.name)}]`;
        if (!o.enabled)
            return `${header}\nenabled = false`;
        const mode = `${o.mode.width}x${o.mode.height}` + (o.mode.refresh ? `@${format(o.mode.refresh)}` : "");
        return [header, "enabled = true", `mode = "${mode}"`, `position = [${o.x}, ${o.y}]`, `scale = ${format(o.scale)}`, `transform = "${o.transform}"`].join("\n");
    }

    function saveRules() {
        const managed = new Set(outputs.map(o => o.name));
        const kept = [];
        let skip = false;
        for (const line of rules.text().split("\n")) {
            const m = line.match(/^\[output\.(?:"([^"]+)"|([^\]]+))\]\s*$/);
            if (m)
                skip = managed.has(m[1] ?? m[2]);
            if (!skip)
                kept.push(line);
        }
        const prefix = kept.join("\n").trim();
        const sections = outputs.map(rule).join("\n\n");
        rules.setText((prefix ? prefix + "\n\n" : "") + sections + "\n");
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
            scale: Theme.clamp(Number(snapped.toFixed(2)), minScale, maxScale)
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
        else if (enabled.length > 1)
            edit(name, {
                enabled: false
            });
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
            xEdges.push(Math.floor(o.x - s.w), Math.round(o.x), Math.round(o.x + (os.w - s.w) / 2), Math.round(o.x + os.w - s.w), Math.ceil(o.x + os.w));
            yEdges.push(Math.floor(o.y - s.h), Math.round(o.y), Math.round(o.y + (os.h - s.h) / 2), Math.round(o.y + os.h - s.h), Math.ceil(o.y + os.h));
        }

        let rx = x;
        let ry = y;

        if (!free(rx, ry)) {
            const rawCx = x + s.w / 2;
            const rawCy = y + s.h / 2;
            let resolved = false;
            const hit = others.find(o => {
                const os = size(o);
                return overlaps(rx, ry, s.w, s.h, o.x, o.y, os.w, os.h);
            });
            if (hit) {
                const os = size(hit);
                const nx = (rawCx - (hit.x + os.w / 2)) / ((s.w + os.w) / 2);
                const ny = (rawCy - (hit.y + os.h / 2)) / ((s.h + os.h) / 2);
                const vertical = Math.abs(ny) > Math.abs(nx) && Math.abs(ny) >= 0.45;
                const px = vertical ? rx : (nx >= 0 ? Math.ceil(hit.x + os.w) : Math.floor(hit.x - s.w));
                const py = vertical ? (ny >= 0 ? Math.ceil(hit.y + os.h) : Math.floor(hit.y - s.h)) : ry;
                if (free(px, py)) {
                    rx = px;
                    ry = py;
                    resolved = true;
                }
            }
            if (!resolved) {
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
                    const dx = (c[0] - x) / s.w;
                    const dy = (c[1] - y) / s.h;
                    const d = dx * dx + dy * dy;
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
        }

        if (snapping) {
            const snapAxis = (val, edges, test) => {
                let best = val;
                let bestD = 96;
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

    function applyProfile(name) {
        const profile = profiles.find(p => p.name === name);
        if (!profile)
            return;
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
            }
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
        path: Quickshell.env("HOME") + "/.config/umbriel/monitors.toml"
        printErrors: false
        onSaveFailed: root.error = "Applied, but could not save it for the next start"
    }

    Process {
        id: change
        onExited: code => {
            if (code === 0)
                root.saveRules();
            else
                root.error = "Could not apply the layout";
            root.reload();
        }
    }
}
