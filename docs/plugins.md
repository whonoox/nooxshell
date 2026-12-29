# Plugins

How to add something of your own to nooxshell: a panel in the corner beside
Wi-Fi and Bluetooth, or a part of the opened clock. A plugin is one folder. No
nooxshell file is edited to add one, and an update never touches it.

It takes a little [QML](https://doc.qt.io/qt-6/qmlapplications.html). It needs a
nooxshell newer than 1.1.0.

## Using plugins

```bash
nooxshell plugin list             # all of them; * marks the ones that are on
nooxshell plugin enable calendar  # nooxshell ships this one, switched off
nooxshell plugin disable calendar
nooxshell plugin check            # what is wrong with any of them
nooxshell toggle calendar         # what its key does
```

To add one, put its folder in `~/.config/nooxshell/plugins/` and enable it. To
remove it, disable it and delete the folder.

**A plugin can do everything you can**: read your files, run programs, use the
network. nooxshell cannot hold it back. So none runs until you enable it, and
`enable` first shows what it runs, and what of that runs as root. Changes to a
plugin that is already on are not shown again.

### Settings and keys

`enable` writes the plugin's settings into `~/.config/nooxshell/plugins.toml`,
with a word on each. Edits apply when you save.

```toml
[calendar]
enabled = true
week_starts = "monday"
key = "SUPER + CTRL + Y"
```

The buttons in the corner, and the parts of the clock, come in the order of
this file.

A plugin suggests a key. It only gets it if nothing else has it, and
`plugin list` says so when it does not. A `key` you write here always goes to the
plugin, whatever had it before; `key = ""` gives it none. After you take such a
line out, `hyprctl reload` gives the key back to what had it.

## Making one

Two files make a plugin. This one shows how long the machine has been up.

`~/.config/nooxshell/plugins/uptime/plugin.json`:

```json
{
  "id": "uptime",
  "name": "Uptime",
  "version": "1.0.0",
  "description": "How long this machine has been running.",
  "api": 1,
  "area": "controls",
  "settings": {
    "warn_days": { "default": 14, "about": "Light the button after this many days." }
  }
}
```

`~/.config/nooxshell/plugins/uptime/Main.qml`:

```qml
import qs.api
import qs.components
import qs.services
import Quickshell.Io
import QtQuick

ControlsPlugin {
    id: root

    property real days: 0

    glyph: "\u{f0954}" // nf-md-clock
    lit: root.days >= root.settings.warn_days
    status: root.lit ? "time for a restart" : ""

    // Read once as the picker comes out, for the button, and once as the
    // panel opens.
    onPeek: reader.running = true
    onOpened: reader.running = true

    Process {
        id: reader
        command: ["cat", "/proc/uptime"]
        stdout: StdioCollector {
            onStreamFinished: root.days = parseFloat(this.text) / 86400
        }
    }

    content: Component {
        Column {
            spacing: Theme.spacing

            // This stops with the panel: content only exists while it is open.
            Timer {
                interval: 60000
                repeat: true
                running: true
                onTriggered: reader.running = true
            }

            Divider { width: parent.width }

            Text {
                text: Math.floor(root.days) + " days, " + Math.floor(root.days % 1 * 24) + " hours"
                color: Theme.foreground
                font.family: Theme.fontFamily
                font.pixelSize: 13
            }
        }
    }
}
```

Then:

```bash
nooxshell plugin check uptime
nooxshell plugin enable uptime
nooxshell toggle uptime
```

Rest the pointer in the top-right corner and its button is there too. After you
change the code, run `nooxshell restart`: Qt keeps what it has loaded. A changed
setting needs no restart.

[`plugins/calendar`](../plugins/calendar) is a complete plugin for the clock.

## plugin.json

| Key | | |
| --- | --- | --- |
| `id` | required | The folder's name: small letters, digits and dashes. Not one of nooxshell's own (`wifi`, `time`, ...) |
| `api` | required | The number of the plugin interface it was written for, now `1` |
| `area` | required | `"controls"` or `"time"` |
| `name`, `version`, `description` | | What people see |
| `key` | | The key it suggests, as in `"SUPER + CTRL + U"` |
| `settings` | | Each setting, with a `default` (text, a number, `true` or `false`) and what it is `about`. The default's kind is the kind it takes. `enabled` and `key` are taken |
| `commands` | | The programs it runs, each with the package it comes from: `{ "jq": "jq" }`. While one is missing, the panel says what to install instead of the plugin's content |
| `root` | | The files of its own that run as root: `["bin/setup"]`. `enable` shows them |
| `background` | | A sentence on what runs while the plugin is out of sight, if anything does |

## The areas

`Main.qml` is a `ControlsPlugin` or a `TimePlugin`, by its area. Both have:

| | |
| --- | --- |
| `settings` | The settings by name: `settings.warn_days`. They change as the file is saved, so bind to them |
| `open` | It is on screen |
| `path("bin/tool")` | A file in the plugin's folder, to run or to read |
| `close()` | Puts it away |
| `opened()`, `closed()` | Signals: it came on screen, and it left |
| `content` | A `Component` with what it shows |

`content` is made as the plugin comes on screen and destroyed as it leaves, with
everything running in it. Give it no fixed width in the corner: it is as wide as
the panel. Its height is its own.

### controls

A button in the picker in the top-right corner, and a panel that comes out
there.

| You give | |
| --- | --- |
| `glyph`, `glyphFont` | The button's glyph, in the shell's font (a Nerd Font) or another |
| `lit` | In the accent colour, or muted |
| `available` | `false` leaves the button out, as for something not set up yet. The key still opens the panel |
| `title`, `status` | The panel's title (the plugin's name if left out) and a few words at its right |
| `action` | A `Component` at the title's right end, such as a switch |
| `panelWidth` | 280 to 440, normally 360 |
| `yielding` | `true` while another window needs the keyboard and the mouse, as a password dialog does. The panel stays, and lets go of both |
| `function back()` | Asked when Esc is pressed. Return `true` if you undid something, such as clearing a field; otherwise the panel closes |

