.pragma library

// The ground the companion (islands/Hoox.qml) walks on: the four edges
// of the screen, and the islands that are out on them.
//
// A place on an edge is u, how far along it, and v, how far in from it. u
// runs the way he walks when he faces right as he is drawn, so it goes once
// around the screen: right along the bottom, up the right side, left along
// the top, down the left side. He is turned with his feet to the edge.

var order = ["bottom", "right", "top", "left"]
var angles = { bottom: 0, right: 270, top: 180, left: 90 }

function length(edge, w, h) {
    return edge === "bottom" || edge === "top" ? w : h
}

function toScreen(edge, u, v, w, h) {
    switch (edge) {
        case "right": return { x: w - v, y: h - u }
        case "top": return { x: w - u, y: v }
        case "left": return { x: v, y: u }
    }
    return { x: u, y: h - v }
}

function fromScreen(edge, x, y, w, h) {
    switch (edge) {
        case "right": return { u: h - y, v: w - x }
        case "top": return { u: w - x, v: y }
        case "left": return { u: y, v: x }
    }
    return { u: x, v: h - y }
}

// The edge past the end he walks off: 1 the way u runs, -1 against it.
function next(edge, way) {
    return order[(order.indexOf(edge) + (way > 0 ? 1 : 3)) % 4]
}

// companion_edges in config.toml: any of the four, "sides", or "all". What
// it does not name he does not go to; naming none of them leaves the bottom.
function allowed(text) {
    const said = String(text || "").toLowerCase()
    if (said.trim() === "" || said.indexOf("all") >= 0) return order.slice()
    const list = order.filter(function (e) {
        return said.indexOf(e) >= 0 || (said.indexOf("side") >= 0 && (e === "left" || e === "right"))
    })
    return list.length > 0 ? list : ["bottom"]
}

// What the boxes (islands' outlines, in screen pixels) that lie on an edge
// take of it: [{ a, b, depth }], from a to b along it and depth in from it.
// `rim` is the see-through border an island has inside its outline: what is
// seen, and stood on, begins past it.
function spans(edge, boxes, w, h, rim) {
    const thin = rim || 0
    const out = []
    for (let i = 0; i < boxes.length; i++) {
        const r = boxes[i]
        if (!(r.width > 0 && r.height > 0)) continue
        const near = edge === "bottom" ? h - (r.y + r.height)
            : edge === "top" ? r.y : edge === "left" ? r.x : w - (r.x + r.width)
        if (near > 2) continue
        const from = fromScreen(edge, r.x, r.y, w, h)
        const to = fromScreen(edge, r.x + r.width, r.y + r.height, w, h)
        out.push({ a: Math.min(from.u, to.u) + thin, b: Math.max(from.u, to.u) - thin,
            depth: Math.max(0, Math.max(from.v, to.v) - thin) })
    }
    return out
}

// How high the ground is at u. An island no deeper than `most` is walked
// over: its flares, `flare` wide at either end, are the ways up. A deeper
// one is not ground (see cover).
function height(list, u, base, flare, most) {
    let top = base
    for (let i = 0; i < list.length; i++) {
        const s = list[i]
        if (s.depth > most || u <= s.a || u >= s.b) continue
        const t = Math.min(1, (u - s.a) / flare, (s.b - u) / flare)
        top = Math.max(top, s.depth * t * t * (3 - 2 * t))
    }
    return top
}

// The deep island he would be hidden behind at u, reaching `reach` to
// either side of him, or null.
function cover(list, u, reach, most) {
    for (let i = 0; i < list.length; i++) {
        const s = list[i]
        if (s.depth > most && u + reach > s.a && u - reach < s.b) return s
    }
    return null
}

// The nearest place out from behind the deep islands, or null when there
// is none on this edge.
function clear(list, u, reach, most, size) {
    let best = null
    const ends = []
    for (let i = 0; i < list.length; i++) ends.push(list[i].a - reach - 1, list[i].b + reach + 1)
    for (let i = 0; i < ends.length; i++) {
        const at = ends[i]
        if (at < reach || at > size - reach || cover(list, at, reach, most)) continue
        if (best === null || Math.abs(at - u) < Math.abs(best - u)) best = at
    }
    return best
}

// How far he gets from u towards `to` before a deep island is in the way.
function reachable(list, u, to, reach, most) {
    let end = to
    for (let i = 0; i < list.length; i++) {
        const s = list[i]
        if (s.depth <= most) continue
        // One he is at already lets him go only away from it.
        const middle = (s.a + s.b) / 2
        if (to > u && middle > u) end = Math.min(end, Math.max(u, s.a - reach))
        if (to < u && middle < u) end = Math.max(end, Math.min(u, s.b + reach))
    }
    return end
}
