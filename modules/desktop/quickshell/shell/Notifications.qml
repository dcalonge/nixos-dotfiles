pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import qs.services
import qs.widgets

Scope {
    NotificationServer {
        id: server
        bodyMarkupSupported: true
        imageSupported: true
        actionsSupported: true
        onNotification: n => n.tracked = true
    }

    PanelWindow {
        visible: server.trackedNotifications.values.length > 0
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

            Repeater {
                model: server.trackedNotifications

                Card {
                    id: popup

                    required property var modelData

                    width: parent.width
                    summary: modelData.summary
                    body: modelData.body
                    image: modelData.image
                    icon: Theme.iconPath(modelData.appIcon)

                    Timer {
                        running: popup.modelData.urgency !== NotificationUrgency.Critical
                        interval: popup.modelData.expireTimeout > 0 ? popup.modelData.expireTimeout : 3000
                        onTriggered: popup.modelData.expire()
                    }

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
        property string image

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
                id: preview

                visible: !!card.image
                readonly property real ratio: implicitHeight > 0 ? implicitWidth / implicitHeight : 1
                width: Math.min(120, 48 * ratio)
                height: width / ratio
                source: card.image
                sourceSize.width: 320
                sourceSize.height: 96
                fillMode: Image.PreserveAspectFit
            }

            Image {
                id: appIcon

                visible: !!card.icon && !card.image
                width: 48
                height: 48
                source: card.icon
                sourceSize.width: 48
                fillMode: Image.PreserveAspectFit
            }

            Column {
                width: parent.width - (preview.visible ? preview.width + Theme.pad : appIcon.visible ? appIcon.width + Theme.pad : 0)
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
            }
        }
    }
}
