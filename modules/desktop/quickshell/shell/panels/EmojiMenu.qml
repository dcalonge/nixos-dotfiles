pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.widgets

Column {
    id: root

    property var emoji: []
    property var glyphs: []
    property int selected: 0

    readonly property int columns: 8
    readonly property int cellSize: Theme.scale(48)
    readonly property var allItems: emoji.concat(glyphs)
    readonly property var matches: {
        const q = searchInput.text.trim().toLowerCase();
        if (!q)
            return allItems.slice(0, 600);
        const words = q.split(/\s+/).filter(w => w);
        const out = [];
        for (let i = 0; i < allItems.length && out.length < 400; i++) {
            const item = allItems[i];
            if (words.every(w => item.search.includes(w)))
                out.push(item);
        }
        return out;
    }
    readonly property int currentIndex: matches.length ? Math.min(selected, matches.length - 1) : -1
    readonly property var current: currentIndex >= 0 ? matches[currentIndex] : null

    function entry(symbol, name, kind) {
        return {
            symbol,
            name,
            kind,
            search: (name + " " + kind).toLowerCase()
        };
    }

    function pick(item) {
        if (!item)
            return;
        Theme.copyText(item.symbol);
        Ui.close();
    }

    function move(delta) {
        if (!matches.length)
            return;
        selected = Theme.clamp(selected + delta, 0, matches.length - 1);
        grid.positionViewAtIndex(currentIndex, GridView.Contain);
    }

    width: columns * cellSize + 32
    padding: 16
    spacing: 10

    Item {
        width: parent.width - 2 * parent.padding
        height: 36

        Input {
            id: searchInput
            anchors {
                left: parent.left
                right: clearBtn.left
                rightMargin: clearBtn.visible ? 6 : 0
                verticalCenter: parent.verticalCenter
            }
            height: 36
            font.pixelSize: Theme.fontHeading
            focus: true
            placeholder: "Search emoji & icons…"
            onTextChanged: root.selected = 0
            onAccepted: root.pick(root.current)
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape && text.length > 0) {
                    text = "";
                    event.accepted = true;
                    return;
                }
                if (event.key === Qt.Key_Left)
                    root.move(-1);
                else if (event.key === Qt.Key_Right)
                    root.move(1);
                else if (event.key === Qt.Key_Up)
                    root.move(-root.columns);
                else if (event.key === Qt.Key_Down)
                    root.move(root.columns);
                else if (event.key === Qt.Key_PageUp)
                    root.move(-root.columns * 5);
                else if (event.key === Qt.Key_PageDown)
                    root.move(root.columns * 5);
                else
                    return;
                event.accepted = true;
            }
        }

        IconButton {
            id: clearBtn
            visible: searchInput.text.length > 0
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            icon: "✕"
            fontSize: Theme.smallSize
            tip: "Clear"
            onClicked: searchInput.text = ""
        }
    }

    Separator {
        width: parent.width - 2 * parent.padding
    }

    GridView {
        id: grid
        width: root.columns * root.cellSize
        height: 7 * root.cellSize
        cellWidth: root.cellSize
        cellHeight: root.cellSize
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.matches

        Label {
            visible: grid.count === 0
            anchors.centerIn: parent
            text: root.allItems.length === 0 ? "Loading symbols…" : "No matches"
            color: Theme.dim
            font.pixelSize: Theme.fontSubtitle
        }

        delegate: Item {
            id: cell

            required property var modelData
            required property int index
            readonly property bool selected: index === root.currentIndex

            width: grid.cellWidth
            height: grid.cellHeight

            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                color: cell.selected ? Theme.selectedFill : cellArea.containsMouse ? Theme.hoverFill : "transparent"
                border.width: cell.selected ? 1 : 0
                border.color: Theme.accent

                Label {
                    anchors.centerIn: parent
                    text: cell.modelData.symbol
                    font.pixelSize: Theme.scaleText(22)
                    color: cell.selected ? Theme.accent : Theme.fg
                }

                MouseArea {
                    id: cellArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.selected = cell.index
                    onClicked: root.pick(cell.modelData)
                }
            }
        }
    }

    Separator {
        width: parent.width - 2 * parent.padding
    }

    Item {
        width: parent.width - 2 * parent.padding
        height: 22

        Label {
            anchors {
                left: parent.left
                right: kindLabel.left
                rightMargin: 8
                verticalCenter: parent.verticalCenter
            }
            text: root.current ? root.current.symbol + "  " + root.current.name : ""
            elide: Text.ElideRight
            font.pixelSize: Theme.smallSize
        }

        Label {
            id: kindLabel
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            text: root.current ? root.current.kind.toUpperCase() : ""
            color: Theme.dim
            font.pixelSize: Theme.fontCaption
            font.bold: true
            font.letterSpacing: 1
        }
    }

    Download {
        url: "https://unicode.org/Public/emoji/latest/emoji-test.txt"
        onLoaded: root.emoji = text().split("\n").map(line => line.match(/; fully-qualified +# (\S+) E\S+ (.+)/)).filter(m => m).map(m => root.entry(m[1], m[2], "emoji"))
    }

    Download {
        url: "https://raw.githubusercontent.com/ryanoasis/nerd-fonts/v3.5.0/glyphnames.json"
        onLoaded: {
            try {
                root.glyphs = Object.entries(JSON.parse(text())).filter(([name]) => name !== "METADATA").map(([name, glyph]) => root.entry(glyph.char, name, "icon"));
            } catch (e) {
                root.glyphs = [];
            }
        }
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
