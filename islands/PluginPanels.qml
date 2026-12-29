pragma ComponentBehavior: Bound
import qs.components
import qs.services
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

// The plugins on the desktop (services/Plugins.qml; docs/plugins.md): a panel
// for each one in the controls corner, and for every plugin its key and its
// place in `nooxshell toggle`. The buttons are the network corner's
// (islands/NetworkCorner.qml), and the ones in the clock are TimeBar's.
Scope {
    id: root

    IpcHandler {
        target: "plugins"
        // "ok", or "" when no plugin of that name is on.
        function toggle(id: string): string { return Plugins.toggle(id) ? "ok" : "" }
        function open(id: string): string { return root.tell(id, "openAsked") }
        function close(id: string): string { return root.tell(id, "closeAsked") }
        // What bin/plugins asks for when it has changed plugins.toml.
        function reload(): string {
            Plugins.settingsFile.reload()
            return "ok"
        }
        // What is wrong with each, as JSON: { id: text }.
        function status(): string { return JSON.stringify(Plugins.problems()) }
    }

    function tell(id, what) {
        const entry = Plugins.entry(id)
        if (!entry) return ""
        entry[what]()
        return "ok"
    }

    // hypr/quickshell-islands.lua binds quickshell:plugin-<id> (QsPlugins).
    Variants {
        model: Plugins.entries

        Scope {
            id: way
            required property var modelData

            GlobalShortcut {
                name: "plugin-" + way.modelData.pluginId
                description: way.modelData.name
                appid: "quickshell"
                onPressed: Plugins.toggle(way.modelData.pluginId)
            }
        }
    }

    Variants {
        model: Plugins.controls

        CornerPanel {
            id: panel
            required property var modelData
            readonly property var entry: panel.modelData
            // Null until it has loaded, and when it does not.
            readonly property var plugin: panel.entry.trouble === "" ? panel.entry.plugin : null

            slot: "plugin:" + panel.entry.pluginId
            namespace: "plugin-panel-main"
            twinNamespace: "plugin-panel-twin-dismiss"
            title: (panel.plugin && panel.plugin.title) || panel.entry.name
            status: panel.plugin ? panel.plugin.status : ""
            action: panel.plugin ? panel.plugin.action : null
            content: panel.plugin ? panel.plugin.content : trouble
            panelWidth: panel.plugin ? Math.min(440, Math.max(280, panel.plugin.panelWidth)) : 360
            yielding: !!panel.plugin && panel.plugin.yielding
            back: function () { return !!panel.plugin && panel.plugin.back() === true }

            onOpenChanged: panel.entry.open = panel.open
            onShownChanged: panel.entry.shown = panel.shown
            // A command that was missing may have been installed since.
            onOpened: if (panel.entry.missing.length > 0) Plugins.read()

            Connections {
                target: panel.entry
                function onToggleAsked() { panel.toggle() }
                function onOpenAsked() { if (!panel.open) panel.show() }
                function onCloseAsked() { panel.close() }
            }

            Component {
                id: trouble
                Column {
                    spacing: Theme.spacing

                    Text {
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: panel.entry.trouble
                        textFormat: Text.PlainText
                        color: Theme.lightForeground
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }

                    Text {
                        width: parent.width
                        wrapMode: Text.Wrap
                        visible: panel.entry.problem !== ""
                        text: "nooxshell plugin check " + panel.entry.pluginId
                        textFormat: Text.PlainText
                        color: Theme.darkForeground
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
