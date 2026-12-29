pragma Singleton
import QtQuick

QtObject {
    id: root

    property string active: "" // "wifi" | "bluetooth" | "agents" | "menu" | "audio" (AudioBar, while expanded) | "plugin:<id>"
    // One of the panels that share the top-right corner is up. Whatever comes
    // out there by itself waits for it.
    readonly property bool cornerHeld: ["wifi", "bluetooth", "agents"].indexOf(active) >= 0
        || active.startsWith("plugin:")
    property string activeHud: "" // "audio" | "brightness"

    function claim(name) {
        active = name
    }

    function release(name) {
        if (active === name) {
            active = ""
        }
    }

    function claimHud(name) {
        activeHud = name
    }

    function releaseHud(name) {
        if (activeHud === name) {
            activeHud = ""
        }
    }
}
