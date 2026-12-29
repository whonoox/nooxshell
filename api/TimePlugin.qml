import Quickshell
import QtQuick
import "../models/Calendar.js" as Calendar

// A plugin in the opened clock: a part of its own under the date. It has no
// window and no keyboard; the clock comes and goes by itself, and stays for
// as long as the pointer is on it.
Plugin {
    id: root

    // What it shows, up to 320 wide. It is made as the clock opens and
    // destroyed as it closes, so what runs in it stops with it.
    property Component content: null

    // Now, by the minute, while the clock is open.
    readonly property date now: clock.date

    SystemClock {
        id: clock
        enabled: root.open
        precision: SystemClock.Minutes
    }

    // A date in the Ethiopian calendar: { year, month, day, monthName }.
    function ethiopianDate(date: date): var {
        const e = Calendar.ethiopianDate(date)
        return { year: e.year, month: e.month, day: e.day, monthName: Calendar.ethiopianMonths[e.month - 1] }
    }
}
