# nooxshell

A floating-island desktop shell for **Omarchy**, built on **Quickshell**. It
layers scoop-shaped islands over the stock Omarchy desktop, follows the live
Omarchy theme, and installs with one command plus a management CLI.

**Version:** `1.1.0` (`manifest.json`), released on 10 Dec 2026: the tag
`v1.1.0` is on the commit `master` and `nightly` both point at. Tags
`v1.0.0`–`v1.0.4`, `v1.1.0-nightly.1` and `v1.1.0` are published. `nightly`
has since moved ahead of the tag (the changelog's Unreleased section: the
islands grow out of the screen edge on springs, the windows around
them give way, and the windows ride the same spring among themselves). This
machine runs Quickshell 0.3.2 and Hyprland 0.57.2 (`qs --version`,
`hyprctl version`), the versions `QUICKSHELL_ARCHITECTURE.md` names.

**Branches:** `nightly` is where features land; `master` is what the
one-line installer ships. At 1.1.0 the two were the same commit, and
`blitz/next`, which held the 1.1.0 passes, was fast-forwarded into both. A
release fast-forwards `master` to `nightly` and tags it; never commit to
`master` directly. Branch blitz work from `nightly`. The branch `wolayta`
held a look of its own until a theme could carry one (see Skins). It is not
developed any more and only points at `nightly`, for the installs that still
follow it; nothing is merged into it or out of it.
`nooxshell switch` installs either of the two (`EDITIONS` in `bin/nooxshell`,
where `master` is called `main`); `nooxshell update` moves a one-line
install of `wolayta` to `nightly` (`current_branch_for`). `switch` puts its
own CLI back over one too old to have `switch`, and removes what only the
last edition's manifest had, so a new branch people should be able to pick
needs an entry there and no more.

**Scale:** 65 QML files (~23k lines: `shell.qml` and 64 in `islands/`,
`components/`, `services/`, `api/`, `plugins/`, `rain/` and `dev/`), 15 JS modules in `models/` (~2.8k
lines, one of them generated), a 1049-line `bin/nooxshell` CLI, `install.sh` (1694 lines) and
`uninstall.sh` (565 lines), Hyprland Lua (1041 lines), 14 command shims, 13
helpers in `bin/` (12 scripts and one binary), one C helper (`src/cursor_tracker.c`, committed prebuilt as the ELF
`bin/cursor-tracker`), one shader for Hyprland (`components/repel.frag`, shipped as
source) and one Omarchy theme (`theme/wolayta`). The manifest installs 217 files: 197 `files` entries
plus `fonts` (4), `shims` (14), `hypr.module`, and `cli`.

**Do not touch:** `fonts/NooxFont-Regular.ttf` is modified in the working tree.
Leave it unstaged unless the task is the font.

**Overrides the auto-memory:** this project's Claude memory says to run
`./install.sh --yes --skip-deps --no-theme` after every edit. That does **not**
apply in a blitz session (any `blitz/*` branch, or any session started from a
prompt that says the live desktop is off limits). Do not install. Write the
step into the user's checklist instead.

## Two Quickshell instances, always

| Instance | Config path | Role |
| --- | --- | --- |
| Stock Omarchy | `/usr/share/omarchy/shell` | bar, lock screen, wallpaper (`omarchy.background`); the installer disables its `omarchy.audio`, `omarchy.menu`, and `omarchy.notifications` plugins (`manifest.json` → `omarchy`) |
| Islands | `~/.config/quickshell` | this repo, once installed: islands, menu, notification daemon, and the volume/brightness HUDs (OSD calls are rerouted by `shims/omarchy-shell`) |

Every `qs` call names its instance. A bare `qs kill` or `qs ipc` can hit the
wrong one.

```bash
qs -p "$HOME/.config/quickshell" ipc show            # read-only: lists targets
qs -p "$HOME/.config/quickshell" ipc call shell ping  # read-only: answers "ok"
```

Any other `ipc call` (`toggle`, `open`, `applyTheme`, …) acts on the user's
live desktop. Both instances, and every `nooxshell` command, run the
**installed** copy in `~/.config/quickshell`, not this working tree. Nothing
you edit here is live until the user reinstalls.

## Map

