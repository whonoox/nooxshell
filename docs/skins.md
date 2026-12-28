# Skins

How to make nooxshell look different with a theme of yours. It takes an
Omarchy theme and one small file in it; no QML and nothing to install in the
shell.

## What a skin is

An Omarchy theme says what everything is colored with, in its `colors.toml`.
nooxshell reads one more file beside it, `nooxshell.toml`, that says how the
islands are drawn. A theme without that file wears nooxshell's own look, and so
does every key you leave out of it.

The file chooses among things the shell already knows how to draw. It is data
and never code: a theme may come from anywhere, so nothing in the file can name
a command, a path or a picture. A key nooxshell does not know is passed over,
and a value it does not know counts as the default.

It needs a nooxshell newer than 1.1.0. An older one, and a desktop without
nooxshell, takes no notice of the file.

## A minimal example

`~/.config/omarchy/themes/<your-theme>/nooxshell.toml`:

```toml
corners = "stepped"
hem = "checks"
window_rounding = 0
```

Then set the theme:

```bash
omarchy theme set <your-theme>
```

The running shell takes the new look with the colors. Omarchy works from a copy
of the theme that it makes when the theme is set, so after an edit set the theme
again. (Setting the theme you are on also moves on to its next wallpaper.)

[`theme/wolayta/nooxshell.toml`](../theme/wolayta/nooxshell.toml) uses every key.

## The keys

The first value is the default.

| Key | Values | What it does |
| --- | --- | --- |
| `corners` | `"round"`, `"stepped"` | Stepped: the islands' corners and the flares they leave the screen edge with are stairs of two steps, controls (rows, buttons, fields, meters) have a 4 px notch cut out of each corner, and the screen loses its round corners. The line round what is selected is 2 px in the accent, and 1 px without `rounding` in `config.toml` still sets how far in an island's corner cuts |
| `hem` | `"none"`, `"checks"` | Checks: an open panel on the top or bottom edge ends in a checked band three rows deep, which fits the panel from corner to corner and climbs the stairs with its edge at the screen's side. Bars are too shallow for one and do not get it, nor do the islands on the sides |
| `divider` | `"line"`, `"stitch"` | The line between two parts of a panel: ruled, 1 px, or sewn, 2 px and dashed |
| `mark` | `"outline"`, `"bar"` | The chosen row in the menu, the Wi-Fi list and the Bluetooth list: a line round it, or a bar down its left end. With the bar, a name or an icon on that row that has a color of its own is drawn in the foreground, which is sure to read on the row |
| `meters` | `"accent"`, `"hide"` | What the empty part of a meter (volume, brightness, battery, the agents' limits) is filled with: a thin accent, or the brown that the theme's orange makes on its background. For themes whose accent goes muddy when it is thinned, as yellow does |
| `window_rounding` | `0` to `20` | The windows' corner radius in px. Left out, the windows follow `rounding` in `config.toml`, as the islands do |
| `window_border` | `0` to `6` | The line Hyprland draws round each window, in px. Left out, there is none |
| `day_names` | `"system"`, `"wolaytta"` | The day on the opened clock: in the system's language, or by its name in Wolaytta. With the second, the date line names the day in the system's language |
| `ethiopian_date` | `false`, `true` | True: the opened clock gives the date in the Ethiopian calendar too |

Any mix of them works; none needs another.

How the file is read:

- One `key = value` to a line. `#` starts a comment. There are no sections: a
  `[heading]` is passed over and the keys below it count as if it were not there.
- Write the numbers and `true`/`false` without quotes. Hyprland's part of the
  shell reads the two `window_` keys for itself when Hyprland reloads, and it
  does not take a number in quotes.
- A number above the most is taken as the most, and one below 0 as left out.

Everything else about the shell, such as `rounding`, `gaps`, `bounce` and the
opacities, is the user's and stays in `config.toml`. A theme cannot set it.

## The colors

There are none in the file. A skin is drawn in the colors of the theme's
`colors.toml`, so the same `nooxshell.toml` in another theme is the same cut in
another cloth:

| In `colors.toml` | What a skin draws with it |
| --- | --- |
| `accent` | most of a hem, the bar beside a chosen row, the line round what is selected |
| `red` | the other checks of a hem; the stitches, half way to the background |
| `selection` | the fill of a chosen row, and the 1 px dividers |
| `foreground` | the text on a chosen row |
| `orange` | the empty part of a `"hide"` meter; the Ethiopian date |
| `hyprland_active_border`, `hyprland_inactive_border` | the line round the focused window, and round the others (Omarchy's own keys) |

## The wallpapers

An island's border is the wallpaper, blurred, with nothing drawn on it. Where the
wallpaper is as dark as the islands there is no border to be seen, so a theme with
a dark `background` wants wallpapers that are not dark along the edges of the
screen, where the islands come out. Small dark things do no harm: the blur takes
in what is round them.

## Giving it to a theme you did not make

- **One you installed from a repository** is a folder in
  `~/.config/omarchy/themes`: put the file in there. `omarchy theme install`
  of the same theme starts the folder over, and the file goes with it.
- **One of Omarchy's own**: make a folder of the same name in
  `~/.config/omarchy/themes` with your `nooxshell.toml` in it. Omarchy lays it
  over its own.

## Publishing it

Commit `nooxshell.toml` to the theme's repository, as a file and not a link.
From a theme installed with `omarchy theme install`, Omarchy drops what could run
code (Lua files, terminal configurations, `vscode.json`) and every symbolic link;
`nooxshell.toml` is none of those and is kept.

## Adding a trait

When what you want is something the shell does not draw yet, it needs QML, once,
and is a key for every theme from then on. In this repository:

1. **`services/Skin.qml`**: a property with nooxshell's own look as its first
   value, a line in `apply()` that reads the key, listing the values it may have
   with the default first, and a `readonly property bool` that the drawing can
   ask for (`Skin.stepped`, `Skin.hemmed`). Say above it what each value looks
   like.
2. **The component that draws it.** Most of a skin is in few places, and a trait
   belongs in one of them rather than in the islands:

   | What | Where |
   | --- | --- |
   | an island's outline and border | `components/ScoopContour.qml`, `components/ScoopV2.qml` |
   | a band along a panel's end | `components/Hem.qml`, placed by `ScoopV2` |
   | a box: a row, a button, a field, a meter | `components/Plate.qml` |
   | a line between two parts | `components/Divider.qml` |
   | the screen's own corners | `islands/RoundedOverlay.qml` |

3. **Tokens, in `services/Theme.qml`**, for a color or a size the islands need to
   know: `dividerColor`, `hemDepth`, `cornerRoom`, `markRoom`. A size
   a trait adds is 0 without it, so that an island can add it to its layout with no
   condition.
4. **Hyprland**, only for something of the windows': `M.skin` in
   `hypr/quickshell-islands.lua`, for a reload, and `loadConfig()` in `Theme.qml`,
   for a change of theme. Both read the value the same way.
5. **This page**, the key's row in the table above, and `CHANGELOG.md`.

Three rules hold for all of it:

- **Without the key, nothing changes**, not by a pixel. Compare screenshots of
  the default look from before and after.
- **Ask for the trait, never for the theme's name.** Two themes may want the same
  corners, and a theme may want one trait of Wolayta's and not the rest.
- **Everything is a live binding.** The theme changes under a running shell, with
  islands open. A value read once, in `Component.onCompleted` or into a plain
  `var`, stays the old theme's.
