# nooxshell

A floating-island desktop shell for **Omarchy**, built on **Quickshell**. It
layers scoop-shaped islands over the stock Omarchy desktop, follows the live
Omarchy theme, and installs with one command plus a management CLI.

**Version:** `1.1.0-nightly.1` (`manifest.json`). The tag `v1.1.0-nightly.1`
is 65 commits behind `nightly`, so installs of very different code all report
that version. `master` is `1.0.4`; tags `v1.0.0`–`v1.0.4` are published. This
machine runs Quickshell 0.3.2 and Hyprland 0.57.2 (`qs --version`,
`hyprctl version`). `QUICKSHELL_ARCHITECTURE.md` still says `qs 0.3.1` and
Hyprland 0.56+.

**Branches:** `nightly` is where features land (current, checkpoint `d2f72d4`,
55 commits ahead of `master`). `master` is what the one-line installer ships.
Branch blitz work from `nightly`; never commit to `master` directly.

**Scale:** 31 QML files (~15.9k lines), 7 JS modules (~2k lines), a 676-line
`bin/nooxshell` CLI, `install.sh` (1449 lines) and `uninstall.sh` (522 lines),
Hyprland Lua (724 lines), 13 command shims, 9 helpers in `bin/` (8 scripts and
one binary), and one
C helper (`src/cursor_tracker.c`, committed prebuilt as the ELF
`bin/cursor-tracker`). The manifest installs 108 files: 91 `files` entries
plus `fonts` (2), `shims` (13), `hypr.module`, and `cli`.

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
shell.qml                 root Scope; mounts every island; shell IPC (applyTheme, ping)
Singletons (`pragma Singleton`): Theme  PopoutCoordinator  ToggleState  Reminders
services/Theme.qml        live colours from Omarchy + IPC; reads config.toml via Quickshell.shellPath
config.toml               user settings, applied live (manifest `preserve: true`: never overwritten)
components/BarVariants.qml per-monitor targeting (a Variants over Quickshell.screens)
services/PopoutCoordinator.qml mutual exclusion: claim/release (wifi, bluetooth, menu, audio while expanded), claimHud (audio, brightness)
ScoopV2 / ScoopContour / components/ScoopShape.qml island geometry
dev/ScoopTestPanel.qml    geometry test panel (IPC `scoopTest`). Mounted in shell.qml and shipped
                          in the manifest; "dev only" in purpose, not removable without the owner
components/SelectionHalo.qml shared selection plate (a Rectangle drawn behind a control)
services/ToggleState.qml  shared toggle state for ToggleBar (11 `property Process` probes/subscribers)
services/Reminders.qml    reminder service used by TimeBar, OmarchyMenu, NotificationPanel
components/ConfirmDialog.qml components/GridPicker.qml components/WifiGlyph.qml components/BluetoothGlyph.qml shared pieces
Islands (mounted in shell.qml): WorkspaceBar TimeBar BatteryBar AudioBar BrightnessBar
         WifiBar BluetoothBar RoundedOverlay OmarchyMenu NotificationPanel ScoopTestPanel
         WallpaperPicker ThemePicker ToggleBar CursorXRay TileGroups
         KeySounds — via LazyLoader `Qt.resolvedUrl("islands/KeySounds.qml")`, only while on
JS (imported by path relative to the importing file, e.g. `import "../models/MenuModel.js" as MenuModel` in an island):
         AppSearch MenuModel NotificationLogic TileTree CursorGlyphs
         WifiModel BluetoothModel
