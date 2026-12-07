import QtQuick

// polkit-gnome replacement: asks for the password of a privileged action.
// Closing it (Escape or a click outside) cancels the request.
Column {
    id: root

    required property var flow

    width: Theme.menuWidth
    Component.onDestruction: if (flow && !flow.isCompleted)
        flow.cancelAuthenticationRequest()

    Label {
        width: parent.width
        padding: Theme.pad
        text: root.flow?.message ?? ""
        font.bold: true
        wrapMode: Text.Wrap
    }

    Label {
        width: parent.width
        leftPadding: Theme.pad
        rightPadding: Theme.pad
        bottomPadding: Theme.pad
        text: "as " + (root.flow?.selectedIdentity?.displayName ?? "")
        color: Theme.dim
    }

    Label {
        visible: !!text
        width: parent.width
        leftPadding: Theme.pad
        rightPadding: Theme.pad
        bottomPadding: Theme.pad
        text: root.flow?.supplementaryMessage || (root.flow?.failed ? "Authentication failed, try again" : "")
        color: root.flow?.supplementaryIsError || root.flow?.failed ? Theme.error : Theme.dim
        wrapMode: Text.Wrap
    }

    Input {
        width: parent.width
        focus: true
        prompt: root.flow?.inputPrompt || "password: "
        echoMode: root.flow?.responseVisible ? TextInput.Normal : TextInput.Password
        onAccepted: {
            if (!root.flow?.isResponseRequired)
                return;
            root.flow.submit(text);
            text = "";
        }
    }
}
