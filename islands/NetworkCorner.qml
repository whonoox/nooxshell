import qs.components
import qs.services
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import QtQuick

// The network corner (hover to open). Wi-Fi, Bluetooth and the agents
// island all come out of the top-right corner, so resting the pointer there
// opens a picker (components/HoverPicker.qml) instead: the Wi-Fi island's
// own glyph in the corner, where that island draws it, then the Bluetooth
// glyph, each in the brand colour while that radio is on and muted while
// it is off, then the agents' robot, and then a button for each plugin in this
// corner (services/Plugins.qml). A click expands that island exactly
// as its shortcut does (a second Super+Ctrl+W or Super+Ctrl+B, or
// Super+Ctrl+I, or a plugin's own key); the shortcuts still open each island directly. It stays
// away while any of them is up, and it is gone before an expanded island
// puts up its twin-dismiss windows. It opens on the primary screen, where
// all of them do.
Scope {
    id: corner

    required property WifiBar wifi
    required property BluetoothBar bluetooth
    required property AgentsBar agents

    // One that is not sound has its button too, muted: its panel says why.
    readonly property var pluginChoices: Plugins.controls
        .filter(function (e) { return e.plugin ? e.plugin.available : e.problem !== "" })
        .map(function (e) {
            return {
                key: "plugin:" + e.pluginId,
                // nf-md-puzzle
                glyph: (e.plugin && e.plugin.glyph) || "\u{f0431}",
                font: e.plugin ? e.plugin.glyphFont : "",
                on: !!e.plugin && e.plugin.lit
            }
        })

    HoverPicker {
        position: "topRight"
        primaryOnly: true
        namespace: "network-corner-main"
        blocked: !(corner.wifi.hideAll && corner.bluetooth.hideAll) || corner.agents.shown || Plugins.panelUp
        // The plugins read whether their button is lit as it comes out, once.
        onOpenChanged: if (open) Plugins.peek()
        choices: [
            { key: "wifi", shape: "wifi", on: Networking.wifiEnabled },
            { key: "bluetooth", shape: "bluetooth", on: !!Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled },
            // nf-md-robot
            { key: "agents", glyph: "\u{f06a9}", on: true }
        ].concat(corner.pluginChoices)
        onPicked: function (key) {
            if (key === "wifi") corner.wifi.expand()
            else if (key === "bluetooth") corner.bluetooth.expand()
            else if (key === "agents") corner.agents.show()
            else Plugins.entry(key.slice("plugin:".length)).openAsked()
        }
    }
}
