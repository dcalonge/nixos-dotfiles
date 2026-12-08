pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.UPower
import qs.services
import qs.widgets

Panel {
    id: root

    readonly property var steps: [0, 1, 2, 3, 5, 10, 15, 20, 30, 45, 60, 90, 120]
    readonly property bool laptop: UPower.displayDevice.isLaptopBattery

    function label(minutes) {
        if (!minutes)
            return "Never";
        return minutes < 60 ? minutes + " min" : minutes / 60 + " h";
    }

    function step(key, direction) {
        const i = Math.max(0, steps.indexOf(Preferences.data[key]));
        Preferences.data[key] = steps[Math.max(0, Math.min(steps.length - 1, i + direction))];
    }

    icon: "󰂄"
    title: "Power"
    keys: [["←→ / h l", "power mode"]]
    Keys.onPressed: event => {
        const [dx] = Theme.direction(event);
        if (dx)
            profiles.cycle(dx);
        event.accepted = dx !== 0;
    }

    Section {
        visible: root.laptop
        title: "Battery"

        BatteryStatus {}
    }

    Section {
        title: "Power mode"

        ProfileSwitch {
            id: profiles
        }
    }

    Section {
        title: "When idle"

        Row {
            spacing: Theme.pad

            Item {
                width: 160
                height: 1
            }

            Label {
                width: 120
                horizontalAlignment: Text.AlignHCenter
                text: "Plugged in"
                color: Theme.dim
            }

            Label {
                visible: root.laptop
                width: 120
                horizontalAlignment: Text.AlignHCenter
                text: "On battery"
                color: Theme.dim
            }
        }

        Repeater {
            model: [["Lock the screen", "Lock"], ["Turn screens off", "Screen"], ["Suspend", "Suspend"]]

            Row {
                id: row

                required property var modelData

                spacing: Theme.pad

                Label {
                    width: 160
                    height: 26
                    text: row.modelData[0]
                }

                Stepper {
                    key: "ac" + row.modelData[1]
                }

                Stepper {
                    visible: root.laptop
                    key: "battery" + row.modelData[1]
                }
            }
        }
    }

    component Stepper: Row {
        id: stepper

        required property string key

        width: 120

        Action {
            flat: true
            text: "\uf104"
            onClicked: root.step(stepper.key, -1)
        }

        Label {
            width: stepper.width - 2 * 26
            height: 26
            horizontalAlignment: Text.AlignHCenter
            text: root.label(Preferences.data[stepper.key])
        }

        Action {
            flat: true
            text: "\uf105"
            onClicked: root.step(stepper.key, 1)
        }
    }
}