```
shell.qml                 root Scope, the only QML file at the root: mounts every island;
                          shell IPC (applyTheme, ping); imports qs.services, qs.islands, qs.dev
config.toml               user settings, applied live (manifest `preserve: true`: never overwritten)
services/                 the eight singletons (`pragma Singleton`), and only those; `import qs.services`
  Theme.qml               live colours from Omarchy + IPC; reads config.toml via Quickshell.shellPath
  Skin.qml                how the shell is drawn: the traits of the theme's nooxshell.toml, which
                          Theme.loadSkin() reads and hands it; nooxshell's own look without one
  PopoutCoordinator.qml   mutual exclusion: claim/release (wifi, bluetooth, agents, menu, audio while
                          expanded), claimHud (audio, brightness)
  ToggleState.qml         shared toggle state for ToggleBar (11 `property Process` probes/subscribers)
  Reminders.qml           reminder service used by TimeBar, OmarchyMenu, NotificationPanel
  IconIndex.qml           where the app icons are: the one scan of the icon themes, for OmarchyMenu
                          and WorkspaceBar; rescans itself when the app list changes
  Plugins.qml             the plugins that are on: runs bin/plugins, loads each Main.qml from outside the root
                          with Qt.createComponent, holds an Entry for each; nothing runs without a plugins.toml
  Companion.qml           what the shell tells Hoox: `tell(kind)`, and where the islands are (every Repel
                          registers itself); nothing runs in it
api/                      the plugin interface (`import qs.api`): Plugin, and ControlsPlugin and TimePlugin, which a
                          plugin's Main.qml is. Promised to other people's code; see Plugins
components/               shared pieces; `import qs.components`
  BarVariants.qml         per-monitor targeting (a Variants over Quickshell.screens; targetScreens);
                          an entry has the screen as `modelData.screen`, never as itself
  HotZone.qml             hover to open: a 2 px edge strip that fires `triggered` (hover_open)
  HoverPicker.qml         a HotZone plus a small island of buttons, for an edge several islands share
                          (topRight, centerLeft, bottomCenter)
  IslandHover.qml         the pointer on an island (a HoverHandler that lets go when its window does)
  TwinDismiss.qml         click-to-close overlays on the other monitors while a panel is open
                          (Wi-Fi, Bluetooth, volume, battery, notification history)
  CornerPanel.qml         a panel in the top-right corner without its content: window, reveal, focus, Esc, click
                          outside, twins, slot; AgentsBar and every plugin's panel are one
  ScoopV2 / ScoopContour / ScoopShape.qml   island geometry; ScoopV2.offset draws the screen edge
                          swelling out to an island that is on its way in or out. ScoopContour describes
                          arcs and lines and turns them into stairs in one place, woven(), in a stepped skin
  Hem.qml                 the checked band at the end of an open panel; ScoopV2 draws it by itself, and gives it
                          the contour's own radii and rounding, so that it meets the border at every step
  Plate.qml               the shell's box: a Rectangle, or one with notched corners in a stepped skin;
                          `mark` is the chosen row
  Divider.qml             the line between two parts of a panel: ruled, or stitched
  Spring.qml              a value on a damped spring (bind target, read value); frame-stepped,
                          keeps its velocity, runs only while it moves
  Reveal.qml              a Spring from 0 (gone) to 1 (in place): an island's way in and out
  Repel.qml               the windows around an island giving way as it moves: tells Hyprland's
                          screen shader where the island is, in cells drawn at the screen's left edge
  repel.frag              that shader (GLSL ES for Hyprland, not Qt): bends each finished frame, live
  HorseSprite.qml         Hoox drawn: one frame of one strip of decorations/hoox/, his sign and his bubble
  HorseStrip.qml          one frame of a strip of his pictures, for him and for what he runs past
  HorseCourse.qml         his run along the bottom edge: the course and the keys; loaded into his
                          band only while there is one
  HorseSenses.qml         what Hoox notices (battery, music, network, load, ...); starts no process
  SelectionHalo.qml       shared selection plate (a Plate drawn behind a control)
  GridPicker.qml          the pickers' zooming grid, apply process and IPC handler (ipcTarget); the pointer
                          is read on its floor and the card under it worked out (cardAt), never by hover on
                          a card, and selecting by pointer never scrolls
  ConfirmDialog  WifiGlyph  BluetoothGlyph
islands/                  one file per island, all mounted in shell.qml; `import qs.islands`
  WorkspaceBar TimeBar BatteryBar AudioBar BrightnessBar WifiBar BluetoothBar
  RoundedOverlay OmarchyMenu NotificationPanel WallpaperPicker ThemePicker
  ToggleBar CursorXRay TileGroups
  AgentsBar               AI agents' usage limits (Super+Ctrl+I): reads Omarchy's records in
                          ~/.local/state/omarchy/agents/usage/, runs omarchy-agent-usage-update when stale
  NetworkCorner           the Wi-Fi/Bluetooth/agents hover corner, a HoverPicker; takes the three by id from shell.qml
  PluginPanels            a CornerPanel for each plugin in the corner, every plugin's shortcut, and the IPC target `plugins`
  LevelsPicker            the volume/brightness hover picker (left edge), the same way
  MenuPicker              the bottom edge's hover picker, the same way: the menu, the menu at Apps, the
                          wallpaper picker and the theme picker (so a resting pointer does not open the whole menu)
  Hoox               Hoox, the companion on the screen edges: his windows, his legs, his plans; via
                          LazyLoader too, only while `ToggleState.companion` (off until turned on)
  HooxScore               the score of his run, bottom-left corner, out only while there is one; Hoox.qml's own
  KeySounds — via LazyLoader `Qt.resolvedUrl("islands/KeySounds.qml")`, only while on
models/                   plain JS, imported by path from an island: `import "../models/MenuModel.js" as MenuModel`
  AppSearch MenuModel NotificationLogic TileTree CursorGlyphs WifiModel BluetoothModel AgentsModel
  HorseGround HorseMind   Hoox: the four edges and the islands as ground; his reactions, quips and ideas
  HorseRun                the rules of his run; `node src/hoox/test-run.js` after any change
  HooxSprites             generated by src/hoox/build.js with decorations/hoox/; never edited by hand
  Calendar                the day's name in Wolaytta and the date in the Ethiopian calendar, for TimeBar
  ReminderTime            what is typed in the reminder input: minutes, or a time of day
  RepelSlots              `.pragma library`, shared by every Repel: the shader's four slots
rain/                     the screensaver, a Quickshell instance of its own (Screensaver.qml), and the rain
                          both it and the lock screen use (Rain.qml). drop.frag is a Qt shader: after a
                          change, rebuild drop.frag.qsb with the command in its header
  lock/                   what bin/rain-lock adds to a copy of Omarchy's lock plugin
plugins/                  plugins shipped with the shell, off until enabled: calendar
dev/ScoopTestPanel.qml    geometry test panel (IPC `scoopTest`); `import qs.dev`. Mounted in shell.qml
                          and shipped; "dev only" in purpose, not removable without the owner
decorations/              SVG icons, hoox/ (his poses, generated)   sounds/{keys,lock}/   key and lock sounds
fonts/                    NooxFont             src/                  cursor_tracker.c + its build script;
                          plugins/test.py (tests of bin/plugins, in a home of their own; run after any change to it);
                          hoox/ (Hoox's drawing; `node src/hoox/build.js` bakes the poses, no packages);
                          weave.py (draws theme/wolayta's wallpapers; how to run it is in its header)
theme/wolayta/            an Omarchy theme with a skin; not in the manifest's file lists but in its `themes`:
                          `install.sh --theme` copies it to ~/.config/omarchy/themes
system/                   nooxshell-dell-fnlock.conf (installed by install.sh with sudo, not via the manifest)
hooks/font-set.d/         Omarchy font hook
hypr/quickshell-islands.lua   bindings, layer rules (M.island_namespaces), autostart (`qs --no-duplicate`),
                          QsPlugins (the plugins' keys), QsRepel (the screen shader on and off), QsMotion (the windows on a spring curve,
                          and decoration.wobble), QsCursor, QsTiles, QsKeys
shims/                    omarchy-* interceptors installed to ~/.local/bin
bin/nooxshell             CLI (see below), installed to ~/.local/bin/nooxshell
bin/*                     helpers installed to ~/.config/quickshell/bin: audio-outputs,
                          notification-sounds, remind-at (a reminder for a time of day; omarchy-reminder
                          only takes minutes), plugins (reads, checks and switches the plugins, for the shell and
                          `nooxshell plugin` both), hoox-coat (dyes Hoox into ~/.cache/nooxshell/hoox), rain-lock (the rain on
                          Omarchy's lock screen), picker-* (the scans also keep card-size copies of the
                          pictures in ~/.cache/nooxshell/thumbnails), cursor-tracker (ELF) + cursor-tracker.py fallback
install.sh / uninstall.sh timestamped backups + manifest-driven install/rollback
manifest.json             version, dependencies, files/fonts/shims/hypr/cli install lists, retiredShims, retiredFiles, themes, hooks
docs/                     skins.md (how to make a skin; every key of nooxshell.toml), plugins.md (how to use and make a
                          plugin; the interface and the rules), logo, screenshots, one-click install plan, release plan and checklist
QUICKSHELL_ARCHITECTURE.md  architecture notes — read before structural changes
```

