pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.services
import qs.widgets

Panel {
    id: root

    property date today: new Date()
    property int viewYear: today.getFullYear()
    property int viewMonth: today.getMonth()
    property int copiedUid: -1

    readonly property bool dnd: Preferences.data.dnd
    readonly property var notifItems: NotificationHistory.entries
    readonly property int weekStart: Preferences.data.weekStart === 7 ? 7 : 1
    readonly property date viewDate: new Date(viewYear, viewMonth, 1, 12)
    readonly property bool viewingCurrentMonth: viewYear === today.getFullYear() && viewMonth === today.getMonth()
    readonly property var weekdays: weekStart === 1 ? ["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"] : ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
    readonly property var weeks: buildMonthGrid(viewYear, viewMonth, weekStart, today)

    function isoWeekNumber(d) {
        const date = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
        const dayNum = date.getUTCDay() || 7;
        date.setUTCDate(date.getUTCDate() + 4 - dayNum);
        const yearStart = new Date(Date.UTC(date.getUTCFullYear(), 0, 1));
        return Math.ceil((((date - yearStart) / 86400000) + 1) / 7);
    }

    function buildMonthGrid(year, month, startDay, now) {
        const first = new Date(year, month, 1, 12);
        const jsDay = first.getDay();
        const isoDay = jsDay === 0 ? 7 : jsDay;
        const offset = startDay === 1 ? isoDay - 1 : jsDay;
        const start = new Date(year, month, 1 - offset, 12);
        const todayY = now.getFullYear(), todayM = now.getMonth(), todayD = now.getDate();

        const rows = [];
        for (let w = 0; w < 6; w++) {
            const days = [];
            for (let d = 0; d < 7; d++) {
                const cell = new Date(start.getFullYear(), start.getMonth(), start.getDate() + w * 7 + d, 12);
                days.push({
                    day: cell.getDate(),
                    inMonth: cell.getMonth() === month,
                    isToday: cell.getFullYear() === todayY && cell.getMonth() === todayM && cell.getDate() === todayD
                });
            }
            const mid = new Date(start.getFullYear(), start.getMonth(), start.getDate() + w * 7 + 3, 12);
            rows.push({
                week: isoWeekNumber(mid),
                days
            });
        }
        return rows;
    }

    function moveMonth(delta) {
        const d = new Date(viewYear, viewMonth + delta, 1, 12);
        viewYear = d.getFullYear();
        viewMonth = d.getMonth();
    }

    function goToToday() {
        today = new Date();
        viewYear = today.getFullYear();
        viewMonth = today.getMonth();
    }

    function toggleWeekStart() {
        Preferences.data.weekStart = weekStart === 1 ? 7 : 1;
    }

    heroVisible: false
    width: 780
    keys: [["←→ / h l / [ ]", "previous / next month"], ["↑↓ / j k / { }", "previous / next year"], ["t / Enter", "jump to today"], ["w", "toggle Monday / Sunday week start"], ["d", "toggle Do Not Disturb"], ["c", "clear all notifications"]]
    Keys.onPressed: event => {
        const [dx, dy] = Theme.direction(event);
        if (dx)
            moveMonth(dx);
        else if (dy)
            moveMonth(dy * 12);
        else if (event.text === "[")
            moveMonth(-1);
        else if (event.text === "]")
            moveMonth(1);
        else if (event.text === "{")
            moveMonth(-12);
        else if (event.text === "}")
            moveMonth(12);
        else if (event.key === Qt.Key_T || Theme.activates(event))
            goToToday();
        else if (event.key === Qt.Key_W)
            toggleWeekStart();
        else if (event.key === Qt.Key_D)
            Preferences.data.dnd = !Preferences.data.dnd;
        else if (event.key === Qt.Key_C)
            NotificationHistory.clear();
        else
            return;
        event.accepted = true;
    }

    Component.onCompleted: NotificationHistory.markAllRead()

    Timer {
        id: copiedReset
        interval: 1400
        onTriggered: root.copiedUid = -1
    }

    SystemClock {
        id: liveClock
        precision: SystemClock.Seconds
    }

    Row {
        id: splitRow
        width: parent.width
        spacing: 14

        readonly property int colWidth: Math.floor((width - 29) / 2)

        Column {
            id: notifCol
            width: splitRow.colWidth
            height: calCol.implicitHeight
            spacing: 10

            Item {
                width: parent.width
                height: 30

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18
                        height: 18
                        text: root.dnd ? "󰂛" : root.notifItems.length > 0 ? "󱅫" : "󰂚"
                        pixelSize: Theme.fontHeading
                        color: root.dnd ? Theme.dim : root.notifItems.length > 0 ? Theme.accent : Theme.fg
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Label {
                            text: "Notifications"
                            font.pixelSize: Theme.fontTitle
                            font.bold: true
                        }

                        Label {
                            text: (root.dnd ? "Do Not Disturb" : root.notifItems.length > 0 ? root.notifItems.length + (root.notifItems.length === 1 ? " item" : " items") : "All caught up").toUpperCase()
                            color: Theme.dim
                            font.pixelSize: 9
                            font.bold: true
                            font.letterSpacing: 1.0
                        }
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    IconButton {
                        visible: root.notifItems.length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "󰩺"
                        urgent: true
                        tip: "Clear all notifications"
                        onClicked: NotificationHistory.clear()
                    }

                    Toggle {
                        anchors.verticalCenter: parent.verticalCenter
                        compact: true
                        checked: !root.dnd
                        tip: root.dnd ? "Enable notifications (turn off DND)" : "Pause notifications (Do Not Disturb)"
                        onToggled: Preferences.data.dnd = !Preferences.data.dnd
                    }
                }
            }

            Separator {}

            Item {
                visible: root.notifItems.length === 0
                width: parent.width
                height: Math.max(180, notifCol.height - 52)

                Column {
                    anchors.centerIn: parent
                    spacing: 8

                    Glyph {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 28
                        height: 28
                        text: root.dnd ? "󰂛" : "󰂚"
                        pixelSize: Theme.fontDisplay
                        color: Theme.alpha(Theme.dim, 0.45)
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
                visible: root.notifItems.length > 0
                maxHeight: Math.max(220, notifCol.height - 52)

                Column {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: root.notifItems

                        Rectangle {
                            id: card

                            required property var modelData
                            readonly property bool hot: cardArea.containsMouse
                            readonly property string iconUrl: Theme.iconPath(modelData.appIcon)

                            width: parent.width
                            implicitHeight: contentRow.implicitHeight + 16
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
                                y: 8
                                width: parent.width - 20
                                spacing: 10

                                NotifBadge {
                                    id: badge
                                    anchors.top: parent.top
                                    image: card.modelData.image
                                    icon: card.iconUrl
                                    fallbackText: card.modelData.appName || card.modelData.summary
                                    critical: card.modelData.critical
                                    size: 30
                                    letterSize: Theme.fontSubtitle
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
                                            width: Math.max(timeLbl.implicitWidth, 20)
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
                                        maximumLineCount: 3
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

        Rectangle {
            width: 1
            height: calCol.implicitHeight
            color: Theme.separator
        }

        Column {
            id: calCol
            width: splitRow.colWidth
            spacing: 10

            Item {
                id: heroBox
                width: parent.width
                implicitHeight: heroCol.implicitHeight + 2

                Column {
                    id: heroCol
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 12

                        Glyph {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 30
                            height: 30
                            text: "󰃭"
                            pixelSize: 28
                            color: heroArea.containsMouse && !root.viewingCurrentMonth ? Theme.accent : Theme.fg
                        }

                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.today.toLocaleDateString(Qt.locale(), "MMMM d")
                            font.pixelSize: 28
                            font.bold: true
                            color: heroArea.containsMouse && !root.viewingCurrentMonth ? Theme.accent : Theme.fg
                        }
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: liveClock.date.toLocaleTimeString(Qt.locale(), "HH:mm:ss") + "  ·  " + root.today.toLocaleDateString(Qt.locale(), "dddd").toUpperCase()
                        color: Theme.dim
                        font.pixelSize: Theme.fontCaption
                        font.bold: true
                        font.letterSpacing: 1.2
                    }
                }

                MouseArea {
                    id: heroArea
                    anchors.fill: parent
                    enabled: !root.viewingCurrentMonth
                    hoverEnabled: enabled
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.goToToday()
                }

                Loader {
                    active: heroArea.containsMouse && !root.viewingCurrentMonth

                    sourceComponent: Tooltip {
                        target: heroBox
                        text: "Jump back to today"
                        shown: true
                        inPopup: true
                    }
                }
            }

            Separator {}

            Item {
                width: parent.width
                height: 26

                IconButton {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "󰅁"
                    tip: "Previous month"
                    onClicked: root.moveMonth(-1)
                }

                Label {
                    anchors.centerIn: parent
                    text: root.viewDate.toLocaleDateString(Qt.locale(), "MMMM yyyy")
                    font.pixelSize: Theme.fontTitle
                    font.bold: true
                    color: root.viewingCurrentMonth ? Theme.fg : Theme.accent
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    IconButton {
                        visible: !root.viewingCurrentMonth
                        icon: "󰃰"
                        tip: "Today"
                        onClicked: root.goToToday()
                    }

                    IconButton {
                        icon: "󰅂"
                        tip: "Next month"
                        onClicked: root.moveMonth(1)
                    }
                }
            }

            Item {
                id: gridArea
                width: parent.width
                implicitHeight: gridCol.implicitHeight

                readonly property int weekColWidth: 26
                readonly property int gutter: 8
                readonly property int cellSpacing: 2
                readonly property real cellWidth: (width - weekColWidth - gutter - 6 * cellSpacing) / 7
                readonly property int cellHeight: 30

                WheelHandler {
                    onWheel: event => {
                        const step = Theme.wheelStep(event);
                        if (step)
                            root.moveMonth(-step);
                    }
                }

                Column {
                    id: gridCol
                    width: parent.width
                    spacing: 3

                    Row {
                        spacing: gridArea.cellSpacing

                        Rectangle {
                            id: weekHeader
                            width: gridArea.weekColWidth
                            height: 20
                            color: weekMouse.containsMouse ? Theme.hoverFill : "transparent"

                            Label {
                                anchors.centerIn: parent
                                text: "W"
                                font.pixelSize: Theme.fontCaption
                                font.bold: true
                                color: weekMouse.containsMouse ? Theme.accent : Theme.alpha(Theme.dim, 0.7)
                            }

                            MouseArea {
                                id: weekMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleWeekStart()
                            }

                            Loader {
                                active: weekMouse.containsMouse

                                sourceComponent: Tooltip {
                                    target: weekHeader
                                    text: root.weekStart === 1 ? "Start weeks on Sunday" : "Start weeks on Monday"
                                    shown: true
                                    inPopup: true
                                }
                            }
                        }

                        Item {
                            width: gridArea.gutter
                            height: 20
                        }

                        Repeater {
                            model: root.weekdays

                            Label {
                                required property string modelData

                                width: gridArea.cellWidth
                                height: 20
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData
                                color: Theme.dim
                                font.pixelSize: Theme.fontCaption
                                font.bold: true
                                font.letterSpacing: 1
                            }
                        }
                    }

                    Repeater {
                        model: root.weeks

                        Row {
                            required property var modelData

                            spacing: gridArea.cellSpacing

                            Label {
                                width: gridArea.weekColWidth
                                height: gridArea.cellHeight
                                horizontalAlignment: Text.AlignHCenter
                                text: String(parent.modelData.week)
                                color: Theme.alpha(Theme.dim, 0.55)
                                font.pixelSize: Theme.fontCaption
                            }

                            Item {
                                width: gridArea.gutter
                                height: gridArea.cellHeight
                            }

                            Repeater {
                                model: parent.modelData.days

                                Rectangle {
                                    required property var modelData

                                    width: gridArea.cellWidth
                                    height: gridArea.cellHeight
                                    color: modelData.isToday ? Theme.alpha(Theme.accent, 0.16) : "transparent"
                                    border.width: modelData.isToday ? 1 : 0
                                    border.color: Theme.accent

                                    Label {
                                        anchors.centerIn: parent
                                        text: String(parent.modelData.day)
                                        font.pixelSize: Theme.fontSize
                                        font.bold: parent.modelData.isToday
                                        color: parent.modelData.isToday ? Theme.accent : parent.modelData.inMonth ? Theme.fg : Theme.alpha(Theme.dim, 0.4)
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
