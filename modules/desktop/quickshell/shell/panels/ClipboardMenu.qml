import QtQuick
import Quickshell.Io
import qs.services
import qs.widgets

Menu {
    id: root

    placeholder: "clipboard"

    Process {
        command: ["cliphist", "list"]
        running: true
        // One "<id>\t<preview>" per line; cliphist decodes the whole line back
        stdout: StdioCollector {
            onStreamFinished: root.items = text.split("\n").filter(line => line).map(line => ({
                        text: line.slice(line.indexOf("\t") + 1),
                        act: () => Ui.launch(["bash", "-c", 'printf "%s" "$1" | cliphist decode | wl-copy', "bash", line])
                    }))
        }
    }
}
