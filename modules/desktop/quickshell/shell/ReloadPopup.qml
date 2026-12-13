import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.widgets

Scope {
    id: root

    property bool opened: false
    property bool failed: false
    property string errorText: ""

    function show(isFailed, msg) {
        failed = isFailed;
        errorText = (msg || "").trim();
        opened = false;
        opened = true;
    }

    Connections {
        target: Quickshell

        function onReloadCompleted() {
            Quickshell.inhibitReloadPopup();
            root.show(false, "");
        }

        function onReloadFailed(errorString) {
            Quickshell.inhibitReloadPopup();
            root.show(true, errorString);
        }
    }

    LazyLoader {
        active: root.opened
        onActiveChanged: if (!active)
            Ui.collectGarbage()

        PanelWindow {
            id: reloadWindow

            readonly property real dpr: devicePixelRatio || 1
            readonly property real borderPx: Theme.px(Theme.border, dpr)

            anchors {
                top: true
                left: true
            }
            margins {
                top: Theme.surfacePos(Theme.gapsOut, dpr)
                left: Theme.surfacePos(Theme.gapsOut, dpr)
            }
            exclusiveZone: 0
            implicitWidth: Theme.surfaceExtent(card.width, dpr)
            implicitHeight: Theme.surfaceExtent(card.implicitHeight, dpr)
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.namespace: "qs-reload"

            Rectangle {
                id: card

                property real progress: 1.0
                property bool copied: false

                Timer {
                    id: copiedTimer
                    interval: 1400
                    onTriggered: card.copied = false
                }

                width: Theme.px(root.failed ? 380 : 240, reloadWindow.dpr)
                height: implicitHeight
                implicitHeight: Theme.pxCeil(innerCol.implicitHeight, reloadWindow.dpr) + 2 * reloadWindow.borderPx
                color: Theme.bg
                border.color: root.failed ? Theme.error : Theme.accent
                border.width: Theme.border
                clip: true

                HoverHandler {
                    id: cardHover
                }

                NumberAnimation {
                    target: card
                    property: "progress"
                    from: 1.0
                    to: 0.0
                    duration: root.failed ? 8000 : 1800
                    running: root.opened
                    paused: running && cardHover.hovered
                    onFinished: if (card.progress <= 0)
                        root.opened = false
                }

                Column {
                    id: innerCol
                    x: reloadWindow.borderPx
                    y: reloadWindow.borderPx
                    width: parent.width - 2 * reloadWindow.borderPx

                    Item {
                        width: parent.width
                        implicitHeight: headerRow.implicitHeight + 24

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.opened = false
                        }

                        Row {
                            id: headerRow
                            x: 12
                            y: 12
                            width: parent.width - 24
                            spacing: 10

                            Glyph {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 18
                                height: 18
                                text: root.failed ? "󰀪" : "󰄬"
                                pixelSize: Theme.fontHeading
                                color: root.failed ? Theme.error : Theme.accent
                            }

                            Label {
                                width: parent.width - 28
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.failed ? "Reload failed" : "Config reloaded"
                                font.pixelSize: Theme.fontTitle
                                font.bold: true
                                color: root.failed ? Theme.error : Theme.fg
                                elide: Text.ElideRight
                            }
                        }
                    }

                    Column {
                        visible: root.failed && root.errorText !== ""
                        width: parent.width

                        ScrollList {
                            x: 12
                            width: parent.width - 24
                            maxHeight: 180

                            Label {
                                width: parent.width
                                bottomPadding: 12
                                text: root.errorText
                                color: Theme.dim
                                font.pixelSize: Theme.smallSize
                                wrapMode: Text.WrapAnywhere
                            }
                        }

                        Separator {}

                        Rectangle {
                            width: parent.width
                            height: 32
                            color: copyArea.containsMouse ? Theme.hoverFill : "transparent"

                            Label {
                                anchors.centerIn: parent
                                text: card.copied ? "󰄬  Copied" : "󰆏  Copy error"
                                font.pixelSize: Theme.smallSize
                                font.bold: true
                                color: card.copied ? Theme.accent : Theme.fg
                            }

                            MouseArea {
                                id: copyArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Theme.copyText(root.errorText);
                                    card.copied = true;
                                    copiedTimer.restart();
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 2
                        color: Theme.separator

                        Rectangle {
                            width: parent.width * card.progress
                            height: parent.height
                            color: root.failed ? Theme.error : Theme.accent
                        }
                    }
                }
            }
        }
    }
}
