import QtQuick
import Qt.labs.folderlistmodel

// Thumbnails of ~/Pictures/walls. Click one, or move with arrows or hjkl and
// press Enter; d fetches the daily image, r picks a random one.
Panel {
    id: root

    readonly property int columns: 3

    function random() {
        if (walls.count)
            Wallpaper.set(walls.get(Math.floor(Math.random() * walls.count), "filePath"));
    }

    icon: "󰸉"
    title: "Wallpaper"
    keys: [["←↓↑→ / h j k l", "move"], ["Enter / Space", "set"], ["d", "daily image"], ["r", "random"]]
    Keys.onPressed: event => event.accepted = handleKey(event)

    function handleKey(event) {
        const [dx, dy] = Theme.direction(event);
        if (dx || dy) {
            grid.currentIndex = Math.max(0, Math.min(walls.count - 1, grid.currentIndex + dx + dy * columns));
            grid.positionViewAtIndex(grid.currentIndex, GridView.Contain);
        }
        else if (Theme.activates(event))
            Wallpaper.set(walls.get(grid.currentIndex, "filePath"));
        else if (event.key === Qt.Key_D)
            Wallpaper.fetchDaily();
        else if (event.key === Qt.Key_R)
            random();
        else
            return false;
        return true;
    }
    width: 540
    actions: [
        Action {
            text: "Daily"
            onClicked: Wallpaper.fetchDaily()
        },
        Action {
            text: "Random"
            onClicked: root.random()
        }
    ]

    FolderListModel {
        id: walls
        folder: "file://" + Wallpaper.dir
        nameFilters: ["*.jpg", "*.jpeg", "*.png"]
        caseSensitive: false
        showDirs: false
    }

    GridView {
        id: grid
        width: parent.width
        height: Math.min(3, Math.ceil(count / root.columns)) * cellHeight // 3 rows at most
        cellWidth: width / root.columns
        cellHeight: Math.round(cellWidth * 0.625)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: walls

        delegate: Item {
            id: thumb

            required property string filePath
            required property int index
            readonly property bool current: Wallpaper.current === filePath

            width: grid.cellWidth
            height: grid.cellHeight

            Image {
                anchors.fill: parent
                anchors.margins: 4
                source: "file://" + thumb.filePath
                sourceSize.width: width
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                color: "transparent"
                border.width: Theme.border
                border.color: thumb.current ? Theme.accent : grid.currentIndex === thumb.index ? Theme.dim : "transparent"
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: grid.currentIndex = thumb.index
                onClicked: Wallpaper.set(thumb.filePath)
            }
        }
    }

    Label {
        width: parent.width
        text: grid.currentItem?.filePath.slice(Wallpaper.dir.length + 1) ?? ""
        elide: Text.ElideMiddle
        color: Theme.dim
        font.pixelSize: Theme.smallSize
    }
}
