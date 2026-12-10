import qs.components
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import QtQuick

// The network corner (hover to open). Wi-Fi and Bluetooth both come out of
// the top-right corner, so resting the pointer there opens a picker
// (components/HoverPicker.qml) instead: the Wi-Fi island's own glyph in the
// corner, where that island draws it, and the Bluetooth glyph beside it, in
// the brand colour while that radio is on and muted while it is off. A
// click expands that island exactly as the second press of its shortcut
// does (Super+Ctrl+W, Super+Ctrl+B); the shortcuts still open each island
// directly. It stays away while either island is up, and it is gone before
// an expanded island puts up its twin-dismiss windows. It opens on the
// primary screen, where both islands do.
Scope {
    id: corner

    required property WifiBar wifi
    required property BluetoothBar bluetooth

    HoverPicker {
        position: "topRight"
        primaryOnly: true
        namespace: "network-corner-main"
        blocked: !(corner.wifi.hideAll && corner.bluetooth.hideAll)
        choices: [
            { key: "wifi", shape: "wifi", on: Networking.wifiEnabled },
            { key: "bluetooth", shape: "bluetooth", on: !!Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled }
        ]
        onPicked: function (key) {
            if (key === "wifi") corner.wifi.expand()
            else corner.bluetooth.expand()
        }
    }
}
