pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The monitor layout, read with wlr-randr, edited in memory and applied in one
// wlr-randr call. Applying also runs `wlr-monitor --init-include`, which saves
// the layout so it survives restarts; wlr-monitor's saved profiles can be
// applied as they are. DisplaysPanel is its UI.
Singleton {
    id: root

    // { name, title, enabled, modes, mode, x, y, scale, transform } per output
    property var outputs: []
    property string applied // `outputs` as last read, to tell pending edits apart
    property var profiles: [] // [{ name, is_active }]
    property string error
    readonly property bool dirty: JSON.stringify(outputs) !== applied
    readonly property var enabled: outputs.filter(o => o.enabled)

    function reload() {
        read.running = true;
        list.running = true;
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

    // A number as wlr-randr takes it: no trailing zeros
    function format(value) {
        return String(Number(value.toFixed(6)));
    }

    // Logical size: the mode divided by the scale, swapped when rotated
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

    function scaleBy(name, delta) {
        const scale = Math.round((get(name).scale + delta) * 100) / 100;
        edit(name, {
            scale: Math.max(0.5, Math.min(4, scale))
        });
    }

    function rotate(name) {
        const turns = ["normal", "90", "180", "270"];
        edit(name, {
            transform: turns[(turns.indexOf(get(name).transform) + 1) % turns.length]
        });
    }

    // Turns an output on (to the right of the others, not on top of them) or
    // off; the last enabled output can't be turned off.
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

    // Moves an output to (x, y). With `snapping` (dragging) it snaps onto the
    // nearest edges of the others when within 64 px. The layout is then shifted
    // so its top-left corner stays at 0,0.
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
        run(["bash", "-c", 'wlr-randr "$@" || exit 1; wlr-monitor --init-include >/dev/null || exit 2', "bash", ...args]);
    }

    function applyProfile(name) {
        run(["wlr-monitor", "--profile", name]);
    }

    function run(command) {
        error = "";
        change.command = command;
        change.running = true;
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

    Process {
        id: list
        command: ["wlr-monitor", "--list-profiles", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.profiles = JSON.parse(text);
                } catch (e) {
                    root.profiles = [];
                }
            }
        }
    }

    Process {
        id: change
        onExited: code => {
            if (code === 2)
                root.error = "Applied, but wlr-monitor couldn't save it";
            else if (code !== 0)
                root.error = "Could not apply the layout";
            root.reload();
        }
    }
}
