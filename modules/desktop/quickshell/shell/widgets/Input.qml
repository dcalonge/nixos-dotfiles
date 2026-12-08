import QtQuick
import qs.services

FocusScope {
    id: root

    property string prompt: "> "
    property string placeholder
    property bool framed
    property alias text: field.text
    property alias echoMode: field.echoMode
    property alias readOnly: field.readOnly
    property alias font: field.font

    signal accepted
    signal editingFinished

    implicitWidth: 200
    implicitHeight: Theme.row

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
        font.pixelSize: field.font.pixelSize
        color: Theme.accent
    }

    TextInput {
        id: field
        anchors {
            fill: parent
            leftMargin: Theme.pad + promptLabel.implicitWidth
            rightMargin: Theme.pad
        }
        focus: true
        clip: true
        verticalAlignment: TextInput.AlignVCenter
        renderType: TextInput.NativeRendering
        color: Theme.fg
        selectionColor: Theme.sel
        selectedTextColor: Theme.fg
        font.family: Theme.font
        font.pixelSize: Theme.fontSize
        onAccepted: root.accepted()
        onEditingFinished: root.editingFinished()

        Label {
            height: parent.height
            visible: !field.text
            text: root.placeholder
            font.pixelSize: field.font.pixelSize
            color: Theme.dim
        }
    }
}
