pragma Singleton

import Quickshell
import Quickshell.Services.Polkit

// Which popup is open ("" for none; the table is in shell.qml), how to start
// programs, and the polkit agent, whose requests open the "polkit" popup.
Singleton {
    id: root

    property string open: ""
    readonly property var polkitFlow: polkit.flow

    function toggle(name) {
        open = open === name ? "" : name;
    }

    function close() {
        open = "";
    }

    // Runs `command` in its own systemd scope, so restarting Quickshell (a
    // switch, SUPER+SHIFT+b) doesn't take apps, the lock screen or the
    // clipboard with it.
    function launch(command) {
        Quickshell.execDetached(["systemd-run", "--user", "--scope", "--collect", "--quiet"].concat(Array.from(command)));
    }

    PolkitAgent {
        id: polkit
        onAuthenticationRequestStarted: root.open = "polkit"
        onIsActiveChanged: if (!isActive && root.open === "polkit")
            root.close()
    }
}
