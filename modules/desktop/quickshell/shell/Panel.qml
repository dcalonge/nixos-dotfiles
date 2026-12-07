import QtQuick

// Frame content for the dropdown panels: a header (icon, title, and any
// controls in `actions`) over a padded body. Panels take the keyboard focus;
// `?` swaps the body for the list in `keys`, and any key brings it back.
Column {
    id: root

    property string icon
    property string title
    default property alias content: body.data
    property alias actions: actions.data
    property var keys: [] // [[key, what it does], ...]
    property bool helping: false

    function toggleHelp() {
        helping = !helping;
        if (helping)
            help.forceActiveFocus();
        else
            root.forceActiveFocus();
    }

    width: Theme.panelWidth
    focus: true

    Item {
        width: parent.width
        height: 40

        Label {
            x: Theme.pad
            height: parent.height
            text: root.icon + "  " + root.title
            font.bold: true
        }

        Row {
            id: actions
            anchors {
                right: parent.right
                rightMargin: Theme.pad
                verticalCenter: parent.verticalCenter
            }
            spacing: Theme.pad / 2
        }
    }

    Rectangle {
        width: parent.width
        height: 1
        color: Theme.sel
    }

    Column {
        id: body
        visible: !root.helping
        x: Theme.pad
        width: parent.width - 2 * Theme.pad
        topPadding: Theme.pad
        bottomPadding: Theme.pad
        spacing: Theme.pad / 2
    }

    Grid {
        id: help
        visible: root.helping
        x: Theme.pad
        topPadding: Theme.pad
        bottomPadding: Theme.pad
        columns: 2
        columnSpacing: Theme.pad
        rowSpacing: 4
        Keys.onPressed: event => {
            root.toggleHelp();
            event.accepted = true;
        }

        Repeater {
            // Qt's JavaScript has no Array.flat
            model: [].concat(...root.keys, ["?", "these keys"], ["Esc", "close"])

            Label {
                required property string modelData
                required property int index

                text: modelData
                color: index % 2 ? Theme.fg : Theme.accent
            }
        }
    }
}
