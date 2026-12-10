import qs.services
import Quickshell
import Quickshell.Wayland
import QtQuick

// The click-to-close overlays an open panel puts on the other monitors.
// While `active`, every screen not in `exclude` (the screens the panel's
// own windows are on) gets a transparent full-screen window on the
// islands' layer; a press anywhere on one emits `dismissed`, and the
// panel closes itself as an outside click on its own screen would. They
// never take the keyboard, so the panel keeps it until it closes.
//
// `namespace` is the layer-shell namespace (`<island>-panel-twin-dismiss`).
// The overlays are deliberately not in M.island_namespaces
// (hypr/quickshell-islands.lua): fully transparent, a blur pass on them
// would cost and show nothing.
Variants {
    id: twins

    property bool active: false
    property var exclude: []
    property string namespace: "panel-twin-dismiss"

    signal dismissed()

    // Each window gets these overlays through its model entry, so it
    // reaches them without reaching outside its delegate.
    model: twins.active
        ? Quickshell.screens
            .filter(function (s) { return twins.exclude.indexOf(s) < 0 })
            .map(function (s) { return { screen: s, owner: twins } })
        : []

    PanelWindow {
        id: twin
        required property var modelData
        screen: twin.modelData.screen

        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.namespace: twin.modelData.owner.namespace
        WlrLayershell.layer: Theme.islandLayer
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: twin.modelData.owner.dismissed()
        }
    }
}