decorations/              SVG icons            sounds/{keys,lock}/   key and lock sounds
fonts/                    NooxFont             src/                  cursor_tracker.c + build script
system/                   nooxshell-dell-fnlock.conf (installed by install.sh with sudo, not via the manifest)
hooks/font-set.d/         Omarchy font hook
hypr/quickshell-islands.lua   bindings, layer rules (M.island_namespaces), autostart (`qs --no-duplicate`)
shims/                    omarchy-* interceptors installed to ~/.local/bin
bin/nooxshell             CLI (see below), installed to ~/.local/bin/nooxshell
bin/*                     helpers installed to ~/.config/quickshell/bin: audio-outputs,
                          notification-sounds, picker-*, cursor-tracker (ELF) + cursor-tracker.py fallback
install.sh / uninstall.sh timestamped backups + manifest-driven install/rollback
manifest.json             version, dependencies, files/fonts/shims/hypr/cli install lists, retiredShims, retiredFiles, hooks
docs/                     logo, screenshots, one-click install plan
QUICKSHELL_ARCHITECTURE.md  architecture notes — read before structural changes (partly stale: see Version)
```

## The install manifest is the source of truth

`install.sh` installs the `{src, dest}` entries of five manifest sections:
`files` (91; `config.toml` has `preserve: true`), `fonts`, `shims` (with
`mode`), `hypr.module`, and `cli`. It fails on a `src` that is not a regular
file. It also removes `retiredShims` and `retiredFiles`, edits
`~/.config/hypr/hyprland.lua` (`hypr.require`) and
`~/.config/omarchy/shell.json` (`omarchy`), and then runs `hooks.post_install`
(`hyprctl reload`, `nooxshell restart`). `uninstall.sh` removes the dests
listed in the **current** manifest, plus its `retiredFiles`. Adding, renaming,
or moving any shipped file means updating `manifest.json` in the **same
commit**, plus `uninstall.sh` behaviour if it special-cases the file.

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
  `services/Theme.qml`. About 26 hex/`Qt.rgba` literals remain outside `services/Theme.qml`
  (most in ScoopTestPanel, BluetoothBar, NotificationPanel, CursorXRay,
  GridPicker). They are audit material, not precedent.
- `config.toml` values (rounding, gaps, opacity, hide delay, key volume) apply
  live and are pushed to Hyprland too. Keep both sides in sync.

## Public surface — do not rename casually

- **IPC targets:** `shell`, `omarchyMenu`, `wifiBar`, `bluetoothBar`,
  `timeBar`, `audioBar`, `batteryBar`, `brightnessBar`, `wallpaperPicker`,
  `themePicker`, `notifications`, `cursorXRay`, `toggleBar` (+ `scoopTest`, dev).
- **CLI:** `start stop restart log status doctor [--fix] toggle <module> ping
  update uninstall version help`. Toggle modules: `menu wifi bluetooth time
  audio battery brightness wallpaper theme notifications cursor xray notif mic
  awake fnlock airplane nightlight keys`.
- **Global shortcut names:** each `GlobalShortcut { name: … }` is bound as
  `quickshell:<name>` in `hypr/quickshell-islands.lua`, and users may bind
  them too.
- **Layer-shell namespaces:** `WlrLayershell.namespace` strings are matched by
  the blur/X-Ray and `no_anim` layer rules (`M.island_namespaces`, around
  `hypr/quickshell-islands.lua:98`). Renaming one silently drops its blur.
- **Installed paths:** code hardcodes `$HOME/.config/quickshell/…`: the
  `bin/` helpers in `shims/omarchy-theme-bg-next:50`; `config.toml` in
  `hypr/quickshell-islands.lua`; and the config root in every shim and in
  `bin/nooxshell:12`. QML reaches `bin/` and `config.toml` through
  `Quickshell.shellPath(…)`, never through `$HOME`.
- Renaming any of these means updating `bin/nooxshell`,
  `hypr/quickshell-islands.lua`, `shims/`, and the README in the same commit.

## QML conventions

- `readonly property` for derived values. No binding loops. No `Timer` or
  `Process` that keeps running while its island is closed.
- Islands that coordinate today keep doing it through `PopoutCoordinator`
  (`claim`/`release`: WifiBar, BluetoothBar, OmarchyMenu, and AudioBar
  while expanded; `claimHud`: AudioBar, BrightnessBar). Bringing another
  island under it changes behaviour, so it is a feature item, not a
  refactor.
- Monitor targeting through `BarVariants`; no new hardcoded screen indices.
  Some `Quickshell.screens[0]` uses remain (GridPicker, BluetoothBar,
  OmarchyMenu); don't copy them.
- Layout: the root is flat today. The QML engine imports neighbouring
  uppercase `.qml` files implicitly, and singletons are reached by name from
  neighbouring files. A file in a subdirectory must be imported: Quickshell
  prefers `import qs.<dir>` (path relative to `shell.qml`'s folder) over
  `import "<dir>"` (relative to the importing file). Moves also break
  file-relative URLs: `source: "decorations/…"` in BatteryBar, TimeBar,
  WifiBar, ToggleBar; `localPath("sounds/…")` in KeySounds;
  `Qt.resolvedUrl("islands/KeySounds.qml")` in shell.qml; and `import "X.js"`.
  `Quickshell.shellPath(…)` is root-relative and survives moves. Reorganize
  **only** when the approved plan (`docs/release-plan.md`) contains the target
  layout, and do it as pure-move commits with no behaviour change.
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
- `bin/nooxshell start|stop|restart|update|uninstall|toggle` and
  `doctor --fix`
- any `qs` that starts or stops an instance (`qs -p "$PWD"`, `qs -d`,
  `qs kill`), and `qs ipc call` other than `ping`
- `hyprctl reload|dispatch|keyword|eval`, `omarchy …` / `omarchy-*`
  commands (on `PATH` they resolve to the installed shims in
  `~/.local/bin`), `omarchy-restart-shell`
- running anything in `shims/`, or `bin/picker-set-*`,
  `bin/notification-sounds`, `bin/audio-outputs` (they act on the theme,
  wallpaper, audio, and WirePlumber state)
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

Qt 6 qmllint exits 0 even with warnings, so compare **counts**:

```bash
QMLLINT=/usr/lib/qt6/bin/qmllint
lint_counts() { for f in "$@"; do printf '%5d  %s\n' "$("$QMLLINT" "$f" 2>&1 | grep -c '^Warning')" "$f"; done; }
lint_counts *.qml        # 2438 warnings total on nightly d2f72d4
```

Run it from the repo root (sibling types resolve from the file's directory).

- **Noise:** `[import] … not declared as singleton in qmldir` and the
  `[missing-property] Member "x" not found on type "Theme"` (or
  PopoutCoordinator/ToggleState/Reminders) that follows from it, because there
  is no qmldir. A throwaway copy with a generated qmldir drops the total from
  2438 to 1480. Quickshell types also don't resolve fully: `PanelWindow is not
  creatable`, `GlobalShortcut … not resolved`, `PostReloadHook was not
  found`, and `Cannot assign binding of type <Singleton> to QObject`.
- **Worth reading:** `[unused-imports]`, `[id-shadows-member]`
  (`services/Theme.qml:350-351`), `[equality-type-coercion]`, `[required]`
  (`islands/KeySounds.qml:209`), and `[unqualified]` (1109 — mostly style, sometimes
  a real scoping bug).
- **Style only:** `[block-scope-var-declaration]` (`var` in loops).
- `.qmlls.ini` in the repo root is a gitignored, dangling symlink into an
  empty Quickshell VFS. Don't rely on it, and don't commit a `qmldir` to
  quiet the linter: that changes how Quickshell resolves types.
- After a file **moves**, its count changes for import reasons alone.
  Compare it per category, not per line.

## Before you say done

```bash
QMLLINT=/usr/lib/qt6/bin/qmllint
lint_counts() { for f in "$@"; do printf '%5d  %s\n' "$("$QMLLINT" "$f" 2>&1 | grep -c '^Warning')" "$f"; done; }
files=$(git diff --name-only --diff-filter=d nightly -- '*.qml')
if [ -n "$files" ]; then lint_counts $files; else echo "no QML changed"; fi
./bin/nooxshell help >/dev/null && echo cli-ok
srcs() { jq -r '[.files[].src, .fonts[].src, .shims[].src, .hypr.module.src, .cli.src][]' manifest.json; }
srcs | while read -r f; do [ -f "$f" ] || echo "manifest missing: $f"; done
# tracked files that ship nowhere (expected: docs, src, system, scripts, top-level docs)
comm -13 <(srcs | sort) <(git ls-files | sort) | grep -vE '^(docs/|src/|system/|shims/README\.md$|README\.md$|QUICKSHELL_ARCHITECTURE\.md$|CLAUDE\.md$|CHANGELOG\.md$|install\.sh$|uninstall\.sh$|manifest\.json$|\.gitignore$)' || echo unlisted-ok
git status --short
```

Report: files changed, qmllint before/after per touched file, any IPC/CLI
surface change, manifest consistency, and the exact manual checks the user
must run.
