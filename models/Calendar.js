// The day as it is said in Wolayta: the name of the day in Wolaytta, and
// the date in the Ethiopian calendar.

// Sunday first, as Date.getDay() counts. From the Wolaytta phrasebook on
// Wikivoyage, set here in the capitals the headline is drawn in.
var wolayttaDays = ["Woggaa", "Sagga", "Ciishsha", "Woliila", "Shaaga", "Bizza", "Qeeraa"]

// Twelve months of thirty days, and the five or six days of Pagume.
var ethiopianMonths = ["Meskerem", "Tikimt", "Hidar", "Tahsas", "Tir", "Yekatit",
    "Megabit", "Miyazya", "Ginbot", "Sene", "Hamle", "Nehase", "Pagume"]

function wolayttaDay(date) {
    return wolayttaDays[date.getDay()]
}

// The Julian day number of a Gregorian date, at noon.
function dayNumber(year, month, day) {
    const a = Math.floor((14 - month) / 12)
    const y = year + 4800 - a
    const m = month + 12 * a - 3
    return day + Math.floor((153 * m + 2) / 5) + 365 * y + Math.floor(y / 4)
        - Math.floor(y / 100) + Math.floor(y / 400) - 32045
}

// { year, month (1-13), day } in the Ethiopian calendar, Amete Mihret. Its
// four-year cycle of 1461 days has run unbroken since the epoch.
function ethiopianDate(date) {
    const since = dayNumber(date.getFullYear(), date.getMonth() + 1, date.getDate()) - 1723856
    const inCycle = since % 1461
    const inYear = inCycle % 365 + 365 * Math.floor(inCycle / 1460)
    return {
        year: 4 * Math.floor(since / 1461) + Math.floor(inCycle / 365) - Math.floor(inCycle / 1460),
        month: Math.floor(inYear / 30) + 1,
        day: inYear % 30 + 1
    }
}

function ethiopianText(date) {
    const e = ethiopianDate(date)
    return ethiopianMonths[e.month - 1] + " " + e.day + ", " + e.year
}