## The install manifest is the source of truth

`install.sh` installs the `{src, dest}` entries of five manifest sections:
`files` (197; `config.toml` has `preserve: true`), `fonts`, `shims` (with
`mode`), `hypr.module`, and `cli`. It fails on a `src` that is not a regular
file. It also removes `retiredShims` and `retiredFiles`, edits
`~/.config/hypr/hyprland.lua` (`hypr.require`) and
`~/.config/omarchy/shell.json` (`omarchy`), and then runs `hooks.post_install`
(`hyprctl reload`, `nooxshell restart`). `uninstall.sh` removes the dests
listed in the **current** manifest, plus its `retiredFiles`. Adding, renaming,
or moving any shipped file means updating `manifest.json` in the **same
commit**, plus `uninstall.sh` behaviour if it special-cases the file.

`themes` is a list of its own and none of the five: the Omarchy themes that
go with the shell, each from a `repo` or from a `src` directory here, one of
them the `default`. `offer_themes` installs the ones that are missing, on
`--theme` or a yes at the prompt, and makes the default current unless one of
them already is; one that is there is never overwritten. `add_missing_skins`
runs on every install, whatever was said to the themes: a theme with a `src`
that was installed before it had a `nooxshell.toml` gets that one file.
`uninstall.sh` leaves the themes alone.

