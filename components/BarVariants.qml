import qs.services
import Quickshell
import Quickshell.Hyprland
import QtQuick

Variants {
    id: root

    // When true, targets only the primary display: Theme.primaryScreen,
    // primary_monitor in config.toml, else the first screen.
    // Used by: BluetoothBar, WifiBar, NotificationPanel, NetworkCorner
    property bool primaryOnly: false
    property alias onlyPrimary: root.primaryOnly

    // When true, targets all detected displays (e.g. RoundedOverlay)
    property bool allScreens: false
    property alias everyScreen: root.allScreens

    // Reactively track the active monitor name from Hyprland
    readonly property string activeMonName: {
        if (Hyprland.focusedMonitor && Hyprland.focusedMonitor.name) {
            return Hyprland.focusedMonitor.name
        }
        if (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.monitor && Hyprland.focusedWorkspace.monitor.name) {
            return Hyprland.focusedWorkspace.monitor.name
        }
        return ""
    }

    readonly property var activeScreen: {
        var screens = Quickshell.screens
        if (!screens || screens.length === 0) return null
        if (screens.length === 1) return screens[0]

        // Hyprland not answering yet (shell start): the primary screen.
        var targetName = root.activeMonName
        if (targetName) {
            for (var i = 0; i < screens.length; i++) {
                if (screens[i].name === targetName) {
                    return screens[i]
                }
            }
        }
        return Theme.primaryScreen
    }

    // The screens the variants are for, which `model` is. A Variants that
    // needs more than the screen in each entry (HotZone) maps over this
    // instead of choosing screens itself.
    readonly property var targetScreens: {
        var screens = Quickshell.screens
        if (!screens || screens.length === 0) return []
        if (root.allScreens) {
            return screens
        }
        if (root.primaryOnly) {
            return [Theme.primaryScreen]
        }
        // Default: display ONLY on the active workspace / focused monitor
        return root.activeScreen ? [root.activeScreen] : [Theme.primaryScreen]
    }

    model: root.targetScreens
}
