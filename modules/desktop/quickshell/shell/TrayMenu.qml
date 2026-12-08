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
    implicitWidth: 260
    implicitHeight: column.height + 2 * Theme.border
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
            x: Theme.border
            y: Theme.border
            width: parent.width - 2 * Theme.border

            Entry {
                visible: root.stack.length > 1
                width: parent.width
                text: "\uf104  Back"
                selected: hovered
                onClicked: root.stack = root.stack.slice(0, -1)
            }

            Repeater {
                model: opener.children

                Item {
                    id: row

                    required property var modelData

                    width: column.width
                    height: modelData.isSeparator ? 9 : Theme.row

                    Rectangle {
                        visible: row.modelData.isSeparator
                        anchors.centerIn: parent
                        width: parent.width - 2 * Theme.pad
                        height: 1
                        color: Theme.sel
                    }

                    Entry {
                        visible: !row.modelData.isSeparator
                        anchors.fill: parent
                        opacity: row.modelData.enabled ? 1 : 0.5
                        text: root.mark(row.modelData) + row.modelData.text
                        detail: row.modelData.hasChildren ? "\uf105" : ""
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
