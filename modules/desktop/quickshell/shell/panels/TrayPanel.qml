pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs.services
import qs.widgets

Panel {
    id: root

    property var subStack: []
    property int selected: -1
    property bool loading: true
    property bool settling: false

    readonly property var item: Ui.trayItem
    readonly property bool itemAlive: !!item && SystemTray.items.values.includes(item)
    readonly property string appTitle: item?.tooltipTitle || item?.title || item?.id || "Tray"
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

    function reset() {
        scroller.contentY = 0;
        clearSubmenus();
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
        if (subStack.length === 0)
            return;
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

    icon: "󰀻"
    iconSource: item?.icon ?? ""
    title: subStack.length > 0 ? subStack[subStack.length - 1].title : appTitle
    meta: subStack.length > 0 ? [appTitle].concat(subStack.slice(0, -1).map(s => s.title)).join(" · ") : "System tray"
    width: 360
    keys: [["↑↓ / j k", "navigate"], ["Enter / Space", "activate"], ["→ / l", "open submenu"], ["← / h / Backspace", "back"]]
    Keys.onPressed: event => event.accepted = handleKey(event)

    onItemAliveChanged: if (!itemAlive)
        Ui.close()

    onItemChanged: reset()

    onEntriesChanged: {
        if (entries.length > 0) {
            loading = false;
            loadTimer.stop();
        }
        if (selected >= entries.length)
            selected = -1;
    }

    Component.onCompleted: {
        if (!itemAlive)
            Ui.close();
        else
            reset();
    }

    Component.onDestruction: clearSubmenus()

    actions: [
        Spinner {
            anchors.verticalCenter: parent.verticalCenter
            running: root.loading
        },
        IconButton {
            visible: root.subStack.length > 0
            anchors.verticalCenter: parent.verticalCenter
            icon: "󰅁"
            tip: "Back"
            onClicked: if (!root.settling)
                root.popSubmenu()
        }
    ]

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
        menu: root.item?.menu ?? null
    }

    Label {
        visible: root.entries.length === 0
        text: root.loading ? "Loading menu…" : "No menu items"
        color: Theme.dim
        font.pixelSize: Theme.smallSize
    }

    ScrollList {
        id: scroller
        visible: root.entries.length > 0
        maxHeight: 420

        Column {
            id: listColumn
            width: parent.width
            spacing: 2

            Repeater {
                model: root.entries

                Item {
                    id: row

                    required property var modelData
                    required property int index

                    width: listColumn.width
                    height: modelData.isSeparator ? 11 : entryItem.implicitHeight

                    Separator {
                        visible: row.modelData.isSeparator
                        anchors.centerIn: parent
                        width: parent.width - 12
                    }

                    Entry {
                        id: entryItem

                        visible: !row.modelData.isSeparator
                        width: parent.width
                        clickable: row.modelData.enabled
                        opacity: row.modelData.enabled ? 1.0 : 0.45
                        icon: row.modelData.buttonType === QsMenuButtonType.None ? row.modelData.icon : ""
                        glyph: root.mark(row.modelData)
                        text: row.modelData.text
                        active: row.modelData.buttonType !== QsMenuButtonType.None && row.modelData.checkState === Qt.Checked
                        selected: row.modelData.enabled && root.selected === row.index
                        onHoveredChanged: if (hovered && row.modelData.enabled)
                            root.selected = row.index
                        onClicked: if (!root.settling)
                            root.activate(row.modelData)

                        Glyph {
                            visible: row.modelData.hasChildren
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16
                            height: 16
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
