pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.SystemTray
import qs.services
import qs.widgets

Item {
    id: root

    property var activeItem: null
    property var subStack: []
    property int selected: -1
    property bool loading: false
    property bool settling: false
    property Item tipTarget: null
    property var tipItem: null
    property string tipText: ""

    readonly property real dpr: QsWindow.window?.devicePixelRatio ?? 1
    readonly property real borderPx: Theme.px(Theme.border, dpr)
    readonly property real gapPx: Theme.px(Theme.gapsOut, dpr)
    readonly property var items: SystemTray.items.values.filter(i => i.status !== Status.Passive)
    readonly property bool activeAlive: !activeItem || items.includes(activeItem)
    readonly property int cols: Math.min(4, Math.max(1, items.length))
    readonly property real cellSize: Theme.px(38, dpr)
    readonly property real cellGap: Theme.px(4, dpr)
    readonly property real gridPad: Theme.px(8, dpr)
    readonly property var currentOpener: subStack.length > 0 ? subStack[subStack.length - 1].opener : rootOpener
    readonly property var rawEntries: currentOpener.children?.values ?? []
    readonly property var entries: {
        const out = [];
        for (const e of rawEntries) {
            if (!e)
                continue;
            if (e.isSeparator) {
                if (out.length > 0 && !out[out.length - 1].isSeparator)
                    out.push(e);
            } else {
                out.push(e);
            }
        }
        while (out.length > 0 && out[out.length - 1].isSeparator)
            out.pop();
        return out;
    }

    function mark(entry) {
        if (entry.buttonType === QsMenuButtonType.CheckBox)
            return entry.checkState === Qt.Checked ? "󰄲" : entry.checkState === Qt.PartiallyChecked ? "󰡖" : "󰄱";
        if (entry.buttonType === QsMenuButtonType.RadioButton)
            return entry.checkState === Qt.Checked ? "󰐾" : "󰄯";
        return "";
    }

    function clearSubmenus() {
        settling = false;
        settleTimer.stop();
        const old = subStack;
        subStack = [];
        for (let i = old.length - 1; i >= 0; i--)
            old[i].opener.destroy();
    }

    function clearMenu() {
        scroller.contentY = 0;
        clearSubmenus();
        activeItem = null;
        selected = -1;
        loading = false;
        loadTimer.stop();
    }

    function selectItem(item) {
        if (activeItem === item) {
            clearMenu();
            return;
        }
        scroller.contentY = 0;
        clearSubmenus();
        activeItem = item;
        selected = -1;
        loading = entries.length === 0;
        if (loading)
            loadTimer.restart();
    }

    function step(delta) {
        const list = entries;
        if (!list.length)
            return;
        let i = selected;
        for (let n = 0; n < list.length; n++) {
            i = i < 0 ? (delta > 0 ? 0 : list.length - 1) : (i + delta + list.length) % list.length;
            if (!list[i].isSeparator && list[i].enabled) {
                selected = i;
                return;
            }
        }
    }

    function enterSubmenu(entry) {
        const opener = subOpenerComponent.createObject(root, {
            menu: entry
        });
        if (!opener)
            return;
        scroller.contentY = 0;
        subStack = subStack.concat([{
                opener: opener,
                title: entry.text
            }]);
        selected = -1;
        settling = true;
        settleTimer.restart();
    }

    function activate(entry) {
        if (!entry || entry.isSeparator || !entry.enabled)
            return;
        if (entry.hasChildren) {
            enterSubmenu(entry);
        } else {
            entry.triggered();
            Ui.close();
        }
    }

    function popSubmenu() {
        if (subStack.length === 0) {
            clearMenu();
            return;
        }
        scroller.contentY = 0;
        const next = subStack.slice();
        const top = next.pop();
        subStack = next;
        top.opener.destroy();
        selected = -1;
        settling = true;
        settleTimer.restart();
    }

    function handleKey(event) {
        if (!activeItem)
            return false;
        const [dx, dy] = Theme.direction(event);
        if (dy)
            step(dy);
        else if (dx < 0 || event.key === Qt.Key_Backspace)
            popSubmenu();
        else if (dx > 0 && selected >= 0 && entries[selected]?.hasChildren)
            activate(entries[selected]);
        else if (Theme.activates(event) && selected >= 0)
            activate(entries[selected]);
        else
            return false;
        return true;
    }

    focus: true
    width: Math.max(gridCard.width, menuCard.visible ? menuCard.width : 0)
    height: gridCard.height + (menuCard.visible ? gapPx + menuCard.height : 0)
    Keys.onPressed: event => event.accepted = handleKey(event)

    onItemsChanged: if (items.length === 0)
        Ui.close()

    onActiveAliveChanged: if (!activeAlive)
        clearMenu()

    onEntriesChanged: {
        if (entries.length > 0) {
            loading = false;
            loadTimer.stop();
        }
        if (selected >= entries.length)
            selected = -1;
    }

    Component.onCompleted: if (items.length === 0)
        Ui.close()

    Component.onDestruction: clearSubmenus()

    Component {
        id: subOpenerComponent

        QsMenuOpener {
            onMenuChanged: if (!menu && root.subStack.length > 0)
                root.clearSubmenus()
        }
    }

    Timer {
        id: loadTimer
        interval: 1500
        onTriggered: root.loading = false
    }

    Timer {
        id: settleTimer
        interval: 200
        onTriggered: root.settling = false
    }

    QsMenuOpener {
        id: rootOpener
        menu: root.activeItem?.menu ?? null
    }

    LazyLoader {
        active: root.tipTarget !== null && root.tipText !== "" && root.tipItem !== root.activeItem

        Tooltip {
            target: root.tipTarget
            text: root.tipText
            shown: true
            inPopup: true
        }
    }

    Rectangle {
        id: gridCard

        x: Theme.px((parent.width - width) / 2, root.dpr)
        y: 0
        width: Theme.pxCeil(iconGrid.implicitWidth + 2 * (root.borderPx + root.gridPad), root.dpr)
        height: Theme.pxCeil(iconGrid.implicitHeight + 2 * (root.borderPx + root.gridPad), root.dpr)
        color: Theme.bg
        border.color: Theme.accent
        border.width: Theme.border

        MouseArea {
            anchors.fill: parent
        }

        Grid {
            id: iconGrid

            x: root.borderPx + root.gridPad
            y: root.borderPx + root.gridPad
            columns: root.cols
            spacing: root.cellGap

            Repeater {
                model: root.items

                Rectangle {
                    id: cell

                    required property var modelData
                    readonly property bool isSelected: root.activeItem === modelData
                    readonly property bool symbolic: String(modelData.icon || "").split("?")[0].endsWith("-symbolic")

                    width: root.cellSize
                    height: root.cellSize
                    color: cellArea.pressed ? Theme.alpha(Theme.fg, 0.22)
                        : isSelected ? Theme.selectedFill
                        : cellArea.containsMouse ? Theme.hoverFill : "transparent"
                    border.width: isSelected || cellArea.containsMouse ? 1 : 0
                    border.color: isSelected ? Theme.accent : Theme.hoverBorder

                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.animFast
                        }
                    }

                    Item {
                        x: Theme.px((parent.width - width) / 2, root.dpr)
                        y: Theme.px((parent.height - height) / 2, root.dpr)
                        width: 20
                        height: 20
                        scale: cellArea.pressed ? 0.92 : 1.0

                        Behavior on scale {
                            NumberAnimation {
                                duration: Theme.animNormal
                                easing.type: Easing.Bezier
                                easing.bezierCurve: Theme.easeOut
                            }
                        }

                        Image {
                            id: cellImg

                            readonly property int loadSize: Theme.imageLoadSize(source, 20, root.dpr)

                            anchors.fill: parent
                            fillMode: Image.PreserveAspectFit
                            sourceSize: Qt.size(loadSize, loadSize)
                            source: cell.modelData.icon
                            smooth: true
                            mipmap: true
                            visible: !cell.symbolic
                            layer.enabled: cell.symbolic
                            layer.smooth: true
                            layer.textureSize: Qt.size(Math.max(1, Math.ceil(width * root.dpr)), Math.max(1, Math.ceil(height * root.dpr)))
                        }

                        Rectangle {
                            anchors.fill: cellImg
                            color: cell.isSelected ? Theme.accent : Theme.fg
                            visible: cell.symbolic
                            layer.enabled: cell.symbolic
                            layer.smooth: true
                            layer.textureSize: Qt.size(Math.max(1, Math.ceil(width * root.dpr)), Math.max(1, Math.ceil(height * root.dpr)))
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: cellImg
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1.0
                            }
                        }
                    }

                    MouseArea {
                        id: cellArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onContainsMouseChanged: {
                            const tip = cell.modelData.tooltipTitle || cell.modelData.title || cell.modelData.id || "";
                            if (containsMouse && tip !== "") {
                                root.tipTarget = cell;
                                root.tipItem = cell.modelData;
                                root.tipText = tip;
                            } else if (root.tipTarget === cell) {
                                root.tipTarget = null;
                                root.tipItem = null;
                                root.tipText = "";
                            }
                        }
                        onClicked: mouse => {
                            if (mouse.button === Qt.MiddleButton) {
                                cell.modelData.secondaryActivate();
                                Ui.close();
                            } else if (cell.modelData.hasMenu) {
                                root.selectItem(cell.modelData);
                            } else {
                                cell.modelData.activate();
                                Ui.close();
                            }
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: menuCard

        readonly property real menuPad: Theme.px(6, root.dpr)

        visible: root.activeItem !== null
        x: Theme.px((parent.width - width) / 2, root.dpr)
        y: gridCard.height + root.gapPx
        width: 244
        height: Theme.pxCeil(menuBody.implicitHeight + 2 * (root.borderPx + menuPad), root.dpr)
        color: Theme.bg
        border.color: Theme.accent
        border.width: Theme.border

        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: menuBody

            x: root.borderPx + menuCard.menuPad
            y: root.borderPx + menuCard.menuPad
            width: parent.width - 2 * (root.borderPx + menuCard.menuPad)
            spacing: Theme.px(4, root.dpr)

            Column {
                visible: root.subStack.length > 0
                width: parent.width
                spacing: 4

                Entry {
                    width: parent.width
                    height: 30
                    glyph: "󰅁"
                    iconSize: Theme.fontTitle
                    text: root.subStack.length > 0 ? root.subStack[root.subStack.length - 1].title : ""
                    selected: hovered
                    onClicked: if (!root.settling)
                        root.popSubmenu()
                }

                Separator {
                    x: 6
                    width: parent.width - 12
                }
            }

            Row {
                visible: root.entries.length === 0
                height: 30
                leftPadding: 8
                spacing: 8

                Spinner {
                    visible: root.loading
                    anchors.verticalCenter: parent.verticalCenter
                    running: root.loading
                }

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.loading ? "Loading…" : "No menu items"
                    color: Theme.dim
                    font.pixelSize: Theme.smallSize
                }
            }

            ScrollList {
                id: scroller

                visible: root.entries.length > 0
                maxHeight: 380

                Column {
                    id: listColumn

                    width: parent.width
                    topPadding: 2
                    bottomPadding: 2
                    leftPadding: 2
                    rightPadding: 2
                    spacing: 2

                    Repeater {
                        model: root.entries

                        Item {
                            id: row

                            required property var modelData
                            required property int index

                            width: listColumn.width - 4
                            height: modelData.isSeparator ? 9 : 30

                            Separator {
                                visible: row.modelData.isSeparator
                                anchors.centerIn: parent
                                width: parent.width - 12
                            }

                            Entry {
                                id: entryItem

                                visible: !row.modelData.isSeparator
                                anchors.fill: parent
                                iconSize: 15
                                clickable: row.modelData.enabled
                                opacity: row.modelData.enabled ? 1.0 : 0.45
                                icon: row.modelData.buttonType === QsMenuButtonType.None ? row.modelData.icon : ""
                                glyph: root.mark(row.modelData)
                                text: row.modelData.text
                                active: row.modelData.buttonType !== QsMenuButtonType.None && row.modelData.checkState === Qt.Checked
                                selected: row.modelData.enabled && root.selected === row.index
                                onHoveredChanged: {
                                    if (hovered && row.modelData.enabled)
                                        root.selected = row.index;
                                    else if (!hovered && root.selected === row.index)
                                        root.selected = -1;
                                }
                                onClicked: if (!root.settling)
                                    root.activate(row.modelData)

                                Glyph {
                                    visible: row.modelData.hasChildren
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 14
                                    height: 14
                                    text: "󰅂"
                                    pixelSize: Theme.fontTitle
                                    color: entryItem.selected || entryItem.active ? Theme.accent : Theme.dim
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
