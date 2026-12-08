import QtQuick
import qs.services

Column {
    id: root

    property string title
    default property alias content: body.data

    width: parent.width
    spacing: Theme.pad / 2

    Heading {
        topPadding: 0
        text: root.title
    }

    Column {
        id: body
        width: parent.width
        spacing: Theme.pad / 2
    }
}
