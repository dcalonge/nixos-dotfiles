import QtQuick
import Quickshell
import qs.services

Rectangle {
    property bool vertical: false
    readonly property real dpr: QsWindow.window?.devicePixelRatio || 1
    readonly property real thickness: Theme.hairline(dpr)

    width: vertical ? thickness : (parent ? parent.width : 100)
    height: vertical ? (parent ? parent.height : 100) : thickness
    implicitWidth: vertical ? thickness : 100
    implicitHeight: vertical ? 100 : thickness
    color: Theme.separator
}
