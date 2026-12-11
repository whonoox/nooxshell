pragma ComponentBehavior: Bound
import qs.services
import Quickshell
import Quickshell.Wayland
import QtQuick

// What the windows do when an island moves through them. An island does
// not push the windows it covers out of its way: they stay where they are
// and it lies over them. This makes them look as if they had tried. The
// strip of screen around the island is shoved ahead of an edge that is
// coming out, gives way almost at once and is back in place as the island
// settles; an edge going back in draws the strip after it for a moment.
// The faster the edge, the further the shove, up to Theme.repelReach, so
// a pill opening barely stirs what is next to it and a whole panel gives
// it a push.
//
// The shell cannot move another window's pixels. What moves is a picture:
// one frame of the screen, taken as the island sets off, drawn back bent
// over the strip for as long as the motion lasts (src/repel.frag) and
// then dropped, so the live screen is all there is again. The strip is
// still for that time, under half a second; a video in it holds a frame.
//
// Put one first in an island's window, before anything it should lie
// under, and give it the island's scoop and the window's screen:
//
//     Repel { around: cardScoop; screen: modelData }
//
// It fills the window, and needs one much bigger than its island: in a
// window that hugs its island there is no strip to bend.
//
// What it costs, and when:
//   - at rest, nothing: no frames asked for, no picture held, no texture;
//   - while the island moves, a rectangle or two measured each frame;
//   - once it moves fast enough to be worth it (wakeSpeed: a clock that
//     grows a digit is not), one picture of the screen, and until the
//     island is still again one pass of a small shader over the strip.
// repel = 0 in config.toml turns it off, and then no picture is taken.
Item {
    id: root

    property ScoopV2 around: null
    // The ShellScreen of the window this is in.
    property var screen: null
    // false keeps it out of a motion that happens too often to be worth a
    // picture each time (the menu resizing at every key typed into it).
    property bool live: true
    property url shader: "file://" + encodeURI(Quickshell.shellPath("components/repel.frag.qsb"))

    anchors.fill: parent

    // The furthest a side shoves, in pixels.
    readonly property real reach: Theme.repelReach
    // How far from the outline the shove has dropped to a third, and
    // where it has gone. The shove bunches the picture up by reach over
    // spread at the most, and spread out by as much where it draws in, so
    // spread stays well above reach.
    readonly property real spread: 10 + 2.2 * root.reach
    readonly property real margin: 3.2 * root.spread
    // Over how far the shove fades towards where the island was when the
    // picture was taken; see held. More than one and a half times the
    // shove, fringe included, or the picture would be read from inside it.
    readonly property real seal: Math.max(16, 2.4 * root.reach)
    readonly property real fringe: 0.08
    // Pixels a second. An edge slower than wakeSpeed is not worth a
    // picture; at fullSpeed a side shoves three quarters of its reach.
    readonly property real wakeSpeed: 120
    readonly property real fullSpeed: 900
    // An edge going back in draws less than one coming out shoves.
    readonly property real drawIn: 0.6
    // Seconds for the shove to follow the edge: quick to take it up, slow
    // to let go, which is the part that is seen. One drawn in lets go
    // sooner: the island's window is gone a moment after the island.
    readonly property real takeUp: 0.035
    readonly property real letGo: 0.09
    readonly property real letGoIn: 0.05
    // A picture older than this is dropped, however long the island
    // keeps moving.
    readonly property real oldest: 1.4
    // The software renderer has no shaders.
    readonly property bool wanted: root.live && root.reach > 0 && root.around !== null && root.screen !== null
        && root.GraphicsInfo.api !== GraphicsInfo.Software

    // 0 at rest, 1 waiting for the picture, 2 drawing.
    property int phase: 0
    // The picture got too old, or could not be drawn: nothing more until
    // the island has come to rest.
    property bool spent: false
    property real age: 0
    // Frames in a row the outline has not changed at all, and frames in a
    // row it has barely moved: a spring creeps for a while before it
    // settles, and the picture is not kept for that.
    property int still: 0
    property int slow: 0
    property bool sampled: true
    // The outline's box a frame ago, in this item's coordinates.
    property rect last: Qt.rect(0, 0, 0, 0)
    // Everywhere the island may be in the picture: its box from the frame
    // before the picture was asked for until the frame it arrived. The
    // picture shows the island there, not what is under it, so that part
    // of the strip is left to the live screen.
    property rect heldBox: Qt.rect(0, 0, 0, 0)
    property real pushLeft: 0
    property real pushTop: 0
    property real pushRight: 0
    property real pushBottom: 0

    // What the shader is given; see place().
    property rect strip: Qt.rect(0, 0, 0, 0)
    property rect bodyA: Qt.rect(0, 0, 0, 0)
    property rect bodyB: Qt.rect(0, 0, 0, 0)
    property rect held: Qt.rect(0, 0, 0, 0)
    property rect maskAt: Qt.rect(0, 0, 0, 0)

    // The part of the scoop drawn into the mask: the scoop, the bounce
    // past it and the ends of its border along the screen edge. Its size
    // goes in steps, so an island that grows does not ask for a new
    // texture every frame.
    readonly property real maskPad: Theme.bounceRoom + Theme.scoopCapOverhang + 4
    readonly property rect maskFrom: root.around === null ? Qt.rect(0, 0, 0, 0)
        : Qt.rect(-root.maskPad, -root.maskPad,
            Math.ceil((root.around.width + 2 * root.maskPad) / 64) * 64,
            Math.ceil((root.around.height + 2 * root.maskPad) / 64) * 64)

    function empty(r) {
        return !(r.width > 0 && r.height > 0)
    }

    function union(a, b) {
        if (root.empty(a)) return b
        if (root.empty(b)) return a
        const x = Math.min(a.x, b.x)
        const y = Math.min(a.y, b.y)
        return Qt.rect(x, y, Math.max(a.x + a.width, b.x + b.width) - x,
            Math.max(a.y + a.height, b.y + b.height) - y)
    }

    // A box of the scoop's, in this item's coordinates.
    function mapped(r) {
        if (root.empty(r)) return Qt.rect(0, 0, 0, 0)
        return root.around.mapToItem(root, r.x, r.y, r.width, r.height)
    }

    // The same box, relative to the strip and with each side that lies on
    // a screen edge carried far past it: the island comes out of that
    // edge, and has no side there for anything to be shoved away from.
    function carried(r) {
        if (root.empty(r)) return Qt.rect(0, 0, 0, 0)
        let x1 = r.x - root.strip.x
        let y1 = r.y - root.strip.y
        let x2 = x1 + r.width
        let y2 = y1 + r.height
        if (root.around.onLeft) x1 -= 4096
        if (root.around.onRight) x2 += 4096
        if (root.around.onTop) y1 -= 4096
        if (root.around.onBottom) y2 += 4096
        return Qt.rect(x1, y1, x2 - x1, y2 - y1)
    }

    // One side's shove, a frame on: towards what its speed asks for.
    function followed(now, speed, live, dt) {
        let want = 0
        if (live) {
            want = root.reach * Math.tanh(speed / root.fullSpeed)
            if (want < 0) want *= root.drawIn
        }
        const rising = Math.abs(want) > Math.abs(now) && want * now >= 0
        const time = rising ? root.takeUp : (now < 0 ? root.letGoIn : root.letGo)
        return now + (want - now) * (1 - Math.exp(-dt / time))
    }

    function rest() {
        root.phase = 0
        root.age = 0
        root.pushLeft = 0
        root.pushTop = 0
        root.pushRight = 0
        root.pushBottom = 0
        root.heldBox = Qt.rect(0, 0, 0, 0)
    }

    // The picture has come.
    function arrived() {
        if (root.phase !== 1) return
        root.phase = 2
        root.age = 0
    }

    // Once a frame while the island moves, after everything that moves it
    // has moved (see ticker).
    function sample(dt) {
        root.sampled = true
        if (root.around === null) {
            root.rest()
            ticker.running = false
            return
        }
        const a = root.mapped(root.around.outline)
        const b = root.mapped(root.around.outlineArm)
        const now = root.union(a, b)
        // Read out before it is written: a rect read from a property
        // goes on following the property.
        const was = Qt.rect(root.last.x, root.last.y, root.last.width, root.last.height)
        root.last = now

        // How fast each free side is going outwards.
        let left = 0, top = 0, right = 0, bottom = 0
        if (dt > 0 && !root.empty(now) && !root.empty(was)) {
            if (!root.around.onLeft) left = (was.x - now.x) / dt
            if (!root.around.onTop) top = (was.y - now.y) / dt
            if (!root.around.onRight) right = (now.x + now.width - was.x - was.width) / dt
            if (!root.around.onBottom) bottom = (now.y + now.height - was.y - was.height) / dt
        }
        const moved = now.x !== was.x || now.y !== was.y || now.width !== was.width || now.height !== was.height
        root.still = moved ? 0 : root.still + 1
        const speed = Math.max(Math.abs(left), Math.abs(top), Math.abs(right), Math.abs(bottom))
        root.slow = speed < root.wakeSpeed / 4 ? root.slow + 1 : 0

        if (root.phase === 0 && root.wanted && !root.spent && speed > root.wakeSpeed) {
            root.heldBox = root.union(was, now)
            root.age = 0
            root.phase = 1
        } else if (root.phase === 1) {
            root.heldBox = root.union(root.heldBox, now)
        }

        if (root.phase > 0) {
            root.age += dt
            if (!root.wanted || root.age > root.oldest) root.spent = true
        }
        const live = root.phase === 2 && !root.spent
        root.pushLeft = root.followed(root.pushLeft, left, live, dt)
        root.pushTop = root.followed(root.pushTop, top, live, dt)
        root.pushRight = root.followed(root.pushRight, right, live, dt)
        root.pushBottom = root.followed(root.pushBottom, bottom, live, dt)
        const calm = Math.max(Math.abs(root.pushLeft), Math.abs(root.pushTop),
            Math.abs(root.pushRight), Math.abs(root.pushBottom)) < 0.5

        if (root.phase === 2 && calm && (root.spent || root.slow >= 2)) root.rest()
        // The island stopped, or the picture never came.
        else if (root.phase === 1 && (root.spent || root.slow >= 6)) root.rest()

        if (root.phase > 0) root.place(a, b, now)
        if (root.phase === 0 && root.still >= 3) {
            root.spent = false
            ticker.running = false
        }
    }

    // Where the strip is this frame, and what is in it.
    function place(a, b, now) {
        const all = root.union(now, root.heldBox)
        // Whole pixels at any scale the islands are shown at: the strip
        // is the picture pixel for pixel where it is not bent.
        const x1 = Math.max(0, Math.floor((all.x - root.margin) / 4) * 4)
        const y1 = Math.max(0, Math.floor((all.y - root.margin) / 4) * 4)
        const x2 = Math.min(root.width, Math.ceil((all.x + all.width + root.margin) / 4) * 4)
        const y2 = Math.min(root.height, Math.ceil((all.y + all.height + root.margin) / 4) * 4)
        root.strip = Qt.rect(x1, y1, Math.max(0, x2 - x1), Math.max(0, y2 - y1))
        if (root.around.ell) {
            root.bodyA = root.carried(a)
            root.bodyB = root.carried(b)
        } else {
            root.bodyA = root.carried(now)
            root.bodyB = Qt.rect(0, 0, 0, 0)
        }
        root.held = root.carried(root.heldBox)
        const corner = root.around.mapToItem(root, root.maskFrom.x, root.maskFrom.y)
        root.maskAt = Qt.rect(corner.x - root.strip.x, corner.y - root.strip.y,
            root.maskFrom.width, root.maskFrom.height)
    }

    Connections {
        target: root.around
        function onOutlineChanged() {
            if (!ticker.running) ticker.running = true
        }
    }

    // The island is measured after the frame's animations have all run:
    // measured from here it would be a frame behind whenever this ticked
    // before the island's springs did, and a frame is 80 px of a panel on
    // its way out. The window says when. Frames of a window that is not
    // drawn (an island's window is unmapped while it is away) are measured
    // from here instead, a frame late, which nothing is there to see.
    FrameAnimation {
        id: ticker
        onTriggered: {
            if (!root.sampled) root.sample(Math.min(frameTime, 0.05))
            root.sampled = false
        }
    }
    Connections {
        target: root.Window.window
        enabled: ticker.running
        function onAfterAnimating() {
            if (!root.sampled) root.sample(Math.min(ticker.frameTime, 0.05))
        }
    }

    Loader {
        anchors.fill: parent
        active: root.phase > 0
        sourceComponent: Item {
            ScreencopyView {
                id: view
                anchors.fill: parent
                // One frame, taken as this is made.
                captureSource: root.screen
                onHasContentChanged: {
                    if (!hasContent) return
                    picture.scheduleUpdate()
                    root.arrived()
                }
            }
            ShaderEffectSource {
                id: picture
                anchors.fill: parent
                sourceItem: view
                live: false
                hideSource: true
                visible: false
            }
            ShaderEffectSource {
                id: outline
                sourceItem: root.around
                sourceRect: root.maskFrom
                visible: false
            }
            ShaderEffect {
                x: root.strip.x
                y: root.strip.y
                width: root.strip.width
                height: root.strip.height
                visible: root.phase === 2 && status === ShaderEffect.Compiled
                fragmentShader: root.shader
                onStatusChanged: if (status === ShaderEffect.Error) root.spent = true

                readonly property var source: picture
                readonly property var mask: outline
                readonly property size stripSize: Qt.size(width, height)
                readonly property point stripOrigin: Qt.point(x, y)
                readonly property size screenSize: Qt.size(root.width, root.height)
                readonly property rect bodyA: root.bodyA
                readonly property rect bodyB: root.bodyB
                readonly property rect held: root.held
                readonly property rect maskRect: root.maskAt
                readonly property vector4d amount: Qt.vector4d(root.pushLeft, root.pushTop, root.pushRight, root.pushBottom)
                readonly property real radius: root.around ? root.around.radius + root.around.cornerRadius : 0
                readonly property real heldRadius: root.around ? root.around.radius / 2 : 0
                readonly property real spread: root.spread
                readonly property real margin: root.margin
                readonly property real seal: root.seal
                readonly property real fringe: root.fringe
            }
        }
    }
}
