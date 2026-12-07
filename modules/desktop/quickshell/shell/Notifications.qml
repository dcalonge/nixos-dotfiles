import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications

// Notification popups, top centre. Notifications in the "osd" and "osd-text"
// categories (sent by the volume, brightness, mic, caps lock and layout
// scripts) share a single OSD card instead.
Scope {
    id: root

    property var osd: null

    NotificationServer {
        id: server
        bodyMarkupSupported: true
        imageSupported: true
        actionsSupported: true
        onNotification: n => {
            if (String(n.hints.category).startsWith("osd")) {
                root.osd = {
                    summary: n.summary,
                    body: n.body,
                    value: n.hints.value ?? -1
                };
                osdTimer.restart();
            } else {
                n.tracked = true;
            }
        }
    }

    Timer {
        id: osdTimer
        interval: 1000
        onTriggered: root.osd = null
    }

    PanelWindow {
        visible: root.osd !== null || server.trackedNotifications.values.length > 0
        anchors.top: true
        margins.top: Theme.pad
        exclusiveZone: 0
        implicitWidth: 400
        implicitHeight: column.implicitHeight
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-notifications"

        Column {
            id: column
            width: parent.width
            spacing: Theme.pad / 2

            Card {
                visible: root.osd !== null
                width: parent.width
                summary: root.osd?.summary ?? ""
                body: root.osd?.body ?? ""
                value: (root.osd?.value ?? -1) / 100
            }

            Repeater {
                model: server.trackedNotifications

                Card {
                    id: popup

                    required property var modelData

                    width: parent.width
                    summary: modelData.summary
                    body: modelData.body
                    // An image, a path or URL, or an icon name from the theme
                    icon: modelData.image || (modelData.appIcon.startsWith("/") ? "file://" + modelData.appIcon : modelData.appIcon.includes("://") ? modelData.appIcon : modelData.appIcon ? Quickshell.iconPath(modelData.appIcon, true) : "")

                    Timer {
                        running: popup.modelData.urgency !== NotificationUrgency.Critical
                        interval: popup.modelData.expireTimeout > 0 ? popup.modelData.expireTimeout : 3000
                        onTriggered: popup.modelData.expire()
                    }

                    // Left click runs the default action, if any; anything else dismisses
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            const action = popup.modelData.actions.find(a => a.identifier === "default");
                            if (action && mouse.button === Qt.LeftButton)
                                action.invoke();
                            else
                                popup.modelData.dismiss();
                        }
                    }
                }
            }
        }
    }

    component Card: Rectangle {
        id: card

        property string summary
        property string body
        property string icon
        property real value: -1

        implicitHeight: content.implicitHeight + 2 * Theme.pad
        color: Theme.bg
        border.color: Theme.accent
        border.width: Theme.border

        Row {
            id: content
            x: Theme.pad
            y: Theme.pad
            width: parent.width - 2 * Theme.pad
            spacing: Theme.pad

            Image {
                visible: !!card.icon
                width: 48
                height: 48
                source: card.icon
                sourceSize.width: 48
                fillMode: Image.PreserveAspectFit
            }

            Column {
                width: parent.width - (card.icon ? 48 + Theme.pad : 0)
                spacing: 4

                Label {
                    width: parent.width
                    text: card.summary
                    font.bold: true
                    wrapMode: Text.Wrap
                }

                Label {
                    visible: !!card.body
                    width: parent.width
                    text: card.body
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    color: Theme.dim
                }

                Rectangle {
                    visible: card.value >= 0
                    width: parent.width
                    height: 4
                    color: Theme.sel

                    Rectangle {
                        width: parent.width * Math.min(card.value, 1)
                        height: parent.height
                        color: Theme.accent
                    }
                }
            }
        }
    }
}
