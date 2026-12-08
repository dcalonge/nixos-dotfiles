pragma ComponentBehavior: Bound

import QtQuick
import qs.panels
import qs.services
import qs.widgets

Panel {
    id: root

    icon: "󰏘"
    title: "Theme"

    Section {
        title: "Colours"

        Flow {
            width: parent.width
            spacing: Theme.pad / 2

            Card {
                name: "wallpaper"
                label: "From wallpaper"

                Image {
                    anchors.fill: parent
                    source: Wallpaper.path ? "file://" + Wallpaper.path : ""
                    sourceSize.width: width
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }

            Repeater {
                model: Preferences.themes

                Card {
                    id: themeCard

                    required property var modelData

                    name: modelData.name
                    label: modelData.label
                    color: modelData.bg

                    Row {
                        anchors.centerIn: parent
                        spacing: 4

                        Repeater {
                            model: ["fg", "primary", "secondary", "tertiary", "red"].map(key => themeCard.modelData[key])

                            Rectangle {
                                required property string modelData

                                width: 16
                                height: 16
                                color: modelData
                            }
                        }
                    }
                }
            }
        }
    }

    WallpaperPanel {
        width: parent.width
    }

    component Card: Column {
        id: card

        required property string name
        required property string label
        property alias color: swatch.color
        default property alias content: swatch.data
        readonly property bool current: Preferences.data.theme === name

        width: 150
        spacing: 4

        Item {
            width: parent.width
            height: 72

            Rectangle {
                id: swatch
                anchors.fill: parent
                clip: true
                color: Theme.bg
            }

            Rectangle {
                anchors.fill: parent
                color: "transparent"
                border.width: card.current ? 2 : 1
                border.color: card.current ? Theme.accent : Theme.sel
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Preferences.applyTheme(card.name)
            }
        }

        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: card.label
            color: card.current ? Theme.accent : Theme.fg
        }
    }
}
