pragma Singleton

import Quickshell
import Quickshell.Services.Polkit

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

    // Own systemd scope, so restarting Quickshell doesn't kill what it started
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
