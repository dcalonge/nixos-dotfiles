import QtQuick

// The list behind every popup, modelled on fuzzel. Type to filter; Up/Down or
// Ctrl+n/p move (wrapping); Enter or click runs item.act; Shift+Enter or
// right-click runs item.alt; Left/Right or scroll run item.adjust.
// Items: { text, detail?, value?, image?, search?, act?, alt?, adjust? }.
Row {
    id: root

    property var items: []
    property string placeholder
    property bool closeOnPick: true
    property int selected: 0
    property alias input: input

    readonly property var matches: {
        const words = input.text.toLowerCase().split(" ").filter(w => w);
        return items.filter(item => {
            const haystack = (item.search ?? item.text).toLowerCase();
            return words.every(w => haystack.includes(w));
        });
    }
    readonly property int currentIndex: Math.min(selected, matches.length - 1)
    readonly property var current: matches[currentIndex] ?? null

    function run(item, action, arg) {
        if (!item?.[action])
            return;
        item[action](arg);
        if (action === "act" && closeOnPick)
            Ui.close();
    }

    function select(index) {
        selected = (index + matches.length) % matches.length;
        list.positionViewAtIndex(currentIndex, ListView.Contain);
    }

    Column {
        id: column
        width: Theme.menuWidth

        Input {
            id: input
            width: parent.width
            focus: true
            placeholder: root.placeholder
            onTextChanged: root.selected = 0
            Keys.onPressed: event => {
                const ctrl = event.modifiers & Qt.ControlModifier;
                const horizontal = event.key === Qt.Key_Left || event.key === Qt.Key_Right;
                if (!root.matches.length)
                    return;
                if (event.key === Qt.Key_Down || ctrl && event.key === Qt.Key_N)
                    root.select(root.selected + 1);
                else if (event.key === Qt.Key_Up || ctrl && event.key === Qt.Key_P)
                    root.select(root.selected - 1);
                else if (horizontal && root.current?.adjust)
                    root.run(root.current, "adjust", event.key === Qt.Key_Right ? 1 : -1);
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                    root.run(root.current, event.modifiers & Qt.ShiftModifier ? "alt" : "act");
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
                detail: modelData.detail ?? ""
                value: modelData.value ?? -1
                selected: index === root.currentIndex
                onHoveredChanged: if (hovered)
                    root.selected = index
                // modelData is a copy without the functions, so run the original item
                onClicked: mouse => root.run(root.matches[index], mouse.button === Qt.RightButton ? "alt" : "act")
                onScrolled: step => root.run(root.matches[index], "adjust", step)
            }
        }
    }

    Image {
        visible: !!root.current?.image
        width: 400
        height: column.height
        source: root.current?.image ? "file://" + root.current.image : ""
        sourceSize.width: width
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
}
