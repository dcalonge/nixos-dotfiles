pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.services

Column {
    id: root

    property string icon: ""
    property string iconSource: ""
    property string title
    property string meta: ""
    property color iconColor: Theme.fg
    property real iconOpacity: 1.0
    property bool heroVisible: true
    default property alias content: body.data
    property alias actions: actions.data
    property var keys: []
    property bool helping: false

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
        height: visible ? Math.max(Theme.heroIconSlot, heroLabels.implicitHeight, actions.implicitHeight) + 2 * Theme.pad : 0

        Glyph {
            id: heroIcon
            visible: root.iconSource === ""
            x: Theme.pad
            width: Theme.heroIconSlot
            height: Theme.heroIconSlot
            anchors.verticalCenter: parent.verticalCenter
            text: root.icon
            color: root.iconColor
            glyphOpacity: root.iconOpacity
            pixelSize: Theme.fontDisplay
        }

        Item {
            readonly property bool symbolic: String(root.iconSource || "").split("?")[0].endsWith("-symbolic")

            visible: root.iconSource !== ""
            x: Theme.pad
            width: Theme.heroIconSlot
            height: Theme.heroIconSlot
            anchors.verticalCenter: parent.verticalCenter
            opacity: root.iconOpacity

            Image {
                id: heroImg
                anchors.fill: parent
                fillMode: Image.PreserveAspectFit
                sourceSize.width: Math.round(width * Screen.devicePixelRatio)
                sourceSize.height: Math.round(height * Screen.devicePixelRatio)
                source: root.iconSource
                visible: !parent.symbolic
                layer.enabled: parent.symbolic
            }

            Rectangle {
                anchors.fill: heroImg
                color: root.iconColor
                visible: parent.symbolic
                layer.enabled: parent.symbolic
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: heroImg
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }
            }
        }

        Column {
            id: heroLabels
            anchors {
                left: heroIcon.right
                leftMargin: 14
                right: actions.left
                rightMargin: actions.width > 0 ? 12 : Theme.pad
                verticalCenter: parent.verticalCenter
            }
            spacing: 2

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
            anchors {
                right: parent.right
                rightMargin: Theme.pad
                verticalCenter: parent.verticalCenter
            }
            spacing: 8
        }
    }

    Separator {
        visible: root.heroVisible
        x: Theme.pad
        width: parent.width - 2 * Theme.pad
    }

    Column {
        id: body
        visible: !root.helping
        x: Theme.pad
        width: parent.width - 2 * Theme.pad
        topPadding: Theme.pad
        bottomPadding: Theme.pad
        spacing: 12
    }

    Item {
        visible: root.helping
        width: parent.width
        implicitHeight: help.implicitHeight + 2 * Theme.pad

        GridLayout {
            id: help
            x: Theme.pad
            y: Theme.pad
            width: parent.width - 2 * Theme.pad
            columns: 2
            columnSpacing: Theme.pad
            rowSpacing: 6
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
