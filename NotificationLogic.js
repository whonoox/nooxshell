// Pure logic for the notification toast panel. No QML imports, no side effects,
// so every rule here is unit-testable and can be reasoned about on its own.

// Popup lifetimes, in milliseconds. A sender's requested expire_timeout is
// honoured only inside this band; anything shorter or longer is clamped.
// Critical notifications ignore the band entirely and are sticky.
var LOW_POPUP_DURATION = 5000
var NORMAL_POPUP_DURATION = 8000
var MAX_POPUP_DURATION = 30000

function requestedDuration(expireTimeout) {
  var ms = Number(expireTimeout || 0)
  if (!isFinite(ms) || ms <= 0) return 0
  return Math.round(ms)
}

// Returns 0 for "never expire", which is how the stock service spells sticky.
function durationFor(urgency, expireTimeout, criticalUrgency) {
  var critical = criticalUrgency === undefined ? 2 : criticalUrgency
  if (urgency === critical) return 0

  var requested = requestedDuration(expireTimeout)
  if (urgency === 0) {
    // Low
    return Math.min(MAX_POPUP_DURATION, Math.max(LOW_POPUP_DURATION, requested))
  }
  return Math.min(MAX_POPUP_DURATION, Math.max(NORMAL_POPUP_DURATION, requested))
}

// Two bypasses only, both deliberate:
//   - omarchy-action is Omarchy's own "you just did a thing" feedback. Silencing
//     the toast that answers the user's own action feels broken.
//   - notify-send at critical urgency is a bare-CLI emergency alert. Chat apps
//     abuse urgency=critical but set app_name to their brand, so they fall
//     outside this rule and are still silenced.
function shouldBypassDnd(notification, criticalUrgency) {
  var critical = criticalUrgency === undefined ? 2 : criticalUrgency
  var appName = String((notification && notification.appName) || "")
  if (appName === "omarchy-action") return true
  return appName === "notify-send" && notification && notification.urgency === critical
}

function isEphemeralApp(appName) {
  var name = String(appName || "")
  return name === "notify-send" || name === "omarchy-action"
}

// Transient notifications are dropped outright while silenced rather than
// queued, because they are by definition not worth remembering.
function isEphemeral(notification) {
  var transient = false
  try {
    transient = !!(notification && notification.hints && notification.hints["transient"])
  } catch (e) {
    transient = false
  }
  return transient || isEphemeralApp(String((notification && notification.appName) || ""))
}

// omarchy-notification-send passes its glyph through a custom hint rather than
// the app_icon field, so it is read from here.
function glyphFromHints(hints) {
  try {
    if (hints && hints["omarchy-glyph"]) return String(hints["omarchy-glyph"])
  } catch (e) { }
  return ""
}

// The click action is a JSON argv array, never a shell string: argv is passed to
// execve directly, so a notification body can never be reinterpreted as a
// command.
function parseExecArgv(raw) {
  if (!raw) return null
  var parsed
  try {
    parsed = JSON.parse(String(raw))
  } catch (e) {
    return null
  }
  if (!Array.isArray(parsed) || parsed.length === 0) return null
  var out = []
  for (var i = 0; i < parsed.length; i++) {
    var value = parsed[i]
    if (value === null || value === undefined) return null
    out.push(String(value))
  }
  return out
}

function execArgvFromHints(hints) {
  try {
    if (hints && hints["omarchy-exec-argv"]) return String(hints["omarchy-exec-argv"])
  } catch (e) { }
  return ""
}

// <b>, <i>, <u> and <a> survive; <img> is stripped because bodyImagesSupported is
// not advertised, and a sender that emitted one would otherwise leave a broken
// image placeholder. Everything else is escaped so a body can never inject
// styled-text markup of its own.
function sanitizeBody(body) {
  var text = String(body || "")
  if (!text) return ""

  var out = ""
  var i = 0
  while (i < text.length) {
    var c = text.charAt(i)
    if (c !== "<") { out += escapeText(c); i++; continue }

    var close = text.indexOf(">", i)
    if (close === -1) { out += escapeText(c); i++; continue }

    var tag = text.substring(i + 1, close)
    var lower = tag.toLowerCase().trim()
    var name = lower.split(/[\s\/>]/)[0]

    if (name === "img") { i = close + 1; continue }
    if (name === "br") { out += "<br>"; i = close + 1; continue }
    if (name === "b" || name === "strong") { out += "<b>"; i = close + 1; continue }
    if (name === "i" || name === "em") { out += "<i>"; i = close + 1; continue }
    if (name === "u") { out += "<u>"; i = close + 1; continue }

    if (name === "/b" || name === "/strong") { out += "</b>"; i = close + 1; continue }
    if (name === "/i" || name === "/em") { out += "</i>"; i = close + 1; continue }
    if (name === "/u") { out += "</u>"; i = close + 1; continue }

    // An <a href> keeps only the label: links are not activated by this panel,
    // and rendering the href would invite the belief that they are.
    if (name === "a") {
      var end = lower.indexOf("</a>")
      var label = ""
      if (end !== -1) label = text.substring(close + 1, i + end)
      out += escapeText(label.replace(/<[^>]*>/g, ""))
      i = end === -1 ? close + 1 : i + end + 4
      continue
    }
    if (name === "/a") { i = close + 1; continue }

    // Unknown tag: drop the markup, keep nothing.
    i = close + 1
  }
  return out
}

