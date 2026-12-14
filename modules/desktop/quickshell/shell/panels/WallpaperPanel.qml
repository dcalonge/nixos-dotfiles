pragma ComponentBehavior: Bound

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import qs.services
import qs.widgets

Item {
    id: root

    readonly property real dpr: QsWindow.window?.devicePixelRatio || 1
    readonly property real borderPx: Theme.px(Theme.border, dpr)
    readonly property real padPx: Theme.px(Theme.pad, dpr)

    property string mode: "wallpapers"
    property real wheelAccum: 0
    property int selectedIndex: 0
    property int themeIndex: 0
    property var allWalls: []
    property bool initializedSelection: false
    property bool sidesReady: false

    readonly property int wallIndex: allWalls.length ? Theme.clamp(selectedIndex, 0, allWalls.length - 1) : -1
    readonly property var currentWall: wallIndex >= 0 ? allWalls[wallIndex] : null

    readonly property var themeEntries: [{
            name: "wallpaper",
            label: "From wallpaper",
            isWallpaper: true
        }].concat(Preferences.themes ?? [])

    readonly property real cardWidth: Theme.px(Theme.clamp(Math.round(width * 0.46), 420, 720), dpr)
    readonly property real cardHeight: Theme.px(Math.round(cardWidth * 0.62), dpr)
    readonly property real sideWidth: Theme.px(Math.round(cardWidth * 0.78), dpr)
    readonly property real sideHeight: Theme.px(Math.round(cardHeight * 0.78), dpr)
    readonly property real cardGap: Theme.px(18, dpr)
    readonly property int visibleRadius: Math.max(1, Math.ceil((width - cardWidth) / (2 * Math.max(1, sideWidth + cardGap))) + 1)

    function rebuildWalls() {
        const list = [];
        for (let i = 0; i < walls.count; i++) {
            const fp = walls.get(i, "filePath");
            if (fp) {
                list.push({
                    filePath: fp
                });
            }
        }
        if (!initializedSelection && list.length > 0) {
            const cur = list.findIndex(w => w.filePath === Wallpaper.current);
            if (cur >= 0)
                selectedIndex = cur;
            initializedSelection = true;
        }
        allWalls = list;
    }

    function stepWall(delta) {
        if (!allWalls.length)
            return;
        selectedIndex = (wallIndex + delta + allWalls.length) % allWalls.length;
    }

    function applyWall(filePath) {
        if (!filePath)
            return;
        Wallpaper.set(filePath);
        Ui.close();
    }

    function pickRandom() {
        if (!allWalls.length)
            return;
        const pick = allWalls[Math.floor(Math.random() * allWalls.length)];
        Wallpaper.set(pick.filePath);
        Ui.close();
    }

    function syncThemeIndex() {
        const idx = themeEntries.findIndex(t => t.name === Preferences.data.theme);
        themeIndex = idx >= 0 ? idx : 0;
    }

    focus: true
    Component.onCompleted: syncThemeIndex()

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            Ui.close();
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_T) {
            mode = mode === "wallpapers" ? "themes" : "wallpapers";
            if (mode === "themes")
                syncThemeIndex();
            event.accepted = true;
            return;
        }

        if (mode === "themes") {
            const cols = 4;
            const [dx, dy] = Theme.direction(event);
            if (dx || dy) {
                themeIndex = Theme.clamp(themeIndex + dx + dy * cols, 0, themeEntries.length - 1);
            } else if (Theme.activates(event)) {
                const entry = themeEntries[themeIndex];
                if (entry)
                    Preferences.applyTheme(entry.name);
            } else {
                return;
            }
            event.accepted = true;
            return;
        }

        if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
            stepWall(-1);
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
            stepWall(1);
        } else if (Theme.activates(event)) {
            if (currentWall)
                applyWall(currentWall.filePath);
        } else if (event.key === Qt.Key_D) {
            Wallpaper.fetchDaily();
            Ui.close();
        } else if (event.key === Qt.Key_R) {
            pickRandom();
        } else {
            return;
        }
        event.accepted = true;
    }

    FolderListModel {
        id: walls
        folder: "file://" + Wallpaper.dir
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.svg"]
        caseSensitive: false
        showDirs: false
        onCountChanged: root.rebuildWalls()
        onStatusChanged: if (status === FolderListModel.Ready)
            root.rebuildWalls()
    }

    component KeyHint: Item {
        id: hint

        property string key: ""
        property string label: ""

        signal clicked

        implicitWidth: hintRow.implicitWidth
        implicitHeight: hintRow.implicitHeight

        Row {
            id: hintRow
            spacing: Theme.px(5, root.dpr)

            Label {
                text: hint.key
                font.pixelSize: Theme.smallSize
                font.bold: true
                color: Theme.accent
                style: Text.Outline
                styleColor: Theme.alpha(Theme.bg, 0.85)
            }

            Label {
                text: hint.label
                font.pixelSize: Theme.smallSize
                color: hintArea.containsMouse ? Theme.fg : Theme.dim
                style: Text.Outline
                styleColor: Theme.alpha(Theme.bg, 0.85)
            }
        }

        MouseArea {
            id: hintArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: hint.clicked()
        }
    }

    Item {
        visible: root.mode === "wallpapers"
        anchors.fill: parent

        WheelHandler {
            enabled: root.mode === "wallpapers"
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                if (event.angleDelta.y === 0)
                    return;
                if (Math.sign(event.angleDelta.y) !== Math.sign(root.wheelAccum))
                    root.wheelAccum = 0;
                root.wheelAccum += event.angleDelta.y;
                if (Math.abs(root.wheelAccum) >= 120) {
                    root.wheelAccum = 0;
                    root.stepWall(-Theme.wheelStep(event));
                }
            }
        }

        Item {
            id: carousel
            anchors.centerIn: parent
            width: parent.width
            height: root.cardHeight

            readonly property real step: root.sideWidth + root.cardGap
            readonly property real centerX: Theme.center(width, root.cardWidth, root.dpr)

            Repeater {
                model: root.allWalls

                Item {
                    id: slice

                    required property var modelData
                    required property int index

                    readonly property int count: root.allWalls.length
                    readonly property int rel: {
                        if (count <= 1)
                            return 0;
                        let d = ((index - root.wallIndex) % count + count) % count;
                        return d > count / 2 ? d - count : d;
                    }
                    readonly property bool isSelected: rel === 0
                    readonly property bool isCurrent: modelData.filePath === Wallpaper.current
                    readonly property bool inWindow: Math.abs(rel) <= root.visibleRadius

                    visible: inWindow
                    x: isSelected ? carousel.centerX : (rel < 0 ? carousel.centerX + rel * carousel.step : carousel.centerX + root.cardWidth + root.cardGap + (rel - 1) * carousel.step)
                    y: isSelected ? 0 : Theme.center(root.cardHeight, root.sideHeight, root.dpr)
                    width: isSelected ? root.cardWidth : root.sideWidth
                    height: isSelected ? root.cardHeight : root.sideHeight
                    z: isSelected ? 100 : 50 - Math.abs(rel)

                    Behavior on x {
                        enabled: slice.inWindow
                        NumberAnimation {
                            duration: 180
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Theme.easeOut
                        }
                    }

                    Behavior on y {
                        enabled: slice.inWindow
                        NumberAnimation {
                            duration: 180
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Theme.easeOut
                        }
                    }

                    Behavior on width {
                        enabled: slice.inWindow
                        NumberAnimation {
                            duration: 180
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Theme.easeOut
                        }
                    }

                    Behavior on height {
                        enabled: slice.inWindow
                        NumberAnimation {
                            duration: 180
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Theme.easeOut
                        }
                    }

                    Loader {
                        active: slice.inWindow
                        anchors.fill: parent

                        sourceComponent: Rectangle {
                            anchors.fill: parent
                            clip: true
                            color: Theme.bg

                            Image {
                                anchors.fill: parent
                                source: (slice.isSelected || root.sidesReady) ? "file://" + slice.modelData.filePath : ""
                                sourceSize: Theme.sourceSize(source, root.cardWidth, root.cardHeight, root.dpr)
                                fillMode: Image.PreserveAspectCrop
                                cache: false
                                asynchronous: true
                                smooth: true
                                opacity: status === Image.Ready ? 1 : 0
                                onStatusChanged: if (slice.isSelected && (status === Image.Ready || status === Image.Error))
                                    root.sidesReady = true
                            }

                            Rectangle {
                                anchors.fill: parent
                                color: Theme.alpha(Theme.bg, slice.isSelected ? 0 : 0.45)

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Theme.animNormal
                                    }
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                color: "transparent"
                                border.color: slice.isSelected ? Theme.accent : slice.isCurrent ? Theme.fg : Theme.alpha(Theme.fg, 0.28)
                                border.width: slice.isSelected ? Theme.border : 1
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: slice.isSelected ? root.applyWall(slice.modelData.filePath) : (root.selectedIndex = slice.index)
                            }
                        }
                    }
                }
            }
        }

        Row {
            x: Theme.center(parent.width, width, root.dpr)
            anchors {
                top: carousel.bottom
                topMargin: Theme.px(14, root.dpr)
            }
            spacing: Theme.px(14, root.dpr)

            KeyHint {
                key: "t"
                label: "Themes"
                onClicked: {
                    root.mode = "themes";
                    root.syncThemeIndex();
                }
            }

            Label {
                text: "·"
                font.pixelSize: Theme.smallSize
                color: Theme.alpha(Theme.dim, 0.5)
                style: Text.Outline
                styleColor: Theme.alpha(Theme.bg, 0.85)
            }

            KeyHint {
                key: "d"
                label: "Daily"
                onClicked: {
                    Wallpaper.fetchDaily();
                    Ui.close();
                }
            }

            Label {
                text: "·"
                font.pixelSize: Theme.smallSize
                color: Theme.alpha(Theme.dim, 0.5)
                style: Text.Outline
                styleColor: Theme.alpha(Theme.bg, 0.85)
            }

            KeyHint {
                key: "r"
                label: "Random"
                onClicked: root.pickRandom()
            }
        }
    }

    Rectangle {
        id: themePanel
        visible: root.mode === "themes"
        x: Theme.center(parent.width, width, root.dpr)
        y: Theme.center(parent.height, height, root.dpr)
        width: Theme.px(Math.min(parent.width - 64, 720), root.dpr)
        height: Theme.pxCeil(themeCol.implicitHeight + 2 * root.padPx + 2 * root.borderPx, root.dpr)
        color: Theme.bg
        border.width: Theme.border
        border.color: Theme.accent

        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: themeCol
            x: root.borderPx + root.padPx
            y: root.borderPx + root.padPx
            width: parent.width - 2 * (root.borderPx + root.padPx)
            spacing: Theme.px(12, root.dpr)

            Item {
                width: parent.width
                height: 24

                Heading {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Matugen Colour Themes"
                }

                Label {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Active: " + Preferences.data.theme
                    color: Theme.accent
                    font.pixelSize: Theme.fontCaption
                    font.bold: true
                }
            }

            Separator {}

            Grid {
                id: themeGrid
                width: parent.width
                columns: 4
                spacing: 10

                readonly property real cardWidth: (width - 3 * spacing) / 4

                Repeater {
                    model: root.themeEntries

                    Column {
                        id: tCard

                        required property var modelData
                        required property int index
                        readonly property bool isCurrent: Preferences.data.theme === modelData.name
                        readonly property bool isSelected: root.themeIndex === index

                        width: themeGrid.cardWidth
                        spacing: 6

                        Rectangle {
                            width: parent.width
                            height: 76
                            clip: true
                            color: tCard.modelData.bg ?? Theme.bg
                            border.width: tCard.isCurrent || tCard.isSelected ? 2 : 1
                            border.color: tCard.isCurrent ? Theme.accent : tCard.isSelected ? Theme.fg : Theme.normalBorder

                            Image {
                                visible: !!tCard.modelData.isWallpaper
                                anchors.fill: parent
                                anchors.margins: 2
                                source: Wallpaper.path ? "file://" + Wallpaper.path : ""
                                sourceSize: Theme.sourceSize(source, Math.max(1, Math.round(themeGrid.cardWidth) - 4), 72, root.dpr)
                                fillMode: Image.PreserveAspectCrop
                                smooth: true
                                mipmap: true
                                cache: false
                                asynchronous: true
                            }

                            Row {
                                visible: !tCard.modelData.isWallpaper
                                anchors.centerIn: parent
                                spacing: 5

                                Repeater {
                                    model: tCard.modelData.isWallpaper ? [] : ["fg", "primary", "secondary", "tertiary", "red"].map(k => tCard.modelData[k])

                                    Rectangle {
                                        required property string modelData

                                        width: 18
                                        height: 18
                                        color: modelData
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: root.themeIndex = tCard.index
                                onClicked: Preferences.applyTheme(tCard.modelData.name)
                            }
                        }

                        Label {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: tCard.modelData.label + (tCard.isCurrent ? "  󰄬" : "")
                            font.pixelSize: Theme.smallSize
                            font.bold: tCard.isCurrent
                            color: tCard.isCurrent ? Theme.accent : Theme.fg
                        }
                    }
                }
            }
        }
    }

    KeyHint {
        visible: root.mode === "themes"
        x: Theme.center(parent.width, width, root.dpr)
        anchors {
            top: themePanel.bottom
            topMargin: Theme.px(14, root.dpr)
        }
        key: "t"
        label: "Wallpapers"
        onClicked: root.mode = "wallpapers"
    }
}
