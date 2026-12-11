import qs.services
import QtQuick

// A value on a spring. Bind `target`, read `value`: it follows the target
// the way a weight on a spring would, arriving a little past it and
// settling back. The islands' positions and sizes ride on these, which is
// where their bounce comes from.
//
// It only ever passes its target upwards, and only once. Every value the
// islands put on one is a size or how far out an island is, and its
// target is what the content needs: a value above it is an island with
// room to spare, a value below it is one smaller than what it holds, with
// the content showing outside its outline. So a value on its way up
// swings past and comes back down to rest without dipping under, and a
// value on its way down lands without passing at all (see bounceDown).
//
// Unlike a NumberAnimation it carries its speed. A target that moves while
// the value is on its way (an island closing as it collapses, a width that
// follows a label) bends the motion instead of restarting it from a
// standstill, so nothing stalls or jerks mid-flight.
//
// The motion is the exact solution of the damped spring stepped by each
// frame's own time, so it is the same on a 60 Hz and a 144 Hz monitor
// (SpringAnimation steps in fixed 16 ms ticks). It asks for frames only
// while the value is moving.
QtObject {
    id: spring

    property real target: 0
    property real value: 0
    property real velocity: 0

    // Seconds for one swing: how quick the spring is.
    property real response: spring.calm ? Theme.springCalmResponse : Theme.springResponse
    // 0 arrives without passing the target; towards 1 it swings past it
    // more and for longer.
    property real bounce: Theme.bounce
    // The furthest it may pass the target, in the value's own units. A
    // long flight is damped until it overshoots by no more than this, so a
    // panel that opens 500 px does not wobble ten times as far as a pill
    // that travels 50.
    property real reach: Theme.bounceReach
    // No bounce at all, and a shorter swing: for an island on its way out,
    // which should just go.
    property bool calm: false
    // true lets it swing below its target as well as above, for a value
    // that nothing has to fit inside.
    property bool bounceDown: false
    // false makes the value follow the target at once.
    property bool animated: true
    // Keeps the value where it is, whatever the target does. Let go, it
    // heads for wherever the target has got to. An island's size is held
    // while it is on its way out and not animated once it is gone: it
    // leaves at the size it had, and comes back already the size it
    // should be, instead of resizing as it goes or as it arrives.
    property bool held: false
    // How close to the target, and how slow, counts as arrived.
    property real precision: 0.05

    readonly property bool moving: spring.driver.running
    // Emitted each time the value comes to rest on its target.
    signal settled()

    // Before the component is complete the value takes the target as it is,
    // so an island is built in place rather than flown there.
    property bool ready: false
    // The damping ratio of the flight under way; see retarget.
    property real ratio: 1

    onTargetChanged: spring.retarget()
    onCalmChanged: if (spring.moving || spring.velocity !== 0) spring.retarget()
    onReachChanged: if (spring.moving || spring.velocity !== 0) spring.retarget()
    onAnimatedChanged: if (!spring.animated && !spring.held) spring.jump()
    onHeldChanged: {
        if (spring.held) {
            spring.driver.running = false
            spring.velocity = 0
        } else {
            spring.retarget()
        }
    }
    Component.onCompleted: {
        spring.jump()
        spring.ready = true
    }

    // A target that is not a number yet (a size read before its item has
    // one) is waited out: the value stays, and nothing runs.
    function jump() {
        spring.driver.running = false
        spring.velocity = 0
        if (isFinite(spring.target) && spring.value !== spring.target) spring.value = spring.target
    }

    function retarget() {
        if (!spring.ready) {
            spring.jump()
            return
        }
        if (spring.held) return
        if (!spring.animated || !isFinite(spring.target) || !isFinite(spring.value)) {
            spring.jump()
            return
        }
        if (spring.value === spring.target && spring.velocity === 0) return
        spring.ratio = spring.damping(spring.value - spring.target, spring.velocity,
            2 * Math.PI / Math.max(0.05, spring.response))
        if (!spring.driver.running) spring.driver.running = true
    }

    // How far a spring of damping ratio z, now x0 from its target and
    // moving at v0, will swing past the target: the larger of its next two
    // turning points that lie on the far side.
    function overshoot(z, x0, v0, w) {
        const wd = w * Math.sqrt(1 - z * z)
        const b = (v0 + z * w * x0) / wd
        let turn = Math.atan2(b * wd - z * w * x0, x0 * wd + z * w * b)
        if (turn <= 0) turn += Math.PI
        let worst = 0
        for (let k = 0; k < 2; k++) {
            const a = turn + k * Math.PI
            const x = Math.exp(-z * w * a / wd) * (x0 * Math.cos(a) + b * Math.sin(a))
            if (x0 === 0 || x * x0 < 0) worst = Math.max(worst, Math.abs(x))
        }
        return worst
    }

    // The damping ratio for the flight from here: the one `bounce` asks
    // for, raised until the swing past the target is no more than `reach`.
    // It is worked out from where the value is and how fast it is going,
    // not from the distance alone: a target nudged mid-flight (a list
    // filling as its panel opens) leaves little way to go but all the
    // speed gathered so far, and sized by the way left alone the spring
    // would let that speed carry it well past.
    function damping(x0, v0, w) {
        if (spring.calm) return 1
        // Above its target, on the way down: it lands.
        if (!spring.bounceDown && x0 > 0) return 1
        const base = Math.min(1, Math.max(0.15, 1 - spring.bounce))
        if (base >= 1 || !(spring.reach > 0)) return base
        if (spring.overshoot(base, x0, v0, w) <= spring.reach) return base
        let low = base
        let high = 0.999
        if (spring.overshoot(high, x0, v0, w) > spring.reach) return 1
        for (let i = 0; i < 14; i++) {
            const mid = (low + high) / 2
            if (spring.overshoot(mid, x0, v0, w) > spring.reach) low = mid
            else high = mid
        }
        return high
    }

    function step(dt) {
        const w = 2 * Math.PI / Math.max(0.05, spring.response)
        const z = spring.ratio
        const x0 = spring.value - spring.target
        const v0 = spring.velocity
        let x, v
        if (z < 0.999) {
            const wd = w * Math.sqrt(1 - z * z)
            const decay = Math.exp(-z * w * dt)
            const c = Math.cos(wd * dt)
            const s = Math.sin(wd * dt)
            const b = (v0 + z * w * x0) / wd
            x = decay * (x0 * c + b * s)
            v = -z * w * x + decay * (b * wd * c - x0 * wd * s)
        } else {
            const decay = Math.exp(-w * dt)
            const b = v0 + w * x0
            x = decay * (x0 + b * dt)
            v = decay * (v0 - w * b * dt)
        }
        if (!isFinite(x) || !isFinite(v)
                || (Math.abs(x) < spring.precision && Math.abs(v) < spring.precision * 40)) {
            spring.jump()
            spring.settled()
            return
        }
        // Past the top of its swing, it comes down without bounce: from
        // rest above the target a spring that is not sprung never crosses.
        if (!spring.bounceDown && z < 0.999 && x > 0 && v <= 0) spring.ratio = 1
        spring.velocity = v
        spring.value = spring.target + x
    }

    property FrameAnimation driver: FrameAnimation {
        // A frame that took long (the shell was busy, the window had just
        // mapped) is not allowed to throw the value across the screen.
        onTriggered: spring.step(Math.min(frameTime, 0.05))
    }
}
