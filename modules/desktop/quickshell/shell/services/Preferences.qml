pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Singleton {
    id: root

    readonly property alias data: adapter
    readonly property string themesDir: Quickshell.env("HOME") + "/.config/matugen/themes"
    property var themes: []

    function setProfile(profile) {
        PowerProfiles.profile = profile;
        adapter.powerProfile = profile;
    }

    function applyTheme(name) {
        adapter.theme = name;
        if (name === "wallpaper")
            Quickshell.execDetached(["matugen", "image", Wallpaper.current || Wallpaper.link]);
        else
            Quickshell.execDetached(["matugen", "json", `${themesDir}/${name}.json`]);
    }

    FileView {
        path: Quickshell.statePath("preferences.json")
        printErrors: false
        onAdapterUpdated: writeAdapter()
        onLoaded: if (adapter.powerProfile >= 0)
            PowerProfiles.profile = adapter.powerProfile

        JsonAdapter {
            id: adapter

            property string theme: "wallpaper"
            property int powerProfile: -1
            property bool dnd: false
            property bool showBatteryPercent: true
            property int weekStart: 1
            property bool nightLight: false
            property bool nightAuto: true
            property string nightStart: "20:00"
            property string nightEnd: "07:00"
            property int nightTemperature: 4000
            property int acLock: 10
            property int acSuspend: 0
            property int batteryLock: 5
            property int batterySuspend: 15
        }
    }

    FileView {
        path: root.themesDir + "/index.json"
        printErrors: false
        onLoaded: {
            try {
                root.themes = JSON.parse(text());
            } catch (e) {
                root.themes = [];
            }
        }
    }
}
