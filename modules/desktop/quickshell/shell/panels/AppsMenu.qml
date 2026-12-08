import QtQuick
import Quickshell
import qs.services
import qs.widgets

Menu {
    placeholder: "Search"
    width: 420
    fontSize: 15
    rowHeight: 40
    iconSize: 20

    items: Array.from(DesktopEntries.applications.values).filter(a => !a.noDisplay).sort((a, b) => a.name.localeCompare(b.name)).map(a => ({
                text: a.name,
                icon: Theme.iconPath(a.icon) || Quickshell.iconPath("application-x-executable", true),
                search: [a.name, a.genericName].concat(Array.from(a.keywords)).join(" "),
                // ponytail: ignores the entry's working directory (Path=), which few apps set
                act: () => Ui.launch((a.runInTerminal ? ["foot"] : []).concat(Array.from(a.command)))
            }))
}
