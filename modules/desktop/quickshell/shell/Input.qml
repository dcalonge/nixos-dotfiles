import QtQuick

// A fuzzel-style input line: accent prompt, dim placeholder. `framed` boxes
// it, for fields inside panels.
TextInput {
    id: root

    property string prompt: "> "
    property string placeholder
    property bool framed

    height: Theme.row
    leftPadding: Theme.pad + promptLabel.implicitWidth
    rightPadding: Theme.pad
    verticalAlignment: TextInput.AlignVCenter
    clip: true
    color: Theme.fg
    selectionColor: Theme.sel
    selectedTextColor: Theme.fg
    font.family: Theme.font
    font.pixelSize: Theme.fontSize

    Rectangle {
        visible: root.framed
        anchors.fill: parent
        color: "transparent"
        border.color: root.activeFocus ? Theme.accent : Theme.sel
        border.width: 1
    }

    Label {
        id: promptLabel
        x: Theme.pad
        height: parent.height
        text: root.prompt
        color: Theme.accent
    }

    Label {
        x: root.leftPadding
        height: parent.height
        visible: !root.text
        text: root.placeholder
        color: Theme.dim
    }
}
