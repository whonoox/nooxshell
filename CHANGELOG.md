# Changelog

Notable changes to nooxshell. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/); the version is the
one in `manifest.json`.

## [Unreleased]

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

**Wallpaper and theme pickers**

- Escape closes a picker at any moment, including while it is still
  loading. A scan that has not answered after 30 seconds closes the
  picker, so it can no longer hold the keyboard with nothing on screen.
- When applying a wallpaper or theme fails, the picker zooms back out to
  the grid with your choice still selected. Before, it zoomed into a
  background that never arrived.

### Changed

- The battery pill's critical and low colours, and the placeholder
  behind a picker card that is still loading, follow the Omarchy theme
  instead of fixed red, orange and dark blue.
- The README lists every bound key (Super+Ctrl+D, Super+Alt+N/M/C/I/L,
  the airplane key) and every `nooxshell` command. The architecture notes
  and the shims README match the code again.
