pragma Singleton

import Quickshell

// Which popup is open ("" for none); see the components in shell.qml.
Singleton {
    property string open: ""

    function toggle(name) {
        open = open === name ? "" : name;
    }

    function close() {
        open = "";
    }
}
