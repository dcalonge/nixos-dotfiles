import QtQuick
import Quickshell

Menu {
    placeholder: "Search"
    width: 420
    fontSize: 15
    rowHeight: 40
    iconSize: 20

    function iconSource(icon) {
        if (!icon)
            return "";
        if (icon.startsWith("/"))
            return "file://" + icon;
        if (icon.includes("://"))
            return icon;
        return Quickshell.iconPath(icon, true);
    }

    items: Array.from(DesktopEntries.applications.values).filter(a => !a.noDisplay).sort((a, b) => a.name.localeCompare(b.name)).map(a => ({
                text: a.name,
                icon: iconSource(a.icon) || Quickshell.iconPath("application-x-executable", true),
                search: [a.name, a.genericName].concat(Array.from(a.keywords)).join(" "),
                // ponytail: ignores the entry's working directory (Path=), which few apps set
                act: () => Ui.launch((a.runInTerminal ? ["foot"] : []).concat(Array.from(a.command)))
            }))
}
