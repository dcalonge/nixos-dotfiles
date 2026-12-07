import QtQuick

// polkit-gnome replacement: asks for the password of a privileged action.
// Closing it (Escape or a click outside) cancels the request.
Panel {
    id: root

    readonly property var flow: Ui.polkitFlow

    icon: "󰌾"
    title: "Authentication required"
    width: Theme.menuWidth
    Component.onCompleted: password.forceActiveFocus()
    Component.onDestruction: if (flow && !flow.isCompleted)
        flow.cancelAuthenticationRequest()

    Label {
        width: parent.width
        text: root.flow?.message ?? ""
        wrapMode: Text.Wrap
    }

    Label {
        visible: !!root.flow?.selectedIdentity
        width: parent.width
        text: "as " + (root.flow?.selectedIdentity?.displayName ?? "")
        color: Theme.dim
    }

    Label {
        visible: !!text
        width: parent.width
        text: root.flow?.supplementaryMessage || (root.flow?.failed ? "Authentication failed, try again" : "")
        color: root.flow?.supplementaryIsError || root.flow?.failed ? Theme.error : Theme.dim
        wrapMode: Text.Wrap
    }

    Input {
        id: password
        width: parent.width
        framed: true
        prompt: "󰌾  "
        placeholder: root.flow?.inputPrompt.replace(/:\s*$/, "") || "Password"
        echoMode: root.flow?.responseVisible ? TextInput.Normal : TextInput.Password
        onAccepted: {
            if (!root.flow?.isResponseRequired)
                return;
            root.flow.submit(text);
            text = "";
        }
    }
}
