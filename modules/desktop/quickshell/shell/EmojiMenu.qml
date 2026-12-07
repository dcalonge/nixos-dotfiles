import QtQuick
import Quickshell
import Quickshell.Io

// Emoji and Nerd Font symbols; picking one copies it.
Menu {
    id: root

    placeholder: "copy symbol"

    // Built by quickshell.nix: "<symbol> <name>" per line
    FileView {
        path: Quickshell.env("QS_SYMBOLS")
        onLoaded: root.items = text().split("\n").filter(line => line).map(line => ({
                    text: line,
                    act: () => Ui.launch(["wl-copy", line.slice(0, line.indexOf(" "))])
                }))
    }
}
