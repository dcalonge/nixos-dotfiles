pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.widgets

Menu {
    id: root

    property var emoji: []
    property var glyphs: []

    function entry(symbol, name) {
        return {
            text: symbol + " " + name,
            act: () => Ui.launch(["wl-copy", symbol])
        };
    }

    placeholder: "copy symbol"
    width: 420
    fontSize: 15
    rowHeight: 40
    iconSize: 20
    items: emoji.concat(glyphs)

    Download {
        url: "https://unicode.org/Public/emoji/latest/emoji-test.txt"
        onLoaded: root.emoji = text().split("\n").map(line => line.match(/; fully-qualified +# (\S+) E\S+ (.+)/)).filter(m => m).map(m => root.entry(m[1], m[2]))
    }

    Download {
        url: "https://raw.githubusercontent.com/ryanoasis/nerd-fonts/v3.5.0/glyphnames.json"
        onLoaded: root.glyphs = Object.entries(JSON.parse(text())).filter(([name]) => name !== "METADATA").map(([name, glyph]) => root.entry(glyph.char, name))
    }

    component Download: FileView {
        id: file

        required property string url
        readonly property Process fetch: Process {
            command: ["curl", "-sfL", "--create-dirs", "--remove-on-error", "-o", file.path, file.url]
            onExited: code => {
                if (code === 0)
                    file.reload();
            }
        }

        path: Quickshell.cachePath(url.split("/").pop())
        onLoadFailed: fetch.running = true
    }
}
