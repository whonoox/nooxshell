import Quickshell
import QtQuick

// What every plugin has, whatever area it is in. A plugin's Main.qml is a
// ControlsPlugin or a TimePlugin, which are this and what their area asks for.
//
// This directory is the plugin interface: what is here is promised to
// plugins (docs/plugins.md). Adding to it raises API_NEWEST in bin/plugins;
// taking anything away raises API_OLDEST too.
Scope {
    id: root

    // The shell's side of it (an entry of services/Plugins.qml). Not for the
    // plugin, which has everything it needs below.
    property var host: null

    // It is on screen: its panel is open, or the clock it is in.
    readonly property bool open: !!root.host && root.host.open
    // Its settings by name, from plugins.toml; one left out has its default.
    // They change as the file is saved.
    readonly property var settings: root.host ? root.host.settings : ({})

    // It came on screen, and it left.
    signal opened()
    signal closed()

    // A file of the plugin's own, to run or to read.
    function path(file: string): string {
        return (root.host ? root.host.dir : "") + "/" + file
    }

    // Puts it away.
    function close() {
        if (root.host) root.host.closeAsked()
    }
}
