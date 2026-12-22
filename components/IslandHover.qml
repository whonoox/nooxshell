import QtQuick

// The pointer on an island: a HoverHandler that forgets it when the island's
// window goes.
//
// A HoverHandler hears that the pointer left from the window, and a window
// that is unmapped under the pointer (or given another screen) says nothing.
// It then stays hovered, tells no one of the next pointer that comes or goes,
// and an island that waits for the pointer to leave before it hides waits for
// good. Disabled, it lets go of the pointer and says so.
HoverHandler {
    id: root

    // The island's PanelWindow.
    required property var around

    readonly property var panelScreen: root.around ? root.around.screen : null
    property bool moving: false

    onPanelScreenChanged: {
        root.moving = true
        Qt.callLater(root.moved)
    }

    function moved() { root.moving = false }

    enabled: !root.moving && root.around !== null && root.around.visible
}
