import QtQuick
import Quickshell.Io
import qs.services
import qs.widgets

Menu {
    id: root

    placeholder: "Clipboard"
    width: 620
    rowHeight: 44
    maxVisibleRows: 10
    deletable: true

    function reload() {
        listProc.running = true;
    }

    onDeleteItem: item => {
        if (!item?.raw)
            return;
        deleteProc.command = ["bash", "-c", 'printf "%s" "$1" | cliphist delete', "bash", item.raw];
        deleteProc.running = true;
    }

    headerActions: IconButton {
        visible: root.items.length > 0
        icon: "󰩺"
        urgent: true
        tip: "Clear clipboard history"
        onClicked: wipeProc.running = true
    }

    Process {
        id: listProc
        command: ["cliphist", "list"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.items = text.split("\n").filter(line => line).map(line => {
                const preview = line.slice(line.indexOf("\t") + 1);
                const isImage = /^\[\[ binary data/.test(preview);
                return {
                    raw: line,
                    glyph: isImage ? "󰋩" : "󰅍",
                    text: isImage ? preview.replace(/^\[\[\s*|\s*\]\]$/g, "") : preview,
                    detail: isImage ? "Image" : "",
                    act: () => Ui.launch(["bash", "-c", 'printf "%s" "$1" | cliphist decode | wl-copy', "bash", line])
                };
            })
        }
    }

    Process {
        id: deleteProc
        onExited: root.reload()
    }

    Process {
        id: wipeProc
        command: ["cliphist", "wipe"]
        onExited: root.items = []
    }
}
