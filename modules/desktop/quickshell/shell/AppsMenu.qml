import QtQuick
import Quickshell

// The launcher: every desktop entry, searchable by name, generic name and keywords.
Menu {
    placeholder: "run"
    items: Array.from(DesktopEntries.applications.values).filter(a => !a.noDisplay).sort((a, b) => a.name.localeCompare(b.name)).map(a => ({
                text: a.name,
                search: [a.name, a.genericName].concat(Array.from(a.keywords)).join(" "),
                // ponytail: ignores the entry's working directory (Path=), which few apps set
                act: () => Ui.launch((a.runInTerminal ? ["foot"] : []).concat(Array.from(a.command)))
            }))
}
