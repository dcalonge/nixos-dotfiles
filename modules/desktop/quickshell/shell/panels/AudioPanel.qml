pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.services
import qs.widgets

Panel {
    id: root

    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio)
    readonly property var sinks: nodes.filter(n => n.isSink && !n.isStream)
    readonly property var sources: nodes.filter(n => !n.isSink && !n.isStream)
    readonly property var apps: nodes.filter(n => n.isSink && n.isStream)
    readonly property var shownSinks: sinks.length > 1 ? sinks : []
    readonly property var shownSources: sources.length > 1 ? sources : []

    readonly property var rows: ["output"].concat(shownSinks, ["input"], shownSources, apps)
    property var chosen: "output"
    property bool usingKeys: false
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
        usingKeys = true;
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
        readonly property bool selected: root.usingKeys && root.current === row

        width: parent.width
        height: 44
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
                    font.pixelSize: Theme.fontSize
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
        id: device

        required property var modelData
        property bool isDefault

        width: parent.width
        text: modelData.description || modelData.name
        active: isDefault
        selected: root.usingKeys && root.current === modelData
        onClicked: root.setDefault(modelData)

        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: device.isDefault ? "󰄬" : ""
            color: Theme.accent
        }
    }

    Heading {
        topPadding: 0
        text: "Output"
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

    Heading {
        text: "Input"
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

    Heading {
        visible: root.apps.length > 0
        text: "Applications"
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
