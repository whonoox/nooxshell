.pragma library

// The first day of the week, 0 (Sunday) to 6: a name from the settings, or
// the locale's own (Qt counts Sunday as 0 there too).
function firstDay(name, system) {
    const at = ["sunday", "monday", "saturday"].indexOf(String(name).toLowerCase())
    return at < 0 ? system % 7 : [0, 1, 6][at]
}

// The month `ahead` months from a date's, as { year, month (0-11) }.
function shifted(date, ahead) {
    const d = new Date(date.getFullYear(), date.getMonth() + ahead, 1)
    return { year: d.getFullYear(), month: d.getMonth() }
}

// A month's cells from the first column of its first week: 0 for the days
// before the 1st, then the days.
function cells(year, month, first) {
    const before = (new Date(year, month, 1).getDay() - first + 7) % 7
    const days = new Date(year, month + 1, 0).getDate()
    const out = []
    for (let i = 0; i < before; i++) out.push(0)
    for (let d = 1; d <= days; d++) out.push(d)
    return out
}
