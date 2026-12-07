//@ pragma UseQApplication
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Services.Polkit
import Quickshell.Wayland

ShellRoot {
    Variants {
        model: Quickshell.screens

        Scope {
            id: output

            required property var modelData

            Bar {
                screen: output.modelData
            }

            PanelWindow {
                screen: output.modelData
                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }
                exclusionMode: ExclusionMode.Ignore
                color: Theme.bg
                WlrLayershell.layer: WlrLayer.Background
                WlrLayershell.namespace: "qs-wallpaper"

                Image {
                    anchors.fill: parent
                    source: Wallpaper.path ? "file://" + Wallpaper.path : ""
                    fillMode: Image.PreserveAspectCrop
                    cache: false
                    asynchronous: true
                }
            }
        }
    }

    Notifications {}

    // `qs ipc call ui toggle <name>`, bound to keys in mango.nix
    IpcHandler {
        target: "ui"

        function toggle(name: string): void {
            Ui.toggle(name);
        }
    }

    PolkitAgent {
        id: polkit
        onAuthenticationRequestStarted: Ui.open = "polkit"
        onIsActiveChanged: if (!isActive && Ui.open === "polkit")
            Ui.close()
    }

    // Every menu opens here: centred on the focused screen, on top of everything.
    // Escape or a click outside closes it.
    PanelWindow {
        id: popup

        visible: Ui.open !== ""
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "qs-popup"

        MouseArea {
            anchors.fill: parent
            onClicked: Ui.close()
        }

        Rectangle {
            anchors.centerIn: parent
            width: content.width + 2 * Theme.border
            height: content.height + 2 * Theme.border
            color: Theme.bg
            border.color: Theme.accent
            border.width: Theme.border

            MouseArea {
                anchors.fill: parent
            }

            Loader {
                id: content
                x: Theme.border
                y: Theme.border
                focus: true
                active: popup.visible
                sourceComponent: ({
                        apps,
                        clipboard,
                        emoji,
                        power,
                        updates,
                        wallpaper,
                        weather,
                        wifi,
                        bluetooth,
                        audio,
                        polkit: polkitPanel
                    })[Ui.open] ?? null
                Keys.onEscapePressed: Ui.close()
            }
        }
    }

    Component {
        id: apps

        Menu {
            placeholder: "run"
            items: Array.from(DesktopEntries.applications.values).filter(a => !a.noDisplay).sort((a, b) => a.name.localeCompare(b.name)).map(a => ({
                        text: a.name,
                        search: [a.name, a.genericName].concat(Array.from(a.keywords)).join(" "),
                        act: () => a.runInTerminal ? Quickshell.execDetached(["foot"].concat(Array.from(a.command))) : a.execute()
                    }))
        }
    }

    Component {
        id: clipboard

        Menu {
            id: menu
            placeholder: "clipboard"

            Process {
                command: ["cliphist", "list"]
                running: true
                stdout: StdioCollector {
                    onStreamFinished: menu.items = text.split("\n").filter(line => line).map(line => ({
                                text: line.slice(line.indexOf("\t") + 1),
                                act: () => Quickshell.execDetached(["bash", "-c", 'printf "%s" "$1" | cliphist decode | wl-copy', "bash", line])
                            }))
                }
            }
        }
    }

    Component {
        id: emoji

        Menu {
            id: menu
            placeholder: "copy symbol"

            // Built by quickshell.nix: "<symbol> <name>" per line
            FileView {
                path: Quickshell.env("QS_SYMBOLS")
                onLoaded: menu.items = text().split("\n").filter(line => line).map(line => ({
                            text: line,
                            act: () => Quickshell.execDetached(["wl-copy", line.slice(0, line.indexOf(" "))])
                        }))
            }
        }
    }

    Component {
        id: power

        Menu {
            items: [["logout", "loginctl", "terminate-user", ""], ["suspend", "systemctl", "suspend"], ["reboot", "systemctl", "reboot"], ["poweroff", "systemctl", "poweroff"]].map(([text, ...command]) => ({
                        text,
                        act: () => Quickshell.execDetached(command)
                    }))
        }
    }

    Component {
        id: updates

        Menu {
            placeholder: Updates.busy ? "checking…" : Updates.entries.length + " updates"
            items: [
                {
                    text: "update",
                    detail: "pull and switch",
                    act: () => Quickshell.execDetached(["updater"])
                }
            ].concat(Updates.entries.map(text => ({
                        text
                    })))
            Component.onCompleted: Updates.refresh()
        }
    }

    Component {
        id: wallpaper

        Menu {
            placeholder: "wallpaper"
            items: {
                const files = [];
                for (let i = 0; i < walls.count; i++)
                    files.push(walls.get(i, "filePath"));
                return [
                    {
                        text: "daily",
                        detail: "Bing image of the day",
                        act: Wallpaper.fetchDaily
                    },
                    {
                        text: "random",
                        act: () => Wallpaper.set(files[Math.floor(Math.random() * files.length)])
                    }
                ].concat(files.map(file => ({
                            text: file.slice(file.lastIndexOf("/") + 1),
                            image: file,
                            act: () => Wallpaper.set(file)
                        })));
            }

            FolderListModel {
                id: walls
                folder: "file://" + Wallpaper.dir
                nameFilters: ["*.jpg", "*.jpeg", "*.png"]
                caseSensitive: false
                showDirs: false
            }
        }
    }

    Component {
        id: weather

        WeatherPanel {}
    }

    Component {
        id: wifi

        WifiPanel {}
    }

    Component {
        id: bluetooth

        BluetoothPanel {}
    }

    Component {
        id: audio

        AudioPanel {}
    }

    Component {
        id: polkitPanel

        PolkitPanel {
            flow: polkit.flow
        }
    }
}
