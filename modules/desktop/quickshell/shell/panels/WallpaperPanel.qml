pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Qt.labs.folderlistmodel
import qs.services
import qs.widgets

Item {
    id: root

    property string mode: "wallpapers"
    property int selectedIndex: 0
    property int themeIndex: 0
    property string filterText: ""
    property var allWalls: []
    property bool initializedSelection: false

    readonly property var filteredWalls: {
        const q = filterText.trim().toLowerCase();
        if (!q)
            return allWalls;
        return allWalls.filter(w => w.label.toLowerCase().includes(q));
    }
    readonly property int wallIndex: filteredWalls.length ? Math.max(0, Math.min(filteredWalls.length - 1, selectedIndex)) : -1
    readonly property var currentWall: wallIndex >= 0 ? filteredWalls[wallIndex] : null

    readonly property var themeEntries: [{
            name: "wallpaper",
            label: "From wallpaper",
            isWallpaper: true
        }].concat(Preferences.themes ?? [])

    readonly property int expandedWidth: Math.max(420, Math.min(720, Math.round(width * 0.46)))
    readonly property int expandedHeight: Math.round(expandedWidth * 0.62)
    readonly property int sliceWidth: Math.max(76, Math.min(108, Math.round(expandedWidth * 0.145)))
    readonly property int sliceHeight: Math.round(expandedHeight * 0.88)
    readonly property int sliceSpacing: -Math.round(sliceWidth * 0.24)
    readonly property int skewOffset: 24
    readonly property int visibleRadius: Math.max(2, Math.min(6, Math.ceil((width - expandedWidth) / (2 * Math.max(24, sliceWidth + sliceSpacing)))))

    function formatLabel(name) {
        return name.replace(/\.[^.]+$/, "").replace(/[_-]+/g, " ");
    }

    function rebuildWalls() {
        const list = [];
        for (let i = 0; i < walls.count; i++) {
            const fp = walls.get(i, "filePath");
            const fn = walls.get(i, "fileName");
            if (fp) {
                list.push({
                    filePath: fp,
                    fileName: fn,
                    label: formatLabel(fn)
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
        if (!filteredWalls.length)
            return;
        selectedIndex = (wallIndex + delta + filteredWalls.length) % filteredWalls.length;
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
            if (mode === "wallpapers" && filterText.length > 0) {
                filterText = "";
                selectedIndex = 0;
            } else {
                Ui.close();
            }
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Tab || (event.key === Qt.Key_T && filterText === "")) {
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
                themeIndex = Math.max(0, Math.min(themeEntries.length - 1, themeIndex + dx + dy * cols));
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

        if (event.key === Qt.Key_Left || (filterText === "" && event.key === Qt.Key_H)) {
            stepWall(-1);
        } else if (event.key === Qt.Key_Right || (filterText === "" && event.key === Qt.Key_L)) {
            stepWall(1);
        } else if (Theme.activates(event)) {
            if (currentWall)
                applyWall(currentWall.filePath);
        } else if (filterText === "" && event.key === Qt.Key_D) {
            Wallpaper.fetchDaily();
            Ui.close();
        } else if (filterText === "" && event.key === Qt.Key_R) {
            pickRandom();
        } else if (event.key === Qt.Key_Backspace) {
            if (filterText.length > 0) {
                filterText = filterText.slice(0, -1);
                selectedIndex = 0;
            }
        } else if (event.text && event.text.length === 1 && event.text.charCodeAt(0) >= 32 && event.text.charCodeAt(0) !== 127 && (event.modifiers === Qt.NoModifier || event.modifiers === Qt.ShiftModifier)) {
            filterText += event.text;
            selectedIndex = 0;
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

    Rectangle {
        id: topBar
        anchors {
            top: parent.top
            topMargin: 28
            horizontalCenter: parent.horizontalCenter
        }
        z: 200
        width: topRow.implicitWidth + 16
        height: 40
        color: Theme.alpha(Theme.bg, 0.94)
        border.width: Theme.border
        border.color: Theme.accent

        MouseArea {
            anchors.fill: parent
        }

        Row {
            id: topRow
            anchors.centerIn: parent
            spacing: 6

            Action {
                icon: "󰸉"
                text: "Wallpapers"
                active: root.mode === "wallpapers"
                onClicked: root.mode = "wallpapers"
            }

            Action {
                icon: "󰏘"
                text: "Themes"
                active: root.mode === "themes"
                onClicked: {
                    root.mode = "themes";
                    root.syncThemeIndex();
                }
            }

            Rectangle {
                visible: root.mode === "wallpapers"
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 18
                color: Theme.separator
            }

            Action {
                visible: root.mode === "wallpapers"
                icon: "󰖟"
                text: "Daily"
                onClicked: {
                    Wallpaper.fetchDaily();
                    Ui.close();
                }
            }

            Action {
                visible: root.mode === "wallpapers"
                icon: "󰒟"
                text: "Random"
                onClicked: root.pickRandom()
            }
        }
    }

    Item {
        visible: root.mode === "wallpapers"
        anchors.fill: parent

        WheelHandler {
            enabled: root.mode === "wallpapers"
            onWheel: event => {
                const step = Theme.wheelStep(event);
                if (step)
                    root.stepWall(-step);
            }
        }

        Item {
            id: carousel
            anchors.centerIn: parent
            width: parent.width
            height: root.expandedHeight

            readonly property real step: root.sliceWidth + root.sliceSpacing
            readonly property real centerX: (width - root.expandedWidth) / 2

            Repeater {
                model: root.filteredWalls

                Item {
                    id: slice

                    required property var modelData
                    required property int index

                    readonly property int rel: index - root.wallIndex
                    readonly property bool isSelected: rel === 0
                    readonly property bool isCurrent: modelData.filePath === Wallpaper.current
                    readonly property bool inWindow: Math.abs(rel) <= root.visibleRadius
                    readonly property bool shouldLoad: Math.abs(rel) <= root.visibleRadius + 1
                    readonly property real targetX: isSelected ? carousel.centerX : (rel < 0 ? carousel.centerX + rel * carousel.step : carousel.centerX + root.expandedWidth + root.sliceSpacing + (rel - 1) * carousel.step)

                    visible: inWindow
                    x: targetX
                    y: isSelected ? 0 : Math.round((root.expandedHeight - root.sliceHeight) / 2)
                    width: isSelected ? root.expandedWidth : root.sliceWidth
                    height: isSelected ? root.expandedHeight : root.sliceHeight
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
                        active: slice.shouldLoad
                        anchors.fill: parent

                        sourceComponent: Item {
                            id: content

                            readonly property real topLeft: root.skewOffset
                            readonly property real topRight: width
                            readonly property real bottomRight: width - root.skewOffset
                            readonly property real bottomLeft: 0

                            component SliceShape: Shape {
                                id: shape

                                property color fill: "transparent"
                                property color stroke: "transparent"
                                property real strokeWidth: 0

                                anchors.fill: parent
                                antialiasing: true

                                ShapePath {
                                    fillColor: shape.fill
                                    strokeColor: shape.stroke
                                    strokeWidth: shape.strokeWidth
                                    startX: content.topLeft
                                    startY: 0
                                    PathLine {
                                        x: content.topRight
                                        y: 0
                                    }
                                    PathLine {
                                        x: content.bottomRight
                                        y: content.height
                                    }
                                    PathLine {
                                        x: content.bottomLeft
                                        y: content.height
                                    }
                                    PathLine {
                                        x: content.topLeft
                                        y: 0
                                    }
                                }
                            }

                            Item {
                                id: maskShape
                                anchors.fill: parent
                                visible: false
                                layer.enabled: true

                                SliceShape {
                                    fill: "white"
                                }
                            }

                            Item {
                                anchors.fill: parent
                                layer.enabled: true
                                layer.smooth: true
                                layer.effect: MultiEffect {
                                    maskEnabled: true
                                    maskSource: maskShape
                                    maskThresholdMin: 0.3
                                    maskSpreadAtMin: 0.3
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    color: Theme.bg
                                }

                                Image {
                                    anchors.fill: parent
                                    source: "file://" + slice.modelData.filePath
                                    sourceSize: Qt.size(root.expandedWidth, root.expandedHeight)
                                    fillMode: Image.PreserveAspectCrop
                                    cache: false
                                    asynchronous: true
                                    smooth: true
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
                            }

                            SliceShape {
                                stroke: slice.isSelected ? Theme.accent : slice.isCurrent ? Theme.fg : Theme.alpha(Theme.fg, 0.28)
                                strokeWidth: slice.isSelected ? 3 : 1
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

        Label {
            visible: root.filterText !== ""
            anchors {
                top: carousel.bottom
                topMargin: 16
                horizontalCenter: parent.horizontalCenter
            }
            width: root.expandedWidth
            horizontalAlignment: Text.AlignHCenter
            text: root.filteredWalls.length > 0 ? root.filterText : root.filterText + " — no matches"
            font.pixelSize: Theme.fontTitle
            color: Theme.accent
            style: Text.Outline
            styleColor: Theme.alpha(Theme.bg, 0.85)
        }
    }

    Rectangle {
        visible: root.mode === "themes"
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 24
        width: Math.min(parent.width - 64, 720)
        height: themeCol.implicitHeight + 2 * Theme.pad + 2 * Theme.border
        color: Theme.bg
        border.width: Theme.border
        border.color: Theme.accent

        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: themeCol
            x: Theme.border + Theme.pad
            y: Theme.border + Theme.pad
            width: parent.width - 2 * (Theme.border + Theme.pad)
            spacing: 12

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
                                sourceSize: Qt.size(200, 120)
                                fillMode: Image.PreserveAspectCrop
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
}
