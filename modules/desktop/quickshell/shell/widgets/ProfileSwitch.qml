pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.UPower
import qs.services

Row {
    id: root

    readonly property var profiles: [
        {
            profile: PowerProfile.PowerSaver,
            icon: "󰾆",
            text: "Saver"
        },
        {
            profile: PowerProfile.Balanced,
            icon: "󰾅",
            text: "Balanced"
        },
        {
            profile: PowerProfile.Performance,
            icon: "󰓅",
            text: "Performance"
        }
    ].filter(p => p.profile !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)

    function cycle(step) {
        const i = profiles.findIndex(p => p.profile === PowerProfiles.profile);
        Preferences.setProfile(profiles[(i + step + profiles.length) % profiles.length].profile);
    }

    width: parent ? parent.width : implicitWidth
    spacing: 6

    Repeater {
        model: root.profiles

        Action {
            required property var modelData

            width: (root.width - root.spacing * (root.profiles.length - 1)) / root.profiles.length
            icon: modelData.icon
            text: modelData.text
            active: PowerProfiles.profile === modelData.profile
            onClicked: Preferences.setProfile(modelData.profile)
        }
    }
}
