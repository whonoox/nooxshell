# Changelog

Notable changes to nooxshell. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/); the version is the
one in `manifest.json`.

## [Unreleased]

### Added

- Plugins. A folder in `~/.config/nooxshell/plugins` adds a button and a panel
  to the top-right corner, or a part to the opened clock, without a change to
  the shell; an update leaves it alone. The plugin says what is shown, and the
  shell does the rest: the window, its motion, the look, the keyboard, the key
  and `nooxshell toggle <id>`. `nooxshell plugin` lists them, switches them on
  and off and says what is wrong with one; none runs until it is switched on.
  Their settings are in `~/.config/nooxshell/plugins.toml`. A key a plugin
  suggests is only bound when nothing else has it.
  [docs/plugins.md](docs/plugins.md) says how to make one.
- A calendar plugin, which comes with the shell switched off
  (`nooxshell plugin enable calendar`): the month under the date in the opened
  clock, with the days of the Ethiopian calendar if you like.
- Skins. How the shell is drawn can come with the Omarchy theme now, as its
  colors do: a theme may carry a `nooxshell.toml` beside its `colors.toml`
  that chooses the corners (round or stepped), a hem on open panels, the
  dividers, how a chosen row is marked, the empty part of the meters, the
  windows' corners and border, and what the opened clock says. Setting a
  theme changes the look in the running shell, open islands included, and
  the windows with it. A theme without the file, Omarchy's or custom, wears
  nooxshell's own look, which is drawn as it was, to the pixel. The file is
  settings and no code. [docs/skins.md](docs/skins.md) says how to make one.
- `theme/wolayta`, an Omarchy theme drawn like a dunguza, the red, yellow
  and black cloth of Wolayta, with nine woven wallpapers. The opened clock
  names the day in Wolaytta and gives the date in the Ethiopian calendar.
  Install it with `--theme` and set it like any theme:
  `omarchy theme set wolayta`.
- `nooxshell status` names the current theme and says whose skin the shell
  wears with it.
- The reminder input takes a time of day as well as minutes. `44`, `1h 30m`
  and `in 20 minutes` count from now; `1:45 PM`, `1pm`, `13:45` and `at 5`
  are the next time the clock shows that, and without AM or PM the nearer of
  the two. The message step says which was understood. A reminder for a time
  goes off on the minute, and straight after waking if the machine slept
  through it.
