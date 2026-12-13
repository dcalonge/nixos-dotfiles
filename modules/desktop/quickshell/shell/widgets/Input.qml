import QtQuick
import Quickshell
import qs.services

FocusScope {
    id: root

    property string prompt: ""
    property string placeholder: ""
    property bool framed: false
    property bool password: false
    property bool revealable: false
    property bool revealed: false
    property alias text: field.text
    property alias font: field.font

    readonly property real dpr: QsWindow.window?.devicePixelRatio ?? 1
    readonly property bool masked: password && !revealed

    signal accepted
    signal editingFinished

    implicitWidth: 200
    implicitHeight: Theme.px(Theme.row, dpr)

    Rectangle {
        visible: root.framed
        anchors.fill: parent
        color: root.activeFocus ? Theme.hoverFill : Theme.normalFill
        border.color: root.activeFocus ? Theme.accent : Theme.normalBorder
        border.width: 1

        Behavior on color {
            ColorAnimation {
                duration: Theme.animFast
            }
        }

        Behavior on border.color {
            ColorAnimation {
                duration: Theme.animFast
            }
        }
    }

    Label {
        id: promptLabel
        visible: root.prompt !== ""
        x: 10
        height: parent.height
        text: root.prompt
        font.pixelSize: field.font.pixelSize
        color: Theme.dim
    }

    TextInput {
        id: field
        anchors {
            fill: parent
            leftMargin: 10 + (promptLabel.visible ? promptLabel.implicitWidth : 0)
            rightMargin: root.revealable ? revealBtn.width + 10 : 10
        }
        focus: true
        clip: true
        echoMode: root.masked ? TextInput.Password : TextInput.Normal
        passwordCharacter: "\u25CF"
        verticalAlignment: TextInput.AlignVCenter
        renderType: TextInput.NativeRendering
        color: Theme.fg
        selectionColor: Theme.alpha(Theme.accent, 0.35)
        selectedTextColor: Theme.fg
        font.family: Theme.font
        font.pixelSize: Theme.fontSize
        font.letterSpacing: root.masked && text.length > 0 ? 3 : 0
        onAccepted: root.accepted()
        onEditingFinished: root.editingFinished()

        Label {
            height: parent.height
            visible: !field.text
            text: root.placeholder
            font.pixelSize: field.font.pixelSize
            color: Theme.alpha(Theme.fg, 0.45)
        }
    }

    IconButton {
        id: revealBtn
        visible: root.revealable
        anchors {
            right: parent.right
            rightMargin: 4
            verticalCenter: parent.verticalCenter
        }
        size: 24
        fontSize: Theme.fontSubtitle
        icon: root.revealed ? "󰈉" : "󰈈"
        tip: root.revealed ? "Hide password" : "Show password"
        onClicked: root.revealed = !root.revealed
    }
}
