pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.services
import qs.widgets

PopupWindow {
    id: root

    property var stack: []
    readonly property var current: stack[stack.length - 1] ?? null

    function show(item, menu) {
        anchor.item = item;
        stack = [menu];
        visible = true;
    }

    function close() {
        visible = false;
        stack = [];
    }

    function mark(entry) {
        if (entry.buttonType === QsMenuButtonType.CheckBox)
            return entry.checkState === Qt.Checked ? "󰄲  " : "󰄱  ";
        if (entry.buttonType === QsMenuButtonType.RadioButton)
            return entry.checkState === Qt.Checked ? "󰐾  " : "󰄯  ";
        return "";
    }

    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    grabFocus: true
    color: "transparent"
    implicitWidth: 250
    implicitHeight: column.height + 2 * Theme.border + 8
    onVisibleChanged: if (!visible)
        stack = []

    QsMenuOpener {
        id: opener
        menu: root.current
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.color: Theme.accent
        border.width: Theme.border

        Column {
            id: column
            x: Theme.border + 4
            y: Theme.border + 4
            width: parent.width - 2 * (Theme.border + 4)
            spacing: 2

            Entry {
                visible: root.stack.length > 1
                width: parent.width
                height: 28
                text: "‹  Back"
                selected: hovered
                onClicked: root.stack = root.stack.slice(0, -1)
            }

            Repeater {
                model: opener.children

                Item {
                    id: row

                    required property var modelData

                    width: column.width
                    height: modelData.isSeparator ? 9 : 28

                    Separator {
                        visible: row.modelData.isSeparator
                        anchors.centerIn: parent
                        width: parent.width - 16
                    }

                    Entry {
                        visible: !row.modelData.isSeparator
                        anchors.fill: parent
                        opacity: row.modelData.enabled ? 1 : 0.45
                        text: root.mark(row.modelData) + row.modelData.text
                        detail: row.modelData.hasChildren ? "›" : ""
                        selected: hovered && row.modelData.enabled
                        onClicked: {
                            if (!row.modelData.enabled)
                                return;
                            if (row.modelData.hasChildren) {
                                root.stack = root.stack.concat([row.modelData]);
                            } else {
                                row.modelData.triggered();
                                root.close();
                            }
                        }
                    }
                }
            }
        }
    }
}
