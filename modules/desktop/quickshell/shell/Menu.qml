import QtQuick

// The picker list behind the launcher, clipboard and emoji menus, modelled on
// fuzzel: type to filter, Up/Down or Ctrl+n/p move (wrapping), Enter or click
// runs the item's `act` and closes. Items: { text, search?, act }.
Column {
    id: root

    property var items: []
    property string placeholder
    property int selected: 0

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
        height: Math.min(count, 15) * Theme.row
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.matches

        delegate: Entry {
            required property var modelData
            required property int index

            width: ListView.view.width
            text: modelData.text
            selected: index === root.currentIndex
            onHoveredChanged: if (hovered)
                root.selected = index
            // modelData is a copy without the functions, so run the original item
            onClicked: root.run(root.matches[index])
        }
    }
}
