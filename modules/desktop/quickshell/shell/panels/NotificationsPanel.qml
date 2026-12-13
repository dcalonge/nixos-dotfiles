pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.widgets

Panel {
    id: root

    property int selectedIndex: -1
    property int copiedUid: -1

    readonly property var items: NotificationHistory.entries
    readonly property bool dnd: Preferences.data.dnd

    icon: dnd ? "󰂛" : items.length > 0 ? "󱅫" : "󰂚"
    iconOpacity: dnd ? 0.5 : 1.0
    title: "Notifications"
    meta: dnd ? "Do Not Disturb" : items.length > 0 ? items.length + (items.length === 1 ? " notification" : " notifications") : "All caught up"
    width: 400
    keys: [["↑↓ / j k", "select"], ["Del / x", "dismiss selected"], ["c", "clear all"], ["d", "toggle Do Not Disturb"]]
    Keys.onPressed: event => event.accepted = handleKey(event)

    function handleKey(event) {
        const [, dy] = Theme.direction(event);
        if (dy && items.length > 0) {
            selectedIndex = Math.max(0, Math.min(items.length - 1, selectedIndex < 0 ? 0 : selectedIndex + dy));
        } else if ((event.key === Qt.Key_Delete || event.key === Qt.Key_X) && selectedIndex >= 0 && selectedIndex < items.length) {
            NotificationHistory.remove(items[selectedIndex].uid);
            selectedIndex = Math.min(selectedIndex, NotificationHistory.entries.length - 1);
        } else if (event.key === Qt.Key_C) {
            NotificationHistory.clear();
            selectedIndex = -1;
        } else if (event.key === Qt.Key_D) {
            Preferences.data.dnd = !Preferences.data.dnd;
        } else {
            return false;
        }
        return true;
    }

    actions: [
        IconButton {
            visible: root.items.length > 0
            anchors.verticalCenter: parent.verticalCenter
            icon: "󰩺"
            urgent: true
            tip: "Clear all notifications"
            onClicked: {
                NotificationHistory.clear();
                root.selectedIndex = -1;
            }
        },
        Toggle {
            anchors.verticalCenter: parent.verticalCenter
            checked: !root.dnd
            tip: root.dnd ? "Enable notifications (turn off DND)" : "Pause notifications (Do Not Disturb)"
            onToggled: Preferences.data.dnd = !Preferences.data.dnd
        }
    ]

    Timer {
        id: copiedReset
        interval: 1400
        onTriggered: root.copiedUid = -1
    }

    Component.onCompleted: NotificationHistory.markAllRead()

    Item {
        visible: root.items.length === 0
        width: parent.width
        height: 110

        Column {
            anchors.centerIn: parent
            spacing: 8

            Glyph {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 28
                height: 28
                text: root.dnd ? "󰂛" : "󰂚"
                pixelSize: Theme.fontDisplay
                color: Theme.alpha(Theme.dim, 0.5)
            }

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.dnd ? "Notifications are paused" : "No notifications yet"
                color: Theme.dim
                font.pixelSize: Theme.smallSize
            }
        }
    }

    ScrollList {
        visible: root.items.length > 0
        maxHeight: 460

        Column {
            width: parent.width
            spacing: 6

            Repeater {
                model: root.items

                Rectangle {
                    id: card

                    required property var modelData
                    required property int index
                    readonly property bool selected: index === root.selectedIndex
                    readonly property bool hot: selected || cardArea.containsMouse
                    readonly property string iconUrl: Theme.iconPath(modelData.appIcon)

                    width: parent.width
                    implicitHeight: contentRow.implicitHeight + 18
                    color: hot ? Theme.hoverFill : Theme.normalFill
                    border.width: 1
                    border.color: modelData.critical ? Theme.error : hot ? Theme.hoverBorder : Theme.separator

                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.animFast
                        }
                    }

                    MouseArea {
                        id: cardArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: root.selectedIndex = card.index
                    }

                    Rectangle {
                        visible: card.modelData.critical
                        anchors {
                            left: parent.left
                            top: parent.top
                            bottom: parent.bottom
                        }
                        width: 3
                        color: Theme.error
                    }

                    Row {
                        id: contentRow
                        x: 10
                        y: 9
                        width: parent.width - 20
                        spacing: 10

                        NotifBadge {
                            id: badge
                            anchors.top: parent.top
                            image: card.modelData.image
                            icon: card.iconUrl
                            fallbackText: card.modelData.appName || card.modelData.summary
                            critical: card.modelData.critical
                            size: 32
                            letterSize: Theme.fontTitle
                        }

                        Column {
                            width: parent.width - badge.width - 10
                            spacing: 3

                            Item {
                                width: parent.width
                                implicitHeight: Math.max(titleLbl.implicitHeight, 20)

                                Label {
                                    id: titleLbl
                                    anchors {
                                        left: parent.left
                                        right: rightMeta.left
                                        rightMargin: 6
                                        verticalCenter: parent.verticalCenter
                                    }
                                    text: card.modelData.summary
                                    font.pixelSize: Theme.fontSize
                                    font.bold: true
                                    elide: Text.ElideRight
                                }

                                Item {
                                    id: rightMeta
                                    anchors {
                                        right: parent.right
                                        verticalCenter: parent.verticalCenter
                                    }
                                    width: Math.max(timeLbl.implicitWidth, 22)
                                    height: 20

                                    Label {
                                        id: timeLbl
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: NotificationHistory.relativeTime(card.modelData.timestamp)
                                        color: Theme.dim
                                        font.pixelSize: Theme.fontCaption
                                        visible: !card.hot
                                    }

                                    IconButton {
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: card.hot
                                        size: 20
                                        fontSize: Theme.smallSize
                                        icon: "󰅙"
                                        urgent: true
                                        tip: "Dismiss"
                                        onClicked: NotificationHistory.remove(card.modelData.uid)
                                    }
                                }
                            }

                            Label {
                                visible: !!card.modelData.body
                                width: parent.width
                                text: card.modelData.body
                                textFormat: Text.StyledText
                                wrapMode: Text.Wrap
                                maximumLineCount: 4
                                elide: Text.ElideRight
                                color: Theme.dim
                                font.pixelSize: Theme.smallSize
                                linkColor: Theme.accent
                                onLinkActivated: url => Ui.launch(["xdg-open", url])
                            }

                            Row {
                                visible: !!card.modelData.appName || !!card.modelData.otpCode
                                spacing: 8
                                topPadding: 2

                                Label {
                                    visible: !!card.modelData.appName
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: card.modelData.appName.toUpperCase()
                                    color: Theme.alpha(Theme.dim, 0.7)
                                    font.pixelSize: 9
                                    font.bold: true
                                    font.letterSpacing: 0.8
                                }

                                Action {
                                    visible: !!card.modelData.otpCode
                                    height: 22
                                    fontSize: Theme.fontCaption
                                    icon: root.copiedUid === card.modelData.uid ? "󰄬" : "󰆏"
                                    text: root.copiedUid === card.modelData.uid ? "Copied" : "Copy " + card.modelData.otpCode
                                    active: root.copiedUid === card.modelData.uid
                                    onClicked: {
                                        Theme.copyText(card.modelData.otpCode);
                                        root.copiedUid = card.modelData.uid;
                                        copiedReset.restart();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
