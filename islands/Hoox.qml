pragma ComponentBehavior: Bound
import qs.components
import qs.services
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "../models/HorseGround.js" as Ground
import "../models/HorseMind.js" as Mind
import "../models/HooxSprites.js" as Sprites

// Hoox, the companion: a small horse in big glasses who lives on the screen
// edges. He strolls, gallops, sits down to his laptop, naps, goes round the
// corners and up the sides, and takes what happens on the system as it
// comes. Loaded by shell.qml only while ToggleState.companion is on.
//
// The islands are part of his ground. He walks over a shallow one, is
// thrown up by one that comes out under him, drops when it goes, and runs
// out from behind a deep one.
//
// What he may cost is next to nothing, as he is there all day:
//   - his window is a band along the one edge he is on, not the screen, so
//     a frame of him is a small redraw for Hyprland too;
//   - a pose is a picture made beforehand, and its clock sleeps for as long
//     as a frame is held: two or three wakeups a second standing, one
//     asleep;
//   - only a gallop, a jump and a fall run at the screen's rate, and he
//     walks 24 steps a second, one art pixel each;
//   - his game (see The run) is loaded as a run begins and gone after it;
//   - under a fullscreen window he has no window at all, and once the user
//     has been gone a quarter of an hour he holds quite still.
Scope {
    id: root

    // ------------------------------------------------------------------
    // Sizes and speeds
    // ------------------------------------------------------------------
    // The ratio of the screen his band is on, and of another he is carried
    // over (0: none).
    property real bandDpr: 1
    property real skyDpr: 0
    readonly property real dpr: skyDpr > 0 ? skyDpr : bandDpr
    // One art pixel: he stands 47 of them tall, and it is a whole number of
    // the screen's.
    readonly property real pixel: root.pixelAt(root.dpr)
    function pixelAt(ratio) { return Math.max(1, Math.round(Theme.companionSize * ratio / 47)) / ratio }
    readonly property real reach: 30 * pixel
    // Past the end of an edge, where nothing of him shows.
    readonly property real beyond: 42 * pixel
    // An island no deeper than this is ground; see HorseGround.
    readonly property real ride: 64
    // From the screen's edge up to an island's far side: its two curves.
    readonly property real flare: 2 * Theme.rounding
    // The band: him at his tallest on top of an island, and his bubble; or,
    // when he is a big one, on top of a jump in his run. By its own screen's
    // ratio: it must not change size while it holds the pointer for him.
    readonly property int depth: Math.ceil(Math.max(58 * root.pixelAt(root.bandDpr) + 116, 102 * root.pixelAt(root.bandDpr)))
    // A small one still gets across the screen: he takes longer leaps.
    readonly property real gallopSpeed: Math.max(220, 150 * pixel)
    // Further than this he does not walk.
    readonly property real far: 210 * pixel
    readonly property real gravity: 900 * pixel

    // ------------------------------------------------------------------
    // Where he is
    // ------------------------------------------------------------------
    // u along the edge and v in from it, to the point he stands on; see
    // models/HorseGround.js. In the air between edges (held, or thrown) it
    // is airX and airY on the screen instead, and past its sides while he is
    // carried over another one: `screen` stays the one he was picked up on
    // until he is let go, as his band there has the pointer.
    property var screen: null
    readonly property real wide: screen ? screen.width : 0
    readonly property real tall: screen ? screen.height : 0
    property string edge: "bottom"
    property real u: 0
    property real v: 0
    property real speedV: 0
    property int facing: 1
    property bool aloft: false
    property bool held: false
    property bool flying: false
    property real airX: 0
    property real airY: 0
    property real airSpeedX: 0
    property real airSpeedY: 0

    readonly property bool loose: held || flying
    readonly property real size: Ground.length(edge, wide, tall)
    readonly property int angle: loose ? 0 : Ground.angles[edge]
    readonly property point foot: {
        if (loose) return Qt.point(Math.round(airX), Math.round(airY))
        const at = Ground.toScreen(edge, Math.round(u / pixel) * pixel, Math.round(v * dpr) / dpr, wide, tall)
        return Qt.point(at.x, at.y)
    }

    // His band is on screen. Off while he changes edges or screens, out of
    // sight, and under a fullscreen window.
    property bool mapped: false
    property bool crossing: false
    // The whole-screen window he is carried and thrown in, one on every
    // screen he can be carried to.
    property bool airborne: false
    property bool carried: false
    // The screen the pointer has carried him over.
    property var overScreen: null
    onAirborneChanged: {
        if (root.airborne) return
        root.skyUp = false
        root.carried = false
        root.overScreen = null
        root.skyDpr = 0
    }
    // That window is up. Until then he is still drawn in his band, and
    // after it only there, or he would show twice, a frame apart.
    property bool skyUp: false

    readonly property var monitor: screen ? Hyprland.monitorFor(screen) : null
    readonly property bool shut: screen !== null && root.covered(screen)
    // A fullscreen window has that monitor. Hyprland counts a maximized one
    // as fullscreen too, but that one leaves the Top layer in sight.
    function covered(on) {
        const its = Hyprland.monitorFor(on)
        const space = its ? its.activeWorkspace : null
        if (!space || !space.hasFullscreen) return false
        const windows = space.toplevels ? space.toplevels.values : []
        const is = function (state) {
            return windows.some(function (w) { return !!w.wayland && w.wayland[state] })
        }
        return is("fullscreen") || !is("maximized")
    }
    readonly property var edges: Ground.allowed(Theme.companionEdges)
    // How thick a border is that shows (edge in the skin): the one round the
    // screen (RoundedOverlay), and the same round each island. It is opaque
    // and drawn over him, so he stands on the outside of it. A hairline is
    // not there to be stood on.
    readonly property real thread: Skin.threaded ? Theme.borderWidth : 0
    // A theme set while he stands there changes the ground under him by those
    // few pixels: his feet stay on it, and he makes nothing of it. Later, once
    // base and the rest have followed.
    property bool shifting: false
    onThreadChanged: {
        root.shifting = true
        Qt.callLater(root.footing)
    }
    function footing() {
        root.shifting = false
        root.survey()
        if (!root.loose && !root.aloft && !root.perched) root.v = root.groundAt(root.u)
    }
    // That border, and under it anything docked to the edge, such as
    // Omarchy's bar: he walks on them.
    readonly property real base: {
        const all = monitor && monitor.lastIpcObject ? monitor.lastIpcObject.reserved : null
        if (!all || all.length < 4) return root.thread
        const own = { left: all[0], top: all[1], right: all[2], bottom: all[3] }[edge]
        return (own > 0 && own <= 64 ? own : 0) + root.thread
    }

    // ------------------------------------------------------------------
    // The islands under him
    // ------------------------------------------------------------------
    property var spans: []
    property real terrainAt: 0
    property var knownLedges: []

    function groundAt(at) {
        const high = function (ahead) {
            return Ground.height(root.spans, at + ahead * root.facing * root.pixel, root.base, root.flare, root.ride)
        }
        // As high as the highest of his feet, fore and hind: an island is
        // drawn over him, and would cut off a leg he had let down behind it.
        return Math.max(high(-12), high(0), high(8))
    }

    function survey() {
        const boxes = []
        const name = root.screen ? root.screen.name : ""
        for (let i = 0; i < Companion.ledges.length; i++) {
            const ledge = Companion.ledges[i]
            if (ledge.last.width > 0 && ledge.screenName === name) boxes.push.apply(boxes, ledge.boxes())
        }
        root.spans = Ground.spans(root.edge, boxes, root.wide, root.tall, Theme.borderWidth - root.thread)
    }

    Connections {
        target: Companion
        enabled: root.mapped && !root.crossing
        function onLedgeMoved(ledge) {
            if (!root.screen || ledge.screenName !== root.screen.name) return
            const out = ledge.last.width > 0 && ledge.last.height > 0
            const at = root.knownLedges.indexOf(ledge)
            root.survey()
            root.terrainMoved()
            if (out && at < 0) {
                root.knownLedges.push(ledge)
                root.glance(ledge.last)
            } else if (!out && at >= 0) {
                root.knownLedges.splice(at, 1)
            }
        }
    }

    // The ground moved, not he.
    function terrainMoved() {
        const now = Date.now()
        const dt = Math.max(0.008, Math.min(0.05, (now - root.terrainAt) / 1000))
        root.terrainAt = now
        if (root.loose || root.shifting) return
        if (root.called && !root.travelling) {
            // His run is over flat ground. Before it he stays on his feet
            // whatever comes out under them.
            if (root.running && root.hemmed()) root.over(false)
            else if (!root.courseUp && !root.aloft) root.v = root.groundAt(root.u)
            return
        }
        const ground = root.groundAt(root.u)
        if (ground > root.v + 0.5) {
            // One that comes out under him throws him up; one that creeps
            // carries him.
            const speed = (ground - root.v) / dt
            root.v = ground
            if (speed > 240 && !(root.aloft && root.speedV > speed)) {
                if (!root.aloft) root.toss(Math.min(230 * root.pixel, speed * 0.55), "lifted")
                else root.speedV = Math.min(230 * root.pixel, speed * 0.55)
            }
        } else if (!root.aloft && ground < root.v - 1) {
            root.toss(0, "")
        }
        // One that comes out in his way stops him, one that goes lets him on.
        if (root.travelling) root.target = root.headingFor(root.step)
        root.dodge()
    }

    // Off his feet without having meant to: whatever he was at is over.
    function toss(speed, kind) {
        const moving = root.step && root.step.go !== undefined
        root.seated = false
        if (!moving) {
            root.halt()
            root.plan = kind !== "" ? root.reaction(kind, null) : [{ pose: "peer", ms: 2000 }]
            root.rank = Math.max(root.rank, 2)
        }
        root.speedV = speed
        root.aloft = true
        root.show(speed > 0 ? "rise" : "fall")
    }

    // Out from behind an island too deep to stand on.
    function dodge() {
        if (root.loose || root.crossing || root.called || (root.step && root.step.flee)) return
        const over = Ground.cover(root.spans, root.u, root.reach, root.ride)
        if (!over || root.u < root.reach || root.u > root.size - root.reach) return
        const out = Ground.clear(root.spans, root.u, root.reach + 4 * root.pixel, root.ride, root.size)
        if (out === null) return
        const back = (over.a + over.b) / 2 > out ? 1 : -1
        root.act([{ go: out, gait: "gallop", flee: true }, { pose: "gaze", ms: 2600, face: back }], 3, true)
    }

    // An island came out somewhere else: he looks up at it.
    property real glancedAt: 0
    function glance(box) {
        if (root.rank > 0 || root.seated || root.aloft || Date.now() - root.glancedAt < 8000) return
        if (!root.step || !root.step.pose) return
        root.glancedAt = Date.now()
        const at = Ground.fromScreen(root.edge, box.x + box.width / 2, box.y + box.height / 2, root.wide, root.tall)
        const ahead = (at.u - root.u) * root.facing >= 0
        root.act([{ pose: ahead ? "gaze" : "gazeback", ms: 2200 }], 1)
    }

    // ------------------------------------------------------------------
    // Poses
    // ------------------------------------------------------------------
    property string pose: "stand"
    property string sign: ""
    property bool seated: false
    // Nobody is there to see him move.
    readonly property bool frozen: gone.isIdle

    IdleMonitor {
        id: gone
        timeout: 900
        respectInhibitors: true
    }

    // Goes through a strip's holds, asleep for the length of each.
    component Clock: Timer {
        id: clock
        property var holds: []
        property int at: 0
        property bool once: false
        property bool still: false
        readonly property int frame: clock.at < clock.holds.length ? clock.holds[clock.at][0] : 0
        signal ended()

        function begin(strip) {
            clock.stop()
            clock.at = 0
            clock.once = !!strip && !!strip.once
            clock.holds = strip ? strip.holds : []
            clock.wind()
        }
        function wind() {
            if (clock.still || clock.holds.length === 0 || (clock.holds.length === 1 && !clock.once)) return
            clock.interval = clock.holds[clock.at][1]
            clock.restart()
        }
        onStillChanged: if (clock.still) clock.stop(); else clock.wind()
        onTriggered: {
            if (clock.at + 1 < clock.holds.length) {
                clock.at += 1
                clock.wind()
            } else if (clock.once) {
                clock.ended()
            } else {
                clock.at = 0
                clock.wind()
            }
        }
    }

    Clock {
        id: poseClock
        still: root.frozen || !(root.mapped || root.airborne)
        onEnded: root.posed()
    }
    Clock {
        id: signClock
        still: poseClock.still
    }

    function show(name) {
        if (root.pose === name && !Sprites.poses[name].once && poseClock.holds.length > 0) return
        const strip = Sprites.poses[name]
        root.pose = name
        root.sign = strip.sign || ""
        poseClock.begin(strip)
        signClock.begin(strip.sign ? Sprites.signs[strip.sign] : null)
    }

    // A pose that is played once is over.
    function posed() {
        if (root.aloft || root.loose) return
        root.next()
    }

    // ------------------------------------------------------------------
    // What he says
    // ------------------------------------------------------------------
    property string words: ""
    function say(text) {
        root.words = Theme.companionTalk ? Mind.clip(text) : ""
        if (root.words === "") hush.stop()
        else {
            hush.interval = Math.min(6500, 1800 + 60 * root.words.length)
            hush.restart()
        }
    }
    Timer {
        id: hush
        onTriggered: root.words = ""
    }

    // ------------------------------------------------------------------
    // What he is at
    // ------------------------------------------------------------------
    // A plan is a list of steps, done one after the other:
    //   { pose, ms }             a pose, for that long if it loops
    //   { go, gait, skid, out }  to a place along the edge; out: past its end
    //   { hop }                  a jump, with that speed
    //   { cross }                round the corner he has just walked off
    //   { screen }               onto another monitor, from out of sight
    //   { drop }                 off a side or the top, down to the bottom
    //   { mount }                up on the score, as it comes out under him
    //   { leap }                 off it, and into his run
    // and any may carry { say, face, rank }. An empty plan makes him think of
    // something. rank is how much it matters; see HorseMind.
    property var plan: []
    property var step: null
    property int rank: 0
    property string lastIdea: ""

    function act(steps, rank, force) {
        if (root.loose || root.called || (!force && rank < root.rank)) return false
        root.take(steps, rank)
        return true
    }

    function take(steps, rank) {
        root.plan = steps
        root.rank = rank
        // On his way round a corner, or off the ground, he does it once he
        // is back.
        if (root.crossing || root.aloft || !root.mapped) return
        root.halt()
        root.next()
    }

    function halt() {
        waiting.stop()
        root.step = null
        root.words = ""
    }

    function wait(ms, then) {
        waiting.then = then
        waiting.interval = Math.max(1, ms)
        waiting.restart()
    }
    Timer {
        id: waiting
        property var then: null
        onTriggered: if (waiting.then) waiting.then()
    }

    function next() {
        waiting.stop()
        if (root.plan.length === 0) {
            root.rank = 0
            root.plan = root.ideas()
        }
        const s = root.plan[0]
        const strip = s.pose ? Sprites.poses[s.pose] : null
        const moves = s.go !== undefined || s.hop !== undefined || s.cross !== undefined || s.screen !== undefined
            || s.drop !== undefined || s.mount !== undefined || s.leap !== undefined
        // He never stops where he cannot be seen.
        if (!moves && (root.u < root.reach || root.u > root.size - root.reach)) {
            const inside = Math.max(root.reach * 2, Math.min(root.size - root.reach * 2, root.u))
            root.plan = [{ go: inside, gait: root.rank > 1 ? "gallop" : "walk" }].concat(root.plan)
            root.next()
            return
        }
        // Round a corner, or to another monitor, only from out of sight. A
        // deep island in the way has kept him from the end.
        if ((s.cross !== undefined || s.screen !== undefined)
                && root.u > 1 - root.beyond && root.u < root.size + root.beyond - 1) {
            root.plan = [{ pose: "peer", ms: 3000 }]
            root.next()
            return
        }
        // Down to a seat, and up from one.
        const seat = !moves && !!strip && !!strip.seat
        if (seat !== root.seated) {
            root.seated = seat
            root.step = { turn: true }
            root.show(seat ? "crouch" : "getup")
            return
        }
        root.plan = root.plan.slice(1)
        root.step = s
        if (s.face) root.facing = s.face
        if (s.rank !== undefined) root.rank = s.rank
        if (s.say) root.say(s.say)
        if (s.go !== undefined) root.travel(s)
        else if (s.hop !== undefined) {
            root.speedV = s.hop
            root.aloft = true
            root.show("rise")
        } else if (s.cross !== undefined) root.cross(s.cross)
        else if (s.screen !== undefined) root.move(s.screen)
        else if (s.drop !== undefined) root.drop()
        else if (s.mount !== undefined) root.mount()
        else if (s.leap !== undefined) root.leap()
        else {
            root.show(s.pose)
            if (!strip.once) root.wait(s.ms || 4000, root.next)
        }
    }

    // ------------------------------------------------------------------
    // Getting about
    // ------------------------------------------------------------------
    property real target: 0
    property real pace: gallopSpeed
    readonly property bool travelling: step !== null && step.go !== undefined && !loose

    // As far that way as no deep island is in it.
    function headingFor(s) {
        const seen = root.u >= root.reach && root.u <= root.size - root.reach
        return s.flee || s.rush || !seen ? s.go : Ground.reachable(root.spans, root.u, s.go, root.reach, root.ride)
    }

    function travel(s) {
        root.target = root.headingFor(s)
        if (Math.abs(root.target - root.u) < 2 * root.pixel) {
            root.next()
            return
        }
        root.facing = root.target > root.u ? 1 : -1
        // Nobody waits for him to cross a wide screen before a run.
        root.pace = Math.max(root.gallopSpeed, s.rush ? Math.abs(root.target - root.u) / 2.2 : 0)
        root.show(s.gait)
    }

    // A way along the edge, and the ground under it.
    function advance(by) {
        root.u += root.facing * by
        const past = (root.target - root.u) * root.facing <= 0
        if (past) root.u = root.target
        if (!root.aloft) {
            const ground = root.groundAt(root.u)
            if (ground >= root.v - 5 * root.pixel) root.v = ground
            else {
                root.speedV = 0
                root.aloft = true
                root.show("fall")
            }
        }
        // In the air he goes no further than he meant to, and arrives as
        // he lands.
        if (past && !root.aloft) root.arrived()
    }

    function arrived() {
        if (root.step.skid) {
            root.step = { turn: true }
            root.show("skid")
        } else {
            const fled = root.step.flee === true
            root.step = { turn: true }
            root.next()
            // It was still growing as he ran.
            if (fled) root.dodge()
        }
    }

    Timer {
        interval: 1000 / 24
        repeat: true
        running: root.travelling && root.step.gait === "walk" && !root.aloft && root.mapped && !root.frozen
        onTriggered: root.advance(root.pixel)
    }

    FrameAnimation {
        running: root.flying || root.leaping || (root.mapped && (root.aloft || (root.travelling && root.step.gait === "gallop")))
        onTriggered: {
            const dt = Math.min(frameTime, 0.04)
            if (root.flying) {
                root.fly(dt)
                return
            }
            if (root.leaping) {
                root.glide(dt)
                return
            }
            if (root.travelling && (root.target - root.u) * root.facing > 0)
                root.advance((root.step.gait === "gallop" ? root.pace : 24 * root.pixel) * dt)
            if (root.aloft) root.fall(dt)
        }
    }

    function fall(dt) {
        root.speedV -= root.gravity * dt
        root.v += root.speedV * dt
        if (root.speedV < 0 && root.pose !== "crash") root.show("fall")
        const ground = root.groundAt(root.u)
        if (root.v > ground || root.speedV > 0) return
        const hard = root.speedV < -110 * root.pixel
        root.v = ground
        root.speedV = 0
        root.aloft = false
        // Played to its end where he comes down; posed() goes on from there.
        if (root.pose === "crash") return
        if (root.travelling) {
            if ((root.target - root.u) * root.facing <= 0) root.arrived()
            else root.show(root.step.gait)
            return
        }
        root.land(hard)
    }

    function land(hard) {
        if (!hard) {
            root.next()
            return
        }
        root.step = { turn: true }
        root.show("land")
    }

    // Round the corner. He has walked off the end, so he is out of sight
    // while his window goes to the other edge.
    function cross(way) {
        root.crossing = true
        root.mapped = false
        root.edge = Ground.next(root.edge, way)
        root.u = way > 0 ? -root.beyond : root.size + root.beyond
        root.facing = way
        root.settle()
    }

    function move(to) {
        root.crossing = true
        root.mapped = false
        const fromEnd = root.u > root.size / 2
        root.screen = to
        root.edge = "bottom"
        root.u = fromEnd ? -root.beyond : root.size + root.beyond
        // It went fullscreen as he set off: onShutChanged has seen to him.
        if (!root.shut) root.settle()
    }

    // The window is taken down, turned, and put up again, each of which
    // Hyprland is given a moment for.
    function settle() {
        root.v = root.base
        root.aloft = false
        Hyprland.refreshMonitors()
        root.wait(90, function () {
            root.knownLedges = []
            root.survey()
            root.mapped = true
            root.wait(160, function () {
                root.crossing = false
                root.v = root.groundAt(root.u)
                root.next()
            })
        })
    }

    // Onto the screen from past one of the ends of its bottom edge.
    function enter() {
        if (!root.screen) root.screen = stage.activeScreen
        if (!root.screen) return
        if (root.shut) {
            // Under a fullscreen window, with the user on another monitor:
            // he comes in there. onShutChanged calls this again for it.
            if (root.apart && !root.covered(stage.activeScreen)) root.screen = stage.activeScreen
            return
        }
        const way = Math.random() < 0.5 ? 1 : -1
        root.halt()
        root.edge = root.edges.indexOf("bottom") >= 0 ? "bottom" : root.edges[0]
        root.u = way > 0 ? -root.beyond : root.size + root.beyond
        root.facing = way
        root.seated = false
        root.rank = 0
        const to = way > 0 ? root.somewhere(0.08, 0.35) : root.somewhere(0.65, 0.92)
        root.plan = [root.going(to, Math.abs(to - root.u)), { pose: "camera", ms: 3000 }]
        root.crossing = true
        root.settle()
    }

    function somewhere(from, to) {
        return Math.round(root.size * (from + Math.random() * (to - from)))
    }

    onShutChanged: {
        if (root.shut) {
            root.abandon()
            root.halt()
            root.plan = []
            root.held = false
            root.flying = false
            root.aloft = false
            root.crossing = false
            root.airborne = false
            root.mapped = false
            root.wait(4000, root.enter)
        } else {
            root.enter()
        }
    }

    // His monitor was unplugged.
    readonly property var screens: Quickshell.screens
    onScreensChanged: {
        if (root.overScreen && root.screens.indexOf(root.overScreen) < 0) root.overScreen = root.screen
        if (!root.screen || root.screens.indexOf(root.screen) >= 0) return
        root.abandon()
        root.held = false
        root.flying = false
        root.airborne = false
        root.mapped = false
        root.screen = null
        root.wait(1500, root.enter)
    }

    Component.onCompleted: root.wait(1500, root.enter)

    // ------------------------------------------------------------------
    // What he thinks of by himself
    // ------------------------------------------------------------------
    // Since when the user has been on another monitor than his.
    readonly property bool apart: stage.activeScreen !== null && root.screen !== null && stage.activeScreen !== root.screen
    property real apartAt: 0
    onApartChanged: {
        root.apartAt = Date.now()
        if (root.apart && root.shut) root.wait(4000, root.enter)
    }
    property var remindedAt: ({})

    function ideas() {
        const date = new Date()
        const hour = date.getHours()

        if (root.apart && !senses.away && Date.now() - root.apartAt > 15000 && !root.covered(stage.activeScreen)) {
            const end = root.u > root.size / 2 ? root.size + root.beyond : -root.beyond
            root.lastIdea = "screen"
            return [{ go: end, gait: "gallop", out: true }, { screen: stage.activeScreen },
                { go: root.somewhere(0.1, 0.9), gait: "gallop", skid: true }]
        }
        if (!senses.away && hour < 5 && root.due("late"))
            return root.reaction("late", { time: hour + ":" + String(date.getMinutes()).padStart(2, "0") })
        if (!senses.away && date.getDay() === 5 && hour >= 15 && hour < 19 && root.due("friday"))
            return root.reaction("friday", null)

        const d = Mind.idea({
            hour: hour, day: date.getDay(), music: senses.music, work: senses.work,
            awake: ToggleState.stayAwake, quiet: ToggleState.dnd, dim: ToggleState.nightLight,
            saver: senses.saver, busy: senses.busy, low: senses.low, away: senses.away,
            edge: root.edge, edges: root.edges.length, last: root.lastIdea
        }, Math.random)
        root.lastIdea = d.name || ""

        switch (d.what) {
            case "sleep": return [{ pose: "yawn" }, { pose: "sleep", ms: d.ms }]
            case "zoom": return [root.dash(), { pose: "stand", ms: 2000 }]
            case "stroll": {
                const way = Math.random() * root.size > root.u ? 1 : -1
                const to = root.u + way * (50 + Math.random() * 240) * root.pixel
                return [{ go: root.within(to), gait: "walk" }]
            }
            case "corner": {
                const ways = [1, -1].filter(function (w) { return root.edges.indexOf(Ground.next(root.edge, w)) >= 0 })
                if (ways.length === 0) break
                // The nearer corner, as a rule.
                const near = root.u > root.size / 2 ? 1 : -1
                const way = ways.length === 2 ? (Math.random() < 0.75 ? near : -near) : ways[0]
                const end = way > 0 ? root.size + root.beyond : -root.beyond
                const inside = 0.12 + Math.random() * 0.4
                const next = Ground.length(Ground.next(root.edge, way), root.wide, root.tall)
                return [Object.assign(root.going(end, Math.abs(end - root.u)), { out: true, skid: false }), { cross: way },
                    root.going(Math.round(way > 0 ? next * inside : next * (1 - inside)), next * inside)]
            }
        }
        return [{ pose: d.pose || "stand", ms: d.ms || 5000, say: d.say }]
    }

    // There, at the gait for so long a way.
    function going(to, length) {
        const fast = length > root.far
        return { go: to, gait: fast ? "gallop" : "walk", skid: fast }
    }

    function within(to) {
        return Math.round(Math.max(root.reach * 1.5, Math.min(root.size - root.reach * 1.5, to)))
    }

    // To the far side at a gallop.
    function dash() {
        return { go: root.u > root.size / 2 ? root.somewhere(0.06, 0.25) : root.somewhere(0.75, 0.94), gait: "gallop", skid: true }
    }

    // ------------------------------------------------------------------
    // How he takes things
    // ------------------------------------------------------------------
    function due(kind) {
        const cool = (Mind.reactions[kind].cool || 0) * 1000
        const last = root.remindedAt[kind]
        if (last !== undefined && Date.now() - last < cool) return false
        root.remindedAt[kind] = Date.now()
        return true
    }

    function reaction(kind, data) {
        const r = Mind.reactions[kind]
        const steps = []
        if (r.hop) steps.push({ hop: 190 * root.pixel })
        const pose = { pose: r.pose, ms: r.ms, say: Mind.words(kind, data, Math.random) }
        // Notifications come up in the bottom right corner.
        if (kind === "notification" && root.edge === "bottom") pose.face = 1
        steps.push(pose)
        if (r.then === "zoom") steps.push(root.dash())
        if (r.then === "sleep") steps.push({ pose: "sleep", ms: 120000 })
        return steps
    }

    function notice(kind, data) {
        const r = Mind.reactions[kind]
        if (!r || !root.mapped || root.shut || root.loose || r.rank < root.rank) return
        const asleep = root.pose === "sleep"
        if (asleep && senses.away) return
        if (!root.due(kind)) return
        if (asleep && r.wake === false) root.act([{ pose: "doze" }, { pose: "sleep", ms: 60000 }], 1)
        else root.act(root.reaction(kind, data), r.rank)
    }

    HorseSenses {
        id: senses
        attentive: root.mapped && !senses.away && root.pose !== "sleep"
        onNoticed: function (kind, data) { root.notice(kind, data) }
        onAwayChanged: if (senses.away && !root.loose) root.act([{ pose: "yawn" }, { pose: "sleep", ms: 3600000 }], 1, true)
    }

    // ------------------------------------------------------------------
    // Hands on him
    // ------------------------------------------------------------------
    property real metAt: 0
    property real airAt: 0

    // The pointer is on him: he stops and looks who it is.
    function met() {
        if (root.rank > 0 || root.seated || Date.now() - root.metAt < 6000) return
        root.metAt = Date.now()
        root.act([{ pose: "camera", ms: 3500 }], 1)
    }

    // Sends him to bed, or gets him up.
    function bed() {
        root.abandon()
        if (root.pose === "sleep") root.act([{ pose: "peer", ms: 3000 }], 1, true)
        else root.act([{ pose: "yawn" }, { pose: "sleep", ms: 300000 }], 1, true)
    }

    // The screen that has this point, given on his own one, or is the nearest
    // to it: they need not lie edge to edge. Never one with a fullscreen
    // window, which he would be under.
    function screenAt(x, y) {
        let best = root.screen
        let least = Infinity
        for (const one of root.screens) {
            if (one !== root.screen && root.covered(one)) continue
            const left = one.x - root.screen.x
            const top = one.y - root.screen.y
            const far = Math.max(left - x, 0, x - (left + one.width - 1)) + Math.max(top - y, 0, y - (top + one.height - 1))
            if (far < least) {
                least = far
                best = one
            }
        }
        return best
    }

    // Onto the screen he has been carried over. His band goes there too, out
    // of sight, and is put up again where he comes down.
    function rehome(to) {
        const from = root.screen
        root.mapped = false
        root.airX += from.x - to.x
        root.airY += from.y - to.y
        root.edge = "bottom"
        root.screen = to
        root.knownLedges = []
        root.survey()
    }

    // By the scruff, which hangs from the pointer.
    function carry(x, y) {
        const now = Date.now()
        root.overScreen = root.screenAt(x, y)
        const toX = x + 4 * root.pixel * root.facing
        const toY = y + 34 * root.pixel
        if (!root.held) {
            root.abandon()
            root.halt()
            root.plan = []
            root.rank = 4
            root.seated = false
            root.aloft = false
            airEnds.stop()
            // For what is docked to the edges, wherever he is put down.
            Hyprland.refreshMonitors()
            root.airborne = true
            root.carried = true
            root.airX = toX
            root.airY = toY
            root.airSpeedX = 0
            root.airSpeedY = 0
            root.held = true
            root.show("dangle")
        } else {
            const dt = Math.max(0.004, (now - root.airAt) / 1000)
            const keep = Math.exp(-dt / 0.05)
            root.airSpeedX = root.airSpeedX * keep + (toX - root.airX) / dt * (1 - keep)
            root.airSpeedY = root.airSpeedY * keep + (toY - root.airY) / dt * (1 - keep)
            root.airX = toX
            root.airY = toY
        }
        root.airAt = now
    }

    function release() {
        if (!root.held) return
        // Held still before he was let go, he just drops.
        if (Date.now() - root.airAt > 90) {
            root.airSpeedX = 0
            root.airSpeedY = 0
        }
        const most = 1800
        root.airSpeedX = Math.max(-most, Math.min(most, root.airSpeedX))
        root.airSpeedY = Math.max(-most, Math.min(most, root.airSpeedY))
        root.flying = true
        root.held = false
        if (root.overScreen && root.overScreen !== root.screen && !root.covered(root.overScreen)) root.rehome(root.overScreen)
        // Put against a side, he takes hold of it.
        const near = 26 * root.pixel
        if (root.airX < near && root.edges.indexOf("left") >= 0) root.alight("left")
        else if (root.airX > root.wide - near && root.edges.indexOf("right") >= 0) root.alight("right")
        else if (root.airY < 60 * root.pixel && root.edges.indexOf("top") >= 0) root.alight("top")
    }

    function fly(dt) {
        // The screen is as high whatever his size.
        root.airSpeedY += Math.max(1500, root.gravity) * dt
        root.airX += root.airSpeedX * dt
        root.airY += root.airSpeedY * dt
        if (Math.abs(root.airSpeedX) > 60) root.facing = root.airSpeedX > 0 ? 1 : -1
        root.show(root.airSpeedY < 0 ? "rise" : "fall")
        // A side he hits hard he sticks to; else he comes back off it.
        const half = 20 * root.pixel
        const side = root.airX < half ? "left" : root.airX > root.wide - half ? "right" : ""
        if (side !== "") {
            if (Math.abs(root.airSpeedX) > 500 && root.edges.indexOf(side) >= 0) {
                root.alight(side)
                return
            }
            root.airX = side === "left" ? half : root.wide - half
            root.airSpeedX = -root.airSpeedX * 0.45
        }
        if (root.airY < 47 * root.pixel && root.airSpeedY < 0) root.airSpeedY = 0
        // The islands on the bottom edge are only known while he is on it.
        const floor = root.tall - (root.edge === "bottom" ? root.groundAt(root.airX) : 0)
        if (root.airY >= floor && root.airSpeedY >= 0) root.alight("bottom")
    }

    // From the air onto an edge. His band has to be there before the
    // whole-screen window goes, and until then both show him, the same.
    function alight(edge) {
        const at = Ground.fromScreen(edge, root.airX, root.airY, root.wide, root.tall)
        const turned = edge !== root.edge || !root.mapped
        root.edge = edge
        root.u = Math.max(root.reach, Math.min(root.size - root.reach, at.u))
        root.speedV = 0
        root.survey()
        root.v = root.groundAt(root.u)
        root.flying = false
        root.plan = root.called ? root.toStart() : root.reaction("dropped", null)
        if (turned) {
            root.mapped = false
            remap.restart()
        }
        airEnds.restart()
        root.land(true)
    }
    Timer {
        id: remap
        interval: 60
        onTriggered: if (!root.shut) root.mapped = true
    }
    Timer {
        id: airEnds
        interval: 400
        onTriggered: if (!root.loose) root.airborne = false
    }

    // ------------------------------------------------------------------
    // The run
    // ------------------------------------------------------------------
    // Click him and he gallops to the bottom left corner. The score comes out
    // of it under his feet and lifts him; he neighs up there, leaps off in
    // slow motion, and as he is down he runs, over fences and under birds, until he runs into one; then he is spent,
    // and sleeps. Clicking him again is another go. What he runs through is
    // components/HorseCourse.qml, the rules models/HorseRun.js.
    //
    // called: from the click until it is over, and nothing else gets him to
    // do anything meanwhile. running: for the run itself. courseUp: the
    // course is there, which it is for a moment longer.
    property bool called: false
    property bool courseUp: false
    property bool running: false
    // He has the keyboard, from when he is up on the score until he has got
    // his breath back.
    property bool keys: false
    property var course: null
    property real crashedAt: 0
    property int best: 0
    // What the score shows. It is a window as large as the screen, so it is
    // told some eight times a second and not at every point he makes.
    property int points: 0
    property real pointsAt: 0
    property int toBeat: 0
    function count(points) {
        if (root.running && Date.now() - root.pointsAt < 120) return
        root.pointsAt = Date.now()
        root.points = points
    }
    // He starts in front of the score: his tail, and the dust he makes.
    readonly property real startAt: Math.round(score.breadth + Theme.scoopCapOverhang + 36 * pixel)
    // Spurred on he comes as far as the middle of the screen.
    readonly property real room: Math.max(0, root.wide / 2 - root.startAt)

    // Where he stands on the score.
    readonly property real perchAt: Math.round(Math.max(34 * pixel, (score.breadth - Theme.rounding) / 2))
    property bool barUp: false
    property bool perched: false
    property bool leaping: false
    // How much of the leap is behind him, and whether he is to be quick.
    property real leapt: 0
    property real leapFrom: 0
    property real leapAt: 0
    property bool hurried: false

    function toStart() {
        return [{ go: root.perchAt, gait: "gallop", rush: true }, { mount: true }]
            .concat(root.reaction("play", null), [{ leap: true }])
    }

    function play() {
        if (root.called) {
            // Asked again on the score or in the air, he gets on with it.
            if (root.leaping) root.hurried = true
            else if (root.perched && root.step && root.step.pose) root.next()
            return
        }
        // A click that was meant as one more jump is not another go.
        if (!root.mapped || root.loose || root.crossing || Date.now() - root.crashedAt < 700) return
        // With the keyboard still his it stays so: the next Space is for him
        // as well.
        root.courseGone(root.keys)
        root.called = true
        // Before he sets off: where he starts depends on it.
        root.toBeat = root.best
        root.take((root.edge !== "bottom" ? [{ drop: true }] : []).concat(root.toStart()), 4)
    }

    // Lets go of the side or the top he is on.
    function drop() {
        const from = root.foot
        const half = 20 * root.pixel
        root.halt()
        root.plan = []
        airEnds.stop()
        root.airX = Math.max(half, Math.min(root.wide - half, from.x))
        root.airY = Math.max(47 * root.pixel, from.y)
        root.airSpeedX = 0
        root.airSpeedY = 0
        root.airborne = true
        root.flying = true
        root.show("fall")
    }

    // An island on the bottom edge is where he would not be seen.
    function hemmed() {
        const from = root.u - root.reach
        const to = Math.max(root.u, root.startAt) + 220 * root.pixel
        return root.spans.some(function (s) { return s.b > from && s.a < to })
    }

    function mount() {
        root.facing = 1
        root.show("stand")
        // Behind an island nobody would see him, and the score of the run
        // before may still be on its way in.
        if (root.hemmed() || score.top > 0) {
            root.keys = root.keys && !root.hemmed()
            root.wait(root.hemmed() ? 400 : 50, root.mount)
            return
        }
        root.points = 0
        root.courseUp = true
        root.keys = true
        root.perched = true
        root.barUp = true
        root.wait(550, root.next)
    }
    Connections {
        target: score
        function onTopChanged() {
            if (root.perched && !root.leaping) root.v = Math.max(root.base, score.top)
        }
    }

    function leap() {
        root.leapt = 0
        root.leapFrom = root.v
        root.leapAt = root.u
        root.hurried = false
        root.leaping = true
        root.show("rise")
    }

    // The leap, a frame on: an arc of half a second, off and down at its own
    // speed and a sixth of it at the top.
    function glide(dt) {
        const far = 2 * root.leapt - 1
        root.leapt = Math.min(1, root.leapt + dt / 0.5 * (root.hurried ? 1 : 0.16 + 0.84 * far * far))
        const t = root.leapt
        const v = root.leapFrom + (root.base - root.leapFrom) * t + 136 * root.pixel * t * (1 - t)
        if (v < root.v) root.show("fall")
        root.u = root.leapAt + (root.startAt - root.leapAt) * t
        root.v = v
        if (t < 1) return
        root.leaping = false
        root.perched = false
        root.run()
    }

    function run() {
        root.u = root.startAt
        root.v = root.base
        root.show("gallop")
        root.running = true
        // One has come out while he was in the air.
        if (root.running && root.hemmed()) root.over(false)
        else if (root.running && root.best === 0) root.say("Space jumps, Down ducks, Right and Left set my pace.")
    }

    // What he made, kept if it is the most so far.
    function tally() {
        const points = root.course ? root.course.points : 0
        root.points = points
        const more = points > root.best
        if (more) {
            root.best = points
            bestFile.setText(String(points))
        }
        return { score: points, kind: more ? "record" : "over" }
    }

    // It is over: hit, he ran into something; not, something else wants the
    // keyboard or the place he runs in. Either way he has had enough.
    function over(hit) {
        if (!root.running) return
        const made = root.tally()
        root.crashedAt = Date.now()
        root.called = false
        root.running = false
        courseSinks.restart()
        // Whoever took the keys has them at once.
        if (hit) keysEnd.restart()
        else root.keys = false

        root.halt()
        root.rank = 4
        root.plan = root.reaction(made.kind, { score: made.score }).concat([{ pose: "sleep", ms: 300000, rank: 1 }])
        root.speedV = 0
        root.aloft = root.v > root.base
        if (hit) {
            root.step = { turn: true }
            root.show("crash")
        } else if (!root.aloft) {
            root.next()
        }
    }
    // After a fall he keeps the keyboard while he gets his breath back, for
    // Space to be another go, and no longer: not once he sleeps or is at
    // something else, nor when a key says that somebody is typing.
    readonly property bool breathless: ["crash", "fall", "land", "crouch", "spent"].indexOf(root.pose) >= 0
    onBreathlessChanged: if (!root.breathless && !root.called) root.handOver()
    function handOver() {
        if (root.running || !root.keys) return
        keysEnd.stop()
        root.keys = false
        // It was kept for its keys.
        if (root.course && !root.course.shown && !courseEnds.running) root.courseUp = false
    }
    // Whatever becomes of him, the keyboard does not stay with him.
    Timer {
        id: keysEnd
        interval: 12000
        onTriggered: root.handOver()
    }
    Timer {
        id: courseSinks
        interval: 2400
        onTriggered: {
            root.barUp = false
            if (root.course) root.course.shown = false
            courseEnds.restart()
        }
    }
    Timer {
        id: courseEnds
        interval: 400
        onTriggered: if (!root.keys) root.courseUp = false
    }
    function courseGone(keep) {
        courseSinks.stop()
        courseEnds.stop()
        keysEnd.stop()
        root.keys = keep === true
        root.barUp = false
        root.courseUp = false
    }

    // Whatever became of it, there is no run now.
    function abandon() {
        if (!root.called && !root.courseUp) return
        if (root.running) root.tally()
        root.called = false
        root.running = false
        root.perched = false
        root.leaping = false
        root.courseGone()
        // Stopped in the middle of a jump.
        if (root.v > root.groundAt(root.u) + 1 && !root.loose) {
            root.speedV = 0
            root.aloft = true
        }
    }

    FileView {
        id: bestFile
        path: Quickshell.env("HOME") + "/.local/state/nooxshell/hoox-best"
        printErrors: false
        onLoaded: root.best = Math.max(0, parseInt(bestFile.text(), 10) || 0)
    }

    // ------------------------------------------------------------------
    // IPC
    // ------------------------------------------------------------------
    // `nooxshell react <mood> [words]`: scripts can tell him things too.
    function told(mood, words) {
        if (mood === "play") {
            if (!root.mapped || root.loose || root.crossing) return "away"
            root.play()
            return "ok"
        }
        if (root.called) return "playing"
        const known = !!Mind.reactions[mood]
        if (!known && !Sprites.poses[mood]) return "unknown mood"
        if (!root.mapped || root.loose) return "away"
        root.act(known ? root.reaction(mood, words !== "" ? { words: words } : null)
            : [{ pose: mood, ms: 5000, say: words }], 3, true)
        return "ok"
    }

    IpcHandler {
        target: "companion"
        function react(mood: string): string { return root.told(mood, "") }
        function tell(mood: string, words: string): string { return root.told(mood, words) }
        function say(words: string): string { root.say(words); return "ok" }
        function moods(): string {
            return Object.keys(Mind.reactions).concat(Object.keys(Sprites.poses)).sort().join(" ")
        }
        function status(): string {
            return JSON.stringify({
                screen: root.screen ? root.screen.name : "", edge: root.edge, at: Math.round(root.u),
                pose: root.pose, idea: root.lastIdea, rank: root.rank, visible: root.mapped,
                playing: root.running, best: root.best,
                busy: senses.busy, music: senses.music, away: senses.away
            })
        }
        function ping(): string { return "ok" }
    }

    // ------------------------------------------------------------------
    // His coat
    // ------------------------------------------------------------------
    // The pictures are chestnut; any other coat is a dyed copy in the cache
    // (bin/hoox-coat), made once.
    readonly property string drawn: "file://" + Quickshell.shellPath("decorations/hoox") + "/"
    property string pictures: root.drawn
    readonly property string coat: Theme.companionCoat === "theme" ? String(Theme.brand) : Theme.companionCoat
    onCoatChanged: dyeSoon.restart()
    // A theme's colours arrive in several steps.
    Timer {
        id: dyeSoon
        interval: 250
        running: true
        onTriggered: {
            if (root.coat === "chestnut" || root.coat === "") root.pictures = root.drawn
            else {
                dyer.running = false
                dyer.running = true
            }
        }
    }
    // His dyed pictures are gone from the cache: chestnut, and to the dyer
    // again, but not over and over.
    property real undyedAt: 0
    function undyed() {
        if (root.pictures === root.drawn || dyer.running) return
        root.pictures = root.drawn
        if (Date.now() - root.undyedAt > 60000) dyeSoon.restart()
        root.undyedAt = Date.now()
    }
    Process {
        id: dyer
        command: ["python3", Quickshell.shellPath("bin/hoox-coat"), Quickshell.shellPath("decorations/hoox"), root.coat]
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim()
                if (path !== "") root.pictures = "file://" + path + "/"
            }
        }
    }

    // ------------------------------------------------------------------
    // The windows
    // ------------------------------------------------------------------
    HooxScore {
        id: score
        screen: root.screen
        points: root.points
        best: root.toBeat
        shown: root.barUp
    }

    // His own two are on the Top layer: under the islands, which come first,
    // and under a fullscreen window.
    component Stage: HorseSprite {
        property real originX: 0
        property real originY: 0
        pose: root.pose
        frame: poseClock.frame
        sign: root.sign
        signFrame: signClock.frame
        words: root.words
        footX: root.foot.x - originX
        footY: root.foot.y - originY
        angle: root.angle
        facing: root.facing
        pixel: root.pixel
        pictures: root.pictures
        onLost: Qt.callLater(root.undyed)
    }

    // He picks his own monitor, and stays on it until he goes to another. So
    // his one entry is himself, whose `screen` that is, and BarVariants only
    // says which monitor has the focus.
    BarVariants {
        id: stage
        model: [root]

        PanelWindow {
            id: band
            required property var modelData
            readonly property bool level: root.edge === "bottom" || root.edge === "top"
            readonly property real originX: root.edge === "right" ? root.wide - root.depth : 0
            readonly property real originY: root.edge === "bottom" ? root.tall - root.depth : 0
            readonly property real ratio: band.devicePixelRatio
            onRatioChanged: if (band.ratio > 0) root.bandDpr = band.ratio

            screen: band.modelData.screen
            visible: root.mapped && root.screen !== null
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "companion-main"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: root.keys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            anchors.bottom: root.edge !== "top"
            anchors.top: root.edge !== "bottom"
            anchors.left: root.edge !== "right"
            anchors.right: root.edge !== "left"
            implicitWidth: root.depth
            implicitHeight: root.depth

            // Everything but him is click-through, or all of it as he runs.
            mask: Region { item: root.running ? yard : body }
            Item {
                id: yard
                // As high as he jumps; above that the windows keep their
                // clicks.
                y: band.height - root.base - Math.ceil(84 * root.pixel)
                width: parent.width
                height: Math.ceil(84 * root.pixel) - Theme.hotZoneDepth
            }

            Loader {
                anchors.fill: parent
                focus: true
                active: root.courseUp
                onLoaded: root.course = item
                onActiveChanged: if (!active) root.course = null
                sourceComponent: HorseCourse {
                    pixel: root.pixel
                    dpr: root.dpr
                    wide: root.wide
                    room: root.room
                    footX: root.startAt
                    footY: band.height - root.base
                    pictures: root.drawn
                    running: root.running
                    onAlongChanged: root.u = root.startAt + along * root.pixel
                    onLiftChanged: root.v = root.base + lift * root.pixel
                    onGaitChanged: root.show(gait)
                    onPointsChanged: root.count(points)
                    onCheered: score.cheer()
                    onCrashed: root.over(true)
                    onLost: root.over(false)
                    onAgain: root.play()
                    // The keys he was still running with say nothing.
                    onEnough: if (!root.called && Date.now() - root.crashedAt > 700) root.handOver()
                }
            }

            Stage {
                visible: !(root.loose && root.skyUp)
                originX: band.originX
                originY: band.originY
            }

            // The strip along the edge is left to hover to open. In steps,
            // so that the compositor is not told of every pixel he walks.
            MouseArea {
                id: body
                readonly property real at: Math.round(root.u / 16) * 16
                readonly property real low: root.v + Theme.hotZoneDepth
                readonly property real high: root.v + (root.seated ? 38 : 47) * root.pixel
                readonly property var one: Ground.toScreen(root.edge, at - 19 * root.pixel, low, root.wide, root.tall)
                readonly property var two: Ground.toScreen(root.edge, at + 19 * root.pixel, high, root.wide, root.tall)
                property point pressedAt: Qt.point(0, 0)

                x: Math.min(one.x, two.x) - band.originX
                y: Math.min(one.y, two.y) - band.originY
                width: Math.abs(one.x - two.x)
                height: Math.abs(one.y - two.y)
                enabled: !root.running
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: root.held ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                // Where the pointer is on the screen. The button keeps its
                // events coming here wherever it goes.
                function place(mouse) {
                    const p = body.mapToItem(band.contentItem, mouse.x, mouse.y)
                    return Qt.point(p.x + band.originX, p.y + band.originY)
                }
                onEntered: root.met()
                onPressed: function (mouse) { body.pressedAt = body.place(mouse) }
                onPositionChanged: function (mouse) {
                    if (!(mouse.buttons & Qt.LeftButton) || root.crossing) return
                    const p = body.place(mouse)
                    if (root.held || Math.abs(p.x - body.pressedAt.x) + Math.abs(p.y - body.pressedAt.y) > 8) root.carry(p.x, p.y)
                }
                onReleased: function (mouse) {
                    if (root.held) root.release()
                    else if (mouse.button === Qt.RightButton) root.bed()
                    else root.play()
                }
                onCanceled: root.release()
            }
        }
    }

    Timer {
        interval: 120
        running: root.airborne
        onTriggered: root.skyUp = true
    }

    // On every screen while he is carried, so that he is whole between two of
    // them; for a fall only on his own.
    Variants {
        model: !root.airborne || !root.screen ? []
            : !root.carried ? [root.screen]
            : root.screens.filter(function (one) { return one === root.screen || !root.covered(one) })

        PanelWindow {
            id: sky
            required property var modelData
            readonly property real originX: root.screen ? sky.modelData.x - root.screen.x : 0
            readonly property real originY: root.screen ? sky.modelData.y - root.screen.y : 0
            // He is as large as suits the screen the pointer is on.
            readonly property bool under: root.overScreen === sky.modelData
            readonly property real ratio: sky.devicePixelRatio
            onUnderChanged: sky.measure()
            onRatioChanged: sky.measure()
            function measure() {
                if (sky.under && root.held) root.skyDpr = sky.modelData === root.screen ? 0 : sky.ratio
            }

            screen: sky.modelData
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "companion-main"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors { top: true; bottom: true; left: true; right: true }
            mask: Region {}

            Stage {
                // Nowhere near this screen, he costs it no frames.
                readonly property real margin: 120 * root.pixel
                visible: footX > -margin && footX < sky.width + margin && footY > -margin && footY < sky.height + margin
                originX: sky.originX
                originY: sky.originY
            }
        }
    }
}