**A `dest` that changes or is dropped goes into `retiredFiles` in the same
commit.** Otherwise the old copy stays in `~/.config/quickshell` after an
update. For QML that matters: a stale root-level `WifiBar.qml` is still an
implicitly imported sibling type. `retiredFiles` holds `~/.config/quickshell/…`
dest paths only (anything else is ignored with a warning) and must never name a
current dest. `install.sh` backs each one up and removes it, then the
directories it leaves empty; it skips them all when the config directory is a
git checkout. `nooxshell doctor` lists any that remain, once every current dest
is installed, and `doctor --fix` removes them.

QML is resolved at runtime against the **installed** tree. Under
`~/.config/quickshell`, the `dest` layout must mirror the `src` layout. A
moved QML/JS/asset file whose `dest` did not move breaks the installed shell.

## Theming — already centralized

- `services/Theme.qml` is the single source of colours. It reads
  `~/.local/state/omarchy/current/theme/colors.toml` and `theme.name`, and takes
  live theme changes over IPC (`applyTheme`, base64 payload) because Omarchy
  replaces the theme directory and breaks file watches.
- **No new hardcoded colours in islands.** Use `Theme.accent`, `Theme.bgc`,
  `Theme.foreground`, `Theme.selectedFill`, … If one is missing, add a token to
  `services/Theme.qml`. About 26 hex/`Qt.rgba` literals remain outside it
  (most in ScoopTestPanel, BluetoothBar, NotificationPanel, CursorXRay,
  GridPicker). They are audit material, not precedent.
- Two tokens are fixed on purpose, not read from the theme: `Theme.caution`
  (gold) and `Theme.danger` (red), for warnings that must read as warnings
  in any palette (the battery's low and critical charge, the agents'
  meters). A theme's own `red`/`orange` may be shades of its accent.
- `config.toml` values (rounding, gaps, opacity, hide delay, key volume) apply
  live and are pushed to Hyprland too. Keep both sides in sync. `bounce`
  is the islands' (`Theme.bounce`; see Motion under QML conventions) and,
  with `window_springs` and `wobble`, the windows' too: `QsMotion.set` in
  the Hyprland module, which the module calls as it loads and `Theme`
  calls over `hyprctl eval` on every read of the file.

## Skins — the look comes with the theme

An Omarchy theme may carry `nooxshell.toml` beside its `colors.toml`.
Omarchy copies it with the rest to `~/.local/state/omarchy/current/theme/`,
`Theme.loadSkin()` reads it on every change of theme, `services/Skin.qml`
holds it, and `hypr/quickshell-islands.lua` reads `window_rounding` and
`window_border` from it (`M.skin`) for a `hyprctl reload`. The keys, their
values and what they do are in `docs/skins.md`; `theme/wolayta` is the
example. It is data, never code: a value is one of a list in `Skin.apply()`,
or a number held within bounds. These keys are not `config.toml`'s, which is
the user's.

- **The default look is pixel-identical** with and without the skin code. A
  theme without the file, Omarchy's or custom, must draw what it drew
  before; compare screenshots after touching a component below.
- **Ask for the trait, never the theme's name**: `Skin.stepped` (corners),
  `Skin.hemmed`, `Skin.stitched`, `Skin.barred`, `Skin.hidden` (empty meters),
  `Skin.wolayttaDays`, `Skin.ethiopianDate`. A skin mixes them freely, so
  take the one that causes the need.
- **Everything is a live binding.** The theme changes under open islands;
  nothing about the look is read once.
- **A new box is a `Plate`**, not a `Rectangle` with a `radius`: any radius
  above 0 is a notched corner in a stepped skin. Its `border.width` starts
  at 0 where a `Rectangle`'s is 1, so set it, and it has no gradient. Small
  round dots stay `Rectangle`s.
- **A new 1 px line between two parts is a `Divider`** (`vertical` for an
  upright one). Its thickness is its own: give it a length only.
- **A chosen row is `mark: <condition>`** on its `Plate`, which is the outline
  or the bar. Its content adds `Theme.markRoom` to its left margin, and a
  colour of its own on it goes through `Theme.onChosen(chosen, colour)`.
- **An island's border is the X-Ray hairline in every skin**, which `ScoopV2`
  has already. The owner had an opaque line round the islands, and one round
  the screen, taken out again: do not bring either back unasked.
  `RoundedOverlay` draws nothing in a stepped skin.
- **An island that opens on the top or bottom edge adds `Theme.hemDepth` to
  its depth** and keeps its content off the band with its scoop's `hemRoom`.
  Whether it has a hem follows from its depth.
- **What stands at an island's end keeps `Theme.cornerRoom` more from it**,
  as `Theme.plateEndPad` and `Theme.sidePanelPad` do. `hemDepth`, `hemRoom`,
  `cornerRoom` and `markRoom` are 0 in the default look: add them without a
  condition. `Theme.check` is always 4: never add it to a layout without one.
- A trait nobody has drawn yet: "Adding a trait" in `docs/skins.md`. A new
  key is a row in its table in the same commit.