function escapeText(value) {
  return String(value)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
}

// omarchy-action sends headlines that already begin with the glyph followed by
// two spaces; showing the icon slot as well would double it up.
function summaryStartsWithGlyph(summary) {
  var text = String(summary || "")
  if (!text.startsWith("__ ")) return false
  var glyph = text.substring(0, 2)
  return glyph.length === 2 && glyph.charCodeAt(0) > 0x2000
}

function shouldRenderCompactGlyph(glyph, smallIconSource, singleLineToast) {
  if (!glyph) return false
  if (!singleLineToast) return false
  return !smallIconSource
}

// Newest first, which is the order the stack renders in.
function sortPopups(rows) {
  var list = Array.isArray(rows) ? rows.slice() : []
  list.sort(function (a, b) {
    return (b.timestamp || 0) - (a.timestamp || 0)
  })
  return list
}

function desktopEntryFrom(notification) {
  if (!notification) return ""
  var entry = String(notification.desktopEntry || "")
  try {
    if (!entry && notification.hints && notification.hints["desktop-entry"]) {
      entry = String(notification.hints["desktop-entry"])
    }
  } catch (e) { }
  return entry.trim()
}

function extractImagePath(image, hints, appIcon, body, summary) {
  var raw = ""
  try {
    if (hints && hints["image-path"]) raw = String(hints["image-path"])
    else if (hints && hints["image_path"]) raw = String(hints["image_path"])
  } catch (e) { }

  if (!raw && image) raw = String(image)
  if (!raw && appIcon && (appIcon.startsWith("/") || appIcon.startsWith("file://"))) raw = String(appIcon)

  if (raw) {
    if (raw.startsWith("image://icon/")) raw = raw.substring(13)
    if (raw.startsWith("file://")) raw = raw.substring(7)
    if (raw.startsWith("/")) return raw
  }

  // Check if body or summary references a local image file path
  var text = String(body || "") + " " + String(summary || "")
  var match = text.match(/(?:^|\s)(\/(?:[^\s'"<>]+\/)*[^\s'"<>]+\.(?:png|jpe?g|webp|bmp|gif))(?:$|\s|['">])/i)
  if (match && match[1]) {
    return match[1]
  }
  return ""
}

function isScreenshotNotification(entry) {
  if (!entry) return false
  var app = String(entry.app || "").toLowerCase()
  var summary = String(entry.summary || "").toLowerCase()
  var body = String(entry.body || "").toLowerCase()
  var desktopEntry = String(entry.desktopEntry || "").toLowerCase()

  var keywords = [
    "screenshot", "screen-capture", "screen capture", "screencap",
    "grim", "hyprshot", "grimblast", "flameshot", "tensaku", "swappy", "shot"
  ]
  for (var i = 0; i < keywords.length; i++) {
    var k = keywords[i]
    if (app.indexOf(k) !== -1 || summary.indexOf(k) !== -1 || body.indexOf(k) !== -1 || desktopEntry.indexOf(k) !== -1) {
      return true
    }
  }
  return false
}

function findPrimaryAction(actions) {
  if (!actions || !actions.length) return null
  // 1. Explicit default action (standard freedesktop body click)
  for (var i = 0; i < actions.length; i++) {
    var a = actions[i]
    if (a && a.identifier === "default") return a
  }
  // 2. Common activation identifiers
  var common = ["open", "view", "activate", "show", "read", "reply"]
  for (var c = 0; c < common.length; c++) {
    var target = common[c]
    for (var j = 0; j < actions.length; j++) {
      var act = actions[j]
      if (act && act.identifier && String(act.identifier).toLowerCase() === target) return act
    }
  }
  // 3. Fallback to first available action
  return actions[0] || null
}

// With the action-icons hint, each action identifier is a freedesktop icon
// name. The common ones are drawn as Material Design glyphs from the Nerd
// Font, so they take the theme's colours like the rest of the shell. Keyed
// by the name without "-symbolic".
var ACTION_GLYPHS = {
  "edit-copy": "\u{F018F}",
  "edit-cut": "\u{F0190}",
  "edit-paste": "\u{F0192}",
  "edit-delete": "\u{F01B4}",
  "user-trash": "\u{F01B4}",
  "document-edit": "\u{F03EB}",
  "edit": "\u{F03EB}",
  "accessories-text-editor": "\u{F03EB}",
  "image-edit": "\u{F11E3}",
  "edit-undo": "\u{F054C}",
  "edit-redo": "\u{F044E}",
  "edit-find": "\u{F0349}",
  "system-search": "\u{F0349}",
  "document-open": "\u{F03CC}",
  "window-new": "\u{F03CC}",
  "folder-open": "\u{F0770}",
  "document-open-folder": "\u{F0770}",
  "document-save": "\u{F0193}",
  "document-save-as": "\u{F0193}",
  "document-print": "\u{F042A}",
  "document-share": "\u{F0497}",
  "emblem-shared": "\u{F0497}",
  "send-to": "\u{F0497}",
  "image-crop": "\u{F019E}",
  "transform-crop": "\u{F019E}",
  "insert-link": "\u{F0337}",
  "go-down": "\u{F01DA}",
  "download": "\u{F01DA}",
  "go-up": "\u{F0552}",
  "view-refresh": "\u{F0450}",
  "view-reveal": "\u{F0208}",
  "view-visible": "\u{F0208}",
  "view-hidden": "\u{F0209}",
  "mail-reply-sender": "\u{F045A}",
  "mail-reply": "\u{F045A}",
  "mail-reply-all": "\u{F045B}",
  "mail-send": "\u{F048A}",
  "dialog-ok": "\u{F012C}",
  "object-select": "\u{F012C}",
  "emblem-ok": "\u{F012C}",
  "window-close": "\u{F0156}",
  "dialog-cancel": "\u{F0156}",
  "process-stop": "\u{F0156}",
  "media-playback-start": "\u{F040A}",
  "media-playback-pause": "\u{F03E4}",
  "media-playback-stop": "\u{F04DB}",
  "media-skip-forward": "\u{F04AD}",
  "media-skip-backward": "\u{F04AE}",
  "call-start": "\u{F03F2}",
  "call-stop": "\u{F03F5}",
  "preferences-system": "\u{F0493}",
  "starred": "\u{F04CE}",
  "bookmark-new": "\u{F00C0}",
  "notifications-disabled": "\u{F009B}"
}

function actionGlyphFor(iconName) {
  var name = String(iconName || "").trim().toLowerCase().replace(/-symbolic$/, "")
  return ACTION_GLYPHS.hasOwnProperty(name) ? ACTION_GLYPHS[name] : ""
}

// The action buttons. "default" is the card body click, so it is never a
// button. Without the action-icons hint, only actions with a text label are
// buttons, drawn as text. With it, every action is a button: an icon (glyph
// here, or a theme icon the panel finds) with its label as the tooltip, or
// the label itself when there is no icon, so no button is blank.
function actionListFrom(actions, actionIcons) {
  if (!actions || !actions.length) return []
  var list = []
  for (var i = 0; i < actions.length; i++) {
    var a = actions[i]
    if (!a) continue
    var id = String(a.identifier || "")
    var txt = String(a.text || "").trim()
    if (id === "default" || id.length === 0) continue
    if (actionIcons) {
      list.push({ identifier: id, text: txt || id, iconic: true, glyph: actionGlyphFor(id), iconSource: "" })
    } else if (txt.length > 0) {
      list.push({ identifier: id, text: txt })
    }
  }
  return list
}

function addCandidate(list, str) {
  if (!str || typeof str !== "string") return
  str = str.trim()
  if (!str || str.startsWith("/") || str.startsWith("file://") || str.startsWith("image://")) return
  list.push(str)
  if (str.endsWith(".desktop")) {
    var stripped = str.substring(0, str.length - 8)
    if (stripped.length > 0) list.push(stripped)
  }
}

function focusCandidatesFor(entry) {
  if (!entry) return []
  var rawList = []
  addCandidate(rawList, entry.desktopEntry)
  addCandidate(rawList, entry.appIcon)

  var rawApp = String(entry.app || "").trim()
  if (rawApp) {
    var firstWord = rawApp.split(/[\s_-]+/)[0]
    addCandidate(rawList, firstWord)
    addCandidate(rawList, rawApp)
  }

  var ignored = {
    "notify": true,
    "notify-send": true,
    "omarchy": true,
    "omarchy-action": true,
    "omarchy-notification-send": true,
    "bash": true,
    "sh": true,
    "quickshell": true,
    "qs": true
  }

  var out = []
  var seen = {}
  for (var i = 0; i < rawList.length; i++) {
    var c = rawList[i]
    var lower = c.toLowerCase()
    if (!c || seen[lower] || ignored[lower]) continue
    seen[lower] = true
    out.push(c)
  }
  return out
}