- `nooxshell switch main|nightly` installs another edition of the
  shell, and `nooxshell switch` lists them. It keeps `config.toml` and the
  Omarchy theme (`--theme` installs the shell's own), removes what only the
  edition before installed, and stays available on a release that is older
  than it.
- Rain. The screensaver is a calm matrix rain on a fogged window: the letters
  a drop leaves behind turn into clear windows of their own shape and mist over
  again. `nooxshell rain-lock on` puts it on Omarchy's lock screen too, with a
  big 12-hour clock cut out of the mist and the date below it.
- Hoox, a companion: a small horse in big glasses who lives on the
  screen edges, in the theme's brand colour. He walks, gallops, goes round the corners and up the
  sides, works at his laptop and sleeps, and he reacts to what happens:
  the battery, notifications, reminders, the processor and the memory,
  the network, music, agents out of tokens, a new theme, the toggles, you
  coming back. The islands are ground to him: one that comes out under
  him throws him into the air. Right-click to send him to bed, drag to
  carry him, to another monitor too, or throw him.

  Click him and he gallops to the bottom left corner, neighs on top of the
  score, an island of its own, leaps off it in slow motion and runs: an
  endless run along the bottom edge, with fences to jump, birds to duck,
  carrots to catch and a best score that is kept. Space or Up jumps, Down
  ducks, Right spurs him on, up to the middle of the screen, and Left
  reins him in. When he runs into something he is spent, and sleeps; Space
  while he pants, or another click, is another go. `nooxshell react play`
  starts it too.

  `Super+Alt+H` (shortcut name `companionToggle`), the horse in the
  toggle island or `nooxshell toggle hoox` turns him on and off. He is off
  until you turn him on. `nooxshell react <mood> [words]` lets a script tell
  him something. `companion_size`, `companion_coat`, `companion_edges`
  and `companion_talk` in `config.toml` are his; an existing
  `config.toml` is not rewritten by an update and gets the defaults.

  He starts no process but the one that dyes his coat when the colour
  changes, has no window under a fullscreen one, and takes about 0.2 % of
  one core standing or asleep and 2 % walking.
- The windows around an island give way as it moves. They are not moved
  (an island still lies over what it covers), but the screen next to its
  edge is shoved away as it comes out or grows, by up to about 18 pixels
  for a whole panel and less for a pill, gives in almost at once, and is
  back in place as the island settles. Once the island has left, the
  screen is drawn in after it for a moment. Every island in a
  full-screen window does it: time, workspaces, Wi-Fi, Bluetooth,
  agents, volume, brightness, battery, the toggles, the notifications,
  the menu as it opens and closes, and the three hover pickers.

  It is live. Hyprland bends the frame itself, with a screen shader
  (`components/repel.frag`) that the shell has it put on as an island
  sets off and take off when the windows are back, about half a second
  later. A video next to the island goes on playing while it is shoved,
  and a workspace can change under it. Nothing is captured: no
  screencast is announced, and a window marked `no_screen_share` is
  shoved like any other.
- The windows move like the islands. In a tiled layout a window that
  opens or closes pushes the others, and they used to slide to their new
  places on an ease and stop. They now ride the islands' spring: a
  pushed window swings a little past its place and settles (about 3% of
  the way it travels at the default `bounce`), and a layout that changes
  again mid-flight bends the motion instead of restarting it. A window
  that opens pops up to its size, and one that closes pops back the same
  way. On top of that a window gives like jelly as it is moved, pushed or
  resized. All of it is quicker than the islands: a window looks settled
  about 220 ms after it set off, so several opened in a row do not seem
  to wait for one another.

  Both are Hyprland's own, from 0.57 on: a curve of type `spring` for
  the `windows`, `windowsIn` and `windowsOut` animations (with `fadeIn`
  and `fadeOut` timed to go with them), and `decoration:wobble`. The
  shell sets them from `config.toml`: `window_springs` (default `true`;
  `false` keeps Omarchy's window animations), `bounce`, which the
  islands already had, and `wobble` (0-1, default 0.5; 0 turns it off).
  An existing `config.toml` is not rewritten by an update and gets the
  defaults; add the lines to change them. On an older Hyprland nothing
  is set.
- `repel` in `config.toml` (0-1, default 0.5) sets how far the shove
  goes; 0 turns it off. An existing `config.toml` is not rewritten by an
  update, so add the line to change it.

  What it costs: for that half second Hyprland makes one more pass over
  each frame and draws every frame whole (`debug:damage_tracking` 1), as
  an island's window, being the whole screen, already has it do. At rest
  there is no screen shader at all. If you set a `screen_shader` of your
  own, it is left alone and nothing is shoved: Hyprland has room for one.

### Changed

- `install.sh --theme` installs the shell's two themes, Nooxnpaints and
  Wolayta, whichever is missing, and makes Nooxnpaints current unless one of
  the two already is. The prompt asks for both. One that is installed is
  left as it is, with one exception, on every install: a Wolayta theme from
  before there were skins gets the `nooxshell.toml` it lacks.
  `manifest.json` lists them under `themes`, where it had one `theme`.
- The shell does less work while something moves. An island's outline is
  one path, made once a frame, where it was nine shapes (eight of them
  hidden) and a rebuild for every point in them that moved. What is
  drawn is the same, to the pixel.
- Moving the focus to another monitor no longer stops the shell. The
  eight islands that follow the focus were torn down and built again on
  the monitor it went to, a good part of a frame just as the workspaces
  bar was to slide in. Each is now one window that goes from screen to
  screen. An island on its way out finishes on the screen it was on.
- The menu and the workspaces bar share one scan of the app icons. Each
  made its own, and the bar made one more a second after every window
  that opened, reading some eight thousand lines on the thread that
  draws. There is now one at the start, one when the app list changes,
  and one when a window opens whose app has no icon; its list is about
  a thousand lines, read in one piece.
- The workspaces bar draws its pills and icons again only when they
  change. A workspace switch did it three times in its first fifth of a
  second. An icon that is still loading leaves its place empty rather
  than showing the stand-in for a moment.
- The wallpaper and theme pickers open in about half the time. A grid
  card used to load the whole picture behind it (a 5K background, a
  full-screen preview), Qt decodes those one at a time, and the grid
  waited for them: most of a second for 28 themes, every time. A card
  now shows a card-size copy, kept in `~/.cache/nooxshell/thumbnails`
  and made in the background the first time a picture is seen, so no
  open waits for it; the shell also looks for missing ones shortly after
  it starts and after a theme change. The grid loads the still it opens
  out of first, then the cards in view, and the rest as it comes out.
  Needs `vipsthumbnail` or ImageMagick, as the JPEG-XL support already
  did; without either the cards load the pictures as before.
- The pointer in the pickers' grid selects without scrolling. Selecting
  a card used to scroll it to the middle, which slid the next card under
  the pointer, which selected that one, and so on to the end of the
  list. The card under the pointer is now selected where it is. The grid
  scrolls for the pointer at the screen's left and right edges, slowly
  where a card peeks in and faster towards the edge itself, and for the
  wheel (a column a notch) or two fingers on a touchpad. The arrow keys
  work as before, and bring the selection back to the middle; a pointer
  resting on a card no longer takes it back from them.
- Resting the pointer on the middle of the bottom edge no longer opens
  the whole Omarchy menu, which took the keyboard and a third of the
  screen for a pointer that had only stopped there. It opens a picker
  like the network corner's instead, a row of four glyphs: Omarchy's
  mark for the menu (`Super+Space`), a grid for the menu at Apps
  (`Super+Alt+Space`), a picture for the wallpaper picker
  (`Super+Ctrl+Space`) and a palette for the theme picker
  (`Super+Shift+Ctrl+Space`). A click does what that shortcut does, and
  the shortcuts are as they were. The picker stays away while any of the
  four is up.
- Every bar is as deep as the side ones. The islands on the top and
  bottom edges (time, workspaces, Wi-Fi, Bluetooth, agents, the toggles'
  two arms, the corner and menu pickers) were 39 px deep and the volume,
  brightness and battery islands 48 px wide; all are 48 now, at the
  default gaps, and grow with the gaps together.
- One plate under the pointer, in every bar. It is the one the volume
  and brightness picker had: 34 px square, rounded as the meters' ends
  are, 5 px clear of the island's inside on both sides and at its ends,
  the screen's edge included. The corner and menu pickers' plates filled
  their button to the island's edge and into its curve, and the toggles
  had none.
- The Wi-Fi and Bluetooth glyphs are the size of the shell's other
  icons: 17 px across with a 2 px line, where they were 21 px with a
  3 px line and stood a third taller than the agents' robot beside them
  in the corner. They are that size in their own islands too.
- The time island offers the reminder to a pointer. Brought out by
  resting on the top edge, or once the pointer comes onto it, it shows
  the alarm beside the time, and a click on the alarm opens the reminder
  input, as `Super+Ctrl+R` does. The alarm is clickable whenever it
  shows (with a reminder pending, too), except while a reminder is going
  off, when a click anywhere puts that away as before.
- The time island stays while the pointer is on it, as the battery's
  and the workspace bar do, and goes `hide_delay` after the pointer
  leaves. It used to go from under the pointer.
- An island's window no longer takes Hyprland's own layer fade as it
  maps (`no_anim` on the islands' layer rule). The island comes out of
  the screen edge by itself; faded in by the compositor as well, it was
  see-through for its first tenth of a second.
- Islands grow out of the screen edge instead of sliding in. The edge
  swells where an island comes out, shallow and at four fifths of the
  island's width, then deepens into the island, and the content fades in
  once there is a body to hold it. An island in a corner stays against
  its corner; one in the middle of an edge narrows at both ends. Going
  away is the same in reverse. Every island does it: time, workspaces,
  Wi-Fi, Bluetooth, agents, volume, brightness, battery, the toggles,
  the menu, the notifications and the hover pickers.
- Islands bounce. Coming out, and growing (the Wi-Fi panel opening, the
  time island showing the date, the battery's profiles), an island
  swings a little past its size, once, and settles. Shrinking and going
  away it lands without passing its size, so it is never smaller than
  what it holds. The motion keeps its speed when it is interrupted, so
  opening an island that is still closing bends it back instead of
  restarting it. It takes about as long to arrive as the old slide did.
- The content stays inside the outline throughout: it shows only once
  the outline has its full breadth and its own corners.
- `bounce` in `config.toml` (0-1, default 0.45) sets how far the swing
  goes; 0 turns it off and keeps the morph. An existing `config.toml` is
  not rewritten by an update, so add the line to change it.
- An island closed while it is expanded (Wi-Fi, Bluetooth, volume) goes
  back into the edge in one motion. It used to shrink to its small size
  first and leave after that.

### Fixed

- `nooxshell update` in a clone with uncommitted edits works with
  `pull.rebase` set in git, and keeps the edits.
- An island no longer stays on screen for good after the focus goes to
  another monitor with the pointer on it. The volume, workspaces and
  toggles islands waited for a pointer that had left with their window;
  time and battery had a guard of their own. All of them now share one.

### Removed

- Wolayta as an edition. It was a branch of its own, picked with
  `nooxshell switch wolayta`; it is a theme now. That command says how to
  get it, and `nooxshell update` moves an install made from the branch with
  the one-line installer to `nightly`. The branch itself points at
  `nightly`, for the installs that follow it.
  `window_rounding`, `window_border`, `day_names` and `ethiopian_date`, which
  that edition read from `config.toml`, are the theme's to set and are
  ignored there.

## [1.1.0] — 2026-12-10

Everything since 1.0.4: the features that were on `nightly`, and the work
on top of them.

### Added

- Updates clean up after themselves. Files an earlier version installed
  and this one no longer ships are listed in the manifest
  (`retiredFiles`). The installer backs each one up, removes it, and
  removes any directory it leaves empty. `nooxshell doctor` reports any
  still there, and `nooxshell doctor --fix` removes them. `uninstall.sh`
  removes them too, along with every empty directory under
  `~/.config/quickshell` and the font directory.
- Notification history. `Super+Shift+Alt+,` (Omarchy's "Open
  notification history", a no-op until now) brings back the last six
  notifications, each labelled with the time it arrived, or says there
  are none. The session keeps the last 20. `Esc`, or a click anywhere off
  the list, closes all of it, as with the other panels.
- Missed while Do Not Disturb. When DND goes off, one toast says how many
  notifications it held back and from whom; its Show button lists them.
- Power profile switch. A second `Super+Ctrl+P`, or a click on the
  battery meter, opens a column of the power profiles power-profiles-daemon
  offers (power saver, balanced, performance where there is one); a click
  switches profile; so do `↑`/`↓` and `Enter`, and `Esc` or a click
  anywhere off the island closes it. The
  `batteryBar` IPC target gains `expand`.
- Clickable workspace pills. A click on a workspace's circle in the
  workspace bar switches to it; the bar stays while the pointer is on it.
- Hover to open. Resting the pointer on the screen edge where an island
  comes out opens it as its shortcut would: the workspace bar (top-left
  corner), the time (top centre), the battery (right edge), every toggle
  (bottom-left corner), the Omarchy menu (bottom centre) and the
  notification history (bottom-right corner). The middle of the left edge,
  which volume and brightness share, opens a picker with a glyph for each;
  a click opens that island as `Super+Ctrl+A` or `Super+Ctrl+D` does. The strips
  are 2 px deep, on every monitor, under fullscreen windows and Omarchy's
  bar, and open nothing for a pointer that only passes by (200 ms).
  `hover_open = false` in `config.toml` turns it off.
- The network corner. Resting the pointer on the top-right corner, which
  Wi-Fi and Bluetooth share, opens a small island with both glyphs,
  coloured by whether each radio is on; a click expands that island as
  its shortcut's second press does. The `wifiBar` and `bluetoothBar`
  `expand` calls now share that one function with it.
- Agents. `Super+Ctrl+I`, or a robot added to the top-right corner's
  picker, opens an island listing every AI agent with usage limits
  (Claude, Codex, Gemini, Cursor, …): its plan, and per limit window a
  meter, the share used as a percentage, and the time until it resets.
  A model's own allowance (Claude's Fable weekly) has a meter of its own.
  It reads the usage records Omarchy's agents panel uses, and refreshes
  them once when they are over five minutes old. `Super+Ctrl+I` was
  Omarchy's idle toggle, which the shell had unbound (stay awake is
  `Super+Alt+I`). The `agentsBar` IPC target and `nooxshell toggle agents`
  are new.
- Choose the primary monitor. `primary_monitor = "DP-1"` in `config.toml`
  (a name from `hyprctl monitors`) moves Wi-Fi, Bluetooth, the network
  corner and the notifications to that monitor, live. Unset, or a monitor
  that is not connected, keeps the first one, as before.
- Tile groups. On a workspace with three or more tiled windows, a dot
  sits on each split. Hover or click a dot to pick the windows on both
  sides of it; `Super+Shift+Arrows` moves the picked group one step, and
  dragging a dot onto a window or another dot trades the two.
- Key sounds. `Super+Alt+K`, or the keyboard button on the toggles
  island, plays a switch sound on every key press and release, on the
  laptop's built-in speaker only; with them on, locking the screen plays
  a lock click. `key_sound_volume` in `config.toml` sets how loud.
- Every output device on the volume island. `Super+Ctrl+A`, or a click on
  the meter, shows a column per device: `←`/`→` pick one, `↑`/`↓` set its
  level, `Enter` switches the output to it. The mute key opens the island
  instead of the stock OSD.
- Reminders. `Super+Ctrl+R` opens a reminder input under the time; the
  time island rings when one goes off and lists the pending ones when
  expanded.
- Emoji picker. `Super+Ctrl+E`, or `omarchy menu emoji`, opens the menu
  as an emoji picker: type to search, `Enter` types it into the focused
  window.
- The toggles island shows more, and all at once. `Super+Ctrl+O` shows
  every toggle, as an L in the bottom-left corner; a toggle changed from
  the keyboard shows on its own. New on it: Caps Lock, the Fn lock on
  laptops where it can be read (Dell, Lenovo IdeaPad), and the input
  language (`Super+Alt+.` switches it).
- NooxFont, the shell's own typeface, ships with it and sets every island
  title and readout. The shell restarts when the system font changes.
- One selection style for every island. In the Wi-Fi and Bluetooth lists
  the row is the action: `Enter` or a click connects or disconnects.
- New Wi-Fi and Bluetooth glyphs. The Wi-Fi glyph warns when the network
  has no internet, and shows the down and up rates when expanded; the
  Bluetooth glyph is the connected device's battery meter.
- The X-Ray cursor takes the real cursor's shape.
- Notifications draw icon-only action buttons for apps that ask for them
  (the `action-icons` hint), and Do Not Disturb also mutes the sounds
  apps play for notifications.
- `nooxshell --version`. `nooxshell update` follows the branch the shell
  was installed from.

### Fixed

**The menu and Omarchy's commands**

- `omarchy menu keybindings`, `clipboard`, `file`, `share`, `timezone`,
  `region-formats` and `plugin` work again. The shell's `omarchy` wrapper
  sent them to its menu, which rejected them as unknown verbs. They now
  reach Omarchy's own commands.
- `omarchy menu images` opens Omarchy's image picker instead of failing
  with "No such file".
- Multi-select prompts work. Omarchy's input-method setup, and anything
  else that calls `omarchy-menu-select … -- --multiple`, got a
  single-choice list before. The rows now toggle (✓ or ○), and an Apply
  row returns the picked values. When the caller asks for it
  (`--on-change`), each toggle takes effect at once.
- A script waiting on `omarchy-menu-select` or `omarchy-menu-input` is
  answered (as cancelled) when the menu is opened for something else, for
  example with Super+Space. Before, the script hung for ten minutes.
- Running a menu action by its route while the menu is closed
  (`omarchy menu toggle <action>`) no longer swallows your next click.
- When the islands shell is not running, `omarchy-menu-select` hands its
  width and height to Omarchy's own picker correctly. Before, they could
  show up as two extra rows.
- The apps grid hides the apps Omarchy hides (`NoDisplay`, `Hidden`,
  `OnlyShowIn`/`NotShowIn` entries such as btop or the Electron runtimes),
  as the stock launcher does. Some entries you saw before are gone for
  that reason.

**Wi-Fi and Bluetooth**

- The DNS buttons on the expanded Wi-Fi island change the system DNS.
  They use `omarchy-dns`, as Omarchy's own network panel does, so you may
  be asked for your password. Before, they only moved the highlight. The
  highlight now shows the provider the system really uses, read each time
  the island opens.
- A Wi-Fi or Bluetooth connection no longer closes the menu or the other
  network island. Its glance shows next to the menu, and is skipped while
  the other network panel is open in that corner.
- A failed Wi-Fi join asks for a password only for a protected network,
  and only while the island is open. Before, an open network asked too,
  and a closed island could take the keyboard out of sight.
- The DNS, QR code and speed-test buttons no longer leave a process
  object behind on every press.
- Hovering the OK and Cancel buttons of the Wi-Fi password prompt moves
  the selection, as it does everywhere else.
- Bluetooth favourites (press `f` on a device) show their star. The list
  was saved but never read back correctly.
- A Bluetooth scan started over IPC while the island is closed stops
  after a minute instead of running until something else stops it.
- Closing the Bluetooth island cancels a rename in progress, so it does
  not come back on the next open.

**Islands and HUDs**

- Every island is drawn above a fullscreen window. On the Top layer a
  pinned island, such as a critical battery, was covered by any
  fullscreen app.
- The islands draw their border at the `gaps` width, so they keep the
  windows' spacing.
- The brightness HUD stays while the pointer is on it. Scrolling the
  wheel on it used to hide it under the pointer.
- The brightness HUD follows focus to another monitor instead of
  vanishing.
- Pressing Super+Ctrl+T while the reminder input is open (Super+Ctrl+R)
  closes the input and frees the keyboard.
- The microphone and airplane toggles keep following the system after
  PipeWire or the rfkill service restarts. Before, they froze until the
  next shell restart.
- Night light is read again whenever the whole toggles island is shown
  (Super+Ctrl+O), so a change made outside the shell shows.
- Notifications received under Do Not Disturb no longer stay in memory
  for the rest of the session.
- A critical battery's island lets go when you plug in. It stays on
  screen while the battery drains at 20% or less; plugged in, it could
  stay for good, when the charger was reported in one order rather than
  the other. It now leaves after the usual wait either way.
- The battery's colours change with its number. They were decided on the
  unrounded charge, so the island could read 20 and not be red yet, or 25
  and not be gold yet.
- The charging bolt is red again while the charge is still at 20% or
  less; that bolt had become unreachable.
- A notification body that writes `&` as `&amp;` (Telegram does) shows
  `&`, not `&amp;`; the same goes for `&lt;`, `&quot;`, `&#39;` and the
  like. Bold, italic and underlined text stops where the sender closes it
  instead of running on to the end, and a `<` that starts no tag
  (`5 < 6 > 4`) stays in the text.

**Wallpaper and theme pickers**

- Escape closes a picker at any moment, including while it is still
  loading. A scan that has not answered after 30 seconds closes the
  picker, so it can no longer hold the keyboard with nothing on screen.
- When applying a wallpaper or theme fails, the picker zooms back out to
  the grid with your choice still selected. Before, it zoomed into a
  background that never arrived.

### Changed

- The placeholder behind a picker card that is still loading follows the
  Omarchy theme instead of a fixed dark blue. The battery's low and
  critical colours stay gold and red in every theme (a theme may define
  its red and orange as shades of its accent); they are now the theme
  tokens `caution` and `danger`, which the agents island's meters use too.
- The README lists every bound key (Super+Ctrl+D, Super+Alt+N/M/C/I/L,
  the airplane key) and every `nooxshell` command. The architecture notes
  and the shims README match the code again.
- Caps Lock is now bound in Hyprland, without taking the key: the
  module's new `M.listen_bindings` sends the new global shortcut
  `quickshell:capsLockChanged` on each press, and the toggles island
  reads the Caps Lock light then. These bindings are added without
  unbinding the key, so a Caps Lock binding of your own keeps working.
- The menu keeps the list of installed packages in
  `$XDG_RUNTIME_DIR/nooxshell/menu-packages` and lists them again only
  after pacman installs or removes something.
- The shell's files are organised in directories: `islands/`,
  `components/`, `services/`, `models/` and `dev/`. Only `shell.qml` and
  `config.toml` stay at the top of `~/.config/quickshell`. The update
  removes the 37 old top-level copies, after backing them up in
  `~/.local/state/nooxshell/backups/<date-time>/`. If you edited one of
  them by hand, your edit is in that backup, not in the new file.
- Eight icons that nothing used are no longer installed, and an update
  removes the installed copies.

**For contributors** (no change on screen)

- `services/Theme.qml` has tokens for values the islands repeated:
  `durationXs`/`Sm`/`Md`/`Lg`/`Xl` (120, 150, 180, 220, 250 ms),
  `tint(colour, alpha)`, `scrim(alpha)`, `hairline` and `cardEdge`. Use
  them rather than the literals.
- The battery, time, Wi-Fi and Bluetooth islands toggle through one
  `toggle()` that both the IPC call and the shortcut use.
- The wallpaper and theme pickers' IPC handler and apply process live in
  `components/GridPicker.qml` (`ipcTarget`, `runApply()`). The IPC targets and their
  functions are unchanged.
- Every island reaches `bin/` through `Quickshell.shellPath`, never
  `$HOME/.config/quickshell`.
- Code that nothing called is gone: unused Wi-Fi, Bluetooth, battery,
  notification and toggle helpers, and the menu's fuzzy search, which
  only ever received an empty query. No IPC function was removed.
- The qmllint warnings that pointed at real code are fixed: two ids in
  `services/Theme.qml` that shadowed properties, the key-sound shortcuts'
  delegate, a url comparison in the toggles island, a key constant in
  the Wi-Fi island that does not exist (`Qt.Key_s`), and the selection
  halo's radius lookup.
- The layout's rules (CLAUDE.md, "QML conventions"): a file reaches
  another directory with `import qs.<dir>`, never a relative directory
  import; JS with `import "../models/X.js"`; icons, sounds and helpers
  with `Quickshell.shellPath(…)`. A moved or dropped file's old dest goes
  into `retiredFiles` in the same commit.
- Plain `qmllint` no longer resolves anything behind `import qs.<dir>`.
  CLAUDE.md's `lint_cats` lints a copy with the `qmldir` files Quickshell
  synthesizes, which is the check to compare before and after an edit.

### Performance

Less work while nothing is happening. Before these changes the islands
shell woke about ten times as often as Omarchy's own shell (33 against
3.2 context switches a second on the test machine).

- **Toggles island.** The Caps Lock light was read 5 times a second;
  now it is read when the key is pressed, with a check every 5 s as a
  safety net. On IdeaPads the Fn lock is read without starting `cat`
  every second. Without a Caps Lock light, the shell looks for one once
  a minute instead of every 5 s. An input-language reader that exits at
  once is no longer restarted every 5 s forever.
- **Tile dots.** The window-geometry check slows to every 5 s after ten
  checks with nothing moved, and returns to every second on any Hyprland
  event or when the pointer is over a dot. A mouse resize can take up
  to 5 s to move the dots.
- **Workspaces bar.** A window whose app has no icon no longer rescans
  every icon theme once a second. While the bar is hidden, a burst of
  window events causes one refresh instead of three per event.
- **Volume HUD.** A burst of audio events runs one probe. There is no
  poll while the event stream is running, and a failing event stream is
  restarted less and less often, up to once a minute.
- **Menu.** Opening the menu reuses the installed-package list (288 ms
  down to 15 ms on the test machine) and the icon index (rescanned after
  five minutes, or when the app list changes).
- **Notifications.** Each toast runs one timer instead of a tick every
  50 ms. Adwaita's icons are listed when a notification first needs
  them, not at every start.
- **Wi-Fi island.** `omarchy-network-band` no longer runs every 1.5 s
  while the island is expanded. Nothing showed its answer.
- **Key sounds.** The lock-sound watcher looks for a restarted Omarchy
  shell every 30 s instead of every 5 s, so after that shell restarts,
  the lock click can be missing for up to half a minute.
- **Volume and brightness keys** start one `qs` process each instead of
  two.
- **Pickers.** Closing the wallpaper or theme picker frees its
  thumbnails and its full-screen image.
