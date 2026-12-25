.pragma library

// What the companion makes of things: how he takes what happens on the
// system, and what he does when nothing does. Plain data and plain
// functions; islands/Hoox.qml has the legs.
//
// Ranks: 0 his own ideas, 1 something caught his eye, 2 something happened,
// 3 it matters, 4 a hand on him. A thing never interrupts one of a higher
// rank.

// pose: one of models/HooxSprites.js. ms: how long, for a pose that loops.
// say: one of these, with {x} filled in from what came with the event; none
// and he keeps quiet. cool: not again within so many seconds. wake: false
// and it only opens one of his eyes when he is asleep.
var reactions = {
    notification: { pose: "alert", ms: 2600, rank: 2, cool: 6, wake: false },
    urgent: { pose: "shout", ms: 3600, rank: 3, cool: 10, say: ["This one looks serious.", "You'll want to see this."] },
    reminder: { pose: "shout", ms: 5200, rank: 3, say: ["{text}"], plain: ["It's time!"] },

    critical: { pose: "nervous", ms: 9000, rank: 3, cool: 60, say: ["{percent}% left. Charger?", "{percent}%. This is fine."] },
    low: { pose: "flop", ms: 7000, rank: 2, cool: 300, say: ["{percent}%. I'm fading.", "Running on fumes."] },
    charging: { pose: "munch", ms: 8000, rank: 2, cool: 20, say: ["Mmm, electrons.", "Finally, lunch."] },
    unplugged: { pose: "peer", ms: 3500, rank: 2, cool: 20 },
    full: { pose: "grin", ms: 5000, rank: 2, cool: 600, say: ["100%. Straight A's."] },

    music: { pose: "dance", ms: 12000, rank: 2, cool: 60, say: ["♪ {title}"], plain: ["♪"], wake: false },
    busy: { pose: "nervous", ms: 6000, rank: 2, cool: 240, then: "zoom", say: ["Is it warm in here?", "All the cores!", "Compiling, compiling..."] },
    calm: { pose: "grin", ms: 5000, rank: 2, cool: 60, say: ["And... done.", "It compiles! Ship it."] },
    cramped: { pose: "judge", ms: 6000, rank: 2, cool: 900, say: ["Who opened all these tabs?", "We're out of RAM."] },
    offline: { pose: "lost", ms: 9000, rank: 2, cool: 60, say: ["Where did the internet go?", "404: internet."] },
    online: { pose: "grin", ms: 4000, rank: 2, cool: 30, say: ["We're back.", "Found it!"] },
    tokens: { pose: "flop", ms: 9000, rank: 2, cool: 1800, say: ["{agent} is out of tokens."] },

    quiet: { pose: "yawn", rank: 2, cool: 5, then: "sleep", say: ["Shh."] },
    unquiet: { pose: "peer", ms: 3500, rank: 2, cool: 5 },
    coffee: { pose: "coffee", ms: 20000, rank: 2, cool: 5, say: ["No sleep till it ships.", "Refuelling."] },
    dusk: { pose: "yawn", rank: 2, cool: 60, say: ["Easy on the eyes."] },
    caps: { pose: "shout", ms: 2600, rank: 2, cool: 20, say: ["WHY ARE WE YELLING", "CAPS LOCK. NOTED."] },
    airplane: { pose: "alert", ms: 1600, rank: 2, cool: 20, then: "zoom", say: ["Prepare for takeoff."] },
    xray: { pose: "glasses", rank: 2, cool: 20, say: ["I can see right through you."] },
    look: { pose: "grin", ms: 4500, rank: 2, cool: 5, hop: true, say: ["Ooh, new look.", "This one suits me."] },
    live: { pose: "camera", ms: 6000, rank: 2, cool: 30, say: ["Are we live?", "Hi, mum."] },
    late: { pose: "judge", ms: 7000, rank: 1, cool: 3600, say: ["It's {time}. Go to bed.", "It's {time}. The bug will keep."] },
    friday: { pose: "nervous", ms: 6000, rank: 1, cool: 14400, say: ["It's Friday. Don't deploy."] },
    back: { pose: "camera", ms: 4500, rank: 2, cool: 60, say: ["Oh, you're back.", "I guarded everything.", "Nothing happened. Probably."] },

    // His run (islands/Hoox.qml): off to it, and after it.
    play: { pose: "rear", rank: 4, say: ["Neiiigh!", "Neigh!", "Neigh! Race you."] },
    over: { pose: "spent", ms: 5200, rank: 4, say: ["{score}. Legs... gone.", "{score}. Who put that there?", "{score}. One more?"], plain: ["Phew."] },
    record: { pose: "spent", ms: 6200, rank: 4, say: ["{score}! New best.", "{score}! Nobody beats that."], plain: ["Phew."] },
    dropped: { pose: "glasses", rank: 4, say: ["My glasses!", "Rude.", "Have you tried a softer landing?"], often: 0.6 },
    lifted: { pose: "alert", ms: 1500, rank: 2, say: ["Whoa."], often: 0.3 }
}

