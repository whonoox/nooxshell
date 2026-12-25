pragma ComponentBehavior: Bound
import qs.services
import Quickshell.Hyprland
import QtQuick
import "../models/RepelSlots.js" as Slots

// What the windows do when an island moves through them. An island does
// not push the windows it covers out of its way: they stay where they are
// and it lies over them. This makes them look as if they had tried. The
// screen around the island is shoved away as it lands, gives way almost
// at once and is back in place as the island settles; one that has gone
// draws it in after it for a moment. The faster the edge was, the further
// the shove, up to Theme.repelReach, so a pill opening stirs what is next
// to it and a whole panel gives it a push.
//
// The shell cannot move another window's pixels, and it does not try: the
// compositor bends them. For as long as an island is moving, Hyprland
// runs components/repel.frag over each finished frame (its
// decoration:screen_shader, put on and taken off by QsRepel in
// hypr/quickshell-islands.lua), so what is bent is the screen as it is
// that frame. A video next to the island goes on playing while it is
// shoved, and a workspace can change under it.
//
// Hyprland tells a screen shader nothing, so this tells it, in the frame
// itself: where the island is and how hard each side shoves, written as a
// column of small coloured cells at the left edge of the island's own
// window (see repel.frag for what is in them). They are drawn with the
// island and reach the compositor in the same frame as it does, which is
// what keeps the bend on the island's edge. The shader paints over them.
//
// Put one first in an island's window and give it the island's scoop:
//
//     Repel { id: repel; around: cardScoop }
//
// It fills the window, which has to be the whole screen: the cells are
// looked for at the screen's left edge. The window stays mapped while it
// is `busy` (`visible: … || repel.busy`), or the cells would go with an
// island that leaves and the windows would snap back.
//
// What it costs, and when:
//   - at rest, nothing: no shader on the screen, no cells, nothing ticking;
//   - while the island moves, a rectangle or two measured each frame;
//   - once it moves fast enough to be worth it (wakeSpeed: a clock that
//     grows a digit is not), the shader, until the island is still again:
//     one more pass over the screen for each frame of that half second,
//     and each of those frames drawn whole (see QsRepel).
// repel = 0 in config.toml turns it off, and then the shader is never set.
Item {
    id: root

    property ScoopV2 around: null
    // false keeps it out of a motion that happens too often to be worth
    // putting the shader on each time (the menu resizing at every key
    // typed into it). It is asked as a motion starts; one under way is
    // played out.
    property bool live: true

    anchors.fill: parent
    // All it draws is the cells, and they must not be under the island
    // where the two meet: the shader reads them out of the finished frame.
    z: 1

    // The furthest a side shoves, in pixels.
    readonly property real reach: Theme.repelReach
    // How far from the outline the shove has dropped to a third. It
    // bunches the screen up by reach over spread at the most, and spreads
    // it out by as much where it draws in, so spread stays well above
    // reach. The shader has done with it 3.2 times as far out.
    readonly property real spread: 10 + 2.2 * root.reach
    // Pixels a second. An edge slower than wakeSpeed is not worth the
    // shader; one that got to fullSpeed shoves three quarters of its
    // reach.
    readonly property real wakeSpeed: 120
    readonly property real fullSpeed: 600
    // An edge going back in draws less than one coming out shoves.
    readonly property real drawIn: 0.6
    // The shove does not follow the edge's speed as it is but the most
    // it has been: kept for `lead` while the shader is put on, for `grip`
    // seconds more once it shoves, so that the shove gets there, and
    // wearing off over `hold` after that. An island's flight is over in
    // an eighth of a second; a shove that stopped with the edge would
    // hardly be seen. What is seen instead is the windows giving way as
    // the island lands and coming back.
    readonly property real lead: 0.04
    readonly property real grip: 0.07
    readonly property real hold: 0.05
    // Seconds for the shove to get to what is asked of it, and to let go.
    readonly property real takeUp: 0.035
    readonly property real letGo: 0.08
    // The shader is not kept on longer than this for one motion, however
    // long the island goes on moving. QsRepel takes it off by itself a
    // while after (a shell that died mid-flight could not).
    readonly property real longest: 2
    readonly property bool able: root.reach > 0 && root.around !== null

    // 0 at rest, 1 while the shader is being put on, 2 shoving.
    property int phase: 0
    // This motion has had its time, or there was no slot for it: nothing
    // more until the island has come to rest.
    property bool spent: false
    property real age: 0
    // Frames in a row the outline has not changed at all, and frames in a
    // row it has barely moved: a spring creeps for a while before it
    // settles, and the shader is not kept on for that.
    property int still: 0
    property int slow: 0
    property bool sampled: true
    // The outline's box a frame ago, in this item's coordinates.
    property rect last: Qt.rect(0, 0, 0, 0)
    property real pushLeft: 0
    property real pushTop: 0
    property real pushRight: 0
    property real pushBottom: 0
    // The most each side's speed has been; see hold.
    property real kickLeft: 0
    property real kickTop: 0
    property real kickRight: 0
    property real kickBottom: 0
    // true from the moment the shader is asked for until the windows are
    // back in place. An island's window stays mapped for it.
    readonly property bool busy: root.phase > 0

    // The shader's slots this has, -1 for none, and the island's box in
    // each: the second is the upright arm of the island that is an L. A
    // box is kept when the island has gone, for the screen to be drawn in
    // after it.
    property int slotA: -1
    property int slotB: -1
    property rect boxA: Qt.rect(0, 0, 0, 0)
    property rect boxB: Qt.rect(0, 0, 0, 0)
    // What is written into each slot; see cells().
    property var cellsA: []
    property var cellsB: []

    // As in repel.frag.
    readonly property int cellCount: 14
    readonly property real cellFirst: 0.14
    readonly property real cellStep: 1 / 270
    readonly property real cellWidth: 2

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

    // The most a side's speed has been, a frame on. It is not counted
    // past twice fullSpeed, where the shove is all but whole: a panel
    // would otherwise hold its windows off for as long as that took to
    // wear down.
    function kicked(kick, speed, dt) {
        const most = 2 * root.fullSpeed
        const now = Math.max(-most, Math.min(most, speed))
        if (Math.abs(now) >= Math.abs(kick)) return now
        if (root.phase === 1 || (root.phase === 2 && root.age < root.lead + root.grip)) return kick
        return kick * Math.exp(-dt / root.hold)
    }

    // How far a side with that behind it shoves.
    function asked(kick) {
        const want = root.reach * Math.tanh(kick / root.fullSpeed)
        return want < 0 ? want * root.drawIn : want
    }

    // One side's shove, a frame on.
    function followed(now, want, dt) {
        const rising = Math.abs(want) > Math.abs(now) && want * now >= 0
        return now + (want - now) * (1 - Math.exp(-dt / (rising ? root.takeUp : root.letGo)))
    }

    // Hyprland's Lua, over the socket Quickshell already has to it. An
    // installed module without QsRepel (an older one) is left alone.
    function shader(on) {
        Hyprland.dispatch("function() if QsRepel then QsRepel.set(" + (on ? "true" : "false") + ") end end")
    }

    function wake() {
        const slot = Slots.claim()
        if (slot < 0) {
            root.spent = true
            return
        }
        root.slotA = slot
        // The L is two boxes. With no slot left for the second it goes
        // without: one arm shoves.
        root.slotB = root.around.ell ? Slots.claim() : -1
        root.age = 0
        root.phase = 1
        if (Slots.hold()) root.shader(true)
    }

    function rest() {
        const was = root.phase
        root.phase = 0
        root.age = 0
        root.pushLeft = 0
        root.pushTop = 0
        root.pushRight = 0
        root.pushBottom = 0
        root.kickLeft = 0
        root.kickTop = 0
        root.kickRight = 0
        root.kickBottom = 0
        if (was === 0) return
        Slots.release(root.slotA)
        Slots.release(root.slotB)
        root.slotA = -1
        root.slotB = -1
        if (Slots.drop()) root.shader(false)
    }

    // A slot's fourteen numbers for a box; see repel.frag.
    function cells(box) {
        const whole = function (v) { return Math.max(0, Math.min(4095, Math.round(v))) }
        const side = function (v) { return whole(v * 16 + 2048) }
        const edges = (root.around.onLeft ? 1 : 0) + (root.around.onTop ? 2 : 0)
            + (root.around.onRight ? 4 : 0) + (root.around.onBottom ? 8 : 0)
        const radius = Math.max(0, Math.min(255, Math.round(root.around.radius + root.around.cornerRadius)))
        const out = [0xA5C, 0x3C9, whole(root.width),
            whole(box.x), whole(box.y), whole(box.x + box.width), whole(box.y + box.height),
            edges * 256 + radius,
            side(root.pushLeft), side(root.pushTop), side(root.pushRight), side(root.pushBottom),
            whole(root.spread * 4)]
        let sum = 0
        for (let i = 0; i < out.length; i++) sum += out[i]
        out.push(sum % 4096)
        return out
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

        if (root.phase === 0 && root.able && root.live && !root.spent && speed > root.wakeSpeed) root.wake()

        if (root.phase > 0) {
            root.age += dt
            if (root.phase === 1 && root.age >= root.lead) root.phase = 2
            if (!root.able || root.age > root.longest) root.spent = true
        }
        root.kickLeft = root.kicked(root.kickLeft, left, dt)
        root.kickTop = root.kicked(root.kickTop, top, dt)
        root.kickRight = root.kicked(root.kickRight, right, dt)
        root.kickBottom = root.kicked(root.kickBottom, bottom, dt)
        const shoving = root.phase === 2 && !root.spent
        const wantLeft = shoving ? root.asked(root.kickLeft) : 0
        const wantTop = shoving ? root.asked(root.kickTop) : 0
        const wantRight = shoving ? root.asked(root.kickRight) : 0
        const wantBottom = shoving ? root.asked(root.kickBottom) : 0
        root.pushLeft = root.followed(root.pushLeft, wantLeft, dt)
        root.pushTop = root.followed(root.pushTop, wantTop, dt)
        root.pushRight = root.followed(root.pushRight, wantRight, dt)
        root.pushBottom = root.followed(root.pushBottom, wantBottom, dt)
        // Nothing shoved and nothing left to shove with.
        const calm = Math.max(Math.abs(root.pushLeft), Math.abs(root.pushTop),
            Math.abs(root.pushRight), Math.abs(root.pushBottom),
            Math.abs(wantLeft), Math.abs(wantTop), Math.abs(wantRight), Math.abs(wantBottom)) < 0.5

        if (root.phase === 2 && calm && (root.spent || root.slow >= 2)) root.rest()

        if (root.phase > 0) {
            // An island that has gone has no outline: the last it had,
            // flat on its edge by then, is what the screen is drawn in to.
            if (!root.empty(a)) root.boxA = a
            if (!root.empty(b)) root.boxB = b
            root.cellsA = root.cells(root.around.ell ? root.boxA : root.union(root.boxA, root.boxB))
            root.cellsB = root.slotB >= 0 ? root.cells(root.boxB) : []
        }
        if (root.phase === 0 && root.still >= 3) {
            root.spent = false
            root.kickLeft = 0
            root.kickTop = 0
            root.kickRight = 0
            root.kickBottom = 0
            ticker.running = false
        }
    }

    // The companion walks on the islands (services/Companion.qml), and this
    // is where their outlines are measured: which screen, and the boxes of
    // it, one for each arm of an L. Not the score of his run, which carries
    // him in its own way.
    property bool ground: true
    readonly property string screenName: Screen.name
    function boxes() {
        if (root.around === null) return []
        return [root.mapped(root.around.outline), root.mapped(root.around.outlineArm)]
    }
    onLastChanged: if (root.ground) Companion.ledgeMoved(root)
    Component.onCompleted: if (root.ground) Companion.addLedge(root)

    // A Repel that goes while it holds the shader gives it back.
    Component.onDestruction: {
        Companion.removeLedge(root)
        root.rest()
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

    // The cells, down the left edge: the first slot's fourteen and the
    // second's. Their place and height are parts of the screen's height,
    // which is how the shader finds them without being told the scale;
    // their colours are whole steps of a fifteenth, which an 8-bit frame
    // keeps exactly.
    // Not before the shader has had `lead` to come on: without it they
    // would show, a dotted line two pixels wide.
    Loader {
        anchors.fill: parent
        active: root.phase === 2
        sourceComponent: Item {
            Repeater {
                model: 2 * root.cellCount

                Rectangle {
                    required property int index
                    readonly property bool second: index >= root.cellCount
                    readonly property int slot: second ? root.slotB : root.slotA
                    readonly property var values: second ? root.cellsB : root.cellsA
                    readonly property int value: values.length === root.cellCount ? values[index % root.cellCount] : 0
                    visible: slot >= 0 && values.length === root.cellCount
                    x: 0
                    y: root.height * (root.cellFirst + (slot * root.cellCount + index % root.cellCount) * root.cellStep)
                    width: root.cellWidth
                    height: root.height * root.cellStep
                    color: Qt.rgba(((value >> 8) & 15) / 15, ((value >> 4) & 15) / 15, (value & 15) / 15, 1)
                }
            }
        }
    }
}
