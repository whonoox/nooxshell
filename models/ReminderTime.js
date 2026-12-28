// When a reminder is for, from what was typed on the time island: a number
// of minutes ("44", "44 min", "1h 30m", "in 20 minutes") or a time of day
// ("1:45 PM", "1pm", "13:45", "at 5").
//
// A bare number is minutes, as it always was; a time of day has a colon, an
// AM or PM, or "at" before it. One with neither AM nor PM is whichever comes
// next, as the shell's own clock counts to twelve: "1:45" at one in the
// afternoon is 1:45 PM, and at two it is 1:45 AM.

// What Omarchy's own reminder window takes: five digits.
var maxMinutes = 99999

// { minutes } for a duration, { at } (ms since the epoch) for a time of day,
// null for anything else. now is a Date.
function parse(text, now) {
  var typed = String(text || "").toLowerCase().trim().replace(/\s+/g, " ")
  var lead = /^(in|after|at)\b ?/.exec(typed)
  var word = lead ? lead[1] : ""
  var rest = lead ? typed.substring(lead[0].length) : typed

  if (word === "" || word === "at") {
    var clock = /^(\d{1,2})(?:[:.](\d{2}))? ?([ap])(?:\.?m\.?)?$/.exec(rest)
      || /^(\d{1,2}):(\d{2})$/.exec(rest)
      || (word === "at" ? /^(\d{1,2})$/.exec(rest) : null)
    if (clock) return nextTime(Number(clock[1]), Number(clock[2] || 0), clock[3] || "", now)
    if (word === "at") return null
  }

  var span = /^(?:(\d+(?:\.\d+)?) ?h(?:ours?|rs?)?)? ?(?:(\d+) ?(?:m(?:in(?:ute)?s?)?)?)?$/.exec(rest)
  if (!span) return null
  var minutes = Math.round(Number(span[1] || 0) * 60) + Number(span[2] || 0)
  return minutes > 0 && minutes <= maxMinutes ? { minutes: minutes } : null
}

// The next time a clock shows hour:minute, today or tomorrow. half is "a",
// "p" or "", for either.
function nextTime(hour, minute, half, now) {
  if (minute > 59 || hour > 23 || (half && (hour < 1 || hour > 12))) return null
  var hours = half ? [hour % 12 + (half === "p" ? 12 : 0)]
    : hour === 0 || hour > 12 ? [hour]
    : [hour % 12, hour % 12 + 12]
  for (var day = 0; day < 2; day++) {
    for (var i = 0; i < hours.length; i++) {
      var at = new Date(now.getFullYear(), now.getMonth(), now.getDate() + day, hours[i], minute).getTime()
      if (at > now.getTime()) return { at: at }
    }
  }
  return null
}
