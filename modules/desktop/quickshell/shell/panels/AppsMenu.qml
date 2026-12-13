import QtQuick
import Quickshell
import qs.services
import qs.widgets

Menu {
    placeholder: "Apps"
    width: 480
    fontSize: Theme.fontTitle
    rowHeight: 48
    iconSize: 24
    maxVisibleRows: 9

    items: Array.from(DesktopEntries.applications.values).filter(a => !a.noDisplay).sort((a, b) => a.name.localeCompare(b.name)).map(a => ({
                text: a.name,
                subtitle: a.genericName && a.genericName !== a.name ? a.genericName : (a.comment || ""),
                icon: Theme.iconPath(a.icon) || Quickshell.iconPath("application-x-executable", true),
                search: [a.name, a.genericName, a.comment].concat(Array.from(a.keywords)).join(" "),
                act: () => Ui.launch((a.runInTerminal ? ["foot"] : []).concat(Array.from(a.command)))
            }))
}
