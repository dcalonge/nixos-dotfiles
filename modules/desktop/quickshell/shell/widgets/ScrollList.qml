import QtQuick

Flickable {
    id: root

    default property alias content: column.data
    property int maxHeight: 320

    width: parent.width
    height: Math.min(contentHeight, maxHeight)
    contentHeight: column.height
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    function ensureVisible(item) {
        const y = item.mapToItem(column, 0, 0).y;
        if (y - 2 < contentY)
            contentY = Math.max(0, y - 2);
        else if (y + item.height + 2 > contentY + height)
            contentY = Math.min(Math.max(0, contentHeight - height), y + item.height + 2 - height);
    }

    Column {
        id: column
        width: root.width
    }
}
