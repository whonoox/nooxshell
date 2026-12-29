<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/logo/nooxshell-wordmark-mint.svg">
    <img src="docs/logo/nooxshell-wordmark-jade.svg" alt="nooxshell" width="560">
  </picture>
</h1>

A floating-island desktop shell for [Omarchy](https://omarchy.org), built on
[Quickshell](https://quickshell.org). Panels float over the stock Omarchy
desktop as single-vector "scoop" shapes with a compositor-level X-Ray blur.

Managed with the `nooxshell` command.

<a href="https://github.com/whonoox/nooxshell/releases/download/v1.1.0/nooxshell-launch.mp4">
  <img src="docs/screenshots/launch-video.webp" alt="Play the Nooxshell launch video (2:58)">
</a>

The launch video, from the install to every island (2:58, music: Nerliv —
Addis Ketema).

## A tour

![Workspace bar, clock, Wi-Fi and battery islands over three terminals, with a notification in the corner](docs/screenshots/hero.webp)

An island comes out of the screen's edge only while it has something to
show: the workspace bar, the clock, Wi-Fi and the battery here, and a
notification in the bottom-right corner. It does not slide in: the edge
itself swells, most of the island's width from the start, then deepens
into it and settles with a small bounce (`bounce` in
[`config.toml`](#configuration)). The windows next to it give way as it
comes: the screen around its edge is shoved away by a few pixels as it
lands and springs back as it settles (`repel`), live, by Hyprland itself. Windows are see-through, so the
blurred wallpaper shows behind them as it does behind the islands.

The windows move the same way among themselves. One that opens or closes
in a tiled layout pushes the others, and they ride a spring like the islands' to
their new places: a little past, and back (`window_springs`, with the same
`bounce`). As a window is pushed, moved or resized it gives like jelly
(`wobble`). Both are Hyprland's own (a spring curve and
`decoration:wobble`, 0.57 or newer), set by the shell.

![A tile group picked on the right column, then moved to the left](docs/screenshots/tile-groups.webp)

[Tile groups](#tile-groups). A dot on each split stands for
the windows on both sides of it. Hovering the right column's dot picks
those two windows and closes the gap between them, so they read as one
piece (top). `Super+Shift+←` then moves the whole group, which trades
places with the left column (bottom).

![The Wi-Fi island in four Omarchy themes](docs/screenshots/themes.webp)

The islands take every color from the current Omarchy theme and follow it
live: the same Wi-Fi island in Nooxnpaints, Catppuccin, Gruvbox and
Flexoki Light.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/wifi.webp" alt="The Wi-Fi island expanded"></td>
    <td width="50%"><img src="docs/screenshots/toggles.webp" alt="The toggles island as an L in the bottom-left corner"></td>
  </tr>
  <tr>
    <td>Wi-Fi: down and up rates beside the glyph, ping and loss, a DNS
    switch (DHCP, Cloudflare, Google) and the networks around.</td>
    <td>The <a href="#the-toggles-island">toggles island</a>, an L in the
    corner: system toggles up the edge, input ones along the bottom.</td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/volume.webp" alt="The volume island with two output devices"></td>
    <td><img src="docs/screenshots/notification.webp" alt="A notification with two action buttons"></td>
  </tr>
  <tr>
    <td>Volume with every output device side by side: arrows pick one and
    set its level, <code>Enter</code> switches to it.</td>
    <td>Notifications, with their action buttons, on their own island in
    the corner.</td>
  </tr>
</table>

![The Omarchy menu, the apps grid and the emoji picker](docs/screenshots/menu.webp)

The Omarchy menu as an island card, with the apps grid
(`Super+Alt+Space`) and the emoji picker (`Super+Ctrl+E`) on the same card.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/wallpapers.webp" alt="The wallpaper picker"></td>
    <td width="50%"><img src="docs/screenshots/theme-picker.webp" alt="The theme picker"></td>
  </tr>
  <tr>
    <td>The wallpaper picker (<code>Super+Ctrl+Space</code>).</td>
    <td>The theme picker (<code>Super+Shift+Ctrl+Space</code>).</td>
  </tr>
</table>

## Skins

![The shell with the Wolayta theme: the clock and the menu over a hat on the hills of Wolayta](docs/screenshots/wolayta.webp)

The islands take their colors from any Omarchy theme, and a theme can say
how they are drawn as well: round corners or stepped ones, plain
dividers or stitches, a hem. It does so in a file of its own,
`nooxshell.toml`, beside its `colors.toml`. A theme without that file,
Omarchy's or anybody's, wears nooxshell's own look, the one in the pictures
above. Set another theme and the look changes with the colors, in the
running shell.

Two themes come with nooxshell:

| | |
| --- | --- |
| [Nooxnpaints](https://github.com/whonoox/omarchy-nooxnpaints-theme) | nooxshell's own look and colors |
| [Wolayta](theme/wolayta) | drawn like a dunguza, the red, yellow and black cloth of Wolayta and the Gamo highlands |

```bash
./install.sh --theme              # installs whichever of the two is missing
nooxshell switch nightly --theme  # the same, without a clone
omarchy theme set wolayta         # or the theme picker, Super+Shift+Ctrl+Space
omarchy theme set nooxnpaints     # and back
```

In Wolayta:

- A loom has no curves, so the islands' corners are stairs and the controls'
  are notched. The workspaces are shields.
- An open panel at the top or the bottom ends in a checked hem, and its
  parts are sewn together with red stitches. The chosen row has a bar of
  thread down its left end.
- The opened clock names the day in Wolaytta and gives the date in the
  Ethiopian calendar too. The day names are from the Wolaytta phrasebook on
  Wikivoyage and have not been checked by a speaker.
- Windows are square, with a line round each: red round the focused one,
  dark round the others.
- Nine woven wallpapers come with it, one of them with an intro that dances.

The islands, keys, commands and settings are the same in every skin. To make
one, or to give another theme this one's, see [docs/skins.md](docs/skins.md):
it is a few lines of settings and no code.

## Install

Needs Omarchy 4.0 or newer. Video wallpapers and background intros are
played by OWE, whose handover with the Omarchy shell came with 4.5: on
4.0.x the shell works with still wallpapers only, and the pickers skip
intros. The installer says which of the two you have.

```bash
git clone https://github.com/whonoox/nooxshell.git nooxshell
cd nooxshell
./install.sh --dry-run    # optional: see every change first, touch nothing
./install.sh
```

The installer asks before installing packages, backs up every file it
changes, and `./uninstall.sh` puts them all back.

Or in one line, which fetches the same repository into
`~/.cache/nooxshell/repo` and runs the installer from there:

```bash
bash <(curl -fsSL https://github.com/whonoox/nooxshell/raw/master/install.sh)
```

To install or update to a specific release, name its tag:

```bash
NOOXSHELL_REPO_REF=v1.1.0 bash <(curl -fsSL https://github.com/whonoox/nooxshell/raw/v1.1.0/install.sh)
```

### Nightly

New features land on the `nightly` branch before they are in a release.
It is the newest work and has had the least use. To install it:

```bash
NOOXSHELL_REPO_REF=nightly bash <(curl -fsSL https://github.com/whonoox/nooxshell/raw/nightly/install.sh)
```

From a clone, `git checkout nightly` and run `./install.sh`. The plain
one-line install above goes back to `master`.

Once it is installed, `nooxshell switch` goes from one edition to another;
see [Editions](#editions).

Options:

```bash
./install.sh              # interactive
./install.sh --dry-run    # show what would change, touch nothing
./install.sh --yes        # accept defaults
./install.sh --theme      # also install the two themes, no prompt
./install.sh --no-theme   # do not offer the themes
./install.sh --font       # install NooxFont without asking
./install.sh --no-font    # leave NooxFont out (and remove it if installed)
```

The installer also installs [NooxFont](#fonts), the shell's typeface. It
is opt-out: the prompt defaults to yes, and `--yes` takes that default.
The answer is remembered, so `nooxshell update` keeps the font current
without asking again and never brings it back if you said no. An install
from before the font shipped is asked once, on its next update.

At the end, the installer offers the [two themes](#skins) that go with the
shell, Nooxnpaints and Wolayta. They are opt-in: the prompt defaults to no,
and `--yes` leaves them out. On yes, or with `--theme`, it installs the ones
you do not have, and makes Nooxnpaints the current theme unless one of the
two already is. Nooxnpaints lives in its own repository and is installed
with `omarchy theme install <repo>`; Wolayta is copied from
[`theme/wolayta`](theme/wolayta). Both go to `~/.config/omarchy/themes`,
where one that is already there is left as it is, local changes and all. The
list is `themes` in `manifest.json`.

A Wolayta theme from when the look was a branch of its own has no
`nooxshell.toml` and would be drawn plain. The installer gives it that one
file on every install, `--no-theme` or not, unless the theme's directory is
a link or a git checkout.

Newer Ghostty, foot and GTK 4 apps (Files and the rest) ask Hyprland not
to blur behind their windows, which leaves the wallpaper sharp behind them.
The installer adds one setting to each so they ask for the blur:
`background-blur = true` in `~/.config/ghostty/config`, `alpha=0.99` at
the top of `~/.config/foot/foot.ini`, and a `backdrop-filter` rule in
`~/.config/gtk-4.0/gtk.css` (GTK 4.24 and later). Each sits between
`nooxshell blur` markers, which the uninstaller takes out. A file that
already sets the value is left alone. Open windows pick it up when the app
is restarted.

The installer backs up every file it touches to
`~/.local/state/nooxshell/backups/<timestamp>/` and writes the
installed state to `~/.local/state/nooxshell/state.json`.

## Uninstall

```bash
./uninstall.sh
```

Restores every backed-up file, removes the Hyprland module and its require
line, restores `shell.json`, and brings the stock Omarchy shell back up. Your
[plugins](#plugins) and their settings stay in `~/.config/nooxshell`.

## Shortcuts

| Key | Action |
| :--- | :--- |
| `Super+Space` | Omarchy menu |
| `Super+Alt+Space` | Apps menu |
| `Super+Esc` / power key | System menu |
| `Super+Ctrl+C` / `H` / `S` / `R` | Capture, Hardware, Share and Set reminder menus |
| `Super+Ctrl+O` | Toggles island, to see every toggle's state without changing one |
| `Super+Ctrl+E` | Emoji picker on the menu: type to search, arrows to pick, `Enter` to type it into the focused window |
| `Super+Ctrl+W` | Wi-Fi |
| `Super+Ctrl+B` | Bluetooth |
| `Super+Ctrl+I` | Agents: each AI agent's usage limits, `Esc` or a click outside to close |
| `Super+Ctrl+T` | Time |
| `Super+Ctrl+P` | Battery; again for the power profile, a third time to close |
| `Super+Ctrl+D` | Brightness |
| `Super+Ctrl+A` | Volume, with every output device: `←`/`→` pick, `↑`/`↓` level, `Enter` switch to it, `Esc` or a click outside to close |
| `Super+Ctrl+Space` | Wallpaper picker: arrows or the pointer pick, the wheel and the screen's left and right edges scroll, `Enter` or a click applies, `Esc` or a click beside the cards cancels |
| `Super+Shift+Ctrl+Space` | Theme picker, the same way |
| Volume / Brightness keys | Island HUDs |
| `Super+Shift+Arrows` | Swap the active window, or move the picked tile group |
| `Super+Alt+N` | Do Not Disturb on or off |
| `Super+Shift+Alt+,` | Notification history (Omarchy's own binding) |
| `Super+Alt+M` | Microphone mute |
| `Super+Alt+C` | Cursor X-Ray on or off |
| `Super+Alt+I` | Stay awake on or off (Omarchy's idle toggle on `Super+Ctrl+I` is replaced by the agents island) |
| `Super+Alt+L` | Night light on or off |
| `Super+Alt+K` | Key sounds on or off |
| `Super+Alt+H` | Hoox, the horse on the screen edges, on or off |
| `Super+Alt+.` | Next input language (Fcitx), shown on the toggles island |
| Airplane-mode key | Airplane mode (every radio), shown on the toggles island |

## Hover to open

Rest the pointer on the screen edge where an island comes out and it
opens, as its shortcut would:

| Edge | Opens |
| :--- | :--- |
| Top-left corner | Workspace bar |
| Top, centre | Time (`Super+Ctrl+T`), with an alarm to click for a reminder (`Super+Ctrl+R`) |
| Top-right corner | The network corner: Wi-Fi, Bluetooth, the agents and [plugins](#plugins) (below) |
| Right edge, middle | Battery (`Super+Ctrl+P`; only with a battery) |
| Left edge, middle | Volume and brightness, a picker for the two (below) |
| Bottom-left corner | Every toggle (`Super+Ctrl+O`) |
| Bottom, centre | The menus and pickers, a picker for the four (below) |
| Bottom-right corner | Notification history, when no notification is showing |

The pointer has to rest there for a fifth of a second, so passing along an
edge or crossing to another monitor opens nothing; a corner works from
either of its edges. An island opened this way closes the way it always
does, and one that takes the keyboard from its shortcut (the menu, the
volume island, the notification history) takes it from a hover too, until
it closes. The pointer has
to leave the edge before the same island opens again.

The time comes out with an alarm beside it, as it has when a reminder is
pending. Click the alarm to set a reminder: it opens the input
`Super+Ctrl+R` opens. Type minutes from now (`44`, `1h 30m`) or a time of
day (`1:45 PM`, `13:45`, `at 5`), then a message if you want one. The alarm also appears when the pointer comes onto
a time island that something else brought out, and the island stays for
as long as the pointer is on it.

The strips are invisible, two pixels deep (inside the gap every window
keeps from the edge) and on every monitor. A fullscreen window and
Omarchy's own bar stay above them, so neither loses its edge. Set
`hover_open = false` in `config.toml` to turn all of it off.

Wi-Fi, Bluetooth and the agents island come out of the same top-right
corner, so resting there opens a small island with a glyph for each: Wi-Fi
and Bluetooth in the brand color while that radio is on and grey while it
is off, then the agents' robot. Click one to open that island, as a second
press of `Super+Ctrl+W` or `Super+Ctrl+B`, or `Super+Ctrl+I`, does. It
goes when the pointer leaves it, or when one of the islands opens on its
own; the shortcuts still open each island directly. Like the islands, it
is on the primary monitor only: the first one, or the one
`primary_monitor` in `config.toml` names.

Volume and brightness share the middle of the left edge, so resting there
opens the same kind of picker, a column of two glyphs: the speaker (crossed
out and grey while the output is muted) and the sun. Click the speaker for
the volume island with every output device, as `Super+Ctrl+A` opens it, or
the sun for the brightness HUD, as `Super+Ctrl+D`. While either one is
already showing, the edge opens nothing.

The middle of the bottom edge, where the menu comes up, opens a picker
too, a row of four glyphs, and not the whole menu: the menu takes the
keyboard and a third of the screen, which is a lot for a pointer that only
came to rest. Click Omarchy's mark for its menu (`Super+Space`), the
grid for the menu at Apps (`Super+Alt+Space`), the picture for the
wallpaper picker (`Super+Ctrl+Space`) or the palette for the theme picker
(`Super+Shift+Ctrl+Space`). It opens on the monitor the pointer is on, as
the menu does, and not while any of the four is up.

## Agents

`Super+Ctrl+I`, or the robot in the top-right corner, opens the agents
island: every AI agent with usage limits (Claude, Codex, Gemini, Cursor
and the rest Omarchy knows), its plan, and a meter per limit window with
the share used as a percentage and the time until it resets. A model's
own allowance, such as Claude's Fable weekly limit, has a meter of its
own under the window it runs on, named for the model.
A meter turns gold at 75% and red at 90%. When an
agent's sign-in has lapsed, its line says so (in the words Omarchy uses,
such as "Limits paused") and keeps the last known numbers.

The numbers are Omarchy's: `omarchy-agent-usage-update` writes them to
`~/.local/state/omarchy/agents/usage/`, and Omarchy's own agents panel
draws the same files. The island reads them when it opens and, when they
are more than five minutes old, runs that command once (limits only),
showing "updating" in its corner until the new numbers land. The order is
the agents panel's, if you have dragged its lines. `Esc` or a click
anywhere off the island closes it. Over IPC, the `agentsBar` target takes
`toggle`, `open`, `close` and `refresh`.

## Plugins

A plugin adds something of its own to the shell: a button and a panel in the
top-right corner, or a part of the opened clock. It is one folder in
`~/.config/nooxshell/plugins/`, which no update touches, and it wears the theme
and the skin like everything else. None runs until you switch it on.

```bash
nooxshell plugin list
nooxshell plugin enable calendar   # a month under the date, on Super+Ctrl+M
```

The calendar comes with nooxshell, switched off. Settings, and keys of your own
choice, are in `~/.config/nooxshell/plugins.toml`. A plugin can do whatever you can,
so only enable one you trust.
[docs/plugins.md](docs/plugins.md) says how to make one.

## Workspace bar

The workspace bar comes out of the top-left corner when the workspace
changes, or when focus moves in a fullscreen or full-width window. The
current workspace shows its windows' icons; every other workspace with a
window on it is a circle with its window count. Click a circle to switch to
that workspace. The bar stays while the pointer is on it.

## Tile groups

On a workspace with three or more tiled windows, a small dot sits on each
split between them. A dot stands for the windows on both sides of its
split, the way Hyprland's dwindle layout divided them. Picking a dot closes
the gaps between those windows, so they read as one piece and it is clear
which windows move together.

- Hover a dot to pick its group for as long as the pointer stays on it.
  Click the dot to keep the group picked; click it again to let go.
- `Super+Shift+Arrows` moves the picked group one step, trading places with
  its neighbour on that side. With nothing picked, the keys swap the active
  window as in stock Omarchy. A group moved with the keys stays picked
  until Super is released.
- Drag a dot onto a window, or onto another dot, to trade the two.

The dots stay away from a workspace with a fullscreen window, a special
workspace on top, or a tabbed window group.

## The toggles island

A toggle changed from the keyboard shows on its own, on a small island in
the bottom-left corner. `Super+Ctrl+O` shows every toggle: the island grows
into an L in that corner, system toggles up the screen's edge and input
ones along the bottom, with the one that last changed in the corner. A
toggle that is on is filled in the brand color; one that is off is an
outline in grey.

## Notifications

Notifications stack on an island in the bottom-right corner. Hovering it
holds every toast; a click acts on one (its default action, or focusing the
app), a right click or its × dismisses it.

`Super+Shift+Alt+,` (Omarchy's "Open notification history") brings back
the last six notifications, newest on top, each labelled with the time it
arrived. They no longer have a sender to answer their buttons, so a click
focuses the app instead. With nothing recorded it says "No recent
notifications". Like the other panels, the list takes the keyboard while
it is open: `Esc`, or a click anywhere off it, closes all of it at once. The history keeps the last 20 for the session; Omarchy's
own feedback toasts and `notify-send` without `-a <app>` are not kept, as
in Omarchy's own notification service. Over IPC:
`omarchy-shell notifications showHistory`.

Do Not Disturb (`Super+Alt+N`) holds notifications back. When it goes off,
one toast says how many arrived and from whom; its Show button lists them,
and that list closes the same way.
Left alone, they stay in the history, marked DND.

## Power profile

The battery island on the right edge opens wider to switch the power
profile: press `Super+Ctrl+P` a second time, or click the meter. A column
beside the meter holds the profiles power-profiles-daemon offers, the
current one filled in the brand color: a leaf for power saver, scales for
balanced, and a speedometer for performance (only where the machine has
one). A click switches to that profile at once, the same as
`powerprofilesctl set`; a change made elsewhere shows there as well.
Nothing else is on the panel. While the profiles show they take the
keyboard: `↑`/`↓` move the selection (it starts on the current profile,
and the pointer moves it too), `Enter` switches to it and folds the
profiles away, `Esc` closes the island. As with the volume island, a
click anywhere off the island closes it, on any monitor.

The island stays open while the pointer is on it and hides the usual time
after it leaves. A third `Super+Ctrl+P` closes it; on a critical battery
the meter stays and only the profiles fold away.

The meter's bottom bar turns gold at 25% and red at 20%, with the number,
in every theme. At 20% or less on the battery the island comes out and
stays until you plug in; it then leaves after the usual wait. The bolt
shows whenever the machine is on the mains, and is red while the charge
is still at 20% or less. Over IPC, the
`batteryBar` target takes `open`, `expand` (straight to the profiles),
`toggle` and `close`:
`qs -p ~/.config/quickshell ipc call batteryBar expand`.

## Fn lock and Caps Lock

The toggle island shows Caps Lock and, on laptops where the shell can read
it, the Fn lock, and pops up when either changes, for keyboards without a
light for them. On Lenovo IdeaPads the Fn button also sets the lock.

A Dell keeps its Fn lock (Fn+Esc) in the BIOS, where only root can read it.
On a Dell the installer offers to add `/etc/modprobe.d/nooxshell-dell-fnlock.conf`
with sudo, which lets the shell read it and see Fn+Esc presses in the kernel
log ([system/nooxshell-dell-fnlock.conf](system/nooxshell-dell-fnlock.conf)
explains each line). The island then shows the lock but cannot set it.
Without the file there is no Fn button on a Dell. Your answer is kept, so
updates don't ask again; `./install.sh --fn-lock` adds the file later, and
`./install.sh --no-fn-lock` takes it out. `./uninstall.sh` removes it too.

## Input language

With more than one input method set up in Fcitx (English and Amharic Sera,
say), the toggle island shows the one being typed as its language code.
`Super+Alt+.`, or a click on it,
switches to the next one. Fcitx keeps a language per window; switching with
its own keys inside a window pops the island up too, but moving focus to a
window typing another language does not. The shell reads Fcitx through
Omarchy's `default/input-methods/indicator.py`, the reader Omarchy's own bar
uses for `Super+I`.

## Key sounds

`Super+Alt+K`, or the keyboard button in the toggle island, plays a
mechanical switch sound on every key press and release, with its own sound
for Space and Backspace, a pistol shot for Enter and for `Super+W`, which
closes the window (with the usual click when the key comes back up), and a
slightly different one for each row.
The set is a smooth linear switch in the style of Gateron Milky Yellow,
recorded on Alpaca switches (from [kbsim](https://github.com/tplai/kbsim),
MIT). With them on, locking the screen also plays a lock click, however it
locks: `Super+Ctrl+L`, the menu, going idle or closing the lid.

The sounds play only through the laptop's built-in speaker, even while
music goes to Bluetooth or HDMI. Headphones in the laptop's own jack share
that sound card, so they hear them too. `key_sound_volume` in
`config.toml` sets how loud they are. On or off is remembered across
restarts.

## Hoox

Hoox, a horse for Noox: small, in big glasses, and at home on the edges of
the screen. He wears the current theme's brand colour and changes coat with
it. He strolls along the bottom, gallops off when he feels like it, goes
round the corners and up the sides, hangs from the top, sits down to his
laptop when you are in an editor or a terminal, and falls asleep.
He is off until you call him: `Super+Alt+H`, or the horse in the toggle
island, brings him out and sends him away again; that is remembered across
restarts.

The islands are ground to him. He walks over a shallow one, is thrown up
when one comes out under him, falls when it goes, and runs out from behind
one too big to stand on.

He takes things as they come:

- the battery low, critical, on the charger or full;
- notifications and reminders (he says what a reminder says, and only
  looks up for a notification);
- the processor busy for half a minute, and done; memory running out;
- the network gone, and back;
- music, an agent out of tokens, a new theme, Caps Lock, airplane mode,
  stay awake, do not disturb, night light, the screen being recorded;
- you coming back after a while, and you still there at two in the
  morning.

Click him and he [runs](#his-run). Right-click sends him to bed, or gets him
up. Drag him and he is carried by the scruff, to another monitor too: let
go and he falls, throw him at a side and he holds on to it. Everything
around him stays click-through.

### His run

An endless run along the bottom edge of the screen. Click him, wherever he is:
he gallops to the bottom left corner, where the score comes out under his feet
as an island and lifts him. He neighs up there, leaps off in slow motion and
is off; `Space` or another click skips ahead. Jump the fences, jump or duck
the birds, and catch the carrots for 25 points each.

You set his pace. Hold `Right` and he speeds up and moves up the screen, as
far as its middle: the points come quicker, and so does what is in his way,
with less of the course to see. Hold `Left` and he slows down and drops back.
Let go and he stays where he is, at that speed. The slowest and the fastest he
goes both rise for the first minute and a quarter. When he runs into something
he stands there panting, and then sleeps: `Space` while he pants, or a click
at any time, is another go.

| Key | |
| --- | --- |
| `Space`, `Up`, `W`, left button | Jump; a tap is a short hop |
| `Down`, `S`, right button | Duck; in the air, drop |
| `Right`, `D` | Faster, and up the screen |
| `Left`, `A` | Slower, and back |

He takes the keyboard as the run begins and gives it back once he has his
breath back, or sooner, at the first key that is not one of these, so your
typing goes nowhere else meanwhile. The buttons work anywhere along the bottom
edge, as high as he jumps; above that, clicks go to your windows as ever. The
run ends, and its score counts, when something else takes the keyboard, such
as the menu or the lock screen, or when an island comes out where he is
running. Your best score is kept in `~/.local/state/nooxshell/hoox-best`.

Scripts can tell him things too:

```bash
make && nooxshell react calm || nooxshell react lost "Oh no."
nooxshell react           # every mood he has
nooxshell react play      # his run, without the click
```

`companion_size`, `companion_coat`, `companion_edges` and `companion_talk`
in [`config.toml`](#configuration) set how big he is, his colour, where he
goes and whether he talks.

He is made to cost next to nothing. His poses are 57 KB of pictures drawn
beforehand, of which one is loaded at a time; his window is a band along
one edge, not the screen; and nothing runs between two of his frames.
Standing or asleep he takes about 0.2 % of one processor core, walking
about 2 %, and 2 MB of memory. A run takes about 10 % for as long as it lasts,
and nothing of it is loaded otherwise. Under a fullscreen window he is gone,
and once you have been away for a quarter of an hour he holds still.

## Rain

The screensaver is a calm matrix rain on a fogged window. The wallpaper mists
over, and drops of letters run down it, Ethiopic among them. Each letter a drop
leaves behind loses its colour and turns into a clear window of its own shape,
which mists over again. It comes on when Omarchy's screensaver would; a key, a
click or the mouse closes it. `omarchy-launch-screensaver force` shows it now.

The lock screen can have the same rain, with a big clock cut out of the mist:

```bash
nooxshell rain-lock on    # and off, or status
```

It stays Omarchy's own lock screen, copied to a plugin with a small patch, and
is rebuilt after each Omarchy update. If an update changes too much for the
patch, Omarchy's plain lock screen comes back by itself. If you already use a
lock screen plugin of your own, `rain-lock on` leaves it alone and says which
one to disable first.

## Managing the shell

```bash
nooxshell version         # installed version, branch and commit (also --version)
nooxshell status          # instance, theme and skin, IPC health, available targets
nooxshell doctor [--fix]  # check for stray instances, stale files and theme problems
nooxshell start | stop | restart
nooxshell ping            # does the shell answer over IPC
nooxshell log [-f] [-n N] # this shell's log; -f follows
nooxshell toggle <module> # menu, wifi, bluetooth, agents, time, audio, battery, brightness,
                          # wallpaper, theme, notifications, cursor, xray, notif,
                          # mic, awake, fnlock, airplane, nightlight, keys, hoox,
                          # and any plugin that is on
nooxshell plugin [list]   # the plugins; also enable <id>, disable <id>, check [id]
nooxshell react <mood>    # have Hoox take something that way; no mood lists them
nooxshell rain-lock on|off # the rain on the lock screen
nooxshell update          # pull the newest revision and restart
nooxshell switch [edition] # main or nightly; alone, lists them
nooxshell uninstall       # remove the shell and restore the stock desktop
nooxshell help
```

Two Quickshell instances are always running: the stock Omarchy shell at
`/usr/share/omarchy/shell` and the islands at `~/.config/quickshell`. The
CLI scopes every operation to the islands instance with `qs --path`.

If every panel appears twice, once in the live theme colors and once in the
default palette, a stray instance is running. `nooxshell doctor`
identifies it and `nooxshell doctor --fix` stops it.

### Editions

nooxshell comes in two, each a branch of this repository:

| | |
| --- | --- |
| `main` | the released shell (the branch `master`) |
| `nightly` | what is coming next |

```bash
nooxshell switch                  # which there are, and which this is
nooxshell switch nightly          # install it
nooxshell switch nightly --theme  # and the shell's themes, as install.sh --theme does
nooxshell switch main             # back to the release
```

It gets the newest revision, runs its installer and takes away the files only
the edition before had. Your `config.toml` and your Omarchy theme stay, unless
you ask for the themes. In a clone of your own it changes the branch, brings it
forward if it only lags behind, and keeps your uncommitted edits; if they are
in the way, it says so and changes nothing. The rain is taken off the lock
screen on the way to an edition that does not have it.

`wolayta` was an edition too, before a theme could carry the look. It is a
[theme](#skins) now. An install of that edition made with the one-line
installer moves to `nightly` at its next `nooxshell update`.

## Configuration

`~/.config/quickshell/config.toml` holds the user settings. Edits apply
live as soon as the file is saved.

```toml
rounding = 20                # corner radius in px for the islands, their scoops and the windows (0-20)
gaps = 4                     # px between windows and to the screen edge, and the islands' border (2-12, even)
active_opacity = 0.87        # how see-through the focused window is (0.3-1, 1 is solid)
inactive_opacity = 0.87      # the same for the other windows
two_column_app_grid = true   # the apps menu two to a line; false for a single list
hide_delay = 3.5             # seconds an island stays after popping up on its own (0.5-60)
bounce = 0.45                # how far an island swings past its place as it comes out or resizes (0-1, 0 for none)
repel = 0.5                  # how far the windows around an island are shoved as it moves (0-1, 0 for none and no screen shader)
window_springs = true        # windows ride a quick spring as they open, close and push each other; false keeps Omarchy's animations
wobble = 0.5                 # how much a window gives, like jelly, as it is moved or pushed (0-1, 0 for none)
workspace_hide_factor = 0.43 # the workspace bar's wait as a fraction of hide_delay (0-1, or 0-100 as %)
key_sound_volume = 80        # loudness of the key sounds on the built-in speaker (0-100)
companion_size = 47          # how tall Hoox stands, in px (40-280; 94 is twice as big)
companion_coat = "theme"     # his colour: the theme's brand colour, "#c06a3a", chestnut, emerald, midnight, grape, palomino or dapple
companion_edges = "all"      # the edges he goes to: any of bottom, left, right, top
companion_talk = true        # his speech bubbles
hover_open = true            # rest the pointer on an island's edge to open it; false turns it off
primary_monitor = "DP-1"     # where Wi-Fi, Bluetooth and notifications open (`hyprctl monitors`); unset: the first
```

Hyprland's window rounding, gaps and opacity follow these values, so set
them here rather than in `looknfeel.lua`. A theme with a [skin](#skins) can
give the windows a rounding of their own, and a line round each; `rounding`
is then the islands' alone. The see-through windows are what
let the blurred, grainy wallpaper show behind them, as behind the islands;
Omarchy's own per-app opacity (terminals, Glassy windows) multiplies on
top, so its Opaque window mode no longer makes windows solid: set both
opacities to 1 for that. An odd `gaps` rounds down to the even
number below it, so the gap between two windows splits evenly. Reinstalling keeps your copy;
a key missing from it keeps its default.

## Layout

```
install.sh / uninstall.sh     one-click installer and rollback
manifest.json                 declarative deployment manifest
config.toml                   user settings (rounding, gaps, app grid, hide delays, hover)
shell.qml                     the root: mounts every island
islands/                      one file per island (and the key sounds, and Hoox)
rain/                         the rain: screensaver, and what the lock screen gets
components/                   shared pieces: monitor targeting, scoops, the picker grid, hover strips
services/                     the theme, the skin, the toggle state, reminders, popout coordination, plugins
api/                          what a plugin is written against
plugins/                      the plugins that come with the shell
models/                       plain JavaScript the islands use
dev/                          the scoop geometry test panel
bin/nooxshell                 management CLI
bin/                          helpers the islands run (pickers, audio outputs, cursor tracker)
hypr/                         Hyprland bindings, layer rules, autostart
shims/                        command interceptors for ~/.local/bin
system/                       the one system file, added on Dells only
decorations/                  vector assets, and Hoox's poses
theme/wolayta/                the Omarchy theme that brings the Wolayta look
src/                          what the prebuilt helper, Hoox's poses and Wolayta's wallpapers are made from
sounds/                       key and lock sounds
fonts/                        NooxFont and Hibur Mono, with their licenses
docs/                         how to make a skin and a plugin, the distribution plan, the release plan, the README screenshots and the logo
```

## Fonts

The shell's typeface is **NooxFont**, the display face cut from the
Nooxshell wordmark: every glyph is a rounded block with bites taken out of
it, on the grid of the Nooxshell icon. Every island title and readout is
set in it.

It ships in [`fonts/`](fonts) and the installer puts it in
`~/.local/share/fonts/nooxshell/` (see [Install](#install) for opting
out); the uninstaller removes it. Without it the titles use the system
font and everything still works. `nooxshell doctor` reports which one is
in use.

NooxFont was made by Noox, for Nooxshell first, and is free for anyone to
use: it is licensed under the
[SIL Open Font License 1.1](fonts/OFL.txt). You may use it in anything,
embed it, modify it and share it; you may not sell the font on its own.

The Ethiopic letters in the rain are set in **Hibur Mono** by the
[Hibur Mono project](https://github.com/typehabesha/HiburMono), under the same
[license](fonts/HiburMono-OFL.txt).

## Documentation

- [docs/skins.md](docs/skins.md) — how to make a skin for a theme
- [docs/plugins.md](docs/plugins.md) — how to use plugins, and how to make one
- [docs/one_click_installable_shell_plan.md](docs/one_click_installable_shell_plan.md) — distribution plan and the verified facts behind it
- [QUICKSHELL_ARCHITECTURE.md](QUICKSHELL_ARCHITECTURE.md) — how the shell works internally
