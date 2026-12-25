# Shims

These are the command interceptors that route Omarchy's commands at this
config's own Quickshell islands instead of the ones shipped in
`/usr/share/omarchy/shell`.

Two Quickshell instances run side by side. Anything that reaches the shell
over IPC has to name this config explicitly, or it opens the stock UI and the
two appear to disagree.

`install.sh` deploys all of them; see `../manifest.json` for the list and
modes.

## Install

```sh
install -Dm755 shims/omarchy                       ~/.local/bin/omarchy
install -Dm755 shims/omarchy-shell                 ~/.local/bin/omarchy-shell
install -Dm755 shims/omarchy-osd                   ~/.local/bin/omarchy-osd
install -Dm755 shims/omarchy-launch-screensaver    ~/.local/bin/omarchy-launch-screensaver
install -Dm755 shims/omarchy-menu                  ~/.local/bin/omarchy-menu
install -Dm755 shims/omarchy-menu-select           ~/.local/bin/omarchy-menu-select
install -Dm755 shims/omarchy-menu-input            ~/.local/bin/omarchy-menu-input
install -Dm755 shims/omarchy-menu-emoji            ~/.local/bin/omarchy-menu-emoji
install -Dm644 shims/_omarchy-menu-shim            ~/.local/bin/_omarchy-menu-shim
install -Dm755 shims/omarchy-audio-output-volume  ~/.local/bin/omarchy-audio-output-volume
install -Dm755 shims/omarchy-brightness-display   ~/.local/bin/omarchy-brightness-display
install -Dm755 shims/omarchy-brightness-display-ddc ~/.local/bin/omarchy-brightness-display-ddc
install -Dm755 shims/omarchy-theme-bg-next         ~/.local/bin/omarchy-theme-bg-next
install -Dm755 shims/omarchy-theme-bg-boot-intro   ~/.local/bin/omarchy-theme-bg-boot-intro
```

`~/.local/bin` must precede `/usr/bin` in `PATH`. `_omarchy-menu-shim` is
sourced rather than executed, hence mode 644.

## Why each one exists

`omarchy-menu*` — direct entry points. The packaged copies summon the stock
menu; these summon ours.

`omarchy` — a pass-through. `/usr/bin/omarchy` derives `OMARCHY_BIN_DIR` from
its own location, so `omarchy menu ...` resolves to `/usr/bin/omarchy-menu` and
bypasses the shims above, which would make `omarchy menu` and `omarchy-menu`
open different menus. This wrapper re-routes `omarchy menu` with no verb or
with one of the menu's own verbs (`toggle`, `summon`, `close`, `refresh`,
`ping`, help), `omarchy menu select|input|emoji`, and `omarchy theme bg next`.
Everything else, including the stock menu commands this shell does not
replace (`omarchy menu keybindings`, `clipboard`, `file`, `images`, `share`,
`timezone`, `region-formats`, `plugin`), goes to the packaged binary
untouched.

`omarchy-shell` — intercepts the OSD show/hide calls that hardware media keys
and daemons emit, parsing the payload to summon `AudioBar` or `BrightnessBar`
instead of the stock on-screen display.

`omarchy-osd` — the same interception for the dedicated OSD entry point.

`omarchy-launch-screensaver` — shows `rain/Screensaver.qml` in place of Omarchy's
screensaver, both when idle and from the menu. It runs in the foreground under
the stock program's name, because Omarchy's idle service waits for it to exit
and closes it with `pkill -f` on that name. Without the rain it hands over to
the packaged command.

`omarchy-theme-bg-next` — cycles to the next theme background, with JPEG-XL (`.jxl`) image format support enabled. A background with an intro is set instantly through `bin/picker-set-background`, which plays the intro; any other gets Omarchy's usual transition.

`omarchy-theme-bg-boot-intro` — the Omarchy shell runs this at login to play the
current background's intro. The shell stops answering for a few seconds while
its plugins load, and an intro started then plays out unseen under its black
startup cover. This waits until the shell answers promptly, then hands over to
the packaged script; its other modes pass straight through.

`omarchy-audio-output-volume` — applies the volume change with `pactl`
against the active physical sink, then opens the audio HUD (its `open` re-reads
the level).

`omarchy-brightness-display` / `omarchy-brightness-display-ddc` — apply the
backlight step via `brightnessctl` or DDC/CI, then open the brightness HUD.


## The theme is left to Omarchy

The theme commands are **not** shadowed. `omarchy-theme-bg-set`,
`omarchy-theme-bg-switcher` and `omarchy-theme-switcher` are Omarchy's own,
so the stock switcher behaves exactly as it always did.

The wallpaper is Omarchy's own too: its background plugin draws stills and
OWE plays videos and background intros. The installer keeps
`omarchy.background` enabled (`enablePlugins` in the manifest) and retires
the awww wallpaper bridge an earlier version used.

A background intro is a short video next to the still,
`backgrounds/intros/<stem>.mp4`. Omarchy has OWE play it once at login
and when a theme switch lands on that background, then settle on the
still. This shell plays it every time that background is set: from the
wallpaper picker, the theme picker and `omarchy-theme-bg-next`.
`omarchy theme bg intro disable` turns intros off.

This shell's own wallpaper and theme pickers apply through the same
commands, but without Omarchy's background transition: their zoom is the
transition, so they set the background instantly and run
`omarchy-theme-set` with `OMARCHY_THEME_SKIP_BACKGROUND=1`, then start the
intro themselves (see `bin/picker-*`).

The `omarchy-shell` shim forwards a theme change to this shell as well, so
the islands follow the theme.

## Behaviour

Each shim checks that our instance answers (`ping`) and falls back to the
packaged command when it does not, so a stopped shell degrades into the stock
menu rather than a dead command. `MENU_QS_PATH` and `MENU_IPC_TIMEOUT` in
`_omarchy-menu-shim` can be set in the environment to change the instance and
the timeout; the IPC target, `MENU_QS_TARGET`, is fixed at `omarchyMenu`.

The select and input shims block on a done-file the menu writes once the
request resolves, then print the selection — which is what makes
`omarchy-menu-input` usable from scripts. Opening anything else on the menu
while a prompt waits answers that prompt as cancelled (exit 1).

`omarchy-menu-select` takes the stock picker's menu args after `--`:
`--width`, `--maxheight`, and for a multi-select `--multiple`, `--selected
<value>` (repeatable), `--on-change <command-json>` and `--change-key <key>`.
With `--multiple` the rows toggle and an Apply row prints the picked values
as a JSON array; with `--on-change` each toggle runs that command with the
selection appended instead, and there is no Apply row.

## Layout

The shims must be installed flat into one directory: `omarchy` locates
`omarchy-menu` beside itself, and the rest source `_omarchy-menu-shim` from
their own directory.