## Plugins — other people's folders

`docs/plugins.md` has the format, the interface and the rules, for people;
section 5.12 of `QUICKSHELL_ARCHITECTURE.md` has how the shell carries them.

- **The user's plugins and `plugins.toml` are in `~/.config/nooxshell`**, which
  `install.sh`, `update`, `switch` and `uninstall.sh` never write to. The ones
  shipped in `plugins/` are in `manifest.json` like any file.
- **What `docs/plugins.md` promises is public**: `api/`, `Plate`, `Divider`,
  `SelectionHalo` and the `Theme` names it lists. Adding to that raises
  `API_NEWEST` in `bin/plugins`; taking something away raises `API_OLDEST`
  too, and needs a changelog entry.
- **The shell never names a plugin**, and a plugin's need is met in `api/` or
  `CornerPanel`, not with a case of its own.
- **The rules live in `bin/plugins` alone.** The shell takes its word; a check
  in QML would be a second opinion.
- **A plugin can be missing, broken or gone at any time**: read
  `entry.plugin` as something that may be null, and show `entry.trouble`.
- With no plugins on, every island must draw what it drew before.
- A new `nooxshell toggle` module goes in `RESERVED` in `bin/plugins`;
  `python3 src/plugins/test.py` fails until it does.

## Public surface — do not rename casually

- **IPC targets:** `shell`, `omarchyMenu`, `wifiBar`, `bluetoothBar`, `agentsBar`,
  `timeBar`, `audioBar`, `batteryBar`, `brightnessBar`, `wallpaperPicker`,
  `themePicker`, `notifications`, `cursorXRay`, `toggleBar`, `companion` (only while Hoox is on), `plugins` (+ `scoopTest`, dev).
- **CLI:** `start stop restart log status doctor [--fix] toggle <module>
  react <mood> [words] ping
  update switch [main|nightly] [--theme] plugin [list|enable|disable|check] rain-lock on|off|status uninstall version help`. Toggle modules: `menu wifi bluetooth agents time
  audio battery brightness wallpaper theme notifications cursor xray notif mic
  awake fnlock airplane nightlight keys hoox`, and the id of any plugin that
  is on.
- **Global shortcut names:** each `GlobalShortcut { name: … }` is bound as
  `quickshell:<name>` in `hypr/quickshell-islands.lua`, and users may bind
  them too.
- **Layer-shell namespaces:** `WlrLayershell.namespace` strings are matched by
  the blur/X-Ray and `no_anim` layer rule (`M.island_namespaces`, around
  `hypr/quickshell-islands.lua:109`). Renaming one silently drops its blur.
- **Plugins:** the interface and the format in `docs/plugins.md` (above).
- **Skin keys:** the keys and values of `nooxshell.toml` (`docs/skins.md`).
  They are in themes other people keep, so one that goes away is a change
  of its own with a changelog entry.
- **Installed paths:** code hardcodes `$HOME/.config/quickshell/…`: the
  `bin/` helpers in `shims/omarchy-theme-bg-next:50`; `config.toml` and
  `components/repel.frag` in `hypr/quickshell-islands.lua`; and the config root in every shim and in
  `bin/nooxshell:12`. QML reaches `bin/` and `config.toml` through
  `Quickshell.shellPath(…)`, never through `$HOME`.
- Renaming any of these means updating `bin/nooxshell`,
  `hypr/quickshell-islands.lua`, `shims/`, and the README in the same commit.

## QML conventions

- `readonly property` for derived values. No binding loops. No `Timer` or
  `Process` that keeps running while its island is closed.
- Islands that coordinate today keep doing it through `PopoutCoordinator`
  (`claim`/`release`: WifiBar, BluetoothBar, OmarchyMenu, every
  `CornerPanel` (the agents, the plugins), and AudioBar while expanded; `claimHud`: AudioBar, BrightnessBar). Bringing another
  island under it changes behaviour, so it is a feature item, not a
  refactor.
