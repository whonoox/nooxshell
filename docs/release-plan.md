# nooxshell 1.1.0 release plan

> **Tick, then commit this file before running 04b.** Change `[ ]` to `[x]`
> in the `build?` column of every row you want built. Rows left `[ ]` are
> not built.

Written 2026-12-09 on `blitz/next` (`nightly` `d2f72d4` plus the CLAUDE.md
commit `c24caf6`). No code changed in this session. Every `file:line` below
was read in the working tree by the lead; anything not checked that way is
listed separately in [Reported, not verified](#reported-not-verified) and is
not in the table.

## Read this first: the reorganization

The directory move (P3) is **not unsafe, but it is the one item in this plan
that cannot be proven without a running shell**, and a mistake in it breaks
every island at once. What is and is not known:

- **Checked statically.** A scratch copy of the tree was moved into the
  target layout under `/tmp` with the import table in
  [Directory layout](#directory-layout). With the `qmldir` files Quickshell
  would synthesize, Qt 6 `qmllint` gives the same result before and after
  the move: 1476 warnings, identical per file and per category. Removing one
  import from the copy is caught (the `[import]` count goes from 13 to 15).
- **Not checked.** Whether Quickshell 0.3.2 as Omarchy builds it (revision
  `2b4501a`) resolves `import qs.<dir>` the way the scanner source on the
  Quickshell `master` branch does; whether the four singletons stay single
  instances; whether a relative `import "../models/X.js"` works from a file
  loaded through a `qs.` module; and what the shell does when it hot-reloads
  halfway through an update. None of this can be run from an agent session
  (CLAUDE.md forbids starting a second instance).
- **Mitigations in the plan.** The move is the last code change before the
  release commits, so it reverts as one block. Updated installs are cleaned
  by a `retiredFiles` list that lands first (P3-01). Asset URLs are made
  root-relative before anything moves (P3-02). There is a fallback layout if
  the relative JS import fails (keep each `.js` beside its island).
- **Your part.** After the P3 block, install and run the
  [5-minute test](#5-minute-manual-test) before tagging. If it fails,
  `git revert` the three move commits; P3-01 and P3-02 can stay.
- **Checked in pass 3, from source.** At the installed revision
  (`2b4501a`), `src/core/scan.cpp` follows `import qs.<dir>` header lines
  and writes `singleton` for a header `pragma Singleton`;
  `src/core/generation.cpp` sets the import path `qs:@/` and loads
  `qs:@/qs/shell.qml`; `src/core/qsintercept.cpp` maps `qs:@/qs/<path>`
  into the config directory, keeps the `qs:` URL for a `.qml` from
  `Qt.resolvedUrl`, and turns `qs:/<absolute path>` into `file://`. Qt's
  `QUrl` resolves `../models/X.js` from `qs:@/qs/islands/X.qml` to
  `qs:@/qs/models/X.js`, the form root files already used. So the
  fallback layout was not needed. Still for the running shell: the hot
  reload during an update, and the checks in `docs/release-checklist.md`
  section 9.

## State of the shell

nooxshell on `nightly` is a working, feature-complete shell: 17 islands in
31 QML files (15,904 lines) and 7 JS modules (1,968 lines), a manifest of
116 installed files that is internally consistent, and a CLI whose every
toggle module resolves to a real IPC function. The public surface is sound:
all 27 Lua key bindings name a `GlobalShortcut` that exists, and every IPC
call in `bin/nooxshell` and `shims/` hits a real target with the right
number of arguments. The weak spots are at the edges. The `omarchy` shim
breaks every `omarchy menu <name>` route except four. The menu, Wi-Fi and
Bluetooth islands have close and state bugs. The toggle state singleton
polls two sysfs files for the whole life of the shell, which makes the
installed shell's main thread wake about ten times as often as the stock
Omarchy shell. The root directory holds 38 source files with no structure,
the docs trail the code, and there is no changelog.

## Version

Decided: **`1.1.0` stable.**

### What says what today

| Place | Says | Note |
| --- | --- | --- |
| `manifest.json:3` on `nightly` | `1.1.0-nightly.1` | |
| tag `v1.1.0-nightly.1` | `1.1.0-nightly.1` | 65 commits behind `nightly`, same version string |
| `master` `manifest.json` | `1.0.4` | `nightly` is 55 commits ahead, `master` 0 ahead |
| tags | `v1.0.0`–`v1.0.4`, `v1.1.0-nightly.1` | annotated, message `Nooxshell <version>` |
| `./bin/nooxshell version` | `1.1.0-nightly.1 (nightly, 767b0d5-dirty)` | reads `~/.local/state/nooxshell/state.json`; the installed copy is one docs commit behind `nightly` and was installed from a dirty tree |
| `README.md:14` | release asset under `v1.1.0-nightly.1` | the launch video |
| `README.md:110` | pin example `v1.0.4` (twice) | |
| `README.md:32` | "new in nightly" | tile groups |
| README badges | none | there are no version badges to change |
| `QUICKSHELL_ARCHITECTURE.md:84`, `:26` | `qs 0.3.1`, Hyprland 0.56+ | machine runs Quickshell 0.3.2, Hyprland 0.57.2 |
| `CHANGELOG.md` | does not exist | CLAUDE.md forbids a version bump without an entry |

Mismatches: one version string covers 65 commits of different code; the
README pins `v1.0.4` and links a nightly asset; the architecture doc names
older Quickshell and Hyprland versions; no changelog. Releases so far were
one commit, `chore(release): <version>`, touching `README.md` and
`manifest.json`.

### What must change for 1.1.0

| File | Change |
| --- | --- |
| `manifest.json:3` | `"version": "1.1.0"` |
| `CHANGELOG.md` (new, not shipped) | entries for 1.1.0 since 1.0.4: the 29 `feat` and 16 `fix` commits on `nightly` plus what 04b builds. The manifest check in CLAUDE.md already expects this file to be unlisted |
| `README.md:14` | point the video link at the `v1.1.0` release asset (upload it to that release first), or keep the nightly URL on purpose |
| `README.md:32` | drop "new in nightly" |
| `README.md:110` | pin example becomes `v1.1.0` in both places |
| `README.md:178-196` | add the bound keys the table omits (see P0-22) |
| `README.md:313-327` | the Layout tree, if P3 is built |
| `QUICKSHELL_ARCHITECTURE.md` | versions at `:26` and `:84`, plus the drift in P0-22 |
| `CLAUDE.md` | the Version paragraph, the scale numbers and the Map |

### True before tagging `v1.1.0`

1. Every ticked row is merged to `nightly`, and the
   [5-minute test](#5-minute-manual-test) passed on an install of that
   commit.
2. `git status --short` is empty. Today `fonts/NooxFont-Regular.ttf` is
   modified; commit it or restore it first (your call, it is off limits to
   agents). An install from a dirty tree records `-dirty`.
3. `CHANGELOG.md` has the 1.1.0 entry and `manifest.json` says `1.1.0` in
   the same commit.
4. The manifest checks print nothing and `unlisted-ok`; `retiredFiles`
   shares no path with a current `dest`.
5. `./install.sh` on a clean user and `./uninstall.sh` afterwards both
   pass (see the [release checklist](#release-checklist)).
6. `nightly` is merged to `master`, the tag `v1.1.0` (annotated,
   `Nooxshell 1.1.0`) is on that merge, and `nightly` is bumped to the next
   pre-release so nightly installs stop reporting `1.1.0`.

## Inventory

### Islands

`*` marks a Theme value driven by `config.toml`. Idle means the island is
hidden and nothing is changing.

| File (lines) | IPC target | Opens via | Owns | Reads | Timers and processes |
| --- | --- | --- | --- | --- | --- |
| `WorkspaceBar.qml` (711) | none | Hyprland raw events: workspace switch, focus on a full-width window, fullscreen | `workspaces-panel-main` | `workspaceHideDelay`*, `rounding`*, `borderWidth`*, colours, fonts | 4 single-shot timers; `iconIndexScan` (`find` + `awk`) at start and on retry. Idle: 0, but see P1-05, P1-06 |
| `TimeBar.qml` (832) | `timeBar` | `timeToggle`, `reminderSetToggle`, hourly, reminders, shell start | `time-panel-main`; runs `omarchy-reminder` | `hideDelay`*, `rounding`*, `borderWidth`*, title sizes, colours | `SystemClock` (1/min hidden, 1/s shown), `hourlyTimer` (1/h), 2 single-shot |
| `BatteryBar.qml` (284) | `batteryBar` | `batteryToggle`, UPower state change, critical battery | `battery-panel-main` | `hideDelay`*, side-panel sizes, colours | 1 single-shot timer. Idle: 0 |
| `AudioBar.qml` (857) | `audioBar` | `audioToggle`, volume shims, `pactl` events | `audio-panel-main`, `audio-panel-twin-dismiss`; `claimHud("audio")`, and `claim("audio")` while expanded | `hideDelay`*, side-panel sizes, selection tokens | `pactl subscribe` (always), `bin/audio-outputs` probe per event, 900 ms poll while shown |
| `BrightnessBar.qml` (302) | `brightnessBar` | `brightnessToggle`, brightness shims, wheel | `brightness-panel-main`; `claimHud("brightness")` | `hideDelay`*, side-panel sizes | 1 s poll while shown, probe process. Idle: 0 |
| `WifiBar.qml` (1937) | `wifiBar` | `wifiToggle`, connection events, header click | `wifi-panel-main`, `wifi-panel-twin-dismiss`; `claim("wifi")` | `hideDelay`*, `rounding`*, `borderWidth`*, palette, selection tokens | 9 timers; while expanded a 1.5 s tick runs `omarchy-network-status` and `omarchy-network-band`, 12 s rescan. Idle: 0 |
| `BluetoothBar.qml` (1372) | `bluetoothBar` | `bluetoothToggle`, device connects | `bluetooth-panel-main`, `bluetooth-panel-twin-dismiss`; `claim("bluetooth")`; `~/.local/state/nooxshell/bluetooth-favorites` | same family as Wi-Fi | 5 single-shot timers, 1 file watch. Idle: 0 |
| `OmarchyMenu.qml` (2138) | `omarchyMenu` | 8 shortcuts (`menuToggle`, `appsToggle`, `systemToggle`, `captureToggle`, `hardwareToggle`, `shareToggle`, `emojiToggle`, `menuRefresh`), menu shims | `quickshell-omarchy-menu`; `claim("menu")` | `rounding`*, `borderWidth`*, `twoColumnAppGrid`*, colours | 5 processes, 4 single-shot timers, 3 file watches. Idle: 0; per open see P1-08 |
| `NotificationPanel.qml` (1041) | `notifications` | notifications on the bus | `notification-panel-main`; the bus name `org.freedesktop.Notifications` | `rounding`*, `borderWidth`*, colours | 50 ms timer per toast, `find` over Adwaita at start. Idle: 0 |
| `WallpaperPicker.qml` (133) | `wallpaperPicker` | `wallpaperToggle` | `quickshell-wallpaper-grid` (via `GridPicker`) | none directly | 2 on-demand processes |
| `ThemePicker.qml` (121) | `themePicker` | `themeToggle` | `quickshell-theme-grid` | none directly | 2 on-demand processes |
| `ToggleBar.qml` (1183) | `toggleBar` | 9 shortcuts, any `ToggleState` change, `omarchy-osd` | `toggle-panel-main` | `toggleHideDelay`*, `rounding`*, `borderWidth`* | 1 single-shot timer. Idle: 0 (the cost is in `ToggleState`) |
| `CursorXRay.qml` (416) | `cursorXRay` | `cursorXRayToggle` (in ToggleBar), IPC | `cursor-xray-main` (Overlay); writes the `nooxshell-xray` cursor theme through the tracker | `accent` | tracker process only while on. Idle: 0 |
| `TileGroups.qml` (686) | none | 5 shortcuts (`tilesHoldEnd`, `tilesMove*`), hover and click on dots | `quickshell-tile-groups` (Top), `quickshell-tile-groups-fuse` (Bottom), per screen | `background`, `accent`, `rounding`* | 1 s poll per monitor with 3+ tiled windows (P1-04) |
| `RoundedOverlay.qml` (46) | none | always mounted | one window per screen, default namespace `quickshell` | via `ScoopShape` | none |
| `ScoopTestPanel.qml` (577) | `scoopTest` | `scoopTestToggle` (unbound), IPC | `scoop-v2-inspector`; no window while closed | `rounding`*, palette | none |
| `KeySounds.qml` (219) | none | `LazyLoader` while `ToggleState.keySounds`; 12 `keySound*` shortcuts | no window; the Lua `QsKeys` listener | `keySoundVolume`* | `pactl subscribe`, a 5 s shell loop with `tail -F`, only while on |

IPC targets declared: `shell`, `omarchyMenu`, `timeBar`, `wifiBar`,
`bluetoothBar`, `batteryBar`, `audioBar`, `brightnessBar`,
`wallpaperPicker`, `themePicker`, `notifications`, `cursorXRay`,
`toggleBar`, `scoopTest` (14). All match CLAUDE.md.

### Shared machinery

| Piece | Role | Notes for this plan |
| --- | --- | --- |
| `Theme.qml` (356) | colours, sizes, config.toml, pushes rounding/gaps/opacity to Hyprland | 3 file watches, no polling. No duration tokens; 116 `duration:` literals live in the islands |
| `PopoutCoordinator.qml` (29) | `active` and `activeHud` strings | its comment and CLAUDE.md list wifi, bluetooth, menu; `AudioBar.qml:411` also claims `audio` |
| `ToggleState.qml` (592) | 10 toggles, 11 `property Process` | runs for the whole session; source of most idle cost (P1-01 to P1-03) |
| `Reminders.qml` (146) | reminder service | no timers |
| `BarVariants.qml` (56) | active monitor, `primaryOnly` (`screens[0]`), `allScreens` | "primary" is whatever Quickshell lists first |
| `ScoopV2` → `ScoopContour`, `ScoopShape` | island geometry | `ScoopV2` is used by 11 files, `ScoopShape` only by `RoundedOverlay` |
| `SelectionHalo.qml`, `ConfirmDialog.qml`, `GridPicker.qml`, `WifiGlyph.qml`, `BluetoothGlyph.qml` | shared pieces | each glyph and `ConfirmDialog` has one user |
| JS models (7) | `MenuModel`, `AppSearch` (menu), `NotificationLogic`, `TileTree`, `CursorGlyphs`, `WifiModel`, `BluetoothModel` | each has one importer; only `TileTree` and `CursorGlyphs` are `.pragma library` |
| `hypr/quickshell-islands.lua` (724) | bindings, layer rules, autostart, `QsTiles`, `QsKeys`, `QsCursor` | 27 bindings, all resolve. Blur list has 13 namespaces |
| `shims/` (13) | interceptors in `~/.local/bin` | every `qs` call passes `-p`. Routing bugs in `shims/omarchy` (P0-01, P0-02) |
| `install.sh` (1449) | manifest-driven install, backups, state.json | removes `retiredShims`; has no notion of retired files. The shell keeps running, and watching its files, while files are copied |
| `uninstall.sh` (522) | removes current-manifest dests, restores the pristine backup | special cases: old CLI name, `retiredShims`, Hyprland require block, app blur blocks, Dell Fn-lock file, Fcitx popup, state/cache dirs, the X-Ray cursor theme |
| `bin/nooxshell` (676) | CLI | 19 documented toggle modules plus 7 undocumented aliases; all resolve |
| `src/cursor_tracker.c` (425) | cursor shape and position | blocks on the Wayland fd; the 125 Hz polling path is the legacy fallback only |

### qmllint baseline

`/usr/lib/qt6/bin/qmllint`, run per file from the repo root. Re-run by the
lead; it matches the subagent's count and CLAUDE.md.

**Total: 2438 warnings in 31 files.** With a generated `qmldir` in a
throwaway copy the total is **1476** (the script is in the
[appendix](#appendix-lint-script)); that is the number to compare across the
move.

| File | Count | File | Count | File | Count |
| --- | ---: | --- | ---: | --- | ---: |
| AudioBar | 134 | NotificationPanel | 120 | Theme | 12 |
| BarVariants | 1 | OmarchyMenu | 169 | ThemePicker | 5 |
| BatteryBar | 56 | PopoutCoordinator | 1 | TileGroups | 81 |
| BluetoothBar | 379 | Reminders | 3 | TimeBar | 160 |
| BluetoothGlyph | 12 | RoundedOverlay | 1 | ToggleBar | 217 |
| BrightnessBar | 56 | ScoopContour | 5 | ToggleState | 9 |
| ConfirmDialog | 23 | ScoopShape | 12 | WallpaperPicker | 7 |
| CursorXRay | 49 | ScoopTestPanel | 166 | WifiBar | 520 |
| GridPicker | 73 | ScoopV2 | 5 | WifiGlyph | 20 |
| KeySounds | 11 | SelectionHalo | 6 | WorkspaceBar | 123 |
| | | shell | 2 | | |

| Category | Count | Class | Why |
| --- | ---: | --- | --- |
| `unqualified` | 1109 | style | 956 are `root`, 40 `modelData`. Fixing needs `pragma ComponentBehavior: Bound` across every file; out of scope |
| `missing-property` | 953 | noise (950), worth fixing (3) | 950 are singleton members with no `qmldir`. The 3 real ones: `WifiBar.qml:993` uses `Qt.Key_s`, which does not exist (the key still works through `event.text`); `SelectionHalo.qml:17` reads `parent.radius` twice |
| `block-scope-var-declaration` | 244 | style | `var` in loops |
| `Quick.layout-positioning` | 48 | style | anchors or sizes set on items inside layouts |
| `unresolved-type` | 33 | noise | `GlobalShortcut` |
| `uncreatable-type` | 19 | noise | `PanelWindow` |
| `import` | 17 | noise | 4 singleton, 13 `PostReloadHook` |
| `incompatible-type` | 8 | noise | singleton as a `Connections` target |
| `id-shadows-member` | 4 | worth fixing | `Theme.qml:350-351`: ids `themeNameFile` and `colorsFile` shadow the properties of the same name (2 warnings and their 2 notes) |
| `required` | 2 | worth fixing | `KeySounds.qml:209`, `:211` |
| `equality-type-coercion` | 1 | worth fixing | `ToggleBar.qml:681` |
| `unused-imports` | 0 | | qmllint reports none |

### Manifest consistency

Both CLAUDE.md checks pass: no `src` is missing and the unlisted check
prints `unlisted-ok`. Entries: `files` 99, `fonts` 2, `shims` 13,
`hypr.module` 1, `cli` 1 = 116. No duplicate `src` or `dest`. All 98
`files` entries under `~/.config/quickshell/` mirror their `src`; the 99th
is the font hook. Only `config.toml` has `preserve: true`.

- **No file has ever been dropped.** Every `dest` in `master`, `v1.0.0`
  and `v1.1.0-nightly.1` is still in `nightly`'s manifest, so no install
  has stale files today. The reorganization would be the first time.
- **`retiredShims`** has four entries. One is still called:
  `shims/omarchy:21` execs `omarchy-menu-images` (P0-01).
  `shims/omarchy-theme-bg-next:58` calls `omarchy-theme-bg-set`, which is
  the stock command on `PATH` and is fine.
- **Shipped but unused:** 8 SVGs in `decorations/` that no QML, JS, Lua or
  script names (P2-02).
- **`uninstall.sh` special cases** are listed in the table above. Its
  empty-directory pass misses `sounds/` (P0-19).

## Prioritized work

Sizes: S under an hour, M a few hours, L a day or more. "Static" in the
verification column means: qmllint per file per category does not rise, the
manifest checks pass, and `./bin/nooxshell help` runs. Runtime checks are
yours, in the [5-minute test](#5-minute-manual-test) unless a row names its
own.

### P0: bugs

| ID | Evidence | Change | Risk | Verification | Size | build? |
| --- | --- | --- | --- | --- | --- | --- |
| P0-01 | `shims/omarchy:19-22` execs `$here/omarchy-menu-images`; no such shim exists and `manifest.json:174` retires it | Delete the branch so `omarchy menu images` reaches `/usr/bin/omarchy` | low | static; `omarchy menu images` opens the stock picker | S | [x] done (90b8656) |
| P0-02 | `shims/omarchy:39-42` sends every other `omarchy menu <x>` to the menu shim, where `shims/omarchy-menu:55-58` exits 2 with "unknown verb". Stock ships `omarchy-menu-keybindings`, `-clipboard`, `-file`, `-share`, `-timezone`, `-region-formats`, `-plugin` | Route only no argument, `toggle`, `summon`, `close`, `refresh`, `ping` and the help flags to the shim; hand everything else to `/usr/bin/omarchy` | low | static; `omarchy menu keybindings` and `omarchy menu toggle system` both work | S | [x] done (ae24c83) |
| P0-03 | `OmarchyMenu.qml:1300` runs `<omarchy>/shell/services/hidden-entries.sh`, which is not in the installed Omarchy; it ships `services/desktop-entries.sh`, which prints `hidden<TAB><id>`. The parser at `:1321-1328` takes whole lines | Use `desktop-entries.sh` when present and parse its `hidden` lines; keep the old script as the fallback | low | static; an app hidden by Omarchy is absent from the apps grid | S | [x] done (7f0a277) |
| P0-04 | `OmarchyMenu.qml:1054-1056`, `:1085-1087`, `:1115-1117` drop `requestActive` and `doneFile` without answering; `:1166` lets Super+Space reopen over a prompt. The caller then polls for 600 s (`shims/_omarchy-menu-shim:39-48`) | Answer the pending request (write its done file) before a new open replaces it | low | static; run `omarchy-menu-input "x"`, press Super+Space, the command returns at once | S | [x] done (5d8d441) |
| P0-05 | `shims/omarchy-menu-select:32-50` handles only `--width` and `--height`; stock supports `--multiple`, `--selected`, `--on-change`, `--change-key`, and `/usr/share/omarchy/default/input-methods/typing_setup.py:74` passes them | Carry the four flags in the payload and add a multi-select mode to the menu's select view (toggle rows, Apply, run the change command) | medium: new UI in the largest file | static; Omarchy's typing setup lets you tick several input methods | M | [x] done (177d9e4) |
| P0-06 | `shims/omarchy-menu-select:70-71`: the fallback emits `--maxheight N` with no `--` when no width was given | Emit `--` once when either value is set | low | static (`bash -n`) | S | [x] done (cd3a465) |
| P0-07 | `BluetoothBar.qml:43` reads `favoritesFile.text` as a property. In Quickshell 0.3.2 `FileView.text()` is a function (docs); `Theme.qml:329` and `ToggleState.qml:64` call it | Call `text()` | low. Not confirmed at runtime: if the star already works, skip | static; press `f` on a device, the star shows and survives a restart | S | [x] done (60b76e2) |
| P0-08 | `BluetoothBar.qml:277-283` → `:337-343`: IPC `scan` toggles discovery; it is only stopped on collapse (`:226-228`), so a scan started while closed never ends | Start discovery only while expanded, or stop it on a timer when closed | low | static; `scan` over IPC with the island closed, discovery is off a minute later | S | [x] done (47004e5) |
| P0-09 | `BluetoothBar.qml:214-230`: collapse does not reset `renaming`, `renameText`, `renameAddress` (`cancelRename` is only called at `:636`) | Call `cancelRename()` on collapse | low | static; start a rename, click outside, reopen: no rename row | S | [x] done (63a3e57) |
| P0-10 | `WifiBar.qml:204-209` and `BluetoothBar.qml:113-118` call `PopoutCoordinator.claim(...)` for an automatic glance; `OmarchyMenu.qml:1434-1438` then cancels an open menu | Show the glance without claiming when another popout holds `active` | medium: changes when islands yield to each other | static; with the menu open, reconnect Wi-Fi: the menu stays | S | [x] done (4fe51e7) |
| P0-11 | `WifiBar.qml:1589-1594`: any connection failure opens the password prompt, for known and open networks and with the island closed | Open it only for a protected network while expanded | low | static; a failed join of an open network shows no prompt | S | [x] done (201b020) |
| P0-12 | `WifiBar.qml:667`, `:672`, `:736`, `:738` build a `Process` with `Qt.createQmlObject` and never destroy it | Use `Quickshell.execDetached` | low | static; DNS, QR and speed-test buttons still act | S | [x] done (777f157) |
| P0-13 | `WifiBar.qml:313`, `:671`: `activeDns` starts as `"DHCP"` and is only set by a click, never read from the system | Read the real setting on expand. Needs a getter: check the `omarchy.network` plugin first. Built: the getter is `omarchy-dns` (no args), which Omarchy's network panel uses. The check also found the setter dead: the `omarchy.network` IPC target has no `setDns`, so the buttons changed nothing. They now run `omarchy-dns <provider>` like that panel | medium: depends on what Omarchy exposes | static; the highlight matches after a shell restart | M | [x] done (82a6aca) |
| P0-14 | `BrightnessBar.qml:123` hides with no hover check; the wheel handler restarts the timer at `:295` while the pointer is on the pill | Skip the hide while hovered, as `AudioBar.qml:476` does | low | static; wheel on the pill, keep the pointer there: it stays | S | [x] done (ae3c5ed) |
| P0-15 | `BrightnessBar.qml:139-198`: a new window (focus moved to another monitor) starts `visible: false`, off-screen, and is only shown by `onHideBarChanged` | Initialize the new window from `root.hideBar` | low; multi-monitor only | static; two monitors, open the HUD, move focus: it follows | S | [x] done (b8075d2) |
| P0-16 | `TimeBar.qml:233-246` and `:284-298`: toggling while the reminder input is open expands the island with `inputOpen` still true, so it keeps exclusive keyboard focus (`:321`) and never auto-hides (`:223`) | Close the input first in both paths | low | static; Super+Ctrl+R then Super+Ctrl+T leaves the keyboard free | S | [x] done (ac40214) |
| P0-17 | `NotificationPanel.qml:125`, `:143-155`: a notification silenced by DND stays `tracked` and in `liveRefs`; `silenced` (`:163`) is written and never read | Untrack silenced notifications, keep only the snapshots | low | static; with DND on, send 30 notifications: `liveRefs` stays empty | S | [x] done (b7f114b) |
| P0-18 | `NotificationLogic.js:249-250`: a click on a toast with no default action invokes `actions[0]`, whatever it is | Drop the fallback: with no default or common action a click only dismisses. Owner decision (09 Dec): **keep the fallback**; not built | medium: some apps may rely on it | static; `notify-send -A no=Decline x`, click the body: nothing is invoked | S | [ ] |
| P0-19 | `uninstall.sh:292-307` removes four directories if empty and omits `sounds/keys`, `sounds/lock`, `sounds`, so `~/.config/quickshell` survives an uninstall | Remove every empty directory under the config dir. P3-01 does this too; tick this only if P3-01 is not built. P3-01 was built (`84585fd`) | low | static; after uninstall `~/.config/quickshell` is gone | S | [ ] |
| P0-20 | `GridPicker.qml:180-184` and `:338` take exclusive keyboard focus from the `loading` phase; `:373-375` swallows every key outside `browsing`; nothing times out a scan. `WallpaperPicker.qml:108` and `ThemePicker.qml:96` ignore the apply exit code | Close after a scan timeout, let Escape close in any phase, zoom back when the apply fails | medium: touches the picker state machine | static; a normal open, pick and cancel behave as before | M | [x] done (10529cf) |
| P0-21 | `ToggleState.qml:124-134` and `:525-533` have no restart on exit, unlike the Dell and input readers; night light (`:540-590`) is read at start and after an in-shell toggle only | Restart both subscribers with a growing delay; re-read night light when the toggle island shows | low | static; `systemctl --user restart pipewire-pulse`, mic mute still updates | S | [x] done (3d134f6) |
| P0-22 | Docs drift. `QUICKSHELL_ARCHITECTURE.md`: `:68` says `qs ipc call menu` (the target is `omarchyMenu`); `:91` says islands use `WlrLayer.Top` (they use Overlay, `Theme.qml:74`); `:181` rule omits `toggle-panel-main` and `cursor-xray-main`; `:114` lists `shims/` under the config dir; `:236-255` shows an old `shell.qml`; the component table has no ToggleBar row; `:442-446` shows bare `qs log`. `README.md:178-196` omits Super+Ctrl+D, Super+Alt+N/M/C/I/L and the airplane key; `:273-278` lists 6 of 12 commands. `shims/README.md:17-28` omits `omarchy-menu-emoji`; `:98` calls `MENU_QS_TARGET` tunable (it is fixed at `_omarchy-menu-shim:14`). `PopoutCoordinator.qml:7` omits `audio` | Bring the three docs and the comment in line with the code. Built in pass 1, before the move: P3-06 rewrites the trees again (§3 tree, §5.1 `shell.qml`). The `qs 0.3.1` / Hyprland 0.56+ versions are left for the release commit | none (docs only) | read the diff | M | [x] done (b60accb) |
| P0-23 | `OmarchyMenu.qml:1145`, `:1160` call `cancel()` for an action route while closed; `:1002` then sets `isDismissing`, and `:1531`, `:1547-1551` map a full-screen click-swallowing layer for 400 ms | Skip `beginClose()` when not open | low | static; `omarchy menu toggle <action id>` does not eat a click | S | [x] done (aaead5a) |
| P0-24 | `BatteryBar.qml:240`, `:261` use `"red"` and `"orange"`; `Theme.urgent` and `Theme.orange` exist (`Theme.qml:52`, `:28`). `GridPicker.qml:469` uses `"#121420"` for an empty card | Use the theme tokens. Follow-up after the owner's test (10 Dec): the owner's theme defines `red` and `orange` as greens, so the warnings vanished; the battery now uses `Theme.danger` and `Theme.caution`, fixed red and gold in `Theme.qml` | low; the critical colour now follows the theme | static; drain to critical or force it, the pill uses the theme's red | S | [x] done (020943b) |
| P0-25 | `WifiBar.qml:1870-1873`, `:1897-1900`: `onEntered` on the OK and Cancel buttons with no `hoverEnabled` | Add `hoverEnabled: true` | low | static; hovering OK moves the selection plate | S | [x] done (6df41db) |

### P1: idle cost

Measured on the installed copy (`767b0d5-dirty`, 22 h uptime) from
`/proc/<pid>/status`: the islands shell's main thread made about **33
voluntary context switches a second** over three samples, and 22.5 a second
averaged over its uptime. The stock Omarchy shell made **3.2 a second** on
both measures. This session was running at the time, so it is not a clean
idle, but the ratio is about ten to one. The shell's children used 154 s of
CPU in those 22 h, which matches one `cat` a second. This machine has both
`/sys/class/leds/input3::capslock` and `/sys/class/leds/platform::fnlock`,
so P1-01 and P1-02 are both live here.

| ID | Evidence | Idle cost | Change | Risk | Verification | Size | build? |
| --- | --- | --- | --- | --- | --- | --- | --- |
| P1-01 | `ToggleState.qml:395-400`: 200 ms repeating timer reloads the caps-lock LED file whenever an LED exists | 300 wakeups/min, always | Re-read on a Caps Lock key event from Hyprland (a non-consuming bind dispatching a new `quickshell:` shortcut; check the option name in Hyprland 0.57's Lua API) and keep a 5 s safety poll. If there is no such bind, poll at 1 s. Built: the bind is `non_consuming`, in a new `M.listen_bindings` applied without unbinding, so a user's own Caps_Lock bind survives. It dispatches the new shortcut `quickshell:capsLockChanged`; the LED is read then and 150 ms later | medium: adds one shortcut name to the public surface; remapped Caps keys rely on the safety poll | static; press Caps Lock, the island pops within a moment | M | [x] done (70ecb9c) |
| P1-02 | `ToggleState.qml:279-303`: a 1 s timer spawns `cat` on the Fn-lock LED | 60 wakeups and 60 process spawns/min on IdeaPads | Read it with a `FileView` reload, as caps lock does. No process | low | static; Fn+Esc still pops the island; `ps` shows no `cat` | S | [x] done (54699b6) |
| P1-03 | `ToggleState.qml:402-407`: with no caps-lock LED, spawns `sh` every 5 s forever | 12 spawns/min on desktops | Look again every 60 s | low: a keyboard plugged in later takes up to a minute | static | S | [x] done (2588d9c) |
| P1-04 | `TileGroups.qml:468-473`: 1 s `Hyprland.refreshToplevels()` per monitor whose workspace has 3+ tiled windows | 60/min per such monitor | Use a window-geometry event if Hyprland 0.57's Lua API has one; otherwise back off to 5 s after 10 unchanged ticks and return to 1 s on any raw event or hover. Built: Hyprland 0.57 has no geometry event in socket2 or in Lua, so it is the back-off | medium: dots can lag a mouse resize by up to 5 s | static; resize a split with the mouse, the dot follows | M | [x] done (8f2c535) |
| P1-05 | `WorkspaceBar.qml:107-111` → `:366-368` → `:119-122`: each scan's exit calls `updateWorkspaces()`, which restarts the 1 s retry timer while any window has no icon | up to 60 full `find` + `awk` scans/min for as long as such a window is open. Not seen in my samples | Remember misses per app class; rescan only for a class not yet tried or when the app list changes | low | static; open an app with no icon, `pgrep -af 'find .*icons'` stays empty | S | [x] done (85db4c3) |
| P1-06 | `WorkspaceBar.qml:453-455`, `:507-508`: every watched Hyprland event refreshes workspaces and toplevels at once, again at 60 ms and again at 200 ms, hidden or not | 3 full refreshes per window event | Coalesce into one delayed refresh while hidden, and refresh on reveal | medium: the bar must not show stale icons when it appears | static; switch workspace, the bar is correct on its first frame | M | [x] done (176c4ce) |
| P1-07 | `AudioBar.qml:372-374`: every sink, server or card event runs `bin/audio-outputs` even while hidden; `:487-492`: 900 ms poll while shown; `:377-384`: restart every 1 s with no limit | 0 at rest; a full probe per audio event; 67 probes/min while shown | Debounce the probe, drop the poll while the subscriber is alive, grow the restart delay | medium: the HUD must still appear for a volume change made elsewhere | static; change volume in another app, the HUD shows the new level | M | [x] done (127251d) |
| P1-08 | `OmarchyMenu.qml:1062`, `:1073` and `MenuModel.js:417`: every open runs the guard batch (`pacman -Qq`, `pacman -Qi`) and a `find` over the icon dirs | 0 at rest; 2 heavy scans per open | Reuse the results until a menu file or the app list changes, or a few minutes pass. Built differently: the when/checked tests still run on every open, so a check mark never lags. What is reused is the pacman package list, kept in `$XDG_RUNTIME_DIR/nooxshell/menu-packages` under the timestamp of `/var/lib/pacman/local` (the batch went from 288 ms to 15 ms here), and the icon index, rescanned on open once it is 5 minutes old | medium: a guard can be stale for that long | static; install a package, its menu row appears after a refresh | M | [x] done (0e7be03) |
| P1-09 | `NotificationPanel.qml:765-777`: a 50 ms timer per toast; `:274-276`: `find` over Adwaita at every start | 1200 wakeups/min per visible toast; one `find` per start | Animate `remaining` with a pausable `NumberAnimation`; list Adwaita on the first action-icons notification. Built with one `Timer` of the toast's lifetime instead: an animation advances on every frame and keeps the render loop awake | medium: hover-pause and update behaviour must match | static; a toast still pauses on hover and expires after it | M | [x] done (b393123) |
| P1-10 | `WifiBar.qml:556`, `:650-662`: `omarchy-network-band` runs on every 1.5 s tick; `bandCurrent`, `bandSelected`, `bandAvailable` are only assigned, and `setWifiBand` (`:665`) has no caller | 40 runs/min while expanded | Remove the process and the band state. Built: `WifiModel.parseBandStatus`, its only user, went too | low | static; the expanded island still shows rates and ping | S | [x] done (b31ec9c) |
| P1-11 | `KeySounds.qml:167-183`: a 5 s loop forks `ls`, `head` and `sleep` | about 36 forks/min while key sounds are on | Look for a new stock-shell log every 30 s | low: the lock click can miss the first lock after the Omarchy shell restarts | static | S | [x] done (efd85b2) |
| P1-12 | `shims/omarchy-audio-output-volume:81-82`, `omarchy-brightness-display:87-88`, `omarchy-shell:49-50` and `:53-54`, `omarchy-osd:11-12` and `:16-17` call `open` then `refresh`; `AudioBar.qml:268` and `BrightnessBar.qml:57` already refresh inside `open` | 2 `qs` processes per key press | Drop the `refresh` call | low | static; volume and brightness keys still update the HUD | S | [x] done (d18a25d) |
| P1-13 | `ToggleState.qml:456-466`: the input reader restarts every 5 s forever if it exits at once | 12 spawns/min when Omarchy's `indicator.py` is missing | Give up after a few quick exits; try again on a reload. Built: three exits within 10 s of starting | low | static | S | [x] done (66216f8) |
| P1-14 | `GridPicker.qml:277-284`: `close()` keeps `items`, so every thumbnail and the screen-size still stay decoded | memory, not wakeups | Clear the list and the still on close | low | static; reopen the picker, it looks the same | S | [x] done (4921619) |

### P2: refactor

Each row is behaviour-preserving unless it says otherwise.

| ID | Evidence | Change | Risk | Verification | Size | build? |
| --- | --- | --- | --- | --- | --- | --- |
| P2-01 | No reference outside the definition: `WifiModel.js` `parseNetworkStatus`, `connectionIcon`, `formatHeaderSpeed`, `formatHeaderFreq`, `headerDetail`, `bandLabel`, `bandSectionTitle`, `bandTooltip`, `wifiSectionTitle`; `NotificationLogic.js:155`, `:162`, `:169`; `NotificationPanel.qml:26`, `:37`; `BluetoothBar.qml:349` `launchBlueman`; `BatteryBar.qml:40`; `WifiBar.qml:45`; `ToggleState.qml` `micAvailable`, `setStayAwake`, `setFnLock`, `setAirplane`, `setNightLight`, `fnLockLedPath`; `OmarchyMenu.qml` `naturalCardHeight`, `maxCardHeight`; `AppSearch.js:13-95` (the query is always `""`, `OmarchyMenu.qml:348`) | Delete them. IPC functions stay: they are public surface. Built: `fnLockLedPath` stays, because P1-02's FileView reads it | low | static; `rg` each name returns nothing | S | [x] done (77c08d5) |
| P2-02 | No QML, JS, Lua or script names `bell-slash-fill.svg`, `microphone-slash-fill.svg`, `bluetooth.svg`, `bluetoothidle.svg`, `signal.svg`, `corner-left.svg`, `corner-center.svg`, `corner-right.svg` | Delete the 8 files and their manifest entries, and add their dests to `retiredFiles`. **Depends on P3-01**. Built right after P3-01; the 8 dests are the first `retiredFiles` | low | manifest checks; 91 `files` entries | S | [x] done (4623d84) |
| P2-03 | 116 `duration:` literals (120 ×22, 250 ×18, 150 ×17, 180 ×16, 220 ×8); 12 `Qt.rgba(c.r, c.g, c.b, a)` tints; scrims at `ConfirmDialog.qml:54`, `ScoopTestPanel.qml:77`, `CursorXRay.qml:380`, `:383`; the hairline at `ScoopV2.qml:23`, `ScoopContour.qml:33`; `GridPicker.qml:523` | Add Theme tokens with today's values (five durations, a `tint(color, alpha)` function, scrim, hairline) and replace exact matches only. Built: 81 durations (the five counts add up to 81, not 116), 12 tints, 4 scrims, 2 hairlines, and a `cardEdge` token for `GridPicker.qml:523` | low if values are copied exactly | static; `rg 'duration: (120|150|180|220|250)\b'` returns nothing | M | [x] done (789865f) |
| P2-04 | The toggle logic is written twice in each of `BatteryBar.qml:87-95` / `:112-120`, `TimeBar.qml:233-247` / `:284-298`, `BluetoothBar.qml:249-263` / `:298-313`, and `WifiBar.qml` | One function per island, called by the IPC handler and the shortcut | low | static | S | [x] done (662e8d4) |
| P2-05 | The twin-dismiss window is the same 20 lines in `WifiBar.qml:768-801`, `BluetoothBar.qml:517-549` and `AudioBar.qml:631-658` | A `TwinDismiss.qml` component that takes the namespace and a dismiss signal. Namespaces unchanged | medium: a wrong namespace or mask drops outside-click dismissal on a second monitor | static; `rg twin-dismiss` shows the three names once each. Built: `components/TwinDismiss.qml` (a Variants: `active`, `exclude`, `namespace`, signal `dismissed`), used by the five islands that had a copy by then (Wi-Fi, Bluetooth, volume, battery, notification history); Wi-Fi and Bluetooth exclude their BarVariants' `targetScreens` instead of comparing with `screens[0]` by name, the same screen | M | [x] done |
| P2-06 | `ToggleBar.qml:722-1177`: 8 near-identical toggle buttons | A `ToggleButton.qml` component | medium: the largest visual diff in the plan | static; every toggle looks and clicks the same | M | [ ] |
| P2-07 | `WallpaperPicker.qml:103-109`, `:120-131` and `ThemePicker.qml:91-97`, `:108-119` are the same apply process and IPC body | Move both into `GridPicker` (target name as a property). Built: `ipcTarget` is a required property; each picker keeps its scan, its apply command and its shortcut | low; IPC names must not change | static; `qs ... ipc show` lists both targets with 12 functions | S | [x] done (01ba48a) |
| P2-08 | Two separate icon scans: `WorkspaceBar.qml:99-112` and `OmarchyMenu.qml:1263-1284` | One `IconIndex` singleton that both read. Adds a shipped file | medium: two consumers with slightly different scans | static; icons appear in the bar and the menu | M | [x] done (`services/IconIndex.qml`) |
| P2-09 | Three `pactl subscribe` processes: `AudioBar.qml:360`, `ToggleState.qml:124`, `KeySounds.qml:101` | One subscriber in a singleton that emits per event class | medium | static; the snapshot of the shell's children shows one `pactl subscribe` | M | [ ] |
| P2-10 | `CursorXRay.qml:234-237`, `WallpaperPicker.qml:19`, `ThemePicker.qml:24` hardcode `$HOME/.config/quickshell/bin`; `AudioBar.qml:294` and `ToggleState.qml:27` use `Quickshell.shellPath("bin/…")` | Use `Quickshell.shellPath` in all three | low; same path on an installed shell | static; `rg '\.config/quickshell' *.qml` returns nothing | S | [x] done (359522e) |
| P2-11 | qmllint "worth fixing": `Theme.qml:312`, `:336` ids shadow properties; `KeySounds.qml:209`; `ToggleBar.qml:681`; `WifiBar.qml:993` `Qt.Key_s`; `SelectionHalo.qml:17` | Fix the 6 sites | low | those categories drop to 0 | S | [x] done (b86891d) |
| P2-12 | `AudioBar.qml:543-626` and `BrightnessBar.qml:211-283` share the 4-bar meter, slide and auto-hide logic | A shared side-HUD component. **Recommended: do not build for 1.1.0**; the two files differ in the expanded view | high | | L | [ ] |

### P3: structure

Details, trees and the per-commit table are in
[Directory layout](#directory-layout). Build these as one block, last.

| ID | Evidence | Change | Risk | Verification | Size | build? |
| --- | --- | --- | --- | --- | --- | --- |
| P3-01 | `install.sh:237-269` removes `retiredShims` only; `uninstall.sh:197-289` removes current-manifest dests only; nothing removes a file whose `dest` changed | `retiredFiles` in the manifest, honoured by both scripts; generic empty-directory cleanup; a `doctor` line for stale files. Built: `doctor` lists stale files only once every current dest is installed, because the installer checkout's manifest can be newer than the install (pulled, not yet installed), and its retired files are then the ones the running shell uses. A first install backs a file at a retired path into the pristine copy. Prefix `feat(installer)` | medium: an installer that deletes files | static plus the clean-user install in the release checklist | M | [x] done (84585fd) |
| P3-02 | 16 file-relative asset URLs, `KeySounds.qml:114-118`, `shell.qml:59` | Root-relative paths with `Quickshell.shellPath`. Useful on its own. Built: 28 paths (26 decorations, 2 sounds). The row's `rg` check would also match `shellPath("decorations/…")`, so the check used is that every `"decorations/` follows `shellPath(` | low | static; `rg '"decorations/' *.qml` returns nothing | S | [x] done (a307a72) |
| P3-03 | 4 singletons at root | Move to `services/`. **Depends on P3-01, P3-02** | high (see top of file) | appendix lint script, manifest checks | M | [x] done (9053fc3) |
| P3-04 | 9 shared components at root | Move to `components/`. **Depends on P3-03** | high | same | M | [x] done (b2bd78e) |
| P3-05 | 16 islands, 7 JS models and the test panel at root | Move to `islands/`, `models/`, `dev/`. Built with `models/`: the relative JS import was checked against the Quickshell source and Qt's `QUrl` (see Read this first), so the fallback was not needed. **Depends on P3-04** | high | same, then the 5-minute test | M | [x] done (24032ff) |
| P3-06 | `README.md:313-327`, `QUICKSHELL_ARCHITECTURE.md` §3 and §5.1, the CLAUDE.md Map | Update the trees and the "QML conventions" layout rules. Built: also CLAUDE.md's qmllint section, since plain qmllint no longer resolves `import qs.<dir>`; it now gives the appendix script as `lint_cats`. **Depends on P3-05** | none | read the diff | S | [x] done (018f100) |

### P4: features

None needs a new package or a new privilege.

| ID | Evidence | Change | Risk | Verification | Size | build? |
| --- | --- | --- | --- | --- | --- | --- |
| P4-01 | `NotificationPanel.qml:485` `showHistory()` is a stub that `shims/omarchy-shell` already routes to; `:163` collects silenced notifications and never shows them | **Notification history.** The island lists recent and DND-silenced notifications on `showHistory`, and offers "missed while DND" when DND goes off. Files: `NotificationPanel.qml`, `NotificationLogic.js`, README Built: the session keeps the last 20 (Omarchy's feedback toasts and app-less `notify-send` are not kept, as in Omarchy's service); `showHistory` replays the newest 6 with the time each arrived, or says there are none; when DND goes off one toast names how many were held and from whom, and its Show button lists them. Follow-up after the owner's first test (10 Dec): Esc or a click off an opened list closes all of it (5de80ac); a body's entities and closing tags (9a2de86). | medium | turn DND on, send three, turn it off: they are listed | M | [x] done (8fbf413) |
| P4-02 | `AudioBar.qml` expands to output devices only; Quickshell ships `Quickshell.Services.Mpris` | **Now playing.** Track title and previous / play-pause / next on the expanded volume island, keyboard-driven. Files: `AudioBar.qml`, README | medium | play music, Super+Ctrl+A shows and controls it | M | [ ] |
| P4-03 | `hypr/quickshell-islands.lua:50` calls Super+Ctrl+P "Power HUD and Panel"; `BatteryBar.qml` has only the pill | **Power panel — power profile only** (owner, 09 Dec: "only showing the power profile, nothing more nothing less"). A second press expands to a power-profile switch (power-saver / balanced / performance, the ones `powerprofilesctl` offers) and nothing else: no time remaining, no charge rate. Files: `BatteryBar.qml`, README Built: a column of profile buttons beside the meter (`PowerProfiles`, D-Bus, no process); press 1 meter, 2 profiles, 3 closed; a click on the meter also opens them; hover holds the island; `batteryBar expand` over IPC. | medium | Super+Ctrl+P twice; switching profile changes `powerprofilesctl get` | S | [x] done (ae0aea6) |
| P4-04 | Every island is mounted unconditionally in `shell.qml:40-55`; only KeySounds is lazy | **Island switches.** `config.toml` keys to turn off islands that have no stock counterpart (workspace bar, time, tile groups, rounded corners); off means not loaded. Files: `Theme.qml`, `shell.qml`, `config.toml`, README | medium: config is `preserve: true`, so defaults must keep today's behaviour | set `tile_groups = false`, the dots are gone without a restart | M | [ ] |
| P4-05 | `BarVariants.qml:50-51` and `WifiBar.qml:776`, `BluetoothBar.qml:525` treat `screens[0]` as primary; toasts, Wi-Fi and Bluetooth always open there | **Choose the primary monitor.** `primary_monitor = "DP-1"` in `config.toml`, read in one place; unset keeps today's behaviour. Files: `BarVariants.qml`, `Theme.qml`, the two bars, `config.toml`, README Built: `Theme.primaryMonitor` (read with the other keys) and `Theme.primaryScreen` (that monitor, else the first screen), used by `BarVariants` for `primaryOnly` and as the fallback when Hyprland has no focused monitor, and by OmarchyMenu's and ScoopTestPanel's fallbacks. Wi-Fi's and Bluetooth's twins follow through TwinDismiss (P2-05). GridPicker's `screens[0]` size is a different question (the screen it opens on) and stays | low | two monitors: set the key, toasts move | S | [x] done |
| P4-06 | Owner request (09 Dec). Islands open only by keybind or IPC today | **Hover to open.** Hovering the screen-edge strip where an island appears opens it exactly as its keybind does (same open function, same `PopoutCoordinator` claim where the island uses it), and it closes the way that island already closes (leave + its existing auto-hide or outside-click rule). Hot zones: thin, invisible layer-shell surfaces per island edge, no exclusive zone, input mask only on the strip; a dwell delay (Theme token, ~200 ms) so passing through does not open anything; hover never takes keyboard focus. Keybinds and IPC unchanged. Strip sizes and dwell live in Theme. Where an island has no fixed edge, say so and skip it Built: `components/HotZone.qml`, 2 px (minGaps) strips on the Top layer, under the islands and fullscreen windows, with a layer rule (`order = 1`) under Omarchy's bar; dwell 200 ms; a pointer already on a strip when it appears must leave first; `hover_open` in `config.toml`. Edges: workspaces (top-left, as a workspace change), time, battery, volume (left), toggles (bottom-left), menu (bottom), notification history (bottom-right). Skipped: brightness (shares the volume spot), the two pickers (full screen), X-Ray, tile groups, corners (no edge). The menu and volume take the keyboard from a hover as from their keys. Follow-up after the owner's first test (10 Dec): the left edge opens a volume/brightness picker instead of volume alone (2cb87ce), built on `components/HoverPicker.qml`, which the network corner now uses too (7871b55). | medium-high: an input strip can swallow clicks meant for windows under it; keep strips a few px and masked exactly; second monitor through `BarVariants` | static (qmllint per file, `rg` for the new surfaces' namespaces); runtime: hover each edge, each island opens like its keybind, clicks just inside windows at the edge still reach them | L | [x] done (d0100be) |
| P4-07 | Owner request (09 Dec). `WifiBar.qml` and `BluetoothBar.qml` open in the same corner | **Unified network corner.** With P4-06, hovering that corner opens a small picker showing a Wi-Fi icon and a Bluetooth icon (theme icons, coloured by on/off state). Clicking one expands that island exactly as its keybind does; the picker closes when an island opens or the pointer leaves. Keybinds still open each island directly. Depends on P4-06 Built: `islands/NetworkCorner.qml` on the primary screen (where both bars open), after a refactor that lets HotZone follow `BarVariants.targetScreens` (9a5f058); claims no slot, so the P0-10 glances close it; clicks call the bars' new root `expand()`, which their IPC `expand` now uses too. | medium: must not fight the twin-dismiss windows or the automatic glances (P0-10) | static; runtime: hover the corner, pick each, both expand; Super+Ctrl+W/B unchanged | M | [x] done (e92afcb) |
| P4-09 | Owner request (10 Dec), from Omarchy's agents panel (`/usr/share/omarchy/shell/plugins/agents`) without the rest of it | **Agents island.** `Super+Ctrl+I` (Omarchy's idle toggle, already unbound) and a third button in the network corner open a top-right island: each agent with limits, its plan, and per window a meter with the percentage shown (the stock panel shows it only on hover) and the time to reset. Built: `islands/AgentsBar.qml` reads Omarchy's usage records with one `jq` call on open (and every 30 s while open), `models/AgentsModel.js` applies the stock panel's window rules (a model-scoped window, such as Claude's Fable weekly, gets a meter of its own under its base window: the owner's follow-up, where the stock panel draws a tick), and `omarchy-agent-usage-update --limits-only` runs once per opening when the records are over 5 minutes old; no collector copied, nothing running while closed. Claims `agents`; Wi-Fi's and Bluetooth's connection glances skip the corner while it is open | low: reads files another program writes; a missing command leaves the records as they are | static (qmllint per file, node test of the model against the records); runtime: 10.7 | M | [x] done |
| P4-08 | Owner request (09 Dec). `WorkspaceBar.qml` pills are display-only | **Clickable workspace pills.** Clicking a pill switches to that workspace (Hyprland dispatch through the shell's existing Hyprland binding, e.g. `Hyprland.dispatch("workspace <id>")`), with hover and pressed states from Theme and a pointer cursor. Only existing workspaces get pills, as today Built: the other workspaces' circles; `hl.dsp.focus({ workspace = … })`, the Lua form Hyprland 0.57 reads; the bar holds while hovered. | low | static; runtime: click each pill, the workspace changes | S | [x] done (f0b0a54) |

### Reported, not verified

The subagents reported these; the lead did not confirm them in the code or
they need a running shell. They are **not** in the table. Raise one to a
row only after checking it.

- `AudioBar.qml:57`, `:410`: `pinnedScreen` may point at a removed monitor.
- `BatteryBar.qml:42-74`: the critical pin may not release in one sequence
  of UPower events. **Confirmed and fixed (10 Dec):** plugging in at 20% or
  less with the charge state arriving before `onBattery` left the island
  pinned; `onCriticalBatteryChanged` now starts the wait when the pin
  lets go.
- `ToggleBar.qml:151-214`: the island may pop up at shell start when a
  toggle is already on.
- `ToggleState.qml:222-227`: the stay-awake watch is on a directory; it is
  not documented whether `FileView` reports changes inside one.
- `TimeBar.qml:303-308`: the reminder input may lose focus if the island is
  recreated on another monitor.
- `TileGroups.qml:78-98`: a pick may stay armed in Lua after its monitor is
  removed.
- `CursorXRay.qml:104-108`: a crashed shell leaves the blank cursor until
  the next shell start restores it (`:102`). Real, by design; a
  `doctor` check would be the fix.
- Both pickers can be open at once (neither uses `PopoutCoordinator`).
- `hypr/quickshell-islands.lua:278` starts the shell with a bare
  `qs --no-duplicate`. It finds this shell only because the default config
  path is `~/.config/quickshell`.
- Wrong in the sweep, do not act on it: "unused `import
  Quickshell.Hyprland`" in AudioBar, BrightnessBar, the pickers and
  ScoopTestPanel (`GlobalShortcut` comes from that module), and "DND write
  drops other keys of `notifications.json`" (stock Omarchy stores only
  `dnd` there).

## Refactor sequence

Every commit is behaviour-preserving except where marked **fix** or
**feat**, and those stay in their own commits. Take a qmllint count per
touched file before each commit.

1. **P0 fixes**, one commit per row, shims first (P0-01, P0-02, P0-06),
   then QML. Each is small and independent.
2. **P1 fixes**, one commit per row. P1-10 removes dead state, so do it
   before P2-01.
3. **Installer groundwork:** P3-01 (`retiredFiles`), then P0-19 if P3-01
   was not ticked.
4. **Dead code:** P2-01, then P2-02 (needs step 3).
5. **Tokens and small refactors:** P2-11, P2-10, P2-03, P2-04, P2-07.
6. **Component extractions:** P2-05, P2-06, P2-08, P2-09. New files go in
   the root and are added to the manifest in the same commit. They move
   with everything else in step 8.
7. **Features** (P4), one commit each, on the flat layout.
8. **The move block:** P3-02, P3-03, P3-04, P3-05, P3-06. Pure moves, no
   behaviour change, nothing else in those commits.
9. **Docs** (P0-22) after the move so the trees are written once.
10. **Release commits:** changelog and version bump (see the checklist).

Why the move is last: every behaviour change is then verified on the
layout that is known to work, the move commits revert as one range, and
qmllint comparisons stay per file until one final per-category comparison.
The cost is that the moved layout gets its only runtime test right before
the tag, so do not tag on the day of the move.

## Directory layout

### Before

```
quickshell/
├── shell.qml  config.toml  manifest.json  install.sh  uninstall.sh
├── AudioBar.qml  BarVariants.qml  BatteryBar.qml  BluetoothBar.qml
│   BluetoothGlyph.qml  BrightnessBar.qml  ConfirmDialog.qml  CursorXRay.qml
│   GridPicker.qml  KeySounds.qml  NotificationPanel.qml  OmarchyMenu.qml
│   PopoutCoordinator.qml  Reminders.qml  RoundedOverlay.qml
│   ScoopContour.qml  ScoopShape.qml  ScoopTestPanel.qml  ScoopV2.qml
│   SelectionHalo.qml  Theme.qml  ThemePicker.qml  TileGroups.qml
│   TimeBar.qml  ToggleBar.qml  ToggleState.qml  WallpaperPicker.qml
│   WifiBar.qml  WifiGlyph.qml  WorkspaceBar.qml            (30 QML)
├── AppSearch.js  BluetoothModel.js  CursorGlyphs.js  MenuModel.js
│   NotificationLogic.js  TileTree.js  WifiModel.js          (7 JS)
├── bin/  decorations/  sounds/  fonts/  hooks/  hypr/  shims/  system/
└── src/  docs/
```

### After

```
quickshell/
├── shell.qml  config.toml  manifest.json  install.sh  uninstall.sh
├── islands/      WorkspaceBar  TimeBar  BatteryBar  AudioBar  BrightnessBar
│                 WifiBar  BluetoothBar  OmarchyMenu  NotificationPanel
│                 WallpaperPicker  ThemePicker  ToggleBar  CursorXRay
│                 TileGroups  RoundedOverlay  KeySounds            (16 QML)
├── components/   BarVariants  ScoopV2  ScoopContour  ScoopShape
│                 SelectionHalo  ConfirmDialog  GridPicker  WifiGlyph
│                 BluetoothGlyph                                   (9 QML)
├── services/     Theme  PopoutCoordinator  ToggleState  Reminders (4 QML,
│                 singletons only)
├── models/       AppSearch.js  BluetoothModel.js  CursorGlyphs.js
│                 MenuModel.js  NotificationLogic.js  TileTree.js
│                 WifiModel.js                                     (7 JS)
├── dev/          ScoopTestPanel                                   (1 QML)
├── bin/  decorations/  sounds/  fonts/  hooks/  hypr/  shims/  system/
└── src/  docs/                                              (unchanged)
```

The installed tree under `~/.config/quickshell` changes the same way: 37
files move into five new directories and only `shell.qml` and `config.toml`
stay at its root. Nothing in `~/.local/bin`, `~/.config/hypr` or
`~/.config/omarchy` changes.

Decisions:

- **`decorations/`, `sounds/` and `bin/` stay where they are**, with no
  `assets/` wrapper. Moving them would change 59 more manifest entries and
  every hardcoded `~/.config/quickshell/bin` path
  (`shims/omarchy-theme-bg-next:50`, `CursorXRay.qml:234-237`,
  `WallpaperPicker.qml:19`, `ThemePicker.qml:24`) for no gain in the
  problem being solved, which is 37 source files in one directory.
- **`services/` holds singletons and nothing else.** KeySounds goes in
  `islands/` although it has no window.
- **`dev/ScoopTestPanel.qml`** stays mounted and shipped; its IPC target,
  shortcut and namespace do not change.
- **No IPC target, shortcut name, layer namespace or CLI word changes.**

### Import rules

1. **Use `import qs.<dir>` everywhere, never `import "<dir>"`.** The
   Quickshell guide prefers it. More important here: Quickshell keeps the
   `qs:` URL for QML files so that singletons resolve to one instance. A
   singleton reached by a relative path in one file and by `qs.services` in
   another can be created twice, which would double `ToggleState`'s
   processes and split `PopoutCoordinator`. One spelling, everywhere.
2. **The four singletons** are reached with `import qs.services`, then by
   name as today. Quickshell's scanner writes `singleton Theme 1.0
   Theme.qml` into the directory's synthesized `qmldir` for any file whose
   header has `pragma Singleton` (all four do, on line 1). No singleton
   uses another singleton, so files inside `services/` need no new import.
3. **Do not commit a `qmldir`.** The scanner uses a hand-written one
   instead of its own.
4. **JS models:** `import "../models/X.js" as X`. The scanner does not
   process JS imports; the QML engine resolves them against the importing
   file. This is the least certain rule. If it fails at runtime, the
   fallback is to keep each `.js` in `islands/` beside its importer, with
   the import lines unchanged.
5. **Files in the same directory** still see each other implicitly
   (`ScoopV2` → `ScoopContour`, `GridPicker` → `BarVariants`).

### What breaks, and the fix

| Reference | Where | Fix |
| --- | --- | --- |
| `source: "decorations/…"` | `ToggleBar.qml:673`, `:742`, `:787`, `:832`, `:877`, `:922`, `:988`, `:1037`, `:1110`, `:1155`; `BatteryBar.qml:274`; `TimeBar.qml:493`, `:509`; `WifiBar.qml:1351`, `:1379`, `:1701` (16 lines) | `Quickshell.shellPath("decorations/…")` in P3-02, before any move. Quickshell rewrites non-QML URLs under `qs:` to plain file paths, so a relative asset in a moved file would resolve inside `islands/` |
| `localPath("sounds/…")` built on `Qt.resolvedUrl` | `KeySounds.qml:114-118` | `Quickshell.shellPath("sounds/keys/")` and `…("sounds/lock/lock_sound.wav")`; delete `localPath` |
| `Qt.resolvedUrl("KeySounds.qml")` | `shell.qml:59` | `Qt.resolvedUrl("islands/KeySounds.qml")` in P3-05 |
| `import "X.js"` | `CursorXRay.qml:7`, `NotificationPanel.qml:9`, `BluetoothBar.qml:10`, `OmarchyMenu.qml:7-8`, `TileGroups.qml:7`, `WifiBar.qml:11` (7 lines) | `import "../models/X.js"` in P3-05 |
| Sibling types and singletons | every moved file | the import table below |
| `Quickshell.shellPath(…)` | `Theme.qml:14`, `AudioBar.qml:294`, `ToggleState.qml:27` | none: root-relative |
| `$HOME/.config/quickshell/bin` | `CursorXRay.qml:234-237`, `WallpaperPicker.qml:19`, `ThemePicker.qml:24`, `shims/omarchy-theme-bg-next:50` | none: `bin/` does not move (P2-10 tidies the QML ones) |
| `$HOME/.config/quickshell` as the instance path | every shim, `bin/nooxshell:12`, `uninstall.sh:152`, `install.sh:30` | none |
| `~/.config/quickshell/config.toml` | `hypr/quickshell-islands.lua:126` | none: `config.toml` stays at the root |

### Import table

Checked by the scratch prototype.

| File | Add |
| --- | --- |
| `shell.qml` | `import qs.services`, `import qs.islands`, `import qs.dev` |
| islands: WorkspaceBar, TimeBar, BatteryBar, AudioBar, BrightnessBar, WifiBar, BluetoothBar, OmarchyMenu, NotificationPanel, ToggleBar, CursorXRay | `import qs.services`, `import qs.components` |
| islands: TileGroups, KeySounds | `import qs.services` |
| islands: WallpaperPicker, ThemePicker, RoundedOverlay | `import qs.components` |
| components: ScoopV2, ScoopContour, ScoopShape, SelectionHalo, ConfirmDialog, GridPicker, WifiGlyph, BluetoothGlyph | `import qs.services` |
| components: BarVariants | nothing |
| services: all four | nothing |
| `dev/ScoopTestPanel.qml` | `import qs.services`, `import qs.components` |

That is 40 new import lines, 7 changed JS import lines and one changed
`Qt.resolvedUrl`. Put the new imports before the first existing `import`
line, after any `//@ pragma` and `pragma Singleton` lines.

### P3-01: `retiredFiles`, before any move

- **Manifest.** A top-level `retiredFiles` array of `dest` paths, next to
  `retiredShims`. Empty in this commit.
- **`install.sh`.** A `remove_retired_files` step after `install_files`,
  following `remove_retired_shims` (`:237-269`): skip a path that is also a
  current `dest` (and warn), skip everything when the config directory is a
  git checkout, honour `--dry-run`, then remove directories under the
  config dir that are left empty. Add a check to `verify` (`:1253`) that no
  retired path still exists.
- **`uninstall.sh`.** In `remove_installed` (`:197-289`), remove
  `retiredFiles` the way `retiredShims` is removed, skipping anything in
  `BACKED_UP_FILES`. Replace the fixed list in `remove_empty_dirs`
  (`:292-307`) with a bottom-up removal of empty directories under
  `~/.config/quickshell` and the font directory. This is what lets the new
  manifest clean an old-layout install: the new `dest`s are absent and the
  old root files are in `retiredFiles`.
- **`bin/nooxshell doctor`.** Report any `retiredFiles` path that exists,
  and with `--fix` remove it.
- **CLAUDE.md.** Replace "There is no `retiredFiles` list" with the rule:
  a changed or dropped `dest` goes into `retiredFiles` in the same commit.

Why stale files matter: `shell.qml` stays in the root, and the QML engine
imports every uppercase `.qml` beside it implicitly. A stale root
`WifiBar.qml` would compete with `qs.islands.WifiBar`. Which one wins is
not something to rely on.

Update path: `nooxshell update` runs the new `install.sh`, which copies the
new files, removes the 37 retired ones, then restarts the shell through the
manifest's `post_install` hook. Between the first copy and the restart the
running shell may try to hot-reload a half-new tree and fail; it keeps
running the old code until the restart. Expect error lines in
`nooxshell log` from that window. They are harmless if the log after the
restart is clean.

### Commits

| Commit | Files moved | Import lines | Manifest | Scripts and docs | Static verification |
| --- | --- | --- | --- | --- | --- |
| P3-01 `feat(install): retire files an update no longer ships` | none | none | add `retiredFiles: []` | `install.sh`, `uninstall.sh`, `bin/nooxshell`, CLAUDE.md | `bash -n` on the three scripts; manifest checks; `./bin/nooxshell help` |
| P3-02 `refactor(assets): root-relative paths for decorations and sounds` | none | none (18 path expressions in 5 files) | none | none | `rg '"decorations/\|localPath\(' *.qml` returns nothing; qmllint per file unchanged |
| P3-03 `refactor(layout): move the singletons to services/` | 4 | `import qs.services` in 23 files | 4 `src` and `dest` changed; 4 old dests into `retiredFiles` | none | appendix script: per file per category equal to the baseline; manifest checks; `jq` check that no retired path is a current dest |
| P3-04 `refactor(layout): move the shared components to components/` | 9 | `import qs.components` in 15 files | 9 changed; 9 retired | none | same |
| P3-05 `refactor(layout): move the islands, models and test panel` | 16 + 7 + 1 | `shell.qml`: 2 imports and the KeySounds URL; 7 JS import lines in 6 files | 24 changed; 24 retired (37 in total) | none | same, plus `ls *.qml` shows only `shell.qml` and `rg -n '^import "[A-Za-z]+\.js"'` returns nothing |
| P3-06 `docs: the new layout` | none | none | none | `README.md:313-327`, `QUICKSHELL_ARCHITECTURE.md` §3 tree and §5.1, CLAUDE.md Map, scale and "QML conventions" | read the diff |

Every move commit installs and runs on its own: after P3-03 root files
reach the singletons through `qs.services`, after P3-04 through
`qs.components` as well.

The retired-path check for each move commit:

```bash
comm -12 <(jq -r '.retiredFiles[]' manifest.json | sort) \
         <(jq -r '.files[].dest' manifest.json | sort)      # must print nothing
jq -r '.retiredFiles | length' manifest.json                # 4, then 13, then 37
```

### What cannot be verified without a running shell

- That Quickshell 0.3.2 resolves `qs.services`, `qs.components`,
  `qs.islands` and `qs.dev` and marks the four singletons.
- That each singleton exists once (one `pactl subscribe` from
  `ToggleState`, one answer per toggle).
- That `import "../models/X.js"` loads from a `qs.`-loaded file.
- That the `LazyLoader` still finds `islands/KeySounds.qml`.
- That all 14 IPC targets and every shortcut register exactly once.
- That every icon and sound still loads from its root-relative path.
- That `nooxshell update` from an old-layout install leaves no root `.qml`
  but `shell.qml`.

The 5-minute test covers each of these.

## Out of scope

- `pragma ComponentBehavior: Bound` and the 1109 `[unqualified]` warnings.
- Making the singletons Quickshell `Singleton` types instead of `QtObject`
  (the guide recommends it; today's form works).
- A shared base for the Wi-Fi and Bluetooth popouts beyond P2-05, and the
  side-HUD merge (P2-12).
- Moving `decorations/`, `sounds/` or `bin/`.
- Bringing the pickers, the time island or the toggles under
  `PopoutCoordinator` (CLAUDE.md: a feature, not a refactor).
- Removing `ScoopTestPanel`, any nightly feature, any IPC function or the
  undocumented CLI aliases.
- A persistent Hyprland key listener beyond the one Caps Lock bind in
  P1-01.
- Rebuilding `bin/cursor-tracker`, and anything touching NooxFont.
- Recording the installed file list in `state.json` so future installs
  retire files automatically. Worth doing after 1.1.0; `retiredFiles`
  covers this release.

## Release checklist

1. All ticked rows merged to `nightly`; the "Before you say done" block in
   CLAUDE.md is clean.
2. Working tree clean, including the font decision.
3. `CHANGELOG.md` written; `manifest.json` version `1.1.0`; README links
   and pin example updated; one commit, `chore(release): 1.1.0`.
4. **Clean user install.** As a new user on an Omarchy machine (or with
   the pristine state moved away): `./install.sh --dry-run`, then
   `./install.sh`. The summary ends with "All manifest entries verified",
   `nooxshell status` is healthy, `nooxshell version` says
   `1.1.0 (<branch>, <commit>)` with no `-dirty`.
5. **Update install.** On a machine with 1.0.4 or the current nightly:
   `nooxshell update`. Then `ls ~/.config/quickshell/*.qml` shows only
   `shell.qml`, and `nooxshell doctor` reports no stale files.
6. **Uninstall.** `./uninstall.sh --dry-run`, then `./uninstall.sh`.
   Afterwards: `~/.config/quickshell` is gone, `~/.local/bin/omarchy*`
   shims are gone, `~/.config/hypr/hyprland.lua` has no
   `quickshell-islands` block, `~/.config/omarchy/shell.json` matches its
   pristine copy, the stock bar, menu and notifications work, and Super+
   Space opens the stock menu.
7. **Uninstall across layouts.** Install the old layout (`v1.0.4`), then
   run the new `uninstall.sh` from the 1.1.0 checkout: no root `.qml`
   files remain.
8. Screenshots: retake any island whose look changed (P0-24, P2-06, P4).
   The hero, toggles and battery shots are the likely ones.
9. README: shortcuts table, CLI list, Layout tree, "new in nightly"
   removed, video link.
10. Merge `nightly` into `master`, tag `v1.1.0` on the merge, push the
    tag, create the release and attach the launch video.
11. Bump `nightly` to the next pre-release version with its own changelog
    heading.

## 5-minute manual test

Run on the live desktop after `./install.sh --yes --skip-deps --no-theme`
from the commit under test. Stop at the first failure and keep
`nooxshell log -n 200`.

**Start (1 min)**

1. `nooxshell version` names the commit you installed.
2. `nooxshell status` shows IPC responding.
3. `qs -p ~/.config/quickshell ipc show | grep -c '^target '` prints 14.
4. `nooxshell log -n 200` has no line with `is not a type`,
   `not installed`, `Cannot assign` or `ReferenceError` after the last
   start.
5. `ls ~/.config/quickshell/*.qml` matches the layout you built (after
   P3: `shell.qml` only).
6. `pgrep -a pactl` shows the expected number of `pactl subscribe`
   processes (two today with key sounds off; one after P2-09). More means
   a singleton was created twice.

**Islands (2 min)**

7. Super+Space opens the menu; type to search; Escape closes. Super+Alt+
   Space shows the apps grid with icons. Super+Ctrl+E shows emoji.
8. Super+Ctrl+W twice: Wi-Fi glance, then the expanded panel with rates,
   the QR, gauge and lock icons. Click outside to close.
9. Super+Ctrl+B twice: Bluetooth expands; `f` on a device shows a star.
10. Super+Ctrl+T, then Super+Ctrl+R: the reminder input takes keys; Escape
    releases the keyboard.
11. Volume and brightness keys show their HUDs; Super+Ctrl+A expands the
    outputs.
12. Super+Ctrl+O shows the toggles with every icon drawn; press Caps Lock,
    it pops; Super+Alt+M toggles the mic.
13. `notify-send -A ok=OK test body` shows a toast with a button; hover
    pauses it; it expires after you leave.
14. Super+Ctrl+P shows the battery pill (laptops).

**Pickers, tiles, extras (1 min)**

15. Super+Ctrl+Space opens the wallpaper grid; arrows move; Escape zooms
    back. Super+Shift+Ctrl+Space opens the theme grid; pick a theme and
    every island changes colour.
16. Three tiled windows: dots appear; hover one; Super+Shift+Left moves
    the group.
17. Super+Alt+K: keys click; press it again, they stop. Super+Alt+C: the
    X-Ray cursor follows and takes the hand shape over a link.
18. Edit `rounding` in `~/.config/quickshell/config.toml`: islands and
    windows change at once.

**Shims and idle (1 min)**

19. `omarchy menu keybindings` opens the keybindings list (P0-02).
    `omarchy-menu-select "Pick" a b c` returns the choice.
20. With nothing open, wait 30 s, then (the first line finds the islands
    shell, not the stock one):

    ```bash
    pid=$(qs list -p ~/.config/quickshell | awk '/Process ID:/ {print $3; exit}')
    grep ^voluntary /proc/$pid/status; sleep 10; grep ^voluntary /proc/$pid/status
    ```

    The difference divided by 10 was about 33 before this plan. After
    P1-01 and P1-02 expect well under 10.
21. `ps --ppid $pid -o args=` lists only long-lived children: no `cat`,
    `find`, `sh` or `awk`.

## Appendix: lint script

For the move commits. It copies the tracked QML and JS into a scratch
directory named `qs`, writes the `qmldir` Quickshell would synthesize for
each directory, and lints with that as the import root. It writes only
under `/tmp`. Compare **per file and per category**, never the total: in
the negative control two missing imports lowered the total from 1476 to
1474 while `[import]` rose from 13 to 15.

```bash
T=$(mktemp -d /tmp/nooxlint.XXXXXX); mkdir -p "$T/qs"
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
  /usr/lib/qt6/bin/qmllint -I "$T" "$f" 2>&1 | sed "s|^|$(basename "$f")\t|"
done > "$T/lint.out"

# per category (untagged lines are block-scope-var-declaration)
cut -f2- "$T/lint.out" | grep '^Warning' | grep -oE '\[[A-Za-z.-]+\]$' | sort | uniq -c | sort -rn
# per file
grep -P '\tWarning' "$T/lint.out" | cut -f1 | sort | uniq -c > "$T/per-file.txt"
```

Baseline on `d2f72d4`, flat layout: total 1476; `unqualified` 1109,
untagged 244, `Quick.layout-positioning` 48, `unresolved-type` 33,
`uncreatable-type` 19, `import` 13, `id-shadows-member` 4,
`missing-property` 3, `required` 2, `equality-type-coercion` 1. Take the
baseline again on the commit just before P3-03, save `per-file.txt`, and
`diff` it after each move commit. The file names are basenames, so the diff
is empty when nothing but the location changed.
