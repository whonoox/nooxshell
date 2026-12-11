pragma ComponentBehavior: Bound
import qs.services
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick

// What the windows do when an island moves through them. An island does
// not push the windows it covers out of its way: they stay where they are
// and it lies over them. This makes them look as if they had tried. The
// strip of screen around the island is shoved away as it lands, gives way
// almost at once and is back in place as the island settles; one that has
// gone draws the strip in after it for a moment. The faster the edge was,
// the further the shove, up to Theme.repelReach, so a pill opening stirs
// what is next to it and a whole panel gives it a push.
//
// The shell cannot move another window's pixels. What moves is a picture:
// one frame of the screen, taken as the island sets off, drawn back bent
// over the strip for as long as the motion lasts (src/repel.frag) and
// then dropped, so the live screen is all there is again. The strip is
// still for that time, about half a second; a video in it holds a frame.
// The picture is here a frame or two after it is asked for (20 to 30 ms
// on Hyprland), and nothing is drawn before it is.
//
// A picture is only any good while the screen is still what it shows.
// When the compositor says the windows themselves are on the move (see
// stirs), the one in hand is dropped at once and none is taken until they
// have settled: the strip would be a patch of the old screen, in the
// strip's own shape, on the new one. An island that only ever moves at
// such a time (the workspace bar) has no Repel at all.
//
// Put one first in an island's window, before anything it should lie
// under, and give it the island's scoop and the window's screen:
//
//     Repel { around: cardScoop; screen: modelData }
//
// It fills the window, and needs one much bigger than its island: in a
// window that hugs its island there is no strip to bend. The window stays
// mapped while it is `busy` (`visible: … || repel.busy`).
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
    // It is asked as a motion starts; one under way is played out.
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
    readonly property real seal: Math.max(12, 1.75 * root.reach)
    readonly property real fringe: 0.08
    // Pixels a second. An edge slower than wakeSpeed is not worth a
    // picture; one that got to fullSpeed shoves three quarters of its
    // reach.
    readonly property real wakeSpeed: 120
    readonly property real fullSpeed: 600
    // An edge going back in draws less than one coming out shoves.
    readonly property real drawIn: 0.6
    // The shove does not follow the edge's speed as it is but the most
    // it has been: kept while the picture is awaited, for `grip` seconds
    // more once the strip is drawn, so that the shove gets there, and
    // wearing off over `hold` after that. An island's flight is over in
    // an eighth of a second, most of it before there is a picture to
    // bend; a shove that stopped with the edge would hardly be seen, and
    // would depend on how prompt the compositor was with the picture.
    // What is seen instead is the windows giving way as the island lands
    // and coming back, the same whenever the picture comes.
    readonly property real grip: 0.07
    readonly property real hold: 0.05
    // Seconds for the shove to get to what is asked of it, and to let go.
    readonly property real takeUp: 0.035
    readonly property real letGo: 0.08
    // A picture is not waited for longer than `patience`, and not kept
    // longer than `oldest`, however long the island keeps moving.
    readonly property real patience: 0.6
    readonly property real oldest: 1.4
    // Hyprland's events for the windows moving of themselves: another
    // workspace, a window opened, closed, moved, made full screen or
    // floated. For `unsettled` seconds after one, which is as long as
    // Omarchy's window animations run, the screen is not fit for a picture.
    readonly property var stirs: ["workspace", "activespecial", "openwindow", "closewindow",
        "movewindow", "fullscreen", "changefloatingmode"]
    readonly property real unsettled: 0.45
    // When the last of those was, in ms; a time, not a Timer, so nothing
    // runs for it while the island is away.
    property real stirredAt: 0
    // The software renderer has no shaders.
    readonly property bool able: root.reach > 0 && root.around !== null && root.screen !== null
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
    // The most each side's speed has been; see hold.
    property real kickLeft: 0
    property real kickTop: 0
    property real kickRight: 0
    property real kickBottom: 0
    // true from the moment a picture is asked for until the windows are
    // back in place. An island's window stays mapped for it, or one going
    // away would take the strip with it before the windows had closed in.
    readonly property bool busy: root.phase > 0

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

    // The most a side's speed has been, a frame on. It is not counted
    // past twice fullSpeed, where the shove is all but whole: a panel
    // would otherwise hold its windows off for as long as that took to
    // wear down.
    function kicked(kick, speed, dt) {
        const most = 2 * root.fullSpeed
        const now = Math.max(-most, Math.min(most, speed))
        if (Math.abs(now) >= Math.abs(kick)) return now
        if (root.phase === 1 || (root.phase === 2 && root.age < root.grip)) return kick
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

    function rest() {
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
        root.heldBox = Qt.rect(0, 0, 0, 0)
    }

    // The windows are moving of themselves; see stirs.
    function hush() {
        root.stirredAt = Date.now()
        if (root.phase === 0) return
        root.rest()
        // The ticker is running, and clears this once the island is still.
        root.spent = true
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

        if (root.phase === 0 && root.able && root.live && !root.spent && speed > root.wakeSpeed) {
            if (Date.now() - root.stirredAt < root.unsettled * 1000) {
                // Not this motion, not even its tail end.
                root.spent = true
            } else {
                root.heldBox = root.union(was, now)
                root.age = 0
                root.phase = 1
            }
        } else if (root.phase === 1) {
            root.heldBox = root.union(root.heldBox, now)
        }

        if (root.phase > 0) {
            root.age += dt
            if (!root.able || root.age > root.oldest) root.spent = true
        }
        root.kickLeft = root.kicked(root.kickLeft, left, dt)
        root.kickTop = root.kicked(root.kickTop, top, dt)
        root.kickRight = root.kicked(root.kickRight, right, dt)
        root.kickBottom = root.kicked(root.kickBottom, bottom, dt)
        const live = root.phase === 2 && !root.spent
        const wantLeft = live ? root.asked(root.kickLeft) : 0
        const wantTop = live ? root.asked(root.kickTop) : 0
        const wantRight = live ? root.asked(root.kickRight) : 0
        const wantBottom = live ? root.asked(root.kickBottom) : 0
        root.pushLeft = root.followed(root.pushLeft, wantLeft, dt)
        root.pushTop = root.followed(root.pushTop, wantTop, dt)
        root.pushRight = root.followed(root.pushRight, wantRight, dt)
        root.pushBottom = root.followed(root.pushBottom, wantBottom, dt)
        // Nothing shoved and nothing left to shove with.
        const calm = Math.max(Math.abs(root.pushLeft), Math.abs(root.pushTop),
            Math.abs(root.pushRight), Math.abs(root.pushBottom),
            Math.abs(wantLeft), Math.abs(wantTop), Math.abs(wantRight), Math.abs(wantBottom)) < 0.5

        if (root.phase === 2 && calm && (root.spent || root.slow >= 2)) root.rest()
        // The picture never came, or is no longer wanted.
        else if (root.phase === 1 && (root.spent || root.age > root.patience)) root.rest()

        if (root.phase > 0) root.place(a, b, now)
        if (root.phase === 0 && root.still >= 3) {
            root.spent = false
            root.kickLeft = 0
            root.kickTop = 0
            root.kickRight = 0
            root.kickBottom = 0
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
    Connections {
        target: Hyprland
        enabled: root.able
        function onRawEvent(event) {
            if (root.stirs.indexOf(event.name) >= 0) root.hush()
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
                // Not `status === ShaderEffect.Compiled`: under Quickshell
                // the status stays Uncompiled while the shader is drawing,
                // and waiting for it kept the strip hidden for good.
                visible: root.phase === 2 && status !== ShaderEffect.Error
                fragmentShader: root.shader
                onStatusChanged: {
                    if (status !== ShaderEffect.Error) return
                    console.warn("Repel: the shader did not load:", log)
                    root.spent = true
                }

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