- Motion: an island's place and size ride `Spring`s, not `Behavior`s with
  an easing. Its way in and out is a `Reveal` (`shown`, `travel`): the
  box takes `islandReveal.offset` (as `y`, `x`, a margin or a `Translate`),
  which stops at its place, its `ScoopV2` takes `islandReveal.swing` as
  `offset`, which goes past it on the bounce, its content root binds
  `opacity` to the scoop's `contentOpacity`, and its window stays mapped
  while `islandReveal.value > 0`. A size is a `Spring` with
  `held: !islandReveal.shown` and `animated: islandReveal.value > 0`. Do
  not set an island's window `visible` by hand, and do not position one
  with a `NumberAnimation`: a new island copies TimeBar (top),
  BrightnessBar (side) or NotificationPanel (bottom).
  `ScoopV2` at `offset: 0` must stay pixel-identical to what it drew
  before the morph existed. Content must never show outside the outline:
  nothing may narrow it or round its corners once `contentOpacity` is
  above 0 (`ScoopV2.formedAt`), and a size must never dip below its
  target, which is why a `Spring` only swings past upwards. An island's window is the whole
  screen (HoverPicker's too), so nothing cuts the bounce off. Small
  fades and hover scales inside an island stay `Behavior`s.
- An island in a full-screen window has a `Repel { id: repel; around:
  <its scoop> }` as the window's first child (the windows around it give
  way as it moves), and its window's `visible` ends in `|| repel.busy`.
  Nothing is captured: while an island moves, Hyprland runs
  `components/repel.frag` as its `decoration:screen_shader` over each
  finished frame (`QsRepel` in the Hyprland module puts it on and takes
  it off, with `debug.damage_tracking = 1` for as long), and `Repel`
  tells it where the island is by drawing a column of cells at the left
  edge of the island's own window, which the shader reads and paints
  over. Three things must stay in step: the cell layout in `Repel.qml`
  (`cellCount`, `cellFirst`, `cellStep`, `cellWidth`, `cells()`), the
  same constants and the decoding in `repel.frag`, and the installed
  path `QsRepel` gives Hyprland. `repel.frag` is GLSL ES 3.00 for
  Hyprland, not a Qt shader: no `.qsb`, no `time` or pointer uniform (a
  screen shader that names `time` makes Hyprland demand that damage
  tracking be off), and a compile error is a red bar across the user's
  screen. After editing it, run `glslangValidator -S frag
  components/repel.frag`. The shader must never read from inside an
  island's box or move anything in it: the frame has the island there,
  not what is under it. Set `live` false for a motion that repeats (the
  menu resizing as you type). Quickshell's log does not keep debug lines
  from a `LoggingCategory` of ours; to see what QML is doing on the real
  desktop, log with `console.info` in a build that is not committed, and
  never gate a `ShaderEffect`'s `visible` on `status ===
  ShaderEffect.Compiled` (it stays `Uncompiled` under Quickshell).
- Every bar is one depth off its edge: `Theme.topIslandHeight` (top and
  bottom islands, the toggles' arms, the row pickers) is
  `Theme.sidePanelWidth`. The plate under an icon in a bar (a hover
  picker's buttons, the toggles) is a `SelectionHalo` `Theme.plateSize`
  square with `Theme.plateRadius`, `Theme.platePad` from the island's
  inside across the bar and `Theme.plateEndPad` at its ends; no button draws a plate of its
  own size. Icons in bars are 16 px (`font.pixelSize: 16`, ToggleBar's
  `listIconSize`, the Wi-Fi and Bluetooth glyphs' `span` + `stroke`).
- Hoox must cost next to nothing. No process for him but `bin/hoox-coat`
  when his colour changes, no polling beyond what `HorseSenses` has, no
  `FrameAnimation` for a pose or a walk, no window larger than his band
  unless he is in the air or the score of his run is out (told of the
  points some eight times a second, not every frame). His run is loaded for
  as long as it lasts, moves one item a frame and takes the keyboard only
  from the score's coming out until he has his breath back. His art is a
  pose in `src/hoox/poses.js` and a rebuild, never something drawn at run
  time. A new reaction is a `Companion.tell("<kind>")` where it happens and
  an entry in `HorseMind.reactions`.
- Monitor targeting through `BarVariants`; no new hardcoded screen indices.
  A Variants whose entries need more than the screen maps over
  `BarVariants.targetScreens` (HotZone, HoverPicker) instead of choosing
  screens itself.
  The primary monitor is `Theme.primaryScreen` (`primary_monitor` in
  `config.toml`, else the first screen), which `primaryOnly` uses; never
  `Quickshell.screens[0]`. GridPicker still sizes itself from
  `screens[0]`; don't copy it.
- An island on one screen at a time is one window that goes from screen
  to screen, not one per screen: `screen: <window>.modelData.screen`, and
  the window is not rebuilt when the focus moves, so nothing in it may
  count on `Component.onCompleted` or `onDestruction` for that. An island
  that follows the focus tells BarVariants when it is on its way out
  (`modelData.leaving`, from `!islandReveal.shown`), so it stays where it
  is until it is gone; one that must stay put while open sets
  `pinnedScreen`.
- The pointer on an island is read with an `IslandHover { around:
  <window> }`, never a bare `HoverHandler`: that one stays `hovered` for
  good when its window is unmapped or moved under the pointer.
- `ScoopContour` is one path string in a `PathSvg`. Do not go back to
  `PathLine`/`PathArc` elements with bound coordinates: each coordinate
  that changes rebuilds the whole path.
- Layout: `shell.qml` alone at the root; singletons in `services/`, shared
  pieces in `components/`, islands in `islands/`, JS in `models/`, the test
  panel in `dev/` (see Map). A file sees the uppercase `.qml` files of its
  own directory implicitly. Anything else is imported as `import qs.<dir>`
  (`qs.services`, `qs.components`, `qs.islands`, `qs.dev`), placed before
  the first other `import` and after any `//@ pragma` lines. Quickshell
  synthesizes a `qmldir` for each directory it reaches that way, and lists a
  file as a singleton when `pragma Singleton` is a line of its header (before
  the first `{`). Never `import "../services"` or `import "<dir>"`: a
  singleton reached by two URLs can be created twice. JS is imported by a
  path relative to the importing file: `import "../models/X.js" as X`.
