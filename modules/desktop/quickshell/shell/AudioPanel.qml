import QtQuick
import Quickshell.Services.Pipewire

// pulsemixer replacement. Left/Right or scroll change the volume, Enter mutes;
// on a device, Enter makes it the default.
Menu {
    id: root

    readonly property var devices: Pipewire.nodes.values.filter(n => n.audio && !n.isStream)

    function volume(label, node) {
        return {
            text: label + (node?.audio?.muted ? " (muted)" : ""),
            value: node?.audio?.volume ?? 0,
            act: () => node.audio.muted = !node.audio.muted,
            adjust: step => node.audio.volume = Math.max(0, Math.min(1.5, node.audio.volume + step * 0.05))
        };
    }

    closeOnPick: false
    placeholder: "audio"
    items: [volume("Output", Pipewire.defaultAudioSink), volume("Input", Pipewire.defaultAudioSource)].concat(devices.map(n => ({
                text: (n === Pipewire.defaultAudioSink || n === Pipewire.defaultAudioSource ? "● " : "  ") + (n.description || n.name),
                detail: n.isSink ? "output" : "input",
                act: () => {
                    if (n.isSink)
                        Pipewire.preferredDefaultAudioSink = n;
                    else
                        Pipewire.preferredDefaultAudioSource = n;
                }
            })))

    PwObjectTracker {
        objects: root.devices
    }
}
