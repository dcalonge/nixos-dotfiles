pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // { name, title, enabled, modes, mode, x, y, scale, transform } per output
    property var outputs: []
    property string applied
    // [{ name, outputs: { [output name]: settings(output) } }]
    property var profiles: []
    property string error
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
        else if (enabled.length > 1)
            edit(name, {
                enabled: false
            });
    }

    function move(name, x, y, snapping) {
        if (snapping) {
            const s = size(get(name));
            const others = enabled.filter(o => o.name !== name);
            const snap = (value, edges) => {
                const best = edges.reduce((a, b) => Math.abs(b - value) < Math.abs(a - value) ? b : a, Infinity);
                return Math.abs(best - value) < 64 ? best : value;
            };
            // Qt's JavaScript has no Array.flatMap
            x = snap(x, [].concat(...others.map(o => [o.x - s.w, o.x, o.x + size(o).w - s.w, o.x + size(o).w])));
            y = snap(y, [].concat(...others.map(o => [o.y - s.h, o.y, o.y + size(o).h - s.h, o.y + size(o).h])));
        }
        edit(name, {
            x: Math.round(x),
            y: Math.round(y)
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
                // ponytail: outputs that report no modes (some virtual ones) can't be configured here, so they're left out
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
        onLoadFailed: legacy.path = Quickshell.env("HOME") + "/.config/wlr-monitor/profiles.json"
    }

    FileView {
        id: legacy
        printErrors: false
        onLoaded: {
            try {
                const data = JSON.parse(text());
                root.storeProfiles((data.order ?? Object.keys(data.profiles)).map(name => {
                    const outputs = data.profiles[name].outputs;
                    return {
                        name,
                        outputs: Object.keys(outputs).reduce((all, key) => {
                            const o = outputs[key];
                            return Object.assign(all, {
                                [key]: root.settings({
                                    enabled: o.enabled,
                                    mode: o.mode && {
                                        width: o.mode.width,
                                        height: o.mode.height,
                                        refresh: o.mode.refresh
                                    },
                                    x: o.position?.x ?? 0,
                                    y: o.position?.y ?? 0,
                                    scale: o.scale ?? 1,
                                    transform: o.transform ?? "normal"
                                })
                            });
                        }, {})
                    };
                }));
            } catch (e) {}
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
            if (code === 0)
                root.saveRules();
            else
                root.error = "Could not apply the layout";
            root.reload();
        }
    }
}
