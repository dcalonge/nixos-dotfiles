pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.widgets

Panel {
    id: root

    property string selectedName
    readonly property var selected: Displays.get(selectedName) ?? Displays.enabled[0] ?? null
    property string choosing: ""
    property int choiceIndex: 0
    readonly property var choices: choosing === "mode" ? selected?.modes ?? [] : choosing === "profile" ? Displays.profiles : []
    // ponytail: only the built-in screen's backlight; external monitors would need DDC/CI (ddcutil)
    readonly property var night: Preferences.data
    readonly property bool hasBacklight: Brightness.available && /^(eDP|LVDS|DSI)-/.test(selected?.name ?? "")

    function modeText(m) {
        return `${m.width}x${m.height} @ ${Number(m.refresh.toFixed(2))} Hz`;
    }

    function sameMode(a, b) {
        return a.width === b.width && a.height === b.height && a.refresh === b.refresh;
    }

    function choose(what) {
        choosing = choosing === what || what === "mode" && !selected?.enabled ? "" : what;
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
        else
            return false;
        return true;
    }

    icon: "󰍹"
    title: "Displays"
    width: 460
    keys: [["Tab / Shift+Tab", "next / previous output"], ["←↓↑→ / h j k l", "move it (Shift: 10×)"], ["m", "modes (↑↓, Enter)"], ["p", "profiles (↑↓, Enter; s save, d delete)"], ["[ ]", "scale"], ["r", "rotate"], ["- +", "brightness (built-in screen)"], ["o / Space / Enter", "on/off"], ["n", "night light"], ["a", "apply"], ["u", "undo changes"], ["Ctrl+R", "reload"]]
    Keys.onPressed: event => event.accepted = choosing ? choiceKey(event) : layoutKey(event)
    Component.onCompleted: Displays.reload()

    Rectangle {
        id: canvas

        readonly property var shown: Displays.enabled
        readonly property real minX: Math.min(...shown.map(o => o.x))
        readonly property real minY: Math.min(...shown.map(o => o.y))
        readonly property real spanX: Math.max(...shown.map(o => o.x + Displays.size(o).w)) - minX
        readonly property real spanY: Math.max(...shown.map(o => o.y + Displays.size(o).h)) - minY
        readonly property real k: shown.length ? Math.min((width - 40) / spanX, (height - 40) / spanY) : 1
        readonly property real offX: (width - spanX * k) / 2
        readonly property real offY: (height - spanY * k) / 2

        width: parent.width
        height: 180
        color: "transparent"
        border.color: Theme.sel
        border.width: 1

        Repeater {
            model: canvas.shown

            // Drawn inset so touching monitors don't overlap borders
            Item {
                id: screen

                required property var modelData
                readonly property bool isSelected: modelData.name === root.selected?.name

                x: canvas.offX + (modelData.x - canvas.minX) * canvas.k
                y: canvas.offY + (modelData.y - canvas.minY) * canvas.k
                width: Displays.size(modelData).w * canvas.k
                height: Displays.size(modelData).h * canvas.k
                clip: true

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    color: screen.isSelected ? Theme.sel : Theme.bg
                    border.color: screen.isSelected ? Theme.accent : Theme.dim
                    border.width: screen.isSelected ? Theme.border : 1
                }

                Column {
                    anchors.centerIn: parent

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: screen.modelData.name
                        font.bold: true
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: screen.modelData.mode.width + "x" + screen.modelData.mode.height
                        color: Theme.dim
                        font.pixelSize: Theme.smallSize
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    drag.target: screen
                    drag.minimumX: 0
                    drag.minimumY: 0
                    drag.maximumX: canvas.width - screen.width
                    drag.maximumY: canvas.height - screen.height
                    onPressed: root.selectedName = screen.modelData.name
                    onReleased: {
                        const x = (screen.x - canvas.offX) / canvas.k + canvas.minX;
                        const y = (screen.y - canvas.offY) / canvas.k + canvas.minY;
                        if (Math.abs(x - screen.modelData.x) > 1 || Math.abs(y - screen.modelData.y) > 1)
                            Displays.move(screen.modelData.name, x, y, true);
                    }
                }
            }
        }
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Theme.pad / 2

        Repeater {
            model: Displays.outputs

            Action {
                required property var modelData

                text: modelData.name + (modelData.enabled ? "" : " (off)")
                active: modelData.name === root.selected?.name
                onClicked: root.selectedName = modelData.name
            }
        }
    }

    Column {
        visible: !!root.selected
        width: parent.width
        spacing: Theme.pad / 2

        Item {
            width: parent.width
            height: 26

            Label {
                height: parent.height
                text: root.selected?.title ?? ""
                font.bold: true
            }

            Toggle {
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                checked: root.selected?.enabled ?? false
                onToggled: Displays.toggle(root.selected.name)
            }
        }

        Setting {
            label: "Mode"

            Action {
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

        Setting {
            label: "Scale"

            Slider {
                anchors.verticalCenter: parent.verticalCenter
                width: 200
                value: root.selected?.scale ?? 1
                from: Displays.minScale
                to: Displays.maxScale
                stepSize: Displays.scaleStep
                onMoved: value => Displays.setScale(root.selected.name, value)
            }

            Label {
                height: 26
                text: root.selected ? Displays.format(root.selected.scale) + "×" : ""
            }
        }

        Setting {
            visible: root.hasBacklight && root.selected.enabled
            label: "Brightness"

            Slider {
                anchors.verticalCenter: parent.verticalCenter
                width: 200
                value: Brightness.percent
                to: 100
                onMoved: value => Brightness.set(value)
            }

            Label {
                height: 26
                text: Brightness.percent + "%"
            }
        }

        Setting {
            label: "Rotation"

            Repeater {
                model: [["normal", "0°"], ["90", "90°"], ["180", "180°"], ["270", "270°"]]

                Action {
                    required property var modelData

                    text: modelData[1]
                    active: root.selected?.transform === modelData[0]
                    onClicked: Displays.edit(root.selected.name, {
                        transform: modelData[0]
                    })
                }
            }
        }
    }

    Rectangle {
        width: parent.width
        height: 1
        color: Theme.sel
    }

    Item {
        width: parent.width
        height: 26

        Row {
            height: parent.height
            spacing: Theme.pad

            Label {
                height: parent.height
                text: "Night light"
                font.bold: true
            }

            Label {
                height: parent.height
                color: Theme.dim
                text: !root.night.nightAuto ? `${root.night.nightStart} to ${root.night.nightEnd}` : Weather.forecast ? "Sunset to sunrise" : "Sunset to sunrise (no location yet)"
            }
        }

        Toggle {
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            checked: root.night.nightLight
            onToggled: root.night.nightLight = !checked
        }
    }

    NightSetting {
        label: "Schedule"

        Action {
            text: "Sunset to sunrise"
            active: root.night.nightAuto
            onClicked: root.night.nightAuto = true
        }

        Action {
            text: "Custom"
            active: !root.night.nightAuto
            onClicked: root.night.nightAuto = false
        }
    }

    NightSetting {
        visible: root.page && !root.night.nightAuto
        label: "From"

        TimeInput {
            key: "nightStart"
        }

        Label {
            height: 26
            text: "to"
            color: Theme.dim
        }

        TimeInput {
            key: "nightEnd"
        }
    }

    NightSetting {
        label: "Temperature"

        Slider {
            anchors.verticalCenter: parent.verticalCenter
            width: 200
            value: root.night.nightTemperature
            from: 2500
            to: 6000
            stepSize: 100
            onMoved: value => root.night.nightTemperature = Math.round(value)
        }

        Label {
            height: 26
            text: root.night.nightTemperature + " K"
        }
    }

    Label {
        visible: !!Displays.error
        text: Displays.error
        color: Theme.error
    }

    Rectangle {
        width: parent.width
        height: 1
        color: Theme.sel
    }

    Item {
        width: parent.width
        height: 26

        Action {
            text: (Displays.activeProfile || "Profiles") + "  " + (root.choosing === "profile" ? "▴" : "▾")
            active: root.choosing === "profile"
            onClicked: root.choose("profile")
        }

        Row {
            anchors.right: parent.right
            spacing: Theme.pad / 2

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
        spacing: Theme.pad / 2

        Input {
            id: profileName
            width: parent.width - save.width - remove.width - 2 * parent.spacing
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
        maxHeight: 160

        Repeater {
            model: list.visible ? root.choices : []

            Entry {
                required property var modelData
                required property int index

                width: parent.width
                height: 26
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

    component NightSetting: Setting {
        visible: root.page
    }

    component TimeInput: Input {
        required property string key

        anchors.verticalCenter: parent.verticalCenter
        width: 80
        height: 26
        framed: true
        prompt: ""
        text: root.night[key]
        onEditingFinished: {
            if (/^([01]\d|2[0-3]):[0-5]\d$/.test(text))
                root.night[key] = text;
            else
                text = root.night[key];
        }
    }

    component Setting: Row {
        property string label

        visible: root.selected?.enabled ?? false
        spacing: Theme.pad / 2

        Label {
            width: 90
            height: 26
            text: parent.label
            color: Theme.dim
        }
    }
}
