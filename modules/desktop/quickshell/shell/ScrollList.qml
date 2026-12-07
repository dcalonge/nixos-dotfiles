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
