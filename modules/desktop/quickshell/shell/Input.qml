import QtQuick

// A fuzzel-style input line: accent prompt, dim placeholder.
TextInput {
    id: root

    property string prompt: "> "
    property string placeholder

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
