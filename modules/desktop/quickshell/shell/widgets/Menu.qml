pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.services

Column {
    id: root

    property var items: []
    property string placeholder: "Search"
    property int selected: 0
    property int fontSize: Theme.fontTitle
    property int rowHeight: 46
    property int iconSize: 22
    property int maxVisibleRows: 10
    property bool deletable: false
    property alias headerActions: headerExtra.data
    readonly property real dpr: QsWindow.window?.devicePixelRatio ?? 1
    readonly property real rowPx: Theme.px(rowHeight, dpr)
    readonly property real gapPx: Theme.px(3, dpr)

    signal deleteItem(var item)

    readonly property var matches: {
        const query = input.text.trim().toLowerCase();
        if (!query)
            return items;
        const words = query.split(/\s+/).filter(w => w);
        return items.filter(item => {
            const haystack = (item.search ?? item.text).toLowerCase();
            return words.every(w => haystack.includes(w));
        }).sort((a, b) => score(a, query) - score(b, query));
    }
    readonly property int currentIndex: matches.length ? Math.min(selected, matches.length - 1) : -1

    function score(item, query) {
        const name = (item.text ?? "").toLowerCase();
        if (name === query)
            return 0;
        if (name.startsWith(query))
            return 1;
        if (name.includes(" " + query) || name.includes("-" + query))
            return 2;
        if (name.includes(query))
            return 3;
        return 4;
    }

    function run(item) {
        if (!item)
            return;
        item.act();
        Ui.close();
    }

    function select(index) {
        if (!matches.length)
            return;
        selected = (index + matches.length) % matches.length;
        list.positionViewAtIndex(currentIndex, ListView.Contain);
    }

    width: 460
    padding: 16
    spacing: 10

    Item {
        width: parent.width - 2 * parent.padding
        height: 36

        Input {
            id: input
            anchors {
                left: parent.left
                right: headerExtra.left
                rightMargin: headerExtra.width > 0 ? 8 : 0
                verticalCenter: parent.verticalCenter
            }
            height: 36
            font.pixelSize: Theme.fontHeading
            focus: true
            placeholder: root.placeholder + "…"
            onTextChanged: root.selected = 0
            onAccepted: root.run(root.matches[root.currentIndex])
            Keys.onPressed: event => {
                const ctrl = event.modifiers & Qt.ControlModifier;
                if (event.key === Qt.Key_Escape) {
                    if (input.text.length > 0) {
                        input.text = "";
                        event.accepted = true;
                    }
                    return;
                }
                if (event.key === Qt.Key_Delete && root.deletable && root.currentIndex >= 0) {
                    root.deleteItem(root.matches[root.currentIndex]);
                    event.accepted = true;
                    return;
                }
                if (!root.matches.length)
                    return;
                if (event.key === Qt.Key_Down || (ctrl && event.key === Qt.Key_N))
                    root.select(root.selected + 1);
                else if (event.key === Qt.Key_Up || (ctrl && event.key === Qt.Key_P))
                    root.select(root.selected - 1);
                else if (event.key === Qt.Key_PageDown)
                    root.select(Math.min(root.matches.length - 1, root.selected + 6));
                else if (event.key === Qt.Key_PageUp)
                    root.select(Math.max(0, root.selected - 6));
                else
                    return;
                event.accepted = true;
            }
        }

        Row {
            id: headerExtra
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            spacing: 4

            IconButton {
                visible: input.text.length > 0
                icon: "✕"
                fontSize: Theme.smallSize
                tip: "Clear"
                onClicked: input.text = ""
            }
        }
    }

    Separator {
        width: parent.width - 2 * parent.padding
    }

    ListView {
        id: list
        width: parent.width - 2 * parent.padding
        height: Theme.pxCeil(Math.max(root.rowPx, Math.min(count, root.maxVisibleRows) * (root.rowPx + spacing) - (count > 0 ? spacing : 0)), root.dpr)
        spacing: root.gapPx
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.matches

        Label {
            visible: list.count === 0
            anchors.centerIn: parent
            text: input.text ? "No matches" : "Empty"
            color: Theme.dim
            font.pixelSize: Theme.fontSubtitle
        }

        delegate: Entry {
            id: row

            required property var modelData
            required property int index

            width: ListView.view.width
            height: root.rowPx
            fontSize: root.fontSize
            iconSize: root.iconSize
            text: modelData.text
            subtitle: modelData.subtitle ?? ""
            icon: modelData.icon ?? ""
            glyph: modelData.glyph ?? ""
            detail: modelData.detail ?? ""
            selected: index === root.currentIndex
            onHoveredChanged: if (hovered)
                root.selected = index
            onClicked: root.run(root.matches[index])

            IconButton {
                visible: root.deletable && (row.selected || row.hovered)
                icon: "󰅙"
                urgent: true
                size: 24
                fontSize: Theme.fontSubtitle
                tip: "Remove"
                onClicked: root.deleteItem(root.matches[row.index])
            }
        }
    }
}
