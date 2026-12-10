.pragma library

// The agents island's reading of Omarchy's agent usage records
// (~/.local/state/omarchy/agents/usage/<id>.json, written by
// omarchy-agent-usage-update). The rules are the stock agents panel's
// (/usr/share/omarchy/shell/plugins/agents/Panel.qml, limitWindows and
// displayWindows), kept to what the island shows: one line per agent with
// limits and one meter per window. A model's own allowance ("Fable
// Weekly") gets a meter too, under the window whose clock it runs on and
// named for the model; the stock panel draws it as a tick on that
// window's meter, where its number only shows on hover.

// The window a limit belongs to. A collector that knows says so in
// `title`; otherwise it is read from the label, as the stock panel does.
function windowTitle(label) {
    const text = String(label || "").toLowerCase()
    if (text.indexOf("month") >= 0 || text.indexOf("30-day") >= 0) return "Monthly"
    if (text.indexOf("week") >= 0 || text.indexOf("7-day") >= 0 || text.indexOf("seven") >= 0) return "Weekly"
    if (text.indexOf("session") >= 0 || /\d+\s*-?\s*(h|hour|m|min)/.test(text)) return "Session"
    const plain = String(label || "").replace(/\s*\(.*\)\s*/, "").trim()
    return plain === "" ? "Limit" : plain
}

// "Fable Weekly" -> { model: "Fable", window: "Weekly" }
function scopedPart(title) {
    const match = String(title || "").match(/^(.+) (Session|Weekly|Monthly)$/)
    return match ? { model: match[1], window: match[2] } : null
}

// The meters of one record: [{ title, percent (0-1), resetAt (ms, or 0) }],
// each window followed by the models' own allowances on it. A window past
// its reset reads empty, as it will once the collector next runs.
function windows(record, nowMs) {
    const list = record && Array.isArray(record.limits) ? record.limits : []
    const all = []
    for (let i = 0; i < list.length; i++) {
        const entry = list[i] || {}
        const percent = Number(entry.percent)
        if (!(percent >= 0)) continue
        const reset = new Date(String(entry.resetsAt || "")).getTime()
        const expired = isFinite(reset) && reset <= nowMs
        all.push({
            title: String(entry.title || "") !== "" ? String(entry.title) : windowTitle(entry.label),
            percent: expired ? 0 : Math.min(1, percent),
            resetAt: expired || !isFinite(reset) ? 0 : reset
        })
    }
    const out = []
    const placed = {}
    for (let i = 0; i < all.length; i++) {
        if (scopedPart(all[i].title)) continue
        out.push(all[i])
        for (let j = 0; j < all.length; j++) {
            const part = scopedPart(all[j].title)
            if (!part || part.window !== all[i].title || placed[j]) continue
            placed[j] = true
            // Under its window, the model's name says which it is.
            out.push({ title: part.model, percent: all[j].percent, resetAt: all[j].resetAt })
        }
    }
    // One whose window the record does not have keeps its full title.
    for (let i = 0; i < all.length; i++) {
        if (scopedPart(all[i].title) && !placed[i]) out.push(all[i])
    }
    return out
}

// The island's lines: every record with a meter to show, in the order
// the stock panel keeps (order.json, its drag order), the rest after them
// in the order they came (the usage directory's, alphabetical by id).
function lines(records, order, nowMs) {
    const ranked = []
    const ids = Array.isArray(order) ? order.map(String) : []
    const list = Array.isArray(records) ? records : []
    for (let i = 0; i < list.length; i++) {
        const record = list[i]
        if (!record || !record.id) continue
        const meters = windows(record, nowMs)
        if (meters.length === 0) continue
        const rank = ids.indexOf(String(record.id))
        ranked.push({
            at: i,
            rank: rank < 0 ? ids.length : rank,
            line: {
                id: String(record.id),
                name: String(record.name || record.id),
                plan: String(record.tierLabel || ""),
                // "Limits paused", "Sign-in expired": the meters are the
                // last known ones.
                status: record.limitsStale ? String(record.usageStatusText || "") : "",
                windows: meters
            }
        })
    }
    ranked.sort(function (a, b) { return a.rank - b.rank || a.at - b.at })
    return ranked.map(function (r) { return r.line })
}

// The newest updatedAt among the records, in ms; 0 when none says.
function newestUpdate(records) {
    let newest = 0
    const list = Array.isArray(records) ? records : []
    for (let i = 0; i < list.length; i++) {
        const t = new Date(String(list[i] && list[i].updatedAt || "")).getTime()
        if (isFinite(t) && t > newest) newest = t
    }
    return newest
}

// The time until a reset: "5d 19h", "3h 29m", "12m"; "" when unknown.
function untilText(resetAt, nowMs) {
    if (!(resetAt > 0)) return ""
    const ms = resetAt - nowMs
    if (ms <= 0) return "now"
    const minutes = Math.floor(ms / 60000)
    const hours = Math.floor(minutes / 60)
    const days = Math.floor(hours / 24)
    if (days > 0) return days + "d " + (hours % 24) + "h"
    if (hours > 0) return hours + "h " + (minutes % 60) + "m"
    return Math.max(1, minutes) + "m"
}

function percentText(percent) {
    return Math.round(Math.max(0, Math.min(1, Number(percent) || 0)) * 100) + "%"
}
