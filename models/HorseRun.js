.pragma library

// The rules of Hoox's run along the bottom edge: fences to jump, birds to
// jump or duck, carrots to grab. No drawing (components/HorseCourse.qml)
// and nothing of the shell, so that it can be played by a test
// (node src/hoox/test-run.js), which is to be run after any change here.
//
// Lengths are art pixels, times seconds. x runs along the ground, and `dist`
// is where he is on it: x 0 is under him, at the point he stands on. Heights
// count up from the ground.
//
// From nooxmascot's run.js, for a course as long as the screen, and with a
// speed of his own. There is a slowest and a fastest he goes, and both rise
// as the run goes on. He gains on the screen as he is spurred on, from its
// left end to its middle, and falls back as he is reined in, and he keeps
// the speed of the place he is at. Forward it goes quicker and there is less
// of the course to see, but the points come quicker too.
//
// Speed alone would make it easier (he is over a thing sooner), so his jumps
// get quicker with it: as high as ever, but shorter in time.

var rules = {
    // At first, and once he has been at it for `grown` seconds.
    slowest: [220, 400], fastest: [460, 660], grown: 75,
    // How soon he is at the speed he is asked for, and how fast he then
    // moves up the screen or down it.
    spur: 520, rein: 700, gain: 340, fall: 380,
    // The jump. Let go early for a short hop; duck in the air to drop.
    gravity: 500, leap: 190, shortHop: 85, slam: 900,
    // How much quicker all of that is at the fastest there is.
    tempo: 1.7,
    // A jump asked for so long before he lands still counts.
    buffer: 0.13,
    // Between two things there is room for a jump at the fastest he can go
    // there, and so much of it to spare; and at most so much more, at first
    // and at last. So any speed gets him through, if he is up to it.
    spare: 1.14, more: [230, 150],
    birdsFrom: 180, carrotPoints: 25, perPoint: 22
}

// What of him can be hit: [from x, from height, width, height]. No ears,
// tail, beard or fringe.
var boxes = {
    up: [[-1, 13, 24, 28], [-15, 1, 20, 15]],
    duck: [[3, 3, 24, 27], [-15, 1, 20, 13]]
}
// A fence is one to three lengths of `bay`, and a stand.
var fences = { low: { bay: 10, h: 13 }, high: { bay: 12, h: 20 } }
// How high a bird's picture begins, and what of it hits.
var bird = { w: 16, h: 12, box: [2, 3, 12, 5], at: { low: 10, mid: 34, high: 57 } }
var carrot = { w: 7, h: 12, low: 14, high: 44 }

function between(pair, at) { return pair[0] + (pair[1] - pair[0]) * at }

// behind, ahead: how far there is to see on either side of him at the start;
// room: how far up the screen he may come.
function create(behind, ahead, room, random) {
    return {
        behind: behind, ahead: ahead, room: Math.max(1, room), random: random || Math.random,
        dist: 0, h: 0, vy: 0, quick: 1, time: 0,
        speed: rules.slowest[0], place: 0, drift: 0,
        ducking: false, holding: false, over: false, carrots: 0,
        // Things in his way, nearest first: { kind: "fence", size, n, x, w }
        // or { kind: "bird", at, x, w }; and snacks: { x, y }. A new one is
        // put at the end, and one that is out of sight behind him goes from
        // the front, but a snack also goes as he eats it.
        obstacles: [], snacks: [],
        // Called as they come and go.
        onSpawn: null, onGone: null, onEvent: null,
        wait: 0, nextAt: rules.slowest[0] * 1.9, last: ""
    }
}

function score(run) {
    return Math.floor(run.dist / rules.perPoint) + run.carrots * rules.carrotPoints
}

function press(run) { run.wait = rules.buffer; run.holding = true }
function release(run) { run.holding = false }

// How far along the run is after so long, and how quick his jumps are at a
// speed.
function grown(time) { return Math.min(1, time / rules.grown) }
function tempo(speed) {
    return 1 + (rules.tempo - 1) * (speed - rules.slowest[0]) / (rules.fastest[1] - rules.slowest[0])
}
// How far a jump takes him at a speed.
function reach(speed) { return speed * 2 * rules.leap / rules.gravity / tempo(speed) }

// Where a thing is now, ahead of him. A bird flies towards him, from a
// little behind its place in the row, and is in its place as he gets there,
// so that however far off it came into sight it leaves him the same room.
function away(run, o) {
    const x = o.x - run.dist
    return o.kind === "bird" ? x + Math.max(-60, Math.min(40, x * 0.1)) : x
}