- Asset and helper paths go through `Quickshell.shellPath("decorations/…")`,
  `…("sounds/…")`, `…("bin/…")`. A relative URL (`source: "decorations/…"`)
  resolves against the directory of the file that names it, which is no
  longer the root. `Qt.resolvedUrl("islands/X.qml")` from `shell.qml` is
  fine: Quickshell keeps the `qs:` URL for `.qml`, so singletons still
  resolve.
- A new file goes in the directory of its kind, with a manifest entry whose
  `dest` mirrors its `src`. Moving or dropping a file puts its old `dest` in
  `retiredFiles` in the same commit. A new top-level directory needs an
  approved plan (`docs/release-plan.md`, Directory layout); moves are
  pure-move commits with no behaviour change.
- Comments explain *why* (layer-shell quirks, inode replacement, two-instance
  rules), not *what*.

## Commands that are safe in an agent session

```bash
./bin/nooxshell help
./bin/nooxshell version         # reads ~/.local/state/nooxshell/state.json
./bin/nooxshell status          # read-only; ~15 s
./bin/nooxshell doctor          # read-only without --fix; ~30 s
./bin/nooxshell log -n 200      # never -f: it blocks the session
qs -p "$HOME/.config/quickshell" ipc show
/usr/lib/qt6/bin/qmllint <files>   # see "qmllint" below; NOT /usr/bin/qmllint
git diff --stat
```

`status` and `doctor` describe the **installed** shell, not this tree. They
probe it over IPC (`omarchyMenu ping`, `ipc show`), and `doctor` also queries
the stock shell (`omarchy-shell lock status`), `hyprctl getoption`, `busctl`,
`owe status`, and brightness (backlight or DDC; the DDC path writes a cache
under `$XDG_RUNTIME_DIR`). `ipc: not responding` can be a 3 s timeout on a
busy shell, not a code bug. Only `doctor --fix` changes anything: it edits
`shell.json`, enables plugins, restarts both shells, kills strays, and deletes
stale `retiredFiles` from `~/.config/quickshell`.

These change the **live desktop** or system — never run them unless the user
asks in this session:

- `install.sh` (including `--dry-run`, to keep the rule simple) and
  `uninstall.sh`
- `bin/nooxshell start|stop|restart|update|switch <edition>|uninstall|toggle` and
  `doctor --fix`
- any `qs` that starts or stops an instance (`qs -p "$PWD"`, `qs -d`,
  `qs kill`), and `qs ipc call` other than `ping`
- `hyprctl reload|dispatch|keyword|eval`, `omarchy …` / `omarchy-*`
  commands (on `PATH` they resolve to the installed shims in
  `~/.local/bin`), `omarchy-restart-shell`
- running anything in `shims/`, or `bin/picker-set-*`,
  `bin/notification-sounds`, `bin/audio-outputs`, `bin/remind-at` (they act on the theme,
  reminders, wallpaper, audio, and WirePlumber state), or `rain-lock on|off|refresh`,
  which replaces the user's lock screen
- `src/build-cursor-tracker.sh` (it rewrites the committed binary
  `bin/cursor-tracker`; only when the task is the C helper)
- `sudo` anything
- writing to `~/.config/quickshell`, `~/.config/hypr`, `~/.config/omarchy`,
  `~/.config/{foot,ghostty,gtk-4.0,fcitx5}`, `~/.local/bin`,
  `~/.local/share/fonts`, `~/.local/state/nooxshell`, `~/.cache/nooxshell`,
  or `/etc/modprobe.d`

## Safety rules for changes

- Refactor commits (no behaviour change) and feature commits stay separate.
- `qmllint`: see the next section. Record a **baseline count per file before
  editing**; a higher count, or a new non-noise warning, on a file you
  touched is a regression.
- Do not bump `manifest.json` `version` without a changelog entry.
- Do not delete nightly features (`TileGroups`, `Reminders`, `KeySounds`,
  `CursorXRay`) to "simplify".
- Runtime testing is the user's. `qs -p "$PWD"` starts a *second* islands
  instance that can collide with the installed one and touches Hyprland layer
  rules — only when the user is present and asks.

## qmllint

Use `/usr/lib/qt6/bin/qmllint` (Qt 6.12). `/usr/bin/qmllint` on `PATH` is
Qt 5's syntax checker. It prints nothing for every file here and exits 255,
with no message, on `islands/WifiBar.qml` and `islands/BluetoothBar.qml`. With no file
arguments, it prints usage and exits 255.

