pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.widgets

Panel {
    id: root

    property string selectedName: ""
    readonly property var selected: Displays.get(selectedName) ?? Displays.enabled[0] ?? Displays.outputs[0] ?? null
    property string choosing: ""
    property int choiceIndex: 0
    property bool showNightSettings: false
    readonly property var choices: choosing === "mode" ? selected?.modes ?? [] : choosing === "profile" ? Displays.profiles : []
    readonly property var night: Preferences.data
    readonly property bool isBuiltIn: /^(eDP|LVDS|DSI)-/.test(selected?.name ?? "")
    readonly property bool hasBacklight: Brightness.available && isBuiltIn
    readonly property var scalePresets: [1, 1.25, 1.5, 1.75, 2]

    function modeText(m) {
        return `${m.width}×${m.height} @ ${Number(m.refresh.toFixed(2))} Hz`;
    }

    function sameMode(a, b) {
        return a.width === b.width && a.height === b.height && a.refresh === b.refresh;
    }

    function specsText(o) {
        if (!o)
            return "";
        if (!o.enabled)
            return o.name + " · Disabled";
        return `${o.name} · ${o.mode.width}×${o.mode.height} · ${Math.round(o.mode.refresh)} Hz · ${Displays.format(o.scale)}×`;
    }

    function choose(what) {
        choosing = choosing === what || (what === "mode" && !selected?.enabled) ? "" : what;
        if (choosing === "mode")
            choiceIndex = Math.max(0, selected.modes.findIndex(m => sameMode(m, selected.mode)));
        else if (choosing === "profile")
            choiceIndex = Math.max(0, Displays.profiles.findIndex(p => p.name === Displays.activeProfile));
    }

    function pick(i) {
        if (!choices[i])
            return;
        if (choosing === "mode")
            Displays.edit(selected.name, {
                mode: choices[i]
            });
        else
            Displays.applyProfile(choices[i].name);
        choosing = "";
    }

    function choiceKey(event) {
        const [, dy] = Theme.direction(event);
        if (dy)
            choiceIndex = Math.max(0, Math.min(choices.length - 1, choiceIndex + dy));
        else if (Theme.activates(event))
            pick(choiceIndex);
        else if (choosing === "profile" && event.key === Qt.Key_D)
            deleteProfile();
        else if (choosing === "profile" && event.key === Qt.Key_S)
            profileName.forceActiveFocus();
        else if (event.key === Qt.Key_M || event.key === Qt.Key_P || event.key === Qt.Key_Escape) {
            choosing = "";
            root.forceActiveFocus();
        } else
            return false;
        return true;
    }

    function saveProfile() {
        if (!profileName.text)
            return;
        Displays.saveProfile(profileName.text);
        profileName.text = "";
        root.forceActiveFocus();
    }

    function deleteProfile() {
        if (!choices[choiceIndex])
            return;
        Displays.deleteProfile(choices[choiceIndex].name);
        choiceIndex = Math.max(0, Math.min(choiceIndex, Displays.profiles.length - 1));
    }

    function layoutKey(event) {
        const name = selected?.name;
        const [dx, dy] = Theme.direction(event);
        const grid = event.modifiers & Qt.ShiftModifier ? 320 : 32;
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)
            selectedName = Theme.pick(Displays.outputs, selected, event.key === Qt.Key_Tab ? 1 : -1)?.name ?? "";
        else if (event.key === Qt.Key_R && event.modifiers & Qt.ControlModifier)
            Displays.reload();
        else if (event.key === Qt.Key_P)
            choose("profile");
        else if (event.key === Qt.Key_N)
            night.nightLight = !night.nightLight;
        else if (!name)
            return false;
        else if ((dx || dy) && selected.enabled)
            Displays.move(name, selected.x + dx * grid, selected.y + dy * grid, false);
        else if (event.key === Qt.Key_M)
            choose("mode");
        else if (event.key === Qt.Key_BracketLeft || event.key === Qt.Key_BracketRight)
            Displays.setScale(name, selected.scale + (event.key === Qt.Key_BracketLeft ? -1 : 1) * Displays.scaleStep);
        else if (event.key === Qt.Key_R)
            Displays.rotate(name);
        else if (hasBacklight && (event.key === Qt.Key_Minus || event.key === Qt.Key_Equal || event.key === Qt.Key_Plus))
            Brightness.change(event.key === Qt.Key_Minus ? -1 : 1);
        else if (Theme.activates(event) || event.key === Qt.Key_O)
            Displays.toggle(name);
        else if (event.key === Qt.Key_A)
            Displays.apply();
        else if (event.key === Qt.Key_U)
            Displays.revert();
        else if (event.key === Qt.Key_F && Displays.mirroring)
            Displays.toggleMirrorFreeze();
        else
            return false;
        return true;
    }

    icon: isBuiltIn ? "󰌢" : "󰍹"
    title: selected ? (isBuiltIn ? "Built-in Display" : selected.title) : "Displays"
    meta: specsText(selected)
    width: 430
    keys: [["Tab / Shift+Tab", "next / previous display"], ["←↓↑→ / h j k l", "move display (Shift: 10×)"], ["m", "modes (↑↓, Enter)"], ["p", "profiles (↑↓, Enter; s save, d delete)"], ["[ ]", "scale"], ["r", "rotate"], ["- +", "brightness"], ["o / Space / Enter", "enable / disable"], ["f", "freeze / unfreeze mirror"], ["n", "night light"], ["a", "apply"], ["u", "revert"], ["Ctrl+R", "reload"]]
    Keys.onPressed: event => event.accepted = choosing ? choiceKey(event) : layoutKey(event)
    Component.onCompleted: Displays.reload()

    actions: [
        Row {
            visible: Displays.outputs.length > 1
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            Repeater {
                model: Displays.outputs

                IconButton {
                    required property var modelData

                    icon: /^(eDP|LVDS|DSI)-/.test(modelData.name) ? "󰌢" : "󰍹"
                    active: modelData.name === root.selected?.name
                    opacity: modelData.enabled ? 1.0 : 0.45
                    tip: modelData.title + " · " + modelData.name + (modelData.enabled ? "" : " (off)")
                    onClicked: root.selectedName = modelData.name
                }
            }
        },
        Toggle {
            visible: Displays.outputs.length > 1 && !!root.selected
            anchors.verticalCenter: parent.verticalCenter
            checked: root.selected?.enabled ?? false
            tip: root.selected?.enabled ? "Disable display" : "Enable display"
            onToggled: Displays.toggle(root.selected.name)
        }
    ]

    ScrollList {
        maxHeight: 500

        Column {
            width: parent.width
            spacing: 12

            Column {
                visible: root.hasBacklight && (root.selected?.enabled ?? false)
                width: parent.width
                spacing: 6

                Heading {
                    text: "Brightness"
                    detail: Math.round(brightnessSlider.dragging ? brightnessSlider.liveValue : Brightness.percent) + "%"
                }

                Slider {
                    id: brightnessSlider
                    width: parent.width
                    from: 1
                    to: 100
                    stepSize: 1
                    value: Brightness.percent
                    onMoved: v => Brightness.set(v)
                }
            }

            Separator {
                visible: root.hasBacklight && (root.selected?.enabled ?? false)
            }

            Column {
                visible: root.selected?.enabled ?? false
                width: parent.width
                spacing: 6

                Heading {
                    text: "Scale"
                    detail: root.selected ? Displays.format(root.selected.scale) + "×" : ""
                }

                Row {
                    width: parent.width
                    spacing: 4

                    Repeater {
                        model: root.scalePresets

                        Action {
                            required property real modelData

                            width: (parent.width - 4 * 4) / 5
                            text: modelData + "×"
                            active: root.selected && Math.abs(root.selected.scale - modelData) < 0.01
                            onClicked: Displays.setScale(root.selected.name, modelData)
                        }
                    }
                }

                Slider {
                    width: parent.width
                    value: root.selected?.scale ?? 1
                    from: Displays.minScale
                    to: Displays.maxScale
                    stepSize: Displays.scaleStep
                    onMoved: v => Displays.setScale(root.selected.name, v)
                }
            }

            Separator {
                visible: root.selected?.enabled ?? false
            }

            Column {
                visible: root.selected?.enabled ?? false
                width: parent.width
                spacing: 8

                Item {
                    width: parent.width
                    height: 28

                    Heading {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Resolution"
                    }

                    Action {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.selected ? root.modeText(root.selected.mode) + "  " + (root.choosing === "mode" ? "▴" : "▾") : ""
                        active: root.choosing === "mode"
                        onClicked: root.choose("mode")
                    }
                }

                Choices {
                    kind: "mode"
                    label: m => root.modeText(m)
                    current: m => root.sameMode(m, root.selected.mode)
                }
            }

            Separator {
                visible: root.selected?.enabled ?? false
            }

            Column {
                visible: root.selected?.enabled ?? false
                width: parent.width
                spacing: 8

                Heading {
                    text: "Rotation"
                    detail: root.selected ? ({ normal: "0°", "90": "90°", "180": "180°", "270": "270°" }[root.selected.transform] ?? root.selected.transform) : ""
                }

                Row {
                    width: parent.width
                    spacing: 4

                    Repeater {
                        model: [["normal", "0°"], ["90", "90°"], ["180", "180°"], ["270", "270°"]]

                        Action {
                            required property var modelData

                            width: (parent.width - 3 * 4) / 4
                            text: modelData[1]
                            active: root.selected?.transform === modelData[0]
                            onClicked: Displays.edit(root.selected.name, {
                                transform: modelData[0]
                            })
                        }
                    }
                }
            }

            Separator {
                visible: Displays.outputs.length > 1
            }

            Column {
                visible: Displays.outputs.length > 1
                width: parent.width
                spacing: 8

                Heading {
                    text: "Layout"
                    detail: "Drag to arrange"
                }

                Rectangle {
                    id: canvas

                    property string draggingName: ""
                    property real dragX: 0
                    property real dragY: 0

                    readonly property var shown: Displays.enabled
                    readonly property real minX: shown.length ? Math.min(...shown.map(o => o.x)) : 0
                    readonly property real minY: shown.length ? Math.min(...shown.map(o => o.y)) : 0
                    readonly property real spanX: shown.length ? Math.max(...shown.map(o => o.x + Displays.size(o).w)) - minX : 1
                    readonly property real spanY: shown.length ? Math.max(...shown.map(o => o.y + Displays.size(o).h)) - minY : 1
                    readonly property real k: shown.length ? Math.min((width - 36) / spanX, (height - 36) / spanY) : 1
                    readonly property real offX: (width - spanX * k) / 2
                    readonly property real offY: (height - spanY * k) / 2

                    width: parent.width
                    height: 150
                    clip: true
                    color: Theme.normalFill
                    border.color: Theme.normalBorder
                    border.width: 1

                    Repeater {
                        model: canvas.shown

                        Item {
                            id: screen

                            required property var modelData
                            readonly property bool isSelected: modelData.name === root.selected?.name
                            readonly property bool isDragging: canvas.draggingName === modelData.name

                            x: canvas.offX + ((isDragging ? canvas.dragX : modelData.x) - canvas.minX) * canvas.k
                            y: canvas.offY + ((isDragging ? canvas.dragY : modelData.y) - canvas.minY) * canvas.k
                            z: isDragging ? 2 : isSelected ? 1 : 0
                            width: Displays.size(modelData).w * canvas.k
                            height: Displays.size(modelData).h * canvas.k
                            clip: true

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 2
                                color: screen.isSelected ? Theme.selectedFill : Theme.bg
                                border.color: screen.isSelected ? Theme.accent : Theme.normalBorder
                                border.width: screen.isSelected ? 2 : 1
                            }

                            Column {
                                anchors.centerIn: parent

                                Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: screen.modelData.name
                                    font.bold: true
                                    font.pixelSize: Theme.smallSize
                                    color: screen.isSelected ? Theme.accent : Theme.fg
                                }

                                Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: Displays.mirroring && Displays.mirrorTarget === screen.modelData.name ? "󰍺 " + Displays.mirrorSource : screen.modelData.mode.width + "×" + screen.modelData.mode.height
                                    color: Displays.mirroring && Displays.mirrorTarget === screen.modelData.name ? Theme.accent : Theme.dim
                                    font.pixelSize: Theme.fontCaption
                                }
                            }

                            MouseArea {
                                property real startMouseX: 0
                                property real startMouseY: 0
                                property real startX: 0
                                property real startY: 0
                                property bool moved: false

                                anchors.fill: parent
                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                onPressed: mouse => {
                                    root.selectedName = screen.modelData.name;
                                    const p = mapToItem(canvas, mouse.x, mouse.y);
                                    startMouseX = p.x;
                                    startMouseY = p.y;
                                    startX = screen.modelData.x;
                                    startY = screen.modelData.y;
                                    moved = false;
                                    canvas.dragX = startX;
                                    canvas.dragY = startY;
                                    canvas.draggingName = screen.modelData.name;
                                }
                                onPositionChanged: mouse => {
                                    if (!pressed || canvas.draggingName !== screen.modelData.name)
                                        return;
                                    const p = mapToItem(canvas, mouse.x, mouse.y);
                                    const dx = p.x - startMouseX;
                                    const dy = p.y - startMouseY;
                                    if (!moved && Math.abs(dx) < 3 && Math.abs(dy) < 3)
                                        return;
                                    moved = true;
                                    const pos = Displays.resolvePosition(screen.modelData.name, startX + dx / canvas.k, startY + dy / canvas.k, true);
                                    canvas.dragX = pos.x;
                                    canvas.dragY = pos.y;
                                }
                                onReleased: {
                                    if (canvas.draggingName !== screen.modelData.name)
                                        return;
                                    const x = canvas.dragX;
                                    const y = canvas.dragY;
                                    const didMove = moved;
                                    canvas.draggingName = "";
                                    if (didMove && (Math.abs(x - screen.modelData.x) > 1 || Math.abs(y - screen.modelData.y) > 1))
                                        Displays.move(screen.modelData.name, x, y, true);
                                }
                                onCanceled: {
                                    if (canvas.draggingName === screen.modelData.name)
                                        canvas.draggingName = "";
                                }
                            }
                        }
                    }
                }
            }

            Separator {
                visible: Displays.enabled.length > 1
            }

            Column {
                id: mirrorSection

                readonly property var source: root.selected?.enabled ? root.selected : Displays.enabled[0] ?? null
                readonly property var others: source ? Displays.enabled.filter(o => o.name !== source.name) : []

                visible: Displays.enabled.length > 1
                width: parent.width
                spacing: 8

                Heading {
                    text: "Mirror"
                    detail: Displays.mirroring ? `${Displays.mirrorSource} → ${Displays.mirrorTarget}${Displays.mirrorFrozen ? " · Frozen" : ""}` : "Off"
                }

                Row {
                    visible: !Displays.mirroring && mirrorSection.others.length === 1 && !!mirrorSection.source
                    width: parent.width
                    spacing: 6

                    Action {
                        width: (parent.width - 6) / 2
                        icon: "󰍺"
                        text: mirrorSection.source && mirrorSection.others.length ? `${mirrorSection.source.name} → ${mirrorSection.others[0].name}` : ""
                        onClicked: Displays.startMirror(mirrorSection.source.name, mirrorSection.others[0].name)
                    }

                    Action {
                        width: (parent.width - 6) / 2
                        icon: "󰍺"
                        text: mirrorSection.source && mirrorSection.others.length ? `${mirrorSection.others[0].name} → ${mirrorSection.source.name}` : ""
                        onClicked: Displays.startMirror(mirrorSection.others[0].name, mirrorSection.source.name)
                    }
                }

                Flow {
                    visible: !Displays.mirroring && mirrorSection.others.length > 1 && !!mirrorSection.source
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: mirrorSection.others

                        Action {
                            required property var modelData

                            icon: "󰍺"
                            text: mirrorSection.source ? `${mirrorSection.source.name} → ${modelData.name}` : ""
                            onClicked: Displays.startMirror(mirrorSection.source.name, modelData.name)
                        }
                    }
                }

                Row {
                    visible: Displays.mirroring
                    width: parent.width
                    spacing: 6

                    Action {
                        width: (parent.width - 18) / 4
                        text: Displays.mirrorScaling === "fit" ? "Fit" : "Cover"
                        onClicked: Displays.setMirrorScaling(Displays.mirrorScaling === "fit" ? "cover" : "fit")
                    }

                    Action {
                        width: (parent.width - 18) / 4
                        icon: Displays.mirrorFrozen ? "󰐊" : "󰏤"
                        text: Displays.mirrorFrozen ? "Resume" : "Freeze"
                        active: Displays.mirrorFrozen
                        onClicked: Displays.toggleMirrorFreeze()
                    }

                    Action {
                        width: (parent.width - 18) / 4
                        icon: "󰓡"
                        text: "Swap"
                        onClicked: Displays.swapMirror()
                    }

                    Action {
                        width: (parent.width - 18) / 4
                        urgent: true
                        text: "Stop"
                        onClicked: Displays.stopMirror()
                    }
                }
            }

            Separator {}

            Column {
                width: parent.width
                spacing: 8

                FoldHeader {
                    expanded: root.showNightSettings
                    title: "Night light"
                    summary: "· " + root.night.nightTemperature + " K · " + (!root.night.nightAuto ? `${root.night.nightStart}–${root.night.nightEnd}` : "Auto")
                    onToggled: root.showNightSettings = !root.showNightSettings

                    Toggle {
                        anchors.verticalCenter: parent.verticalCenter
                        compact: true
                        checked: root.night.nightLight
                        tip: root.night.nightLight ? "Disable night light" : "Enable night light"
                        onToggled: root.night.nightLight = !checked
                    }
                }

                Column {
                    visible: root.showNightSettings
                    width: parent.width
                    spacing: 8

                    Row {
                        width: parent.width
                        spacing: 6

                        Action {
                            width: (parent.width - 6) / 2
                            text: "Sunset to sunrise"
                            active: root.night.nightAuto
                            onClicked: root.night.nightAuto = true
                        }

                        Action {
                            width: (parent.width - 6) / 2
                            text: "Custom schedule"
                            active: !root.night.nightAuto
                            onClicked: root.night.nightAuto = false
                        }
                    }

                    Row {
                        visible: !root.night.nightAuto
                        width: parent.width
                        spacing: 8

                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "From"
                            color: Theme.dim
                            font.pixelSize: Theme.smallSize
                        }

                        TimeInput {
                            key: "nightStart"
                        }

                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "to"
                            color: Theme.dim
                            font.pixelSize: Theme.smallSize
                        }

                        TimeInput {
                            key: "nightEnd"
                        }
                    }

                    Column {
                        width: parent.width
                        spacing: 4

                        Heading {
                            text: "Temperature"
                            detail: root.night.nightTemperature + " K"
                        }

                        Slider {
                            width: parent.width
                            value: root.night.nightTemperature
                            from: 2500
                            to: 6000
                            stepSize: 100
                            onMoved: v => root.night.nightTemperature = Math.round(v)
                        }
                    }
                }
            }
        }
    }

    Label {
        visible: !!Displays.error
        text: Displays.error
        color: Theme.error
        font.pixelSize: Theme.smallSize
    }

    Separator {}

    Item {
        width: parent.width
        height: 28

        Action {
            text: (Displays.activeProfile || "Profiles") + "  " + (root.choosing === "profile" ? "▴" : "▾")
            active: root.choosing === "profile"
            onClicked: root.choose("profile")
        }

        Row {
            anchors.right: parent.right
            spacing: 6

            Action {
                visible: Displays.dirty
                text: "Revert"
                onClicked: Displays.revert()
            }

            Action {
                primary: Displays.dirty
                text: "Apply"
                onClicked: Displays.apply()
            }
        }
    }

    Choices {
        kind: "profile"
        label: p => p.name
        current: p => p.name === Displays.activeProfile
    }

    Row {
        visible: root.choosing === "profile"
        width: parent.width
        spacing: 6

        Input {
            id: profileName
            width: parent.width - save.width - remove.width - 12
            height: 28
            framed: true
            prompt: "󰆓  "
            placeholder: "Save current layout as…"
            onAccepted: root.saveProfile()
        }

        Action {
            id: save
            anchors.verticalCenter: parent.verticalCenter
            text: "Save"
            onClicked: root.saveProfile()
        }

        Action {
            id: remove
            anchors.verticalCenter: parent.verticalCenter
            urgent: true
            text: "Delete"
            onClicked: root.deleteProfile()
        }
    }

    component Choices: ScrollList {
        id: list

        required property string kind
        required property var label
        required property var current

        visible: root.choosing === kind
        maxHeight: 150

        Repeater {
            model: list.visible ? root.choices : []

            Entry {
                required property var modelData
                required property int index

                width: parent.width
                height: 28
                text: list.label(modelData)
                active: list.current(modelData)
                detail: active ? "󰄬" : ""
                selected: index === root.choiceIndex
                onHoveredChanged: if (hovered)
                    root.choiceIndex = index
                onSelectedChanged: if (selected)
                    list.ensureVisible(this)
                onClicked: root.pick(index)
            }
        }
    }

    component TimeInput: Input {
        required property string key

        anchors.verticalCenter: parent.verticalCenter
        width: 76
        height: 28
        framed: true
        text: root.night[key]
        onEditingFinished: {
            if (/^([01]\d|2[0-3]):[0-5]\d$/.test(text))
                root.night[key] = text;
            else
                text = root.night[key];
        }
    }
}
