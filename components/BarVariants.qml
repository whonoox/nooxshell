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

    // The screens the variants are for. A Variants that needs more than the
    // screen in each entry (HotZone) maps over this instead of choosing
    // screens itself.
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

    // Keeps the island on one screen whichever is focused (an island that is
    // expanded). null follows the focus again.
    property var pinnedScreen: null

    // ------------------------------------------------------------------
    // One window that goes from screen to screen
    // ------------------------------------------------------------------
    // Variants makes a delegate for each value in its model and destroys it
    // when the value goes. With the screen itself as the value, every step of
    // the focus onto another monitor tore down each island that follows it
    // and built it again there: eight windows, a frame or more of the shell
    // standing still, just as the workspaces bar was to slide in. So an
    // island on one screen at a time has one entry that stays the same, and
    // the screen is a property of it. Quickshell gives a window that is not
    // mapped another screen for nothing, and one that is mapped a new surface
    // with the same content in it.
    //
    // Every entry has the screen as `screen`, here and with allScreens.
    //
    // leaving: set by the delegate while its island is on its way out. The
    // window stays where it is until that is over, so an island does not go
    // out through the edge of a screen it was not on.
    readonly property var place: QtObject {
        property var screen: null
        property bool leaving: false
        onLeavingChanged: root.follow()
    }
    readonly property var wantedScreen: root.pinnedScreen
        || (root.targetScreens.length > 0 ? root.targetScreens[0] : null)
    onWantedScreenChanged: root.follow()

    function follow() {
        if (root.place.screen === root.wantedScreen) return
        // A screen that has been unplugged is not waited on.
        if (root.place.leaving && Quickshell.screens.indexOf(root.place.screen) >= 0) return
        root.place.screen = root.wantedScreen
    }
    Component.onCompleted: root.follow()

    model: root.allScreens
        ? root.targetScreens.map(function (s) { return { screen: s } })
        : root.place.screen ? [root.place] : []
}
