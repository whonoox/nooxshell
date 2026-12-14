import qs.services
import Quickshell
import Quickshell.Wayland
import QtQuick

// A small island for an edge several islands share (hover to open):
// resting the pointer on that edge opens this instead of any of them, with
// one button each. A click emits `picked` with the button's key, and the owner
// opens that island exactly as its shortcut does.
//
// It closes when `blocked` turns true (the owner's islands are up: a click
// here, a shortcut, a glance or a HUD of their own), when PopoutCoordinator's
// slot is claimed, or when the pointer leaves it. It takes no keyboard and
// claims no slot, so whatever pops up on its own shows as it always has,
// and closes it.
Scope {
    id: picker

    // Where it comes out: "topRight", a row under the top edge in that
    // corner; "centerLeft", a column on the left edge like the side
    // islands there; or "bottomCenter", a row over the middle of the
    // bottom edge.
    property string position: "topRight"
    // On BarVariants' primary screen only, for islands that open only there.
    property bool primaryOnly: false
    // The buttons, from the corner, the top or the left: { key, on }, plus either
    // shape ("wifi" or "bluetooth", the islands' own corner glyphs) or
    // glyph (a font glyph, in the shell's font unless font names another).
    // on picks the colour: the brand colour, or muted for something
    // switched off.
    property var choices: []
    property bool blocked: false
    // Its layer-shell namespace, which must be in M.island_namespaces
    // (hypr/quickshell-islands.lua) for the islands' blur.
    property string namespace: "hover-picker-main"

    signal picked(string key)

    property bool open: false
    // Still mounted while it goes back into the edge, and after that for
    // as long as the screen around it is still being let go (see Repel).
    property bool shown: false
    // It has had the time it takes to go.
    property bool left: false
    property bool repelling: false
    // The pointer is on it, and has been since it opened.
    property bool hovered: false
    property bool entered: false

    function show() {
        picker.entered = false
        picker.left = false
        picker.open = true
        picker.shown = true
        unmount.stop()
        leave.restart()
    }

    function unmountIfDone() {
        if (!picker.open && picker.left && !picker.repelling) picker.shown = false
    }

    function close() {
        if (!picker.open) return
        picker.open = false
        leave.stop()
        unmount.restart()
    }

    function pick(key) {
        picker.close()
        picker.picked(key)
    }

    onBlockedChanged: if (picker.blocked) picker.close()

    onHoveredChanged: {
        if (picker.hovered) {
            picker.entered = true
            leave.stop()
        } else if (picker.open) {
            leave.restart()
        }
    }

    Connections {
        target: PopoutCoordinator
        function onActiveChanged() {
            if (PopoutCoordinator.active !== "") picker.close()
        }
    }

    // Closes it once the pointer has left, after the hover dwell so a
    // pointer still on the screen edge beside it can come back. A pointer
    // that never reached it (resting on the far end of the strip) gets the
    // usual hide delay.
    Timer {
        id: leave
        interval: picker.entered ? Theme.hotZoneDwell : Theme.hideDelay
        onTriggered: if (!picker.hovered) picker.close()
    }

    Timer {
        id: unmount
        interval: Theme.leaveDuration
        onTriggered: {
            picker.left = true
            picker.unmountIfDone()
        }
    }

    HotZone {
        edge: picker.position === "centerLeft" ? "left" : picker.position === "bottomCenter" ? "bottom" : "top"
        align: picker.position === "topRight" ? "end" : "center"
        length: picker.position === "centerLeft" ? Theme.sidePanelHeight
            : picker.position === "bottomCenter" ? Theme.hotZoneLength : Theme.hotZoneCorner
        primaryOnly: picker.primaryOnly
        armed: !picker.shown && !picker.blocked
        onTriggered: picker.show()
    }

    BarVariants {
        id: pickerVariants
        primaryOnly: picker.primaryOnly
        // Each window gets this picker through its model entry, so it reads
        // its state without reaching outside its delegate.
        model: picker.shown
            ? pickerVariants.targetScreens.map(function (s) { return { screen: s, picker: picker } })
            : []

        PanelWindow {
            id: panel
            required property var modelData
            readonly property var owner: panel.modelData.picker
            readonly property bool side: panel.owner.position === "centerLeft"
            readonly property bool foot: panel.owner.position === "bottomCenter"
            readonly property int count: panel.owner.choices.length
            // Set a moment after it maps, so the card comes out of the edge.
            property bool ready: false
            readonly property bool out: panel.ready && panel.owner.open

            screen: panel.modelData.screen
            // The whole screen, for the card alone: the windows around it
            // give way as it comes out, and what tells Hyprland where it
            // is is drawn at the screen's left edge (see Repel). The mask
            // keeps all of it but the card click-through.
            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.namespace: panel.owner.namespace
            WlrLayershell.layer: Theme.islandLayer
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            mask: Region { item: card }

            Component.onCompleted: Qt.callLater(function () { panel.ready = true })

            // The windows around the card give way as it moves. The owner
            // keeps this window until they are back in place.
            Repel {
                id: repel
                around: scoop
                onBusyChanged: {
                    panel.owner.repelling = repel.busy
                    panel.owner.unmountIfDone()
                }
            }

            // A window that goes while it is shoving (its monitor
            // unplugged) never says it has stopped.
            Component.onDestruction: if (repel.busy && panel.owner) panel.owner.repelling = false

            Item {
                id: card
                // A button: as tall as a top island in the corner, as wide as
                // the side islands' meters on the side.
                readonly property int buttonSize: panel.side
                    ? Theme.sidePanelWidth - Theme.spacing - 2 * Theme.borderWidth
                    : Theme.topIslandHeight - Theme.borderWidth
                readonly property real gap: panel.side ? Theme.spacing / 2 : Theme.spacing
                // The plate under the pointer. In a row a button is the
                // whole of the island's inside across, and its plate
                // stands in from that (Theme.platePad, plateRadius); on
                // the side a button is already a meter bar's width, and
                // its plate is the bar, rounded as the meters' ends are.
                readonly property real platePad: panel.side ? 0 : Theme.platePad
                readonly property real plateRadius: panel.side
                    ? Math.max(4, Theme.rounding - Theme.spacing) : Theme.plateRadius
                // The side islands keep their content this far from the
                // scoop's caps.
                readonly property real capMargin: Theme.rounding + Theme.spacing * 2

                // In the corner there is a flare on one side of the row, in
                // the middle of an edge one on each. The row runs from one
                // end of the island's inside to the other, so the plates at
                // its ends are as far from the island's corners as from its
                // sides.
                readonly property real rowWidth: panel.count * card.buttonSize + Math.max(0, panel.count - 1) * card.gap
                width: panel.side
                    ? Theme.sidePanelWidth
                    : panel.foot
                        ? card.rowWidth + 2 * (Theme.rounding + Theme.borderWidth)
                        : card.rowWidth + Theme.rounding + Theme.borderWidth
                // A row is as tall as the time island, which is the same
                // shape upside down; in the corner it has the flare under
                // it, down the screen's edge, as well.
                height: panel.side
                    ? 2 * card.capMargin + panel.count * card.buttonSize + (panel.count - 1) * card.gap
                    : panel.foot ? Theme.topIslandHeight
                    : Theme.topIslandHeight + Theme.rounding
                // In the corner, against the top and the right; on the
                // side, half way down the left edge; at the bottom, in
                // the middle of it.
                x: panel.side ? islandReveal.offset
                    : panel.foot ? Math.round((panel.width - card.width) / 2)
                    : panel.width - card.width
                y: panel.side ? Math.round((panel.height - card.height) / 2)
                    : panel.foot ? panel.height - card.height - islandReveal.offset
                    : islandReveal.offset

                // Out of its edge and back; see Reveal and ScoopV2.
                Reveal {
                    id: islandReveal
                    shown: panel.out
                    travel: panel.side ? card.width : card.height
                }

                HoverHandler {
                    id: cardHover
                    onHoveredChanged: panel.owner.hovered = cardHover.hovered
                }

                ScoopV2 {
                    id: scoop
                    anchors.fill: parent
                    position: panel.owner.position
                    color: Theme.bgc
                    radius: Theme.rounding
                    cornerRadius: Theme.rounding
                    borderWidth: Theme.borderWidth
                    offset: islandReveal.swing
                }

                // In the corner the first button sits in the corner itself,
                // where the first island draws its own glyph; on the side
                // they run down from the top; at the bottom they run from
                // the left, in the middle, under the border.
                Grid {
                    x: panel.side ? Theme.borderWidth
                        : panel.foot ? (card.width - width) / 2
                        : card.width - width
                    y: panel.side ? card.capMargin
                        : panel.foot ? Theme.borderWidth
                        : 0
                    columns: panel.side ? 1 : Math.max(1, panel.count)
                    spacing: card.gap
                    opacity: scoop.contentOpacity
                    layoutDirection: panel.side || panel.foot ? Qt.LeftToRight : Qt.RightToLeft

                    Repeater {
                        // Each entry carries the picker, so a button reaches
                        // it without reaching outside its delegate.
                        model: panel.owner.choices.map(function (c) {
                            return Object.assign({ picker: panel.owner, size: card.buttonSize,
                                pad: card.platePad, plateRadius: card.plateRadius }, c)
                        })

                        delegate: Item {
                            id: button
                            required property var modelData
                            readonly property color tone: button.modelData.on ? Theme.brand : Theme.muted

                            width: button.modelData.size
                            height: button.modelData.size

                            SelectionHalo {
                                active: buttonMouse.containsMouse
                                pad: -button.modelData.pad
                                radius: button.modelData.plateRadius
                            }

                            // The islands' corner glyphs are drawn for the
                            // top-right corner, so they hang from the button's
                            // top right; a font glyph is centred.
                            WifiGlyph {
                                visible: button.modelData.shape === "wifi"
                                anchors.top: parent.top
                                anchors.right: parent.right
                                scale: buttonMouse.pressed ? 0.9 : 1
                                dotColor: button.tone
                                nearColor: button.tone
                                midColor: button.tone
                                farColor: button.tone
                                Behavior on scale { NumberAnimation { duration: Theme.durationXs } }
                            }

                            BluetoothGlyph {
                                visible: button.modelData.shape === "bluetooth"
                                anchors.top: parent.top
                                anchors.right: parent.right
                                scale: buttonMouse.pressed ? 0.9 : 1
                                dotColor: button.tone
                                nearColor: button.tone
                                farColor: button.tone
                                tailColor: button.tone
                                Behavior on scale { NumberAnimation { duration: Theme.durationXs } }
                            }

                            Text {
                                visible: !button.modelData.shape
                                anchors.centerIn: parent
                                text: button.modelData.glyph || ""
                                color: button.tone
                                font.family: button.modelData.font || Theme.fontFamily
                                font.pixelSize: 16
                                // A font of marks has the one weight, and
                                // a bold made up for it would thicken them.
                                font.weight: button.modelData.font ? Font.Normal : Font.Bold
                                scale: buttonMouse.pressed ? 0.9 : 1
                                Behavior on scale { NumberAnimation { duration: Theme.durationXs } }
                            }

                            MouseArea {
                                id: buttonMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: button.modelData.picker.pick(button.modelData.key)
                            }
                        }
                    }
                }
            }
        }
    }
}
