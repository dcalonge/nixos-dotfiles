pragma ComponentBehavior: Bound

import QtQuick
import qs.services

Column {
    id: root

    property var items: []
    property string placeholder
    property int selected: 0
    property int fontSize: Theme.fontSize
    property int rowHeight: Theme.row
    property int iconSize: 16

    readonly property var matches: {
        const words = input.text.toLowerCase().split(" ").filter(w => w);
        return items.filter(item => {
            const haystack = (item.search ?? item.text).toLowerCase();
            return words.every(w => haystack.includes(w));
        });
    }
    readonly property int currentIndex: Math.min(selected, matches.length - 1)

    function run(item) {
        if (!item)
            return;
        item.act();
        Ui.close();
    }

    function select(index) {
        selected = (index + matches.length) % matches.length;
        list.positionViewAtIndex(currentIndex, ListView.Contain);
    }

    width: Theme.menuWidth

    Input {
        id: input
        width: parent.width
        height: root.rowHeight
        font.pixelSize: root.fontSize
        focus: true
        placeholder: root.placeholder
        onTextChanged: root.selected = 0
        onAccepted: root.run(root.matches[root.currentIndex])
        Keys.onPressed: event => {
            const ctrl = event.modifiers & Qt.ControlModifier;
            if (!root.matches.length)
                return;
            if (event.key === Qt.Key_Down || ctrl && event.key === Qt.Key_N)
                root.select(root.selected + 1);
            else if (event.key === Qt.Key_Up || ctrl && event.key === Qt.Key_P)
                root.select(root.selected - 1);
            else
                return;
            event.accepted = true;
        }
    }

    ListView {
        id: list
        width: parent.width
        height: Math.min(count, 15) * root.rowHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.matches

        delegate: Entry {
            required property var modelData
            required property int index

            width: ListView.view.width
            height: root.rowHeight
            fontSize: root.fontSize
            iconSize: root.iconSize
            text: modelData.text
            icon: modelData.icon ?? ""
            selected: index === root.currentIndex
            onHoveredChanged: if (hovered)
                root.selected = index
            // modelData is a copy without the functions, so run the original item
            onClicked: root.run(root.matches[index])
        }
    }
}
