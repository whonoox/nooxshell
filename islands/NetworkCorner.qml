import qs.components
import qs.services
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Wayland
import QtQuick

// The network corner (hover to open). Wi-Fi and Bluetooth both come out of
// the top-right corner, so resting the pointer there opens this small
// island instead: a Wi-Fi and a Bluetooth glyph, in the brand colour while
// that radio is on and muted while it is off. A click expands that island
// exactly as the second press of its shortcut does (Super+Ctrl+W,
// Super+Ctrl+B); the shortcuts still open each island directly.
//
// It closes when either island opens (from here, a shortcut, or a glance of
// its own after a connection change), when another panel claims the popout
// slot, or when the pointer leaves it. It takes no keyboard and claims no
// slot, so an automatic glance shows as it always has and closes it; it is
// gone before an expanded island puts up its twin-dismiss windows. It opens
// on the primary screen, where both islands do.
Scope {
    id: corner

    required property WifiBar wifi
    required property BluetoothBar bluetooth

    property bool open: false
    // Still mounted while it slides away.
    property bool shown: false
    // The pointer is on it, and has been since it opened.
    property bool hovered: false
    property bool entered: false

    readonly property bool islandsHidden: corner.wifi.hideAll && corner.bluetooth.hideAll
    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property bool bluetoothOn: !!Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled

    function show() {
        corner.entered = false
        corner.open = true
        corner.shown = true
        unmount.stop()
        leave.restart()
    }

    function close() {
        if (!corner.open) return
        corner.open = false
        leave.stop()
        unmount.restart()
    }

    function pick(name) {
        corner.close()
        if (name === "wifi") corner.wifi.expand()
        else corner.bluetooth.expand()
    }

    onIslandsHiddenChanged: if (!corner.islandsHidden) corner.close()

    onHoveredChanged: {
        if (corner.hovered) {
            corner.entered = true
            leave.stop()
        } else if (corner.open) {
            leave.restart()
        }
    }

    Connections {
        target: PopoutCoordinator
        function onActiveChanged() {
            if (PopoutCoordinator.active !== "") corner.close()
        }
    }

    // Closes it once the pointer has left, after the hover dwell so a
    // pointer still on the screen edge beside it can come back. A pointer
    // that never reached it (resting on the far end of the corner's strip)
    // gets the usual hide delay.
    Timer {
        id: leave
        interval: corner.entered ? Theme.hotZoneDwell : Theme.hideDelay
        onTriggered: if (!corner.hovered) corner.close()
    }

    Timer {
        id: unmount
        interval: Theme.durationLg
        onTriggered: if (!corner.open) corner.shown = false
    }

    HotZone {
        edge: "top"
        align: "end"
        primaryOnly: true
        armed: !corner.shown && corner.islandsHidden
        onTriggered: corner.show()
    }

    BarVariants {
        id: cornerVariants
        primaryOnly: true
        // Each window gets this island through its model entry, so it reads
        // its state without reaching outside its delegate.
        model: corner.shown
            ? cornerVariants.targetScreens.map(function (s) { return { screen: s, corner: corner } })
            : []

        PanelWindow {
            id: panel
            required property var modelData
            readonly property var owner: panel.modelData.corner
            // Set a moment after it maps, so the card slides in.
            property bool ready: false

            screen: panel.modelData.screen
            anchors.top: true
            anchors.right: true
            implicitWidth: card.width
            implicitHeight: card.height
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.namespace: "network-corner-main"
            WlrLayershell.layer: Theme.islandLayer
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            mask: Region { item: card }

            Component.onCompleted: Qt.callLater(function () { panel.ready = true })

            Item {
                id: card
                readonly property int side: Theme.topIslandHeight - Theme.borderWidth

                anchors.right: parent.right
                y: panel.ready && panel.owner.open ? 0 : -(height + 30)
                width: 2 * card.side + Theme.spacing * 2 + Theme.rounding + Theme.borderWidth
                height: Theme.topIslandHeight + Theme.rounding

                Behavior on y {
                    NumberAnimation { duration: Theme.durationLg; easing.type: Easing.OutCubic }
                }

                HoverHandler {
                    id: cardHover
                    onHoveredChanged: panel.owner.hovered = cardHover.hovered
                }

                ScoopV2 {
                    anchors.fill: parent
                    position: "topRight"
                    color: Theme.bgc
                    radius: Theme.rounding
                    cornerRadius: Theme.rounding
                }

                // Wi-Fi in the corner, where the Wi-Fi island's own glyph
                // sits, and Bluetooth beside it. Each glyph is drawn for the
                // corner, so it is anchored to its button's top right, and
                // a square button as tall as the island centres it.
                Row {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    spacing: Theme.spacing
                    layoutDirection: Qt.RightToLeft

                    Rectangle {
                        id: wifiButton
                        width: card.side
                        height: card.side
                        radius: Theme.rounding / 2
                        color: wifiMouse.containsMouse ? Theme.selectedFill : "transparent"
                        border.width: Theme.selectedBorderWidth
                        border.color: wifiMouse.containsMouse ? Theme.selectedBorder : "transparent"

                        WifiGlyph {
                            readonly property color tone: panel.owner.wifiOn ? Theme.brand : Theme.muted
                            anchors.top: parent.top
                            anchors.right: parent.right
                            scale: wifiMouse.pressed ? 0.9 : 1
                            dotColor: tone
                            nearColor: tone
                            midColor: tone
                            farColor: tone
                            Behavior on scale { NumberAnimation { duration: Theme.durationXs } }
                        }

                        MouseArea {
                            id: wifiMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.owner.pick("wifi")
                        }
                    }

                    Rectangle {
                        id: bluetoothButton
                        width: card.side
                        height: card.side
                        radius: Theme.rounding / 2
                        color: bluetoothMouse.containsMouse ? Theme.selectedFill : "transparent"
                        border.width: Theme.selectedBorderWidth
                        border.color: bluetoothMouse.containsMouse ? Theme.selectedBorder : "transparent"

                        BluetoothGlyph {
                            readonly property color tone: panel.owner.bluetoothOn ? Theme.brand : Theme.muted
                            anchors.top: parent.top
                            anchors.right: parent.right
                            scale: bluetoothMouse.pressed ? 0.9 : 1
                            dotColor: tone
                            nearColor: tone
                            farColor: tone
                            tailColor: tone
                            Behavior on scale { NumberAnimation { duration: Theme.durationXs } }
                        }

                        MouseArea {
                            id: bluetoothMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.owner.pick("bluetooth")
                        }
                    }
                }
            }
        }
    }
}
