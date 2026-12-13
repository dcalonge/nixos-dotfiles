pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications
import qs.services
import qs.widgets

Scope {
    id: root

    function durationFor(n) {
        if (n.urgency === NotificationUrgency.Critical)
            return 0;
        const base = n.urgency === NotificationUrgency.Low ? 4000 : 6000;
        return n.expireTimeout > 0 ? Math.min(30000, Math.max(base, n.expireTimeout)) : base;
    }

    NotificationServer {
        id: server
        bodyMarkupSupported: true
        imageSupported: true
        actionsSupported: true
        onNotification: n => {
            NotificationHistory.record(n, Ui.open === "clock");
            if (Preferences.data.dnd && n.urgency !== NotificationUrgency.Critical)
                return;
            n.tracked = true;
        }
    }

    IpcHandler {
        target: "notifications"

        function dnd(): void {
            Preferences.data.dnd = !Preferences.data.dnd;
        }

        function dismissAll(): void {
            const list = Array.from(server.trackedNotifications.values);
            for (const n of list)
                n.dismiss();
        }
    }

    LazyLoader {
        active: server.trackedNotifications.values.length > 0
        onActiveChanged: if (!active)
            Ui.collectGarbage()

        PanelWindow {
            id: notifWindow

            readonly property real dpr: devicePixelRatio || 1

            anchors {
                top: true
                right: true
            }
            margins {
                top: Theme.surfacePos(Theme.gapsOut, dpr)
                right: Theme.surfacePos(Theme.gapsOut, dpr)
            }
            exclusiveZone: 0
            implicitWidth: Theme.surfaceExtent(380, dpr)
            implicitHeight: Theme.surfaceExtent(column.implicitHeight, dpr)
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-notifications"

            Column {
                id: column
                x: Theme.px(parent.width - width, notifWindow.dpr)
                width: Theme.px(380, notifWindow.dpr)
                spacing: Theme.px(8, notifWindow.dpr)

                Repeater {
                    model: server.trackedNotifications

                    ToastCard {
                        required property var modelData

                        width: parent.width
                        notification: modelData
                    }
                }
            }
        }
    }

    component ToastCard: Rectangle {
        id: card

        required property var notification
        readonly property real dpr: QsWindow.window?.devicePixelRatio ?? 1
        readonly property real borderPx: Theme.px(Theme.border, dpr)
        readonly property bool critical: notification.urgency === NotificationUrgency.Critical
        readonly property int totalMs: root.durationFor(notification)
        property real progress: 1.0
        readonly property bool hovered: cardHover.hovered
        readonly property string iconUrl: Theme.iconPath(notification.appIcon)
        readonly property string otpCode: NotificationHistory.extractOtp(notification.summary, notification.body)
        readonly property var extraActions: Array.from(notification.actions ?? []).filter(a => a.identifier !== "default")
        readonly property int deedCount: extraActions.length + (otpCode !== "" ? 1 : 0)
        property bool copiedCode: false
        readonly property string arrivalTime: Qt.formatTime(new Date(), "HH:mm")

        implicitHeight: Theme.pxCeil(innerCol.implicitHeight, dpr) + 2 * borderPx
        color: Theme.bg
        border.color: critical ? Theme.error : Theme.accent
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
            duration: card.totalMs
            running: card.totalMs > 0
            paused: running && card.hovered
            onFinished: if (card.progress <= 0 && card.notification)
                card.notification.expire()
        }

        Timer {
            id: copiedTimer
            interval: 1400
            onTriggered: card.copiedCode = false
        }

        Column {
            id: innerCol
            x: card.borderPx
            y: card.borderPx
            width: parent.width - 2 * card.borderPx

            Item {
                width: parent.width
                implicitHeight: bodyRow.implicitHeight + 22

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            card.notification.dismiss();
                            return;
                        }
                        const def = Array.from(card.notification.actions ?? []).find(a => a.identifier === "default");
                        if (def)
                            def.invoke();
                        card.notification.dismiss();
                    }
                }

                Row {
                    id: bodyRow
                    x: 12
                    y: 11
                    width: parent.width - 24
                    spacing: 12

                    NotifBadge {
                        id: mediaSlot
                        anchors.top: parent.top
                        image: card.notification.image || ""
                        icon: card.iconUrl
                        fallbackText: card.notification.appName || ""
                        critical: card.critical
                        allowMonogram: !!(card.notification.appName) && card.notification.appName !== "notify-send"
                        size: 40
                    }

                    Column {
                        width: parent.width - (mediaSlot.visible ? mediaSlot.width + 12 : 0)
                        spacing: 4

                        Item {
                            width: parent.width
                            implicitHeight: Math.max(summaryLabel.implicitHeight, rightSlot.height)

                            Label {
                                id: summaryLabel
                                anchors.left: parent.left
                                anchors.right: rightSlot.left
                                anchors.rightMargin: 8
                                text: card.notification.summary || card.notification.appName
                                font.pixelSize: Theme.fontTitle
                                font.bold: true
                                wrapMode: Text.Wrap
                                maximumLineCount: card.hovered ? 4 : 2
                                elide: Text.ElideRight
                            }

                            Item {
                                id: rightSlot
                                anchors.right: parent.right
                                anchors.top: parent.top
                                width: Math.max(timeLabel.implicitWidth, 20)
                                height: 20

                                Label {
                                    id: timeLabel
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: card.arrivalTime
                                    color: Theme.dim
                                    font.pixelSize: Theme.fontCaption
                                    opacity: card.hovered ? 0 : 1

                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: Theme.animNormal
                                        }
                                    }
                                }

                                IconButton {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    size: 20
                                    fontSize: Theme.smallSize
                                    icon: "✕"
                                    opacity: card.hovered ? 1 : 0
                                    enabled: card.hovered
                                    onClicked: card.notification.dismiss()

                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: Theme.animNormal
                                        }
                                    }
                                }
                            }
                        }

                        Label {
                            visible: !!card.notification.body
                            width: parent.width
                            text: card.notification.body
                            textFormat: Text.StyledText
                            wrapMode: Text.Wrap
                            maximumLineCount: card.hovered ? 8 : 2
                            elide: Text.ElideRight
                            color: Theme.dim
                            font.pixelSize: Theme.fontSize
                            linkColor: Theme.accent
                            onLinkActivated: url => Ui.launch(["xdg-open", url])
                        }
                    }
                }
            }

            Separator {
                visible: card.deedCount > 0
            }

            Row {
                visible: card.deedCount > 0
                width: parent.width
                height: 32

                Rectangle {
                    id: otpBtn
                    visible: card.otpCode !== ""
                    width: parent.width / card.deedCount
                    height: parent.height
                    color: otpArea.containsMouse ? Theme.hoverFill : "transparent"

                    Label {
                        anchors.centerIn: parent
                        text: card.copiedCode ? "󰄬  Copied" : "󰆏  Copy " + card.otpCode
                        font.pixelSize: Theme.smallSize
                        font.bold: true
                        color: card.copiedCode ? Theme.accent : Theme.fg
                    }

                    MouseArea {
                        id: otpArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Theme.copyText(card.otpCode);
                            card.copiedCode = true;
                            copiedTimer.restart();
                        }
                    }
                }

                Repeater {
                    model: card.extraActions

                    Item {
                        id: actionSeg

                        required property var modelData
                        required property int index

                        width: parent.width / card.deedCount
                        height: parent.height

                        Rectangle {
                            visible: actionSeg.index > 0 || card.otpCode !== ""
                            anchors.left: parent.left
                            width: Theme.hairline(card.dpr)
                            height: parent.height
                            color: Theme.separator
                        }

                        Rectangle {
                            anchors.fill: parent
                            anchors.leftMargin: (actionSeg.index > 0 || card.otpCode !== "") ? Theme.hairline(card.dpr) : 0
                            color: actArea.containsMouse ? Theme.hoverFill : "transparent"

                            Label {
                                anchors.centerIn: parent
                                width: parent.width - 12
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: actionSeg.modelData.text
                                font.pixelSize: Theme.smallSize
                                font.bold: actArea.containsMouse
                                color: actArea.containsMouse ? Theme.accent : Theme.fg
                            }

                            MouseArea {
                                id: actArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    actionSeg.modelData.invoke();
                                    card.notification.dismiss();
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: card.totalMs > 0
                width: parent.width
                height: 2
                color: Theme.separator

                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, card.progress))
                    height: parent.height
                    color: card.critical ? Theme.error : Theme.accent
                }
            }
        }
    }
}
