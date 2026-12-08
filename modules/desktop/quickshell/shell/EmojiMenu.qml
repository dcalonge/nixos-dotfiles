import QtQuick
import Quickshell
import Quickshell.Io

Menu {
    id: root

    placeholder: "copy symbol"
    width: 420
    fontSize: 15
    rowHeight: 40
    iconSize: 20

    // Built by quickshell.nix: "<symbol> <name>" per line
    FileView {
        path: Quickshell.env("QS_SYMBOLS")
        onLoaded: root.items = text().split("\n").filter(line => line).map(line => ({
                    text: line,
                    act: () => Ui.launch(["wl-copy", line.slice(0, line.indexOf(" "))])
                }))
    }
}
