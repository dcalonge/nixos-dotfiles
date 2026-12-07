import QtQuick

// A column that scrolls once it's taller than `maxHeight`.
Flickable {
    id: root

    default property alias content: column.data
    property int maxHeight: 320

    width: parent.width
    height: Math.min(contentHeight, maxHeight)
    contentHeight: column.height
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    // Scrolls just enough to show `item` (a row inside this list)
    function ensureVisible(item) {
        const y = item.mapToItem(column, 0, 0).y;
        if (y < contentY)
            contentY = y;
        else if (y + item.height > contentY + height)
            contentY = y + item.height - height;
    }

    Column {
        id: column
        width: root.width
    }
}
