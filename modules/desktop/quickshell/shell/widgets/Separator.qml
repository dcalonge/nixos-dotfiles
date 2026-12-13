import QtQuick
import Quickshell
import qs.services

Rectangle {
    readonly property real dpr: QsWindow.window?.devicePixelRatio ?? 1

    width: parent ? parent.width : 100
    implicitWidth: 100
    implicitHeight: Theme.hairline(dpr)
    height: Theme.hairline(dpr)
    color: Theme.separator
}
