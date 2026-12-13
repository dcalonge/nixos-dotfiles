pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services

Column {
    id: root

    property string icon
    property string title
    property string meta: ""
    property color iconColor: Theme.fg
    property real iconOpacity: 1.0
    property bool heroVisible: true
    default property alias content: body.data
    property alias actions: actions.data
    property var keys: []
    property bool helping: false
    readonly property real dpr: QsWindow.window?.devicePixelRatio ?? 1
    readonly property real padPx: Theme.px(Theme.pad, dpr)

    function toggleHelp() {
        helping = !helping;
        if (helping)
            help.forceActiveFocus();
        else
            root.forceActiveFocus();
    }

    width: 380
    focus: true

    Item {
        visible: root.heroVisible
        width: parent.width
        height: visible ? Theme.pxCeil(Math.max(heroIcon.implicitHeight, heroLabels.implicitHeight, actions.implicitHeight) + 2 * root.padPx, root.dpr) : 0

        Glyph {
            id: heroIcon
            x: root.padPx
            y: Theme.px((parent.height - height) / 2, root.dpr)
            width: Theme.heroIconSlot
            height: Theme.heroIconSlot
            text: root.icon
            color: root.iconColor
            glyphOpacity: root.iconOpacity
            pixelSize: Theme.fontDisplay
        }

        Column {
            id: heroLabels
            anchors {
                left: heroIcon.right
                leftMargin: Theme.px(14, root.dpr)
                right: actions.left
                rightMargin: actions.width > 0 ? Theme.px(12, root.dpr) : root.padPx
            }
            y: Theme.px((parent.height - height) / 2, root.dpr)
            spacing: Theme.px(2, root.dpr)

            Label {
                width: parent.width
                text: root.title
                font.bold: true
                font.pixelSize: Theme.fontTitle
                elide: Text.ElideRight
            }

            Label {
                visible: root.meta !== ""
                width: parent.width
                text: root.meta.toUpperCase()
                color: Theme.dim
                font.pixelSize: Theme.fontCaption
                font.bold: true
                font.letterSpacing: 1.2
                elide: Text.ElideRight
            }
        }

        Row {
            id: actions
            x: Theme.px(parent.width - width - root.padPx, root.dpr)
            y: Theme.px((parent.height - height) / 2, root.dpr)
            spacing: Theme.px(8, root.dpr)
        }
    }

    Separator {
        visible: root.heroVisible
        x: root.padPx
        width: Theme.px(parent.width - 2 * root.padPx, root.dpr)
    }

    Column {
        id: body
        visible: !root.helping
        x: root.padPx
        width: Theme.px(parent.width - 2 * root.padPx, root.dpr)
        topPadding: root.padPx
        bottomPadding: root.padPx
        spacing: Theme.px(12, root.dpr)
    }

    Item {
        visible: root.helping
        width: parent.width
        implicitHeight: Theme.pxCeil(help.implicitHeight + 2 * root.padPx, root.dpr)

        GridLayout {
            id: help
            x: root.padPx
            y: root.padPx
            width: Theme.px(parent.width - 2 * root.padPx, root.dpr)
            columns: 2
            columnSpacing: root.padPx
            rowSpacing: Theme.px(6, root.dpr)
            Keys.onPressed: event => {
                root.toggleHelp();
                event.accepted = true;
            }

            Repeater {
                model: [].concat(...root.keys, ["?", "these keys"], ["Esc", "close"])

                Label {
                    required property string modelData
                    required property int index

                    Layout.fillWidth: index % 2 === 1
                    Layout.alignment: Qt.AlignTop
                    text: modelData
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.smallSize
                    color: index % 2 ? Theme.fg : Theme.accent
                }
            }
        }
    }
}