Qt 6 qmllint exits 0 even with warnings, so compare **counts**. Plain
`qmllint <file>` is no use here: nothing commits a `qmldir`, so every
`import qs.<dir>` fails (`[import]`) and every singleton and component use
after it is a false warning (2226 in all, against about 1440 real ones). Lint a
scratch copy with the `qmldir` files Quickshell would synthesize instead
(the release plan's appendix script, as a function):

```bash
# Prints "<file> <category> <count>" for every tracked QML file. Writes
# only under /tmp and removes what it wrote. Untagged warnings are
# block-scope-var-declaration.
lint_cats() {
  local T d rel q n f; T=$(mktemp -d /tmp/nooxlint.XXXXXX); mkdir -p "$T/qs"
  git ls-files '*.qml' '*.js' | while read -r f; do
    mkdir -p "$T/qs/$(dirname "$f")"; cp "$f" "$T/qs/$f"; done
  find "$T/qs" -type d | while read -r d; do
    ls "$d"/[A-Z]*.qml >/dev/null 2>&1 || continue
    rel="${d#"$T/qs"}"; rel="${rel#/}"
    { echo "module qs${rel:+.${rel//\//.}}"
      for q in "$d"/[A-Z]*.qml; do n="$(basename "$q" .qml)"
        if grep -qx 'pragma Singleton' "$q"; then echo "singleton $n 1.0 $n.qml"
        else echo "$n 1.0 $n.qml"; fi; done; } > "$d/qmldir"
  done
  find "$T/qs" -name '*.qml' | sort | while read -r f; do
    /usr/lib/qt6/bin/qmllint -I "$T" "$f" 2>&1 | grep '^Warning' |
      sed -E 's/.*\[([A-Za-z.-]+)\]$/\1/; t; s/.*/untagged/' | sed "s|^|${f#"$T/qs/"} |"
  done | sort | uniq -c | awk '{print $2, $3, $1}'
  rm -rf "$T"
}
lint_cats > /tmp/lint-before.txt   # before editing; 1483 in all with the plugins, 1481 on nightly before, 1445 at 1.1.0
```

Run it from the repo root. It lints the working tree, so take the "before"
copy before you edit, and `diff` it with the "after" copy.

- **Noise that stays:** Quickshell's own types do not resolve fully:
  `PanelWindow is not creatable` (`[uncreatable-type]`), `GlobalShortcut …
  not resolved` (`[unresolved-type]`), `PostReloadHook was not found`, and
  the `[import]` warnings for Quickshell's plugin modules (13 in all).
  `rain/lock/Clock.qml` runs in Omarchy's shell and imports its `qs.Commons`,
  which is not here: all 20 of its warnings are that.
- **Must stay at 0:** `[id-shadows-member]`, `[equality-type-coercion]`,
  `[required]`, `[unused-imports]` and real `[missing-property]` (all fixed
  in P2-11). A new one is a bug.
- **Worth reading:** `[unqualified]` (about 1100 — mostly style, sometimes a
  real scoping bug). Inside a delegate, prefer a root-level function or a
  self-contained `Connections` to a new outer id reference.
- **A count that falls a long way is not a cleaner file.** qmllint can
  give up on a file's scopes without a word, and every `[unqualified]` in
  it goes at once (`onHideAllChanged` on TimeBar's root did it; the same
  handler in a `Connections` on `root` did not). Treat a touched file
  whose count dropped by more than you removed as not linted.
- **Style only:** `[block-scope-var-declaration]` (`var` in loops); use
  `let`/`const` in new code.
- `.qmlls.ini` in the repo root is a gitignored, dangling symlink into an
  empty Quickshell VFS. Don't rely on it, and don't commit a `qmldir` to
  quiet the linter: Quickshell would use it instead of the one it
  synthesizes.
- After a file **moves**, compare per file name and category: the counts
  equal the old location's when only the location changed.

## Before you say done

```bash
lint_cats > /tmp/lint-after.txt && diff /tmp/lint-before.txt /tmp/lint-after.txt   # see "qmllint"
./bin/nooxshell help >/dev/null && echo cli-ok
srcs() { jq -r '[.files[].src, .fonts[].src, .shims[].src, .hypr.module.src, .cli.src][]' manifest.json; }
srcs | while read -r f; do [ -f "$f" ] || echo "manifest missing: $f"; done
# tracked files that ship nowhere (expected: docs, src, system, theme, scripts, top-level docs)
comm -13 <(srcs | sort) <(git ls-files | sort) | grep -vE '^(docs/|src/|system/|theme/|shims/README\.md$|README\.md$|QUICKSHELL_ARCHITECTURE\.md$|CLAUDE\.md$|CHANGELOG\.md$|install\.sh$|uninstall\.sh$|manifest\.json$|\.gitignore$)' || echo unlisted-ok
# a retired path must never be a current dest (prints nothing)
comm -12 <(jq -r '.retiredFiles[]' manifest.json | sort) \
  <(jq -r '[.files[].dest, .fonts[].dest, .shims[].dest, .hypr.module.dest, .cli.dest][]' manifest.json | sort)
git status --short
```

Report: files changed, qmllint before/after per touched file and category, any IPC/CLI
surface change, manifest consistency, and the exact manual checks the user
must run.
