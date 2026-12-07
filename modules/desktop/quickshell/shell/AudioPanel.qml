import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// pulsemixer replacement: output and input volumes, the default devices, and
// a volume for every app playing sound. Keys: j/k or arrows select a row,
// h/l or Left/Right change its volume, m or Space mutes it, Enter on a device
// makes it the default.
Panel {
    id: root

    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio)
    readonly property var sinks: nodes.filter(n => n.isSink && !n.isStream)
    readonly property var sources: nodes.filter(n => !n.isSink && !n.isStream)
    readonly property var apps: nodes.filter(n => n.isSink && n.isStream)
    readonly property var shownSinks: sinks.length > 1 ? sinks : []
    readonly property var shownSources: sources.length > 1 ? sources : []

    // Every selectable row, top to bottom: "output", the output devices,
    // "input", the input devices, then the apps
    readonly property var rows: ["output"].concat(shownSinks, ["input"], shownSources, apps)
    property var chosen: "output"
    readonly property var current: rows.includes(chosen) ? chosen : "output"

    function volumeNode(row) {
        if (row === "output")
            return Pipewire.defaultAudioSink;
        if (row === "input")
            return Pipewire.defaultAudioSource;
        return row?.isStream ? row : null;
    }

    function setDefault(node) {
        if (node.isSink)
            Pipewire.preferredDefaultAudioSink = node;
        else
            Pipewire.preferredDefaultAudioSource = node;
    }

    icon: "󰕾"
    title: "Audio"
    keys: [["↑↓ / j k", "select"], ["←→ / h l", "volume"], ["m / Space / Enter", "mute"], ["Space / Enter", "on a device: make it the default"]]
    Keys.onPressed: event => event.accepted = handleKey(event)

    function handleKey(event) {
        const [dx, dy] = Theme.direction(event);
        const audio = volumeNode(current)?.audio;
        if (dy)
            chosen = Theme.pick(rows, current, dy);
        else if (dx && audio)
            Theme.nudgeVolume(audio, dx);
        else if (audio && (event.key === Qt.Key_M || Theme.activates(event)))
            audio.muted = !audio.muted;
        else if (!audio && Theme.activates(event))
            setDefault(current);
        else
            return false;
        return true;
    }

    PwObjectTracker {
        objects: root.nodes
    }

    component Volume: Rectangle {
        id: volume

        required property var row
        property string label
        property var icons: ["󰖁", "󰕾"]
        readonly property var audio: root.volumeNode(row)?.audio ?? null
        readonly property bool selected: root.current === row

        width: parent.width
        height: 40
        color: selected ? Theme.sel : "transparent"

        Row {
            anchors {
                fill: parent
                leftMargin: Theme.pad / 2
                rightMargin: Theme.pad / 2
            }
            spacing: Theme.pad / 2

            Action {
                id: mute
                anchors.verticalCenter: parent.verticalCenter
                text: volume.audio?.muted ? volume.icons[0] : volume.icons[1]
                active: volume.audio?.muted ?? false
                onClicked: volume.audio.muted = !volume.audio.muted
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - mute.width - percent.width - 2 * parent.spacing

                Label {
                    width: parent.width
                    text: volume.label
                    elide: Text.ElideRight
                    color: Theme.dim
                    font.pixelSize: Theme.smallSize
                }

                Slider {
                    width: parent.width
                    value: volume.audio?.volume ?? 0
                    to: Theme.maxVolume
                    track: volume.selected ? Theme.bg : Theme.sel
                    onMoved: value => {
                        root.chosen = volume.row;
                        volume.audio.volume = value;
                    }
                }
            }

            Label {
                id: percent
                anchors.verticalCenter: parent.verticalCenter
                width: 40
                horizontalAlignment: Text.AlignRight
                text: Math.round((volume.audio?.volume ?? 0) * 100) + "%"
            }
        }
    }

    component Device: Tile {
        required property var modelData
        property bool isDefault

        width: parent.width
        icon: isDefault ? "󰄬" : ""
        text: modelData.description || modelData.name
        active: isDefault
        selected: root.current === modelData
        onClicked: {
            root.chosen = modelData;
            root.setDefault(modelData);
        }
    }

    Label {
        text: "Output"
        color: Theme.dim
    }

    Volume {
        row: "output"
        label: Pipewire.defaultAudioSink?.description ?? "No output"
    }

    Repeater {
        model: ScriptModel {
            values: root.shownSinks
        }

        Device {
            isDefault: modelData === Pipewire.defaultAudioSink
        }
    }

    Label {
        topPadding: Theme.pad / 2
        text: "Input"
        color: Theme.dim
    }

    Volume {
        row: "input"
        label: Pipewire.defaultAudioSource?.description ?? "No input"
        icons: ["󰍭", "󰍬"]
    }

    Repeater {
        model: ScriptModel {
            values: root.shownSources
        }

        Device {
            isDefault: modelData === Pipewire.defaultAudioSource
        }
    }

    Label {
        visible: root.apps.length > 0
        topPadding: Theme.pad / 2
        text: "Applications"
        color: Theme.dim
    }

    Repeater {
        model: ScriptModel {
            values: root.apps
        }

        Volume {
            required property var modelData

            row: modelData
            label: modelData.properties["application.name"] || modelData.description || modelData.name
        }
    }
}
