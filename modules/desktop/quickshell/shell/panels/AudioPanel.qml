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
    readonly property var sources: nodes.filter(n => !n.isSink && !n.isStream && n.name !== "quickshell")
    readonly property var apps: nodes.filter(n => n.isSink && n.isStream)
    readonly property var defaultSink: Pipewire.defaultAudioSink
    readonly property var defaultSource: Pipewire.defaultAudioSource

    readonly property real outputVol: defaultSink?.audio?.volume ?? 0
    readonly property bool outputMuted: defaultSink?.audio?.muted ?? false
    readonly property real inputVol: defaultSource?.audio?.volume ?? 0
    readonly property bool inputMuted: defaultSource?.audio?.muted ?? false
    readonly property bool hasOutput: !!(defaultSink && defaultSink.audio)
    readonly property bool hasInput: !!(defaultSource && defaultSource.audio)
    readonly property bool anyAudible: (hasOutput && !outputMuted) || (hasInput && !inputMuted)

    readonly property var rows: ["output"].concat(sinks, hasInput ? ["input"] : [], sources, apps)
    property var chosen: "output"
    property bool usingKeys: false
    readonly property var current: rows.includes(chosen) ? chosen : "output"

    function volumeMood(v, muted) {
        if (!hasOutput)
            return "No output";
        if (muted || v <= 0)
            return "Muted";
        if (v < 0.2)
            return "Whisper";
        if (v < 0.45)
            return "Quiet";
        if (v < 0.75)
            return "Balanced";
        if (v <= 1.0)
            return "Loud";
        return "Boosted";
    }

    function deviceGlyph(node, isSink) {
        if (!isSink)
            return "󰍬";
        if (Theme.isHeadphones(node))
            return "󰋋";
        const text = ((node.description || "") + " " + (node.name || "")).toLowerCase();
        if (/hdmi|displayport|dp-/.test(text))
            return "󰍹";
        return "󰓃";
    }

    function volumeNode(row) {
        if (row === "output")
            return defaultSink;
        if (row === "input")
            return defaultSource;
        return row?.isStream ? row : null;
    }

    function setDefault(node) {
        if (node.isSink)
            Pipewire.preferredDefaultAudioSink = node;
        else
            Pipewire.preferredDefaultAudioSource = node;
    }

    function toggleAllMuted() {
        const mute = anyAudible;
        if (hasOutput)
            defaultSink.audio.muted = mute;
        if (hasInput)
            defaultSource.audio.muted = mute;
    }

    icon: Theme.volumeIcon(defaultSink?.audio, defaultSink)
    iconOpacity: outputMuted ? 0.5 : 1.0
    title: "Audio"
    meta: volumeMood(outputSlider.dragging ? outputSlider.liveValue : outputVol, outputMuted)
    width: 390
    keys: [["↑↓ / j k", "select"], ["←→ / h l", "volume"], ["m / Space / Enter", "mute or set default"], ["Right-click slider", "mute channel"]]
    Keys.onPressed: event => event.accepted = handleKey(event)

    actions: Toggle {
        checked: root.anyAudible
        tip: root.anyAudible ? "Mute all audio" : "Unmute audio"
        onToggled: root.toggleAllMuted()
    }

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
        else if (!audio && current && typeof current === "object" && Theme.activates(event))
            setDefault(current);
        else
            return false;
        return true;
    }

    PwObjectTracker {
        objects: root.nodes
    }

    PwNodePeakMonitor {
        id: inputPeakMonitor
        node: root.defaultSource
        enabled: !!root.defaultSource && !root.inputMuted
    }

    ScrollList {
        maxHeight: 520

        Column {
            width: parent.width
            spacing: 12

            Column {
                width: parent.width
                spacing: 6

                Heading {
                    text: "Output"
                    detail: Math.round((outputSlider.dragging ? outputSlider.liveValue : root.outputVol) * 100) + "%"
                    detailColor: root.outputMuted ? Theme.alpha(Theme.dim, 0.5) : Theme.dim
                }

                Rectangle {
                    readonly property bool selected: root.usingKeys && root.current === "output"

                    width: parent.width
                    height: 36
                    color: selected ? Theme.hoverFill : "transparent"
                    border.width: selected ? 1 : 0
                    border.color: Theme.hoverBorder

                    Slider {
                        id: outputSlider
                        anchors {
                            fill: parent
                            leftMargin: 6
                            rightMargin: 6
                        }
                        value: root.outputVol
                        to: Theme.maxVolume
                        opacity: root.outputMuted ? 0.45 : 1.0
                        enabled: root.hasOutput
                        onMoved: v => {
                            root.chosen = "output";
                            if (root.hasOutput)
                                root.defaultSink.audio.volume = v;
                        }
                        onRightClicked: if (root.hasOutput)
                            root.defaultSink.audio.muted = !root.defaultSink.audio.muted
                    }
                }

                Column {
                    width: parent.width
                    spacing: 2

                    Repeater {
                        model: ScriptModel {
                            values: root.sinks
                        }

                        Tile {
                            id: sinkTile

                            required property var modelData
                            readonly property bool isDefault: modelData === root.defaultSink

                            width: parent.width
                            icon: root.deviceGlyph(modelData, true)
                            text: modelData.description || modelData.name
                            active: isDefault
                            selected: root.usingKeys && root.current === modelData
                            onClicked: root.setDefault(modelData)

                            Label {
                                visible: sinkTile.isDefault
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰄬"
                                color: Theme.accent
                            }
                        }
                    }
                }
            }

            Separator {
                visible: root.hasInput || root.sources.length > 0
            }

            Column {
                visible: root.hasInput || root.sources.length > 0
                width: parent.width
                spacing: 6

                Heading {
                    text: "Input"
                    detail: Math.round((inputSlider.dragging ? inputSlider.liveValue : root.inputVol) * 100) + "%"
                    detailColor: root.inputMuted ? Theme.alpha(Theme.dim, 0.5) : Theme.dim
                }

                Rectangle {
                    visible: root.hasInput
                    readonly property bool selected: root.usingKeys && root.current === "input"

                    width: parent.width
                    height: 44
                    color: selected ? Theme.hoverFill : "transparent"
                    border.width: selected ? 1 : 0
                    border.color: Theme.hoverBorder

                    Column {
                        anchors {
                            left: parent.left
                            right: parent.right
                            leftMargin: 6
                            rightMargin: 6
                            verticalCenter: parent.verticalCenter
                        }
                        spacing: 4

                        Slider {
                            id: inputSlider
                            width: parent.width
                            value: root.inputVol
                            to: Theme.maxVolume
                            opacity: root.inputMuted ? 0.45 : 1.0
                            enabled: root.hasInput
                            onMoved: v => {
                                root.chosen = "input";
                                if (root.hasInput)
                                    root.defaultSource.audio.volume = v;
                            }
                            onRightClicked: if (root.hasInput)
                                root.defaultSource.audio.muted = !root.defaultSource.audio.muted
                        }

                        Rectangle {
                            x: inputSlider.knobSize / 2
                            width: parent.width - inputSlider.knobSize
                            height: 4
                            radius: 2
                            color: Theme.separator
                            opacity: root.inputMuted ? 0.35 : 1.0

                            Rectangle {
                                height: parent.height
                                width: parent.width * Math.max(0, Math.min(1, inputPeakMonitor.peak))
                                radius: parent.radius
                                color: Theme.accent

                                Behavior on width {
                                    NumberAnimation {
                                        duration: 70
                                    }
                                }
                            }
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: 2

                    Repeater {
                        model: ScriptModel {
                            values: root.sources
                        }

                        Tile {
                            id: sourceTile

                            required property var modelData
                            readonly property bool isDefault: modelData === root.defaultSource

                            width: parent.width
                            icon: root.deviceGlyph(modelData, false)
                            text: modelData.description || modelData.name
                            active: isDefault
                            selected: root.usingKeys && root.current === modelData
                            onClicked: root.setDefault(modelData)

                            Label {
                                visible: sourceTile.isDefault
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰄬"
                                color: Theme.accent
                            }
                        }
                    }
                }
            }

            Separator {
                visible: root.apps.length > 0
            }

            Column {
                visible: root.apps.length > 0
                width: parent.width
                spacing: 8

                Heading {
                    text: "Applications"
                }

                Repeater {
                    model: ScriptModel {
                        values: root.apps
                    }

                    Rectangle {
                        id: appRow

                        required property var modelData
                        readonly property var audio: modelData.audio
                        readonly property bool selected: root.usingKeys && root.current === modelData

                        width: parent.width
                        height: 52
                        color: selected ? Theme.hoverFill : "transparent"
                        border.width: selected ? 1 : 0
                        border.color: Theme.hoverBorder

                        Column {
                            anchors {
                                fill: parent
                                leftMargin: 8
                                rightMargin: 8
                                topMargin: 4
                                bottomMargin: 4
                            }
                            spacing: 2

                            Item {
                                width: parent.width
                                height: 20

                                Label {
                                    anchors {
                                        left: parent.left
                                        right: appControls.left
                                        rightMargin: 8
                                        verticalCenter: parent.verticalCenter
                                    }
                                    text: appRow.modelData.properties["application.name"] || appRow.modelData.description || appRow.modelData.name
                                    font.pixelSize: Theme.smallSize
                                    elide: Text.ElideRight
                                }

                                Row {
                                    id: appControls
                                    anchors {
                                        right: parent.right
                                        verticalCenter: parent.verticalCenter
                                    }
                                    spacing: 6

                                    Label {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: Math.round((appRow.audio?.volume ?? 0) * 100) + "%"
                                        color: Theme.dim
                                        font.pixelSize: Theme.fontCaption
                                        opacity: appRow.audio?.muted ? 0.5 : 1.0
                                    }

                                    IconButton {
                                        size: 22
                                        fontSize: Theme.fontSubtitle
                                        icon: appRow.audio?.muted ? "󰖁" : Theme.volumeIcon(appRow.audio, null)
                                        active: appRow.audio?.muted ?? false
                                        tip: appRow.audio?.muted ? "Unmute" : "Mute"
                                        onClicked: if (appRow.audio)
                                            appRow.audio.muted = !appRow.audio.muted
                                    }
                                }
                            }

                            Slider {
                                width: parent.width
                                value: appRow.audio?.volume ?? 0
                                to: Theme.maxVolume
                                opacity: appRow.audio?.muted ? 0.45 : 1.0
                                onMoved: v => {
                                    root.chosen = appRow.modelData;
                                    if (appRow.audio)
                                        appRow.audio.volume = v;
                                }
                                onRightClicked: if (appRow.audio)
                                    appRow.audio.muted = !appRow.audio.muted
                            }
                        }
                    }
                }
            }
        }
    }
}
