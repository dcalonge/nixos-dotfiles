import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications

// "osd" notifications from the volume, brightness, mic, caps lock and layout
// scripts: an icon as summary, then a level (value hint) or a short text.
Scope {
    id: root

    property var osd: null

    NotificationServer {
        id: server
        bodyMarkupSupported: true
        imageSupported: true
        actionsSupported: true
        onNotification: n => {
            if (n.hints.category === "osd") {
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
        visible: root.osd !== null
        anchors.bottom: true
        margins.bottom: 80
        exclusiveZone: 0
        implicitWidth: 300
        implicitHeight: 48
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-osd"

        Rectangle {
            anchors.fill: parent
            color: Theme.bg
            border.color: Theme.accent
            border.width: Theme.border

            Row {
                readonly property real value: root.osd?.value ?? -1

                anchors {
                    fill: parent
                    leftMargin: Theme.pad
                    rightMargin: Theme.pad
                }
                spacing: Theme.pad

                Label {
                    width: 28
                    height: parent.height
                    horizontalAlignment: Text.AlignHCenter
                    text: root.osd?.summary ?? ""
                    font.pixelSize: 22
                    color: Theme.accent
                }

                Rectangle {
                    visible: parent.value >= 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 28 - 44 - 2 * parent.spacing
                    height: 4
                    color: Theme.sel

                    Rectangle {
                        width: parent.width * Math.min(parent.parent.value / 100, 1)
                        height: parent.height
                        color: Theme.accent
                    }
                }

                Label {
                    visible: parent.value >= 0
                    width: 44
                    height: parent.height
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(parent.value) + "%"
                }

                Label {
                    visible: parent.value < 0
                    height: parent.height
                    text: root.osd?.body ?? ""
                }
            }
        }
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
                    icon: modelData.appIcon.startsWith("/") ? "file://" + modelData.appIcon : modelData.appIcon.includes("://") ? modelData.appIcon : modelData.appIcon ? Quickshell.iconPath(modelData.appIcon, true) : ""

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
