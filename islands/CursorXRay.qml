import qs.components
import qs.services
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Shapes
import "../models/CursorGlyphs.js" as CursorGlyphs

// The X-Ray cursor: a pane of frosted glass in the shape of the cursor,
// drawn on a layer of its own that Hyprland blurs with xray.
//
// It takes every shape the real cursor would: the arrow, the hand over a
// link, the beam over text, the arrows on a window edge. Hyprland has no
// way to ask which one, so the real cursor is made to say it. While X-Ray
// is on it is drawn from a theme of blank images (see QsCursor in
// hypr/quickshell-islands.lua), and bin/cursor-tracker reads the shape off
// the size of the image now showing. The tracker also says where the
// pointer is and what the real cursor is doing, all as events from the
// compositor; nothing is polled.
//
// The glass is drawn while the real cursor is one of those blank images,
// and stays where it is when the real cursor hides (see stayWhenHidden).
// It stands back for a cursor an application draws itself, which the blank
// theme does not reach.
Scope {
    id: root

    // Synchronized with global ToggleState singleton
    property bool active: ToggleState.cursorXRay
    property real cursorX: 0
    property real cursorY: 0

    // The size of the arrow, in screen pixels. The other shapes are sized
    // against it (see models/CursorGlyphs.js).
    property real cursorSize: 14

    // Border width in screen pixels (1.0 = razor-thin 1px hairline border, 0.0 = borderless)
    property real borderWidth: 0.0

    // ---- What the tracker says

    // "shapes" once it reports shapes, "legacy" when it can only report the
    // position (no cursor capture protocol), "" until it has said which.
    property string mode: ""

    // The shape wanted, as a CSS cursor name.
    property string shape: "default"

    // The real cursor: "theme" (one of the blank images, so the glass
    // stands in for it), "hidden" (none, as while typing) or "other" (drawn
    // by an application, or not swapped yet).
    property string real: ""

    // The blank theme has been asked for.
    property bool blank: false

    // Swapping the theme hides the real cursor for half a second (see
    // QsCursor). The glass stays over that gap, when the cursor was on
    // screen going into it.
    property bool bridge: false

    // A shape to show whatever the real one is, for looking at them
    // (`qs ipc call cursorXRay preview text`).
    property string preview: ""

    readonly property var glyph: CursorGlyphs.glyph(root.preview !== "" ? root.preview : root.shape)

    // Phosphor's arrow spans 187.28 of its 256 units, from the tip at
    // (36.72, 36.72) to the end of the tail.
    readonly property real glyphScale: root.cursorSize / 187.28 * root.glyph.size

    // The glass stays when the real cursor hides, as it does at the first
    // key pressed (cursor:hide_on_key_press): a screenshot taken with a key
    // still has the cursor in it. False makes it hide with the real one.
    property bool stayWhenHidden: true

    readonly property bool shown: root.mode === "shapes"
        ? (root.real === "theme" || (root.real === "hidden" && (root.bridge || (root.active && root.stayWhenHidden))))
        : (root.mode === "legacy" && root.active)

    property real cursorScaleFactor: 0.85
    property real cursorOpacity: 0.0

    onActiveChanged: {
        if (root.active) {
            root.open()
        } else {
            root.close()
        }
    }

    onShownChanged: {
        showAnim.stop()
        hideAnim.stop()
        if (root.shown)
            showAnim.start()
        else
            hideAnim.start()
    }

    // A shell that went down with X-Ray on left the blank theme behind.
    Component.onCompleted: Hyprland.dispatch("function() if QsCursor and QsCursor.on then QsCursor.set(false) end end")

    Component.onDestruction: {
        // Guarantee the real cursor is back when quickshell terminates
        Quickshell.execDetached(["hyprctl", "eval",
            "if QsCursor and QsCursor.restore then QsCursor.restore() else hl.config({ cursor = { invisible = false } }) end"])
    }

    // ---- Open / Close / Toggle Flow ----

    // The tracker's first line says which way the real cursor is put out of
    // sight. It is still running, and has said, when X-Ray comes back on
    // right after going off.
    function open() {
        initPosProc.running = true
        if (root.mode === "shapes")
            root.setBlank(true)
        else if (root.mode === "legacy")
            root.setInvisible(true)
    }

    function close() {
        if (root.blank)
            root.setBlank(false)
        else if (root.mode === "legacy")
            root.setInvisible(false)
    }

    function toggle() {
        ToggleState.toggleCursorXRay()
    }

    function setBlank(on) {
        root.blank = on
        Hyprland.dispatch("function() if QsCursor then QsCursor.set(" + on + ") end end")
        settleTimer.restart()
    }

    // Without shapes the real cursor is simply hidden, and the arrow drawn
    // wherever it is.
    function setInvisible(on) {
        Quickshell.execDetached(["hyprctl", "eval", "hl.config({ cursor = { invisible = " + on + " } })"])
    }

    function setReal(next) {
        if (next !== "hidden")
            root.bridge = false
        else if (settleTimer.running && root.real !== "hidden" && root.real !== "")
            root.bridge = true
        root.real = next
    }

    // How long a swap of the theme takes at most: the 550 ms QsCursor keeps
    // the cursor hidden, and the half second Hyprland can take to notice it
    // is to show again. The tracker runs on that long after X-Ray goes off,
    // so the glass hands over to the real cursor without a gap.
    Timer {
        id: settleTimer
        interval: 1300
        onTriggered: root.bridge = false
    }

    // ---- Snappy Micro-Animations ----
    ParallelAnimation {
        id: showAnim
        NumberAnimation {
            target: root
            property: "cursorScaleFactor"
            from: root.cursorScaleFactor
            to: 1.0
            duration: Theme.durationXs
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: root
            property: "cursorOpacity"
            from: root.cursorOpacity
            to: 1.0
            duration: 100
            easing.type: Easing.OutCubic
        }
    }

    ParallelAnimation {
        id: hideAnim
        NumberAnimation {
            target: root
            property: "cursorScaleFactor"
            from: root.cursorScaleFactor
            to: 0.85
            duration: 90
            easing.type: Easing.InCubic
        }
        NumberAnimation {
            target: root
            property: "cursorOpacity"
            from: root.cursorOpacity
            to: 0.0
            duration: 80
            easing.type: Easing.InCubic
        }
    }

    // ---- Initial Position Helper ----
    Process {
        id: initPosProc
        command: ["hyprctl", "cursorpos"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var raw = String(text || "").trim()
                var parts = raw.split(",")
                if (parts.length === 2) {
                    var x = parseFloat(parts[0].trim())
                    var y = parseFloat(parts[1].trim())
                    if (!isNaN(x) && !isNaN(y)) {
                        root.cursorX = x
                        root.cursorY = y
                    }
                }
            }
        }
    }

    // ---- The tracker (src/cursor_tracker.c) ----
    // One line per change: "X Y" for the position, "shape NAME",
    // "real STATE", and "ready" or "legacy" first of all.
    Process {
        id: trackerProc
        running: root.active || settleTimer.running
        // The built tracker when it is there, else the Python fallback,
        // both from this shell's own bin/ (root-relative, so a moved QML
        // file or another config path still finds them).
        command: [
            "bash", "-c",
            "if [ -x \"$1\" ]; then exec \"$1\"; else exec python3 -u \"$2\"; fi",
            "bash", Quickshell.shellPath("bin/cursor-tracker"), Quickshell.shellPath("bin/cursor-tracker.py")
        ]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: function(data) {
                var parts = String(data || "").trim().split(" ")
                if (parts.length === 2 && parts[0] === "shape") {
                    root.shape = parts[1]
                } else if (parts.length === 2 && parts[0] === "real") {
                    root.setReal(parts[1])
                } else if (parts[0] === "ready") {
                    root.mode = "shapes"
                    if (root.active && !root.blank)
                        root.setBlank(true)
                } else if (parts[0] === "legacy") {
                    root.mode = "legacy"
                    if (root.active)
                        root.setInvisible(true)
                } else if (parts.length >= 2) {
                    var gx = parseFloat(parts[0])
                    var gy = parseFloat(parts[1])
                    if (!isNaN(gx) && !isNaN(gy)) {
                        root.cursorX = gx
                        root.cursorY = gy
                    }
                }
            }
        }
        onExited: {
            root.mode = ""
            root.real = ""
            root.shape = "default"
            root.bridge = false
            // Gone while X-Ray is on: without it nothing says where to
            // draw, and the real cursor is blank. Turn X-Ray off.
            if (root.active)
                ToggleState.setCursorXRay(false)
        }
    }

    // ---- IPC Handlers ----

    IpcHandler {
        target: "cursorXRay"
        function toggle(): string { root.toggle(); return root.active ? "on" : "off" }
        function open(): string { ToggleState.setCursorXRay(true); return "ok" }
        function close(): string { ToggleState.setCursorXRay(false); return "ok" }
        function status(): string { return root.active ? "on" : "off" }
        function getPos(): string { return root.cursorX + " " + root.cursorY }
        function getShape(): string { return root.shape + " " + (root.real || "none") + " " + (root.mode || "starting") }
        function preview(shape: string): string {
            if (shape === "" || shape === "off") { root.preview = ""; return "off" }
            if (!CursorGlyphs.known(shape)) return "unknown shape"
            root.preview = shape
            return shape
        }
        function setSize(val: real): string { if (val >= 8 && val <= 48) { root.cursorSize = val; return "ok" }; return "invalid" }
        function setBorderWidth(val: real): string { if (val >= 0 && val <= 8) { root.borderWidth = val; return "ok" }; return "invalid" }
        function ping(): string { return "ok" }
    }

    // ---- Fullscreen Layershell Overlay per Screen ----
    BarVariants {
        everyScreen: true

        PanelWindow {
            id: panel
            required property var modelData

            visible: root.active || settleTimer.running || hideAnim.running
            screen: panel.modelData.screen

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            color: "transparent"
            WlrLayershell.namespace: "cursor-xray-main"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore

            // Completely empty input region ensures 100% click-through
            mask: Region {}

            readonly property real screenX: panel.screen ? panel.screen.x : 0
            readonly property real screenY: panel.screen ? panel.screen.y : 0
            readonly property real screenW: panel.screen ? panel.screen.width : 1920
            readonly property real screenH: panel.screen ? panel.screen.height : 1080

            readonly property real localX: root.cursorX - screenX
            readonly property real localY: root.cursorY - screenY

            // The glyph's whole box, which reaches furthest from the
            // pointer on the shapes held by their middle.
            readonly property real reach: 256 * root.glyphScale
            readonly property bool cursorOnScreen: localX >= -reach &&
                                                   localX <= (screenW + reach) &&
                                                   localY >= -reach &&
                                                   localY <= (screenH + reach)

            // The glyph's box, with its hotspot exactly at (localX, localY)
            Item {
                id: cursorContainer
                x: panel.localX - (root.glyph.x * root.glyphScale)
                y: panel.localY - (root.glyph.y * root.glyphScale)
                width: 256 * root.glyphScale
                height: 256 * root.glyphScale

                visible: panel.cursorOnScreen && (root.cursorOpacity > 0.01)
                opacity: root.cursorOpacity

                // It grows out of the pointer as it appears.
                transform: Scale {
                    origin.x: root.glyph.x * root.glyphScale
                    origin.y: root.glyph.y * root.glyphScale
                    xScale: root.cursorScaleFactor
                    yScale: root.cursorScaleFactor
                }

                // The 256-unit box the paths are drawn in, scaled down.
                // Each Shape turns about the middle of it, where every
                // turned shape has its hotspot.
                Item {
                    width: 256
                    height: 256
                    scale: root.glyphScale
                    transformOrigin: Item.TopLeft

                    // 1. Subtle drop-shadow for contrast over bright backgrounds
                    Shape {
                        x: 1 / root.glyphScale
                        y: 1 / root.glyphScale
                        width: 256
                        height: 256
                        rotation: root.glyph.turn
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            fillColor: Theme.scrim(0.40)
                            fillRule: ShapePath.WindingFill
                            strokeWidth: root.borderWidth > 0 ? (root.borderWidth / root.glyphScale) : 0
                            strokeColor: root.borderWidth > 0 ? Theme.scrim(0.40) : "transparent"
                            joinStyle: ShapePath.RoundJoin
                            capStyle: ShapePath.RoundCap
                            PathSvg {
                                path: root.glyph.path
                            }
                        }
                    }

                    // 2. The glass itself
                    Shape {
                        width: 256
                        height: 256
                        rotation: root.glyph.turn
                        preferredRendererType: Shape.CurveRenderer

                        // Interior X-Ray Aperture (alpha > 0.005 triggers Hyprland xray blur) + Thin Hairline Border
                        ShapePath {
                            fillColor: Theme.tint(Theme.accent, 0.12)
                            fillRule: ShapePath.WindingFill
                            strokeWidth: root.borderWidth > 0 ? (root.borderWidth / root.glyphScale) : 0
                            strokeColor: root.borderWidth > 0 ? Theme.accent : "transparent"
                            joinStyle: ShapePath.RoundJoin
                            capStyle: ShapePath.RoundCap
                            PathSvg {
                                path: root.glyph.path
                            }
                        }
                    }
                }
            }
        }
    }
}
