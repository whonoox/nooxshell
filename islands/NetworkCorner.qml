import qs.components
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import QtQuick

// The network corner (hover to open). Wi-Fi, Bluetooth and the agents
// island all come out of the top-right corner, so resting the pointer there
// opens a picker (components/HoverPicker.qml) instead: the Wi-Fi island's
// own glyph in the corner, where that island draws it, then the Bluetooth
// glyph, each in the brand colour while that radio is on and muted while
// it is off, then the agents' robot. A click expands that island exactly
// as its shortcut does (a second Super+Ctrl+W or Super+Ctrl+B, or
// Super+Ctrl+I); the shortcuts still open each island directly. It stays
// away while any of them is up, and it is gone before an expanded island
// puts up its twin-dismiss windows. It opens on the primary screen, where
// all three islands do.
Scope {
    id: corner

    required property WifiBar wifi
    required property BluetoothBar bluetooth
    required property AgentsBar agents

    HoverPicker {
        position: "topRight"
        primaryOnly: true
        namespace: "network-corner-main"
        blocked: !(corner.wifi.hideAll && corner.bluetooth.hideAll) || corner.agents.shown
        choices: [
            { key: "wifi", shape: "wifi", on: Networking.wifiEnabled },
            { key: "bluetooth", shape: "bluetooth", on: !!Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled },
            // nf-md-robot
            { key: "agents", glyph: "\u{f06a9}", on: true }
        ]
        onPicked: function (key) {
            if (key === "wifi") corner.wifi.expand()
            else if (key === "bluetooth") corner.bluetooth.expand()
            else corner.agents.show()
        }
    }
}
