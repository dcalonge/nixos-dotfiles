import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Scope {
    id: root

    readonly property var prefs: Preferences.data
    readonly property var at: Weather.forecast
    readonly property var command: {
        const args = ["wlsunset", "-t", String(prefs.nightTemperature)];
        if (!prefs.nightAuto)
            return args.concat(["-S", prefs.nightEnd, "-s", prefs.nightStart]);
        return at ? args.concat(["-l", String(at.latitude), "-L", String(at.longitude)]) : [];
    }

    IpcHandler {
        target: "nightlight"

        function toggle(): void {
            root.prefs.nightLight = !root.prefs.nightLight;
        }
    }

    Variants {
        model: root.prefs.nightLight && root.command.length ? [JSON.stringify(root.command)] : []

        Process {
            required property string modelData

            command: JSON.parse(modelData)
            running: true
        }
    }
}