function spawn(run) {
    const r = run.random, x = run.nextAt
    // By the time he is there, if he takes his time over it.
    const at = grown(run.time + (x - run.dist) / between(rules.slowest, grown(run.time)))
    const due = Math.floor(x / rules.perPoint) + run.carrots * rules.carrotPoints
    let o
    if (due >= rules.birdsFrom && r() < 0.3 && run.last !== "bird") {
        o = { kind: "bird", at: ["low", "mid", "mid", "high"][Math.floor(r() * 4)], x: x, w: bird.w }
    } else {
        const size = r() < 0.45 ? "high" : "low"
        const most = size === "low" || at > 0.5 ? 3 : at > 0.15 ? 2 : 1
        const n = 1 + Math.floor(r() * most)
        o = { kind: "fence", size: size, n: n, x: x, w: n * fences[size].bay + 2 }
    }
    run.last = o.kind
    run.obstacles.push(o)
    if (run.onSpawn) run.onSpawn(o)

    const gap = o.w + reach(between(rules.fastest, at)) * rules.spare + r() * between(rules.more, at)
    // Some carrots hang at his mouth between two things, some where a jump
    // takes him.
    const s = r()
    let snack = null
    if (s < 0.22) snack = { kind: "carrot", x: x + Math.round((gap + o.w) / 2), y: carrot.low }
    else if (s < 0.42 && o.kind === "fence") snack = { kind: "carrot", x: x + Math.round(o.w / 2) + 12, y: carrot.high }
    if (snack) {
        run.snacks.push(snack)
        if (run.onSpawn) run.onSpawn(snack)
    }
    run.nextAt = x + gap
}

// Whether a box, w by h with its lower left corner at x and y, touches him.
function touches(run, x, y, w, h) {
    const mine = run.ducking && run.h === 0 ? boxes.duck : boxes.up
    for (let i = 0; i < mine.length; i++) {
        const m = mine[i], low = m[1] + run.h
        if (x < m[0] + m[2] && x + w > m[0] && y < low + m[3] && y + h > low) return true
    }
    return false
}

function hit(run, o) {
    const x = away(run, o)
    if (o.kind === "bird") return touches(run, x + bird.box[0], bird.at[o.at] + bird.box[1], bird.box[2], bird.box[3])
    // A pixel in from its sides, and from its caps.
    return touches(run, x + 1, 0, o.w - 2, fences[o.size].h - 1)
}

function emit(run, name) { if (run.onEvent) run.onEvent(name) }

// Up the screen or down it, and the speed that goes with it.
function pace(run, dt, go) {
    const at = grown(run.time)
    const low = between(rules.slowest, at), high = between(rules.fastest, at)
    const want = go > 0 ? high : go < 0 ? low : low + (high - low) * run.place / run.room
    run.speed = Math.max(low, Math.min(high,
        run.speed + Math.max(-rules.rein * dt, Math.min(rules.spur * dt, want - run.speed))))
    // The course never stands still under him as he moves up.
    const drift = go > 0 ? Math.min(rules.gain, run.speed * 0.7) : go < 0 ? -rules.fall : 0
    run.drift += (drift - run.drift) * Math.min(1, dt / 0.12)
    run.place += run.drift * dt
    if (run.place <= 0 || run.place >= run.room) {
        run.place = Math.max(0, Math.min(run.room, run.place))
        run.drift = 0
    }
}

// duck: whether he is asked to. go: 1 spurred on, -1 reined in, 0 neither.
function step(run, dt, duck, go) {
    if (run.over) return
    const was = Math.floor(score(run) / 100)
    run.time += dt
    pace(run, dt, go || 0)
    run.dist += run.speed * dt

    if (run.h === 0 && run.vy === 0 && run.wait > 0) {
        run.quick = tempo(run.speed)
        run.vy = rules.leap * run.quick
        run.wait = 0
        emit(run, "jump")
    }
    run.wait = Math.max(0, run.wait - dt)
    if (run.h > 0 || run.vy > 0) {
        const q = run.quick
        if (!run.holding && run.vy > rules.shortHop * q && run.h > 9) run.vy = rules.shortHop * q
        const pull = (rules.gravity + (duck ? rules.slam : 0)) * q * q
        // The middle of the step, so that a jump is as high at any rate.
        run.h += (run.vy - pull * dt / 2) * dt
        run.vy -= pull * dt
        if (run.h <= 0) {
            run.h = 0
            run.vy = 0
            emit(run, "land")
        }
    }
    run.ducking = duck

    while (run.nextAt < run.dist - run.place + run.ahead + 60) spawn(run)
    const behind = -run.behind - run.place - 4
    while (run.obstacles.length > 0 && away(run, run.obstacles[0]) + run.obstacles[0].w < behind) {
        const gone = run.obstacles.shift()
        if (run.onGone) run.onGone(gone)
    }
    while (run.snacks.length > 0 && run.snacks[0].x + carrot.w - run.dist < behind) {
        const gone = run.snacks.shift()
        if (run.onGone) run.onGone(gone)
    }

    // Only what is near him is looked at, and all of it is in order.
    for (let i = 0; i < run.snacks.length; i++) {
        const s = run.snacks[i], x = s.x - run.dist
        if (x > 40) break
        const mouth = run.h + (run.ducking && run.h === 0 ? 0 : 12)
        if (x < 30 && x + carrot.w > 4 && s.y < mouth + 20 && s.y + carrot.h > mouth) {
            run.snacks.splice(i, 1)
            run.carrots += 1
            if (run.onGone) run.onGone(s)
            emit(run, "munch")
            break
        }
    }
    for (let i = 0; i < run.obstacles.length; i++) {
        const o = run.obstacles[i]
        if (o.x - run.dist > 60) break
        if (hit(run, o)) {
            run.over = true
            emit(run, "crash")
            return
        }
    }
    if (Math.floor(score(run) / 100) > was) emit(run, "hundred")
}
