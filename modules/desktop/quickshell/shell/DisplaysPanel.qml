import QtQuick

Panel {
    id: root

    property string selectedName
    readonly property var selected: Displays.get(selectedName) ?? Displays.enabled[0] ?? null
    property bool choosingMode: false
    property int modeIndex: 0
    // ponytail: only the built-in screen's backlight; external monitors would need DDC/CI (ddcutil)
    readonly property bool hasBacklight: Brightness.available && /^(eDP|LVDS|DSI)-/.test(selected?.name ?? "")

    function modeText(m) {
        return `${m.width}x${m.height} @ ${Number(m.refresh.toFixed(2))} Hz`;
    }

    function sameMode(a, b) {
        return JSON.stringify(a) === JSON.stringify(b);
    }

    function chooseMode(open) {
        choosingMode = open && !!selected?.enabled;
        if (choosingMode)
            modeIndex = Math.max(0, selected.modes.findIndex(m => sameMode(m, selected.mode)));
    }

    function setMode(mode) {
        Displays.edit(selected.name, {
            mode
        });
        chooseMode(false);
    }

    function modeKey(event) {
        const [, dy] = Theme.direction(event);
        if (dy)
            modeIndex = Math.max(0, Math.min(selected.modes.length - 1, modeIndex + dy));
        else if (Theme.activates(event))
            setMode(selected.modes[modeIndex]);
        else if (event.key === Qt.Key_F || event.key === Qt.Key_Escape)
            chooseMode(false);
        else
            return false;
        return true;
    }

    function layoutKey(event) {
        const name = selected?.name;
        const [dx, dy] = Theme.direction(event);
        const grid = event.modifiers & Qt.ShiftModifier ? 320 : 32;
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)
            selectedName = Theme.pick(Displays.outputs, selected, event.key === Qt.Key_Tab ? 1 : -1)?.name ?? "";
        else if (!name)
            return false;
        else if ((dx || dy) && selected.enabled)
            Displays.move(name, selected.x + dx * grid, selected.y + dy * grid, false);
        else if (event.key === Qt.Key_F)
            chooseMode(true);
        else if (event.key === Qt.Key_BracketLeft || event.key === Qt.Key_BracketRight)
            Displays.setScale(name, selected.scale + (event.key === Qt.Key_BracketLeft ? -1 : 1) * Displays.scaleStep);
        else if (event.key === Qt.Key_T)
            Displays.rotate(name);
        else if (hasBacklight && (event.key === Qt.Key_Minus || event.key === Qt.Key_Equal || event.key === Qt.Key_Plus))
            Brightness.change(event.key === Qt.Key_Minus ? -1 : 1);
        else if (Theme.activates(event))
            Displays.toggle(name);
        else if (event.key === Qt.Key_A)
            Displays.apply();
        else if (event.key === Qt.Key_Z)
            Displays.revert();
        else if (event.key === Qt.Key_R && event.modifiers & Qt.ControlModifier)
            Displays.reload();
        else
            return false;
        return true;
    }

    icon: "󰍹"
    title: "Displays"
    width: 460
    keys: [["Tab / Shift+Tab", "next / previous output"], ["←↓↑→ / h j k l", "move it (Shift: 10×)"], ["f", "modes (↑↓, Enter)"], ["[ ]", "scale"], ["t", "rotate"], ["- +", "brightness (built-in screen)"], ["Space / Enter", "on/off"], ["a", "apply"], ["z", "revert"], ["Ctrl+R", "reload"]]
    Keys.onPressed: event => event.accepted = choosingMode ? modeKey(event) : layoutKey(event)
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
                    color: screen.isSelected ? Theme.accent : Theme.bg
                    border.color: screen.isSelected ? Theme.accent : Theme.dim
                    border.width: 1
                }

                Column {
                    anchors.centerIn: parent

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: screen.modelData.name
                        font.bold: true
                        color: screen.isSelected ? Theme.bg : Theme.fg
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: screen.modelData.mode.width + "x" + screen.modelData.mode.height
                        color: screen.isSelected ? Theme.bg : Theme.dim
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
                text: root.selected ? root.modeText(root.selected.mode) + "  " + (root.choosingMode ? "▴" : "▾") : ""
                active: root.choosingMode
                onClicked: root.chooseMode(!root.choosingMode)
            }
        }

        ScrollList {
            id: modeList
            visible: root.choosingMode
            maxHeight: 160

            Repeater {
                model: root.selected?.modes ?? []

                Entry {
                    required property var modelData
                    required property int index

                    width: parent.width
                    height: 26
                    text: root.modeText(modelData)
                    detail: root.sameMode(modelData, root.selected.mode) ? "󰄬" : ""
                    selected: index === root.modeIndex
                    onHoveredChanged: if (hovered)
                        root.modeIndex = index
                    onSelectedChanged: if (selected)
                        modeList.ensureVisible(this)
                    onClicked: root.setMode(modelData)
                }
            }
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

        Row {
            spacing: Theme.pad / 2

            Repeater {
                model: Displays.profiles

                Action {
                    required property var modelData

                    text: modelData.name
                    active: modelData.is_active
                    onClicked: Displays.applyProfile(modelData.name)
                }
            }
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