var quips = [
    "Well, actually...", "It works on my machine.", "Have you tried a stable branch?",
    "sudo make me a carrot", "Tabs or spaces?", "There's no place like ~",
    "I read the docs. For fun.", "That's not a bug.", "Did you commit that?",
    "It's always DNS.", "Hold your horses.", "I use Arch, by the way.",
    "One more plugin...", "Have you hydrated?"
]

function pick(list, rnd) {
    return list[Math.min(list.length - 1, Math.floor(rnd() * list.length))]
}

function fill(text, data) {
    return text.replace(/\{(\w+)\}/g, function (all, name) {
        return data && data[name] !== undefined && data[name] !== null ? String(data[name]) : ""
    })
}

// What he says to an event: "" for nothing. Words that came with it are
// said as they are.
function words(kind, data, rnd) {
    const r = reactions[kind]
    if (data && data.words) return String(data.words)
    if (!r || !r.say) return ""
    if (r.often !== undefined && rnd() > r.often) return ""
    const line = pick(r.say, rnd)
    const names = line.match(/\{(\w+)\}/g) || []
    for (let i = 0; i < names.length; i++) {
        const value = data ? data[names[i].slice(1, -1)] : undefined
        if (value === undefined || value === null || String(value) === "")
            return r.plain ? pick(r.plain, rnd) : ""
    }
    return clip(fill(line, data))
}

// A line that fits his bubble.
function clip(text) {
    const one = String(text || "").replace(/\s+/g, " ").trim()
    return one.length > 64 ? one.slice(0, 63).trim() + "…" : one
}

// The windows he sits down at his own laptop next to.
function isWork(appId) {
    return /code|codium|zed|jetbrains|idea|sublime|vim|emacs|helix|foot|ghostty|kitty|alacritty|wezterm|terminal|konsole|t3/i
        .test(String(appId || ""))
}

// His own next idea. What is so just now:
//   hour (0-23), day (0 Sunday), music, work, awake (stay awake is on),
//   quiet (do not disturb), dim (night light), saver (saving power),
//   busy (the processor is), low (the battery is), away (the user is),
//   edge, edges (how many he may go to), last (the last idea)
// Returns { what, pose, ms, say }: what is "pose", "stroll", "zoom",
// "corner" or "sleep".
function idea(now, rnd) {
    const night = now.hour >= 23 || now.hour < 6
    const calm = now.saver || now.low
    if (now.away) return { what: "sleep", ms: 600000 }
    const odds = {
        stand: 30, peer: 11, camera: 7, judge: 4, bored: night ? 4 : 3, glasses: 5,
        stroll: calm ? 9 : 30,
        zoom: calm ? 0 : now.busy ? 26 : 5,
        corner: now.edges > 1 ? (now.edge === "bottom" ? (calm ? 2 : 7) : 16) : 0,
        munch: now.hour === 12 || now.hour === 13 ? 11 : 3,
        coffee: now.awake ? 20 : now.hour >= 6 && now.hour < 11 ? 10 : 3,
        code: now.work ? 14 : 2,
        dance: now.music ? 20 : 0,
        nervous: now.low ? 9 : 0,
        sleep: (night ? 13 : 5) + (now.quiet ? 12 : 0) + (now.dim ? 4 : 0) + (calm ? 9 : 0) - (now.awake ? 4 : 0) - (now.music ? 3 : 0)
    }
    // Never the same twice running, except to go on standing there.
    if (now.last && now.last !== "stand") odds[now.last] = 0
    // Off the bottom he is passing through: he does not set up a desk on a
    // wall, or hang from the ceiling to sleep for long.
    if (now.edge !== "bottom") { odds.code = 0; odds.coffee *= 0.3; odds.munch *= 0.5 }

    let sum = 0
    for (const k in odds) sum += Math.max(0, odds[k])
    let at = rnd() * sum, name = "stand"
    for (const k in odds) {
        if (odds[k] <= 0) continue
        at -= odds[k]
        if (at < 0) { name = k; break }
    }
    const span = function (a, b) { return Math.round(a + rnd() * (b - a)) }
    switch (name) {
        case "stroll": case "zoom": case "corner": return { what: name, name: name }
        case "sleep": return { what: "sleep", name: name, ms: now.edge === "bottom" ? span(70000, 240000) : span(25000, 60000) }
        case "stand": return { what: "pose", name: name, pose: "stand", ms: span(5000, 12000) }
        case "coffee": case "code": return { what: "pose", name: name, pose: name, ms: span(18000, 40000) }
        case "dance": return { what: "pose", name: name, pose: name, ms: span(8000, 16000) }
        case "munch": return { what: "pose", name: name, pose: name, ms: 8000 }
    }
    const chatty = name === "camera" || name === "judge" || name === "glasses"
    return { what: "pose", name: name, pose: name, ms: span(4000, 7000), say: chatty && rnd() < 0.3 ? pick(quips, rnd) : "" }
}
