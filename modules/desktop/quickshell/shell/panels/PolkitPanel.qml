import QtQuick
import qs.services
import qs.widgets

Panel {
    id: root

    readonly property var flow: Ui.polkitFlow
    readonly property bool hasError: !!(flow?.supplementaryIsError || flow?.failed)
    property int shakeX: 0

    onHasErrorChanged: if (hasError)
        shakeAnim.restart()

    SequentialAnimation {
        id: shakeAnim
        NumberAnimation {
            target: root
            property: "shakeX"
            to: -8
            duration: 45
        }
        NumberAnimation {
            target: root
            property: "shakeX"
            to: 8
            duration: 60
        }
        NumberAnimation {
            target: root
            property: "shakeX"
            to: -5
            duration: 50
        }
        NumberAnimation {
            target: root
            property: "shakeX"
            to: 0
            duration: 45
        }
    }

    icon: "󰌾"
    iconColor: hasError ? Theme.error : Theme.accent
    title: "Authentication required"
    meta: flow?.selectedIdentity ? "as " + flow.selectedIdentity.displayName : "Polkit"
    width: 420
    Component.onCompleted: password.forceActiveFocus()
    Component.onDestruction: if (flow && !flow.isCompleted)
        flow.cancelAuthenticationRequest()

    Label {
        visible: text !== ""
        width: parent.width
        text: (root.flow?.message ?? "").includes("updater-root") ? "Authentication is required to update the system" : (root.flow?.message ?? "")
        font.pixelSize: Theme.fontSize
        wrapMode: Text.Wrap
    }

    Label {
        visible: text !== ""
        width: parent.width
        text: root.flow?.supplementaryMessage || (root.flow?.failed ? "Authentication failed, try again" : "")
        color: root.hasError ? Theme.error : Theme.dim
        font.pixelSize: Theme.smallSize
        wrapMode: Text.Wrap
    }

    Input {
        id: password
        x: root.shakeX
        width: parent.width
        height: 38
        framed: true
        prompt: "󰌾  "
        password: !(root.flow?.responseVisible ?? false)
        revealable: !(root.flow?.responseVisible ?? false)
        placeholder: root.flow?.inputPrompt.replace(/:\s*$/, "") || "Password"
        onAccepted: {
            if (!root.flow?.isResponseRequired)
                return;
            root.flow.submit(text);
            text = "";
        }
    }

    Row {
        anchors.right: parent.right
        spacing: 8

        Action {
            text: "Cancel"
            onClicked: if (root.flow && !root.flow.isCompleted)
                root.flow.cancelAuthenticationRequest()
        }

        Action {
            primary: true
            text: "Authenticate"
            onClicked: password.accepted()
        }
    }
}
