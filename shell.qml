//@ pragma DefaultEnv QS_NO_RELOAD_POPUP=1
//@ pragma DefaultEnv QSG_RENDER_LOOP=threaded
import qs.dev
import qs.islands
import qs.services
import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    // The theme reaches Omarchy's stock shell over IPC. This shell is a
    // separate Quickshell instance, so it has to expose the same
    // interface to be told about a theme change.
    //
    // Watching the theme files is not enough: omarchy-theme-set replaces
    // the whole theme directory (rm -rf, then mv), which destroys the
    // inode a file watch is attached to. The theme arrives over IPC
    // instead, which is exact and immediate.
    IpcHandler {
        target: "shell"

        function ping(): string {
            return "ok"
        }

        function applyTheme(colorsB64: string, shellB64: string): string {
            var colorsRaw = ""
            try {
                colorsRaw = Qt.atob(String(colorsB64 || ""))
            } catch (e) {
                colorsRaw = ""
            }

            Theme.loadSkin()
            if (colorsRaw) {
                Theme.loadColors(colorsRaw)
            }

            return "ok"
        }
    }

    WorkspaceBar{}
    TimeBar{}
    BatteryBar{}
    AudioBar { id: audioBar }
    BrightnessBar { id: brightnessBar }
    // Hover to open for the left edge the two share.
    LevelsPicker {
        audio: audioBar
        brightness: brightnessBar
    }
    WifiBar { id: wifiBar }
    BluetoothBar { id: bluetoothBar }
    AgentsBar { id: agentsBar }
    // The plugins in the same corner, a panel each.
    PluginPanels{}
    // Hover to open for the corner they all share.
    NetworkCorner {
        wifi: wifiBar
        bluetooth: bluetoothBar
        agents: agentsBar
    }
    RoundedOverlay{}
    OmarchyMenu { id: omarchyMenu }
    NotificationPanel{}
    ScoopTestPanel{}
    WallpaperPicker { id: wallpaperPicker }
    ThemePicker { id: themePicker }
    // Hover to open for the bottom edge: the menu, its Apps list and the
    // two pickers, one button each.
    MenuPicker {
        menu: omarchyMenu
        wallpaper: wallpaperPicker
        theme: themePicker
    }
    ToggleBar{}
    CursorXRay{}
    TileGroups{}

    // Only while on: nothing plays and no keys are reported otherwise.
    LazyLoader {
        active: ToggleState.keySounds
        source: Qt.resolvedUrl("islands/KeySounds.qml")
    }

    // The horse on the screen edges, only while on too.
    LazyLoader {
        active: ToggleState.companion
        source: Qt.resolvedUrl("islands/Hoox.qml")
    }
}