And you get the signal `peek()`: the picker is coming out, so read whether the
button is lit, once.

Every key but Esc goes to your content. Set `focus: true` on what should have
them first. A panel taller than the screen scrolls.

### time

A part of the opened clock, under the date. It has no keyboard, and the clock
leaves by itself unless the pointer is on it. `content` may be up to 320 wide.

You also get `now`, the date and time by the minute, and `ethiopianDate(date)`,
which gives `{ year, month, day, monthName }`.

## The rules

nooxshell makes the window, its shape and motion, the blur, the focus, Esc, the
click outside, the other monitors, the key and the command. A plugin says what
is in it. So these are looked for in its files, and a plugin with one of them is
not loaded:

- a window, layer, IPC handler or global shortcut of its own
- `Qt.quit()`, `Qt.exit()` or `Quickshell.reload()`, which would take the shell
  along
- a `Timer`, `Process` or `FrameAnimation` with `running: true`, or a
  `SystemClock`, outside `content`, without a `background` in `plugin.json`

That search is there to catch mistakes. It is no protection from a plugin that
means harm.

What nothing checks, and still matters:

- **Nothing runs out of sight.** What shows things goes in `content`. Only what
  the user started and has to finish, like a connection being made, belongs
  outside it.
- **Take colours and sizes from `Theme`.** They follow the user's theme as it
  changes. `check` points out colours of your own.
- **Boxes are `Plate`s, lines are `Divider`s**, so that they follow a
  [skin](skins.md).

### What you can count on

- `qs.api`: `ControlsPlugin` and `TimePlugin`, all of the above
- `qs.components`: `Plate`, `Divider` and `SelectionHalo`
- `qs.services`, from `Theme`: `accent`, `brand`, `bgc`, `foreground`,
  `lightForeground`, `darkForeground`, `muted`, `selection`, `selectedFill`,
  `selectedBorder`, `caution`, `danger`, `red`, `orange`, `yellow`, `green`,
  `cyan`, `blue`, `magenta`, `isLight`, `spacing`, `rounding`, `fontFamily`,
  `displayFont`, `titleSize`, `titleWeight`, `readoutSize`

The rest of the shell can be imported too, but it changes without notice.

The number of the interface goes up whenever something is added to this list or
taken away. Give the lowest number that has what you use. If nooxshell is too old
for your plugin, or no longer serves its number, the plugin is not loaded and
nooxshell says which of the two to update.

## When something is wrong

A plugin that does not load leaves the shell and the other plugins alone. Its
button stays in the corner, muted, and its panel says why; one in the clock leaves
a line there. `nooxshell plugin check <id>` says it in full, with the last lines
the log has on it, and `nooxshell doctor` counts it.

An error while it runs goes to the log, and that part of the plugin stops
working. But a plugin that never returns from a loop, or crashes Quickshell, takes
the shell with it. The command does not need the shell:

```bash
nooxshell plugin disable <id>
nooxshell restart
```
