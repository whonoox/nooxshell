import qs.services
import Quickshell
import Quickshell.Wayland
import QtQuick

// A hover strip on the screen edge where an island comes out (hover to
// open). When the pointer rests on it for Theme.hotZoneDwell, `triggered`
// fires; the island connects it to the function its shortcut calls, so it
// opens exactly as from the keyboard and closes the way it always does.
//
// It is Theme.hotZoneDepth deep, inside the narrowest gap between a window
// and the screen edge, so no window lies under it. It is on the Top layer:
// under the islands on Overlay, so an open island takes its own edge, and
// under a fullscreen window, so a game or a video keeps the screen edge. A
// layer rule in hypr/quickshell-islands.lua also puts it under every other
// Top surface, such as Omarchy's own bar. It never takes the keyboard and
// reserves no space.
//
// Its windows exist only while it is armed (the island closed) and
// hover_open is on. There is one on every screen, so each monitor's edge
// works; the island opens where it always does, on the focused monitor,
// which Hyprland moves to the pointer's.
BarVariants {
    id: zone

    // The screen edge: "top", "bottom", "left" or "right".
    property string edge: "top"
    // Where along it: "start" (the left or top end), "center" or "end". At
    // either end it is a corner, an L along both edges that meet there, so
    // a pointer thrown into the corner from either side lands on it.
    property string align: "center"
    // Along the edge for a centred strip; each arm of a corner.
    property int length: zone.align === "center" ? Theme.hotZoneLength : Theme.hotZoneCorner
    property bool armed: true

    signal triggered()

    // Every screen, as BarVariants picks them, rather than its focused one;
    // with primaryOnly, only the screen an island that is primaryOnly opens
    // on. Each window gets this zone through its model entry, so it reads
    // its settings without reaching outside its delegate.
    allScreens: !zone.primaryOnly
    model: zone.armed && Theme.hoverOpen
        ? zone.targetScreens.map(function (s) { return { screen: s, zone: zone } })
        : []

    PanelWindow {
        id: strip
        required property var modelData
        readonly property var owner: strip.modelData.zone

        readonly property bool vertical: strip.owner.edge === "left" || strip.owner.edge === "right"
        readonly property bool corner: strip.owner.align !== "center"
        readonly property bool atTop: strip.owner.edge === "top" || (strip.vertical && strip.owner.align === "start")
        readonly property bool atBottom: strip.owner.edge === "bottom" || (strip.vertical && strip.owner.align === "end")
        readonly property bool atLeft: strip.owner.edge === "left" || (!strip.vertical && strip.owner.align === "start")
        readonly property bool atRight: strip.owner.edge === "right" || (!strip.vertical && strip.owner.align === "end")
        readonly property int depth: Theme.hotZoneDepth

        // A pointer already resting here when the strip appears (the island
        // it opened has just closed with the pointer still on the edge) has
        // to leave first, or the island would come straight back.
        property bool parked: false

        screen: strip.modelData.screen
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.namespace: "quickshell-hot-zone"
        WlrLayershell.layer: Theme.hotZoneLayer
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        // Not anchored along the edge: layer-shell centres it there.
        anchors.top: strip.atTop
        anchors.bottom: strip.atBottom
        anchors.left: strip.atLeft
        anchors.right: strip.atRight

        // A corner is a square, of which only the two arms take the pointer.
        implicitWidth: strip.corner || !strip.vertical ? strip.owner.length : strip.depth
        implicitHeight: strip.corner || strip.vertical ? strip.owner.length : strip.depth

        // The arm along the top or bottom edge, and the one along the left
        // or right edge; a centred strip has only its own, the whole window.
        mask: Region {
            x: 0
            y: strip.atTop ? 0 : strip.implicitHeight - strip.depth
            width: strip.corner || !strip.vertical ? strip.implicitWidth : 0
            height: strip.depth

            Region {
                x: strip.atLeft ? 0 : strip.implicitWidth - strip.depth
                y: 0
                width: strip.corner || strip.vertical ? strip.depth : 0
                height: strip.implicitHeight
            }
        }

        Timer {
            id: settle
            interval: Theme.hotZoneDwell
            running: true
        }

        // Fired a moment later rather than in here: opening the island
        // disarms the zone, which takes this window away.
        Timer {
            id: dwell
            interval: Theme.hotZoneDwell
            onTriggered: Qt.callLater(strip.owner.triggered)
        }

        Item {
            anchors.fill: parent

            HoverHandler {
                id: hover
                onHoveredChanged: {
                    if (!hover.hovered) {
                        strip.parked = false
                        dwell.stop()
                    } else if (settle.running) {
                        strip.parked = true
                    } else if (!strip.parked) {
                        dwell.restart()
                    }
                }
            }
        }
    }
}
