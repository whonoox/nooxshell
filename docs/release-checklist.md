# Release checklist: `blitz/next`

The manual test for the work on `blitz/next`, written to take about
twenty minutes on the live desktop. It grows with each pass of
[the release plan](release-plan.md). Stop at the first failure, keep
`nooxshell log -n 200`, and note the step number.

**Built so far:**

- pass 1, the P0 rows (every ticked P0 row; P0-18 and P0-19 were not
  ticked);
- pass 2, every P1 row (idle cost) and the ticked P2 rows (refactor):
  P2-01, P2-03, P2-04, P2-07, P2-10 and P2-11 (P2-05 came later, below);
- pass 3, the directory move: P3-01 (`retiredFiles`), P2-02 (eight
  unused icons, which needed P3-01), P3-02 (root-relative asset paths),
  the three move commits P3-03 to P3-05, and P3-06 (docs);
- pass 4, the ticked P4 rows: P4-01 (notification history), P4-03 (the
  power-profile switch), P4-08 (clickable workspace pills), P4-06 (hover
  to open) and P4-07 (the network corner), then the release commit,
  `chore(release): 1.1.0`. P4-02 and P4-04 were not ticked;
- after your first test of 1.1.0: the history closes at once on Esc or a
  click off it (10.1.9–10.1.12), a body's `&amp;` shows as `&` (10.1.13),
  the left edge opens a volume/brightness picker (10.4.5–10.4.6a), and
  the battery profiles no longer hang outside the island, take the arrow
  keys, and hold the keyboard as the volume island does (10.2.11–10.2.17),
  and a low or critical battery is gold or red again, lets go when you
  plug in, and shows the red bolt (10.2.18–10.2.22);
- then two more plan rows: P2-05, one shared click-to-close overlay for
  the other monitors (8.7), and P4-05, `primary_monitor` (10.6);
- and a new island, P4-09: the agents' usage limits on `Super+Ctrl+I`
  and in the top-right corner (10.7).

`1.1.0` was released on 10 Dec 2026: `master` and `nightly` were
fast-forwarded to the same commit, tagged `v1.1.0`, and the GitHub release
carries the launch video the README links to. Not done before the tag, and
still worth running: the clean-user install, the update from 1.0.4, the
uninstall (the plan's release checklist, steps 4 to 7) and new
screenshots. `nightly` was not bumped to a pre-release version, at the
owner's request, so a nightly install reports `1.1.0` until the next
feature lands there.

**Pass 3 is the one change here that nothing could run before you do.**
Every check an agent can make passed (see "Static checks"), but the moved
layout first runs on your desktop in step 1. If step 9 fails, roll back
the move block (see "Roll back") and keep the log.

**Pass 4 is all new behaviour**, written down in section 10 one feature
at a time. Hover to open (10.4) adds invisible strips on the screen edges:
if one ever takes a click meant for a window, or opens an island you did
not want, set `hover_open = false` in `~/.config/quickshell/config.toml`
(it applies at once) and note the edge and the step.

## 1. Install this branch (2 min)

```bash
cd ~/Projects/quickshell
git switch blitz/next
git log --oneline -1          # the newest commit of this pass, or later
nooxshell doctor | grep stale # before installing: see below
./install.sh --yes --skip-deps --no-theme
```

Before the install, `doctor` prints `stale: not checked: the install is
behind …/manifest.json (37 of its files missing)`. That is the guard
working: the checkout already has the new layout, the installed shell
still runs the old one, and `doctor --fix` must not delete it.

- Install from this clone. `NOOXSHELL_REPO_REF=blitz/next` does not work:
  it fetches from GitHub, and this branch is not pushed.
- `fonts/NooxFont-Regular.ttf` is modified in this tree, so the install
  copies that working copy of the font, and `nooxshell version` reports
  the commit as `<sha>-dirty`. Both are expected.
- The installer restarts the shell at the end (`post_install`: `hyprctl
  reload`, `nooxshell restart`). The reload is what brings in the new
  Caps Lock binding (step 7.1).
- **Stale files.** This install moves 37 files out of the top of
  `~/.config/quickshell` and drops 8 icons. The installer copies the new
  layout first, then removes the 45 old paths (`retiredFiles`) after
  backing them up in `~/.local/state/nooxshell/backups/<date-time>/`,
  and removes any directory left empty. Expect the line "Removed 45
  files an earlier version installed". Afterwards `doctor` lists any
  that are left (`stale:`), and `nooxshell doctor --fix` removes them.
- **Between the copy and the restart** the running shell can see both
  layouts and try to reload a half-new tree. Error lines in
  `nooxshell log` from before the installer's restart are expected and
  harmless; only the lines after the last start count (step 2.4).

**Expected:** the summary has "Removed 45 files an earlier version
installed" and ends with "All manifest entries verified" (it now also
checks that no retired file is left).

## 2. Start (1 min)

| # | Do | Expected |
| --- | --- | --- |
| 2.1 | `nooxshell version` | `1.1.0 (blitz/next, <sha>-dirty)`, with the sha from step 1 |
| 2.2 | `nooxshell status` | IPC responding |
| 2.3 | `qs -p ~/.config/quickshell ipc show \| grep -c '^target '` | `14` |
| 2.4 | `nooxshell log -n 200` | no `is not a type`, `ReferenceError`, `TypeError` or `Cannot assign` after the last start |

## 3. Menu and Omarchy commands (2 min)

| # | Do | Expected | Row |
| --- | --- | --- | --- |
| 3.1 | `omarchy menu keybindings` | Omarchy's keybindings list opens | P0-02 |
| 3.2 | `omarchy menu toggle system` | this shell's menu opens on System; run it again and it closes | P0-02 |
| 3.3 | `omarchy menu images` | Omarchy's image picker opens; no "No such file" error | P0-01 |
| 3.4 | Super+Alt+Space, then type `btop` | no btop row in the apps grid (Omarchy hides it); ordinary apps are all there | P0-03 |
| 3.5 | In a terminal: `omarchy-menu-input "x"; echo "exit=$?"`. While the prompt shows, press Super+Space | the menu replaces the prompt and the terminal prints `exit=1` at once | P0-04 |
| 3.6 | `omarchy-menu-select Pick a b c -- --multiple --selected b` | an Apply row reading "1 selected" above rows ○ a, ✓ b, ○ c. Enter on `a` turns it ✓ and Apply reads "2 selected"; Enter on Apply prints `["a","b"]` | P0-05 |
| 3.7 | `omarchy-menu-select Pick a b -- --multiple --on-change '["notify-send","changed"]'`, toggle `a` | no Apply row; a toast "changed" with body `["a"]`; the ✓ stays. Escape exits 1 | P0-05 |
| 3.8 | `omarchy menu toggle system.about` with the menu closed, then click a window at once | the About window opens; the click reaches the window, and no menu flashes | P0-23 |

## 4. Wi-Fi and Bluetooth (3 min)

| # | Do | Expected | Row |
| --- | --- | --- | --- |
| 4.1 | Super+Ctrl+W twice | the expanded panel; the lit DNS button matches what `omarchy-dns` prints (none lit for AliDNS or Custom) | P0-13 |
| 4.2 | Click another DNS button (accept the password prompt), then `omarchy-dns` | the button stays lit and `omarchy-dns` names it. Repeat with the button you started on to put it back. Cancelling the prompt puts the highlight back | P0-13 |
| 4.3 | Click the QR and speed-test buttons | each opens its card, as before | P0-12 |
| 4.4 | Open a protected network you do not know, type anything, hover OK then Cancel | the selection plate moves to each button as the pointer enters it; Cancel closes the prompt | P0-25 |
| 4.5 | Super+Space to open the menu, then in another terminal `nmcli connection up id "<your SSID>"` (start it with `sleep 5;` in front if the menu has the keyboard) | the menu stays open; the Wi-Fi glance appears beside it | P0-10 |
| 4.6 | Super+Ctrl+B twice, `f` on a device, then `nooxshell restart` and open it again | the star shows, and is still there after the restart | P0-07 |
| 4.7 | On a device, `e` to rename, click outside, Super+Ctrl+B twice | no rename row | P0-09 |
| 4.8 | Island closed: `qs -p ~/.config/quickshell ipc call bluetoothBar scan`, then `bluetoothctl show \| grep Discovering` now and after 70 s | `yes`, then `no` | P0-08 |

## 5. HUDs, time, toggles, notifications (2 min)

| # | Do | Expected | Row |
| --- | --- | --- | --- |
| 5.1 | Brightness key, then scroll the wheel on the pill and leave the pointer there for 10 s | the pill stays; it slides away a few seconds after the pointer leaves | P0-14 |
| 5.2 | Two monitors only: Super+Ctrl+D, then move focus to the other monitor within 3 s | the HUD shows on the newly focused monitor | P0-15 |
| 5.3 | Super+Ctrl+R, then Super+Ctrl+T, then type in a terminal | the island shows the date, the reminder input is gone, and the terminal gets the keys | P0-16 |
| 5.4 | `systemctl --user restart pipewire-pulse`, wait 5 s, Super+Alt+M twice | the toggles island shows the mic muted, then live, matching `pactl get-source-mute @DEFAULT_SOURCE@` | P0-21 |
| 5.5 | `omarchy-toggle-nightlight`, then Super+Ctrl+O | the night-light toggle matches the screen; run it again to put it back | P0-21 |
| 5.6 | Super+Alt+N (DND on), `for i in 1 2 3; do notify-send "dnd $i"; done`, Super+Alt+N (off), `notify-send -A ok=OK test body` | no toast while DND is on; afterwards the toast shows with its button, pauses on hover and expires after you leave | P0-17 |

## 6. Pickers and colours (1 min)

| # | Do | Expected | Row |
| --- | --- | --- | --- |
| 6.1 | Super+Ctrl+Space and press Escape at once, before the grid appears | the picker never appears, and the keyboard works straight away | P0-20 |
| 6.2 | Super+Ctrl+Space, arrows, Escape | it zooms back into the wallpaper it opened on, as before | P0-20 |
| 6.2a | Open each picker twice (Super+Ctrl+Space, Esc; Super+Shift+Ctrl+Space, Esc; and again) | the second time each grid starts to pull back within about a quarter of a second of the key, cards already drawn, and is usable in about half a second. `ls ~/.cache/nooxshell/thumbnails \| grep -c '^card-'` is the number of themes plus the current theme's backgrounds, or more | |
| 6.2b | Theme picker: move the pointer over the three whole columns, card to card | the card under the pointer is selected each time and the grid does not move at all; with the pointer between two cards the last one stays selected | |
| 6.2c | Move the pointer onto the card that peeks in at the right, then on to the screen's edge; then back to the middle; then to the left edge | the grid slides along, slowly on the card and faster at the edge, the selection staying with the pointer, and stops the moment the pointer is back in the middle; it never jumps and stops by itself at either end | |
| 6.2d | Turn the wheel over the grid; on a touchpad, two fingers sideways or up and down | a column a notch, gliding; the touchpad moves the grid with the fingers. The card under the pointer is selected | |
| 6.2e | Rest the pointer on a card and press Right three times | the selection goes three columns on and the grid follows it; the pointer does not take the selection back until it is moved | |
| 6.2f | Click a card that is not selected yet; and open again, click beside the cards | the first applies that card; the second cancels, as Esc does | |
| 6.2g | Put a new picture in the current theme's backgrounds, open the wallpaper picker at once, close it, open it again | it has a card both times (the first shows the picture itself, the second its copy), and a `card-…` file for it is in the cache | |
| 6.3 | Super+Shift+Ctrl+Space, pick a theme | it applies and every island changes colour, as before | P0-20 |
| 6.4 | Laptops: Super+Ctrl+P | the pill looks as before at normal charge. Low and critical charge are gold and red in every theme (see 10.2.18–10.2.22, when you next run low) | P0-24 |

## 7. Idle cost (pass 2, 4 min)

| # | Do | Expected | Row |
| --- | --- | --- | --- |
| 7.1 | `hyprctl binds \| grep -c 'Caps Lock state'`, then press Caps Lock twice in a terminal, typing a letter after each press | `1`; the toggles island pops with Caps Lock on, then off, within a moment of each press, and the letters come out upper case, then lower case (the binding does not take the key) | P1-01 |
| 7.2 | IdeaPads only: Fn+Esc | the toggles island pops with the new Fn-lock state | P1-02 |
| 7.3 | With the bar hidden, open and close a window on another workspace, then switch to it (Super+<number>) | the workspaces bar shows the right icons on its first frame | P1-06 |
| 7.4 | `ghostty --class=noox.noicon &`, wait 10 s, then `pgrep -af 'find .*icons'` | no output (a window with no icon no longer rescans every second). Close the window | P1-05 |
| 7.5 | `wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+`, then `5%-` | the volume HUD shows each new level | P1-07 |
| 7.6 | The volume and brightness keys, a few presses each | the HUD follows every press | P1-12 |
| 7.7 | Super+Space, Escape, Super+Space again. Then `ls $XDG_RUNTIME_DIR/nooxshell/` | the second open is quicker; the menu's ✓ marks match the system; the listing shows `menu-packages` | P1-08 |
| 7.8 | `notify-send hover test`, keep the pointer on the toast for 15 s, then move it away | the toast stays while hovered and goes one full display time after the pointer leaves | P1-09 |
| 7.9 | `notify-send -h boolean:action-icons:true -A edit-copy=Copy icons test` | the button shows the copy icon, not the word | P1-09 |
| 7.10 | Super+Ctrl+W twice, wait 10 s, then `pgrep -af omarchy-network-band` | the rates and ping keep updating; `pgrep` prints nothing | P1-10 |
| 7.11 | Three tiled windows on one workspace, wait 15 s, then drag a split with the mouse | the tile dots follow within 5 s, or within a second with the pointer over a dot | P1-04 |
| 7.12 | Super+Alt+K (key sounds on), type a little, lock (Super+Ctrl+L) and unlock, Super+Alt+K (off) | clicks while typing, and the lock click | P1-11, P2-11 |
| 7.13 | Super+Ctrl+Space, Escape, Super+Ctrl+Space again | the grid looks the same the second time | P1-14 |
| 7.14 | Close everything you opened, wait 30 s, then run the commands below | the difference divided by 10 is well under 10 (it was about 33 before pass 2) | P1 |
| 7.15 | `ps --ppid $pid -o args=` three times, a few seconds apart | the same list each time (long-lived readers only): no `cat`, `find` or `awk` | P1 |

For 7.14 (the first line finds the islands shell, not the stock one):

```bash
pid=$(qs list -p ~/.config/quickshell | awk '/Process ID:/ {print $3; exit}')
grep ^voluntary /proc/$pid/status; sleep 10; grep ^voluntary /proc/$pid/status
```

## 8. Refactors (pass 2, 2 min)

These change no behaviour; each step checks that nothing moved.

| # | Do | Expected | Row |
| --- | --- | --- | --- |
| 8.1 | `qs -p ~/.config/quickshell ipc show \| awk '/^target /{t=$2} /^  function/{n[t]++} END{print n["wallpaperPicker"], n["themePicker"]}'` | `12 12` | P2-07 |
| 8.2 | Super+Ctrl+Space, pick another wallpaper; Super+Shift+Ctrl+Space, pick another theme, then put both back | each applies and the grid steps aside, as in 6.2 and 6.3 | P2-07 |
| 8.3 | Press Super+Ctrl+P, Super+Ctrl+T, Super+Ctrl+W and Super+Ctrl+B three times each; then run `nooxshell toggle battery` (and `time`, `wifi`, `bluetooth`) the same way | glance, then expanded, then closed (the battery pill only shows and hides), the same by key and by command | P2-04 |
| 8.4 | Look over the islands, the menu, a confirm dialog, the pickers and the X-Ray cursor | the colours, fades and borders are as before | P2-03 |
| 8.5 | Super+Alt+C twice | the X-Ray cursor starts and stops | P2-10 |
| 8.6 | Super+Ctrl+W twice, then `s` | a rescan starts | P2-11 |
| 8.7 | For each of Wi-Fi (Super+Ctrl+W twice), Bluetooth (Super+Ctrl+B twice), volume (Super+Ctrl+A), the battery profiles (Super+Ctrl+P twice) and the history (Super+Shift+Alt+,): run `sleep 4; hyprctl layers \| grep -o '[a-z]*-panel-twin-dismiss' \| sort \| uniq -c`, open the island within the 4 s and leave it open until the command prints, then close it | one monitor: prints nothing each time. Second monitor: that island's name once, and a click on the second monitor closes it | P2-05 |

## 9. The new layout (pass 3, 4 min)

Each step checks something only a running shell can show: that
Quickshell resolves `qs.services`, `qs.components`, `qs.islands` and
`qs.dev`, that each singleton exists once, that the islands load their
JS from `models/`, and that icons and sounds load from root-relative
paths.

| # | Do | Expected | Row |
| --- | --- | --- | --- |
| 9.1 | `ls ~/.config/quickshell` and `ls ~/.config/quickshell/*.qml` | `bin components config.toml decorations dev islands models services shell.qml sounds`; the only `.qml` is `shell.qml` | P3-01, P3-05 |
| 9.2 | `nooxshell doctor \| grep stale` | `stale:    none` | P3-01 |
| 9.3 | `ls ~/.local/state/nooxshell/backups/$(ls -t ~/.local/state/nooxshell/backups \| head -1)/files/.config/quickshell` | the old top-level files (`WifiBar.qml`, `Theme.qml`, …) and `decorations/` with the 8 icons | P3-01 |
| 9.4 | `nooxshell log -n 300` | after the last start: no `is not a type`, `is not installed`, `module "qs.`, `ReferenceError`, `TypeError`, `Cannot assign`, or `No such file` for a path under `~/.config/quickshell` | P3-03 to P3-05 |
| 9.5 | `qs -p ~/.config/quickshell ipc show \| grep '^target ' \| sort \| uniq -d` | no output (no target registered twice), and step 2.3 still prints `14` | P3-03 |
| 9.6 | `pid=$(qs list -p ~/.config/quickshell \| awk '/Process ID:/ {print $3; exit}'); ps --ppid $pid -o args= \| grep -c 'pactl subscribe'` with key sounds off | `2` (the volume HUD's and ToggleState's). `3` means ToggleState was created twice | P3-03 |
| 9.7 | Super+Ctrl+W twice, then Super+Ctrl+B twice | the Wi-Fi panel closes as the Bluetooth one opens (one PopoutCoordinator) | P3-03 |
| 9.8 | Super+Shift+Ctrl+Space, pick another theme, then put it back | every island changes colour (one Theme) | P3-03 |
| 9.9 | Super+Ctrl+O; Super+Ctrl+W twice; Super+Ctrl+P (laptops) | every toggle icon; the QR, gauge and lock icons; the battery lightning | P3-02 |
| 9.10 | Super+Ctrl+R, type `1`, Enter, type `test`, Enter, then wait a minute | the alarm icon shows beside the time, and rings with "test" | P3-02 |
| 9.11 | Super+Alt+K, type, lock (Super+Ctrl+L) and unlock, Super+Alt+K | key clicks and the lock click | P3-02, P3-05 |
| 9.12 | Super+Space, type a few letters; `notify-send layout test`; Super+Ctrl+B twice; three tiled windows; Super+Alt+C twice | menu rows and icons, a toast, the device list, tile dots, the X-Ray cursor (each loads one of the seven JS models) | P3-05 |
| 9.13 | Super+Ctrl+Space, Escape | the wallpaper grid opens and closes | P3-04 |

## 10. Features (pass 4)

Each feature's steps come straight after it is built; run them in order.

### 10.1 Notification history (P4-01)

`notify-send` on its own sends as the app `notify-send`, which is not
recorded (as in Omarchy's own service), so these steps name an app with
`-a`.

| # | Do | Expected |
| --- | --- | --- |
| 10.1.1 | `notify-send -a test "history one"`, wait for it to go; `notify-send -a test "history two"` and right-click it away; then Super+Shift+Alt+, | both come back, "history two" on top, each labelled `TEST · <time it arrived>` |
| 10.1.2 | Super+Shift+Alt+, again while they show | the same two, not four |
| 10.1.3 | Click one of them | it goes; nothing else happens (there is no `test` window to focus) |
| 10.1.4 | Super+Alt+N (DND on), `for i in 1 2 3; do notify-send -a app$i "held $i"; done`, Super+Alt+N (off) | nothing while DND is on; then one toast: `DO NOT DISTURB`, "3 notifications arrived while it was on", "From app3, app2 and 1 other", and a Show button |
| 10.1.5 | Click Show | "held 3", "held 2", "held 1", each labelled `APP<n> · <time> · DND` |
| 10.1.6 | DND on, `notify-send -a late "held later"`, DND off, let the offer go, then Super+Shift+Alt+, | "held later" is in the list, marked DND |
| 10.1.7 | `nooxshell restart`, then Super+Shift+Alt+, | "No recent notifications" (the history lasts one session) |
| 10.1.8 | `notify-send -A ok=OK test body`, click OK | a live toast still shows its button and the click works, as in 5.6 |
| 10.1.9 | Super+Shift+Alt+, with several in the history, then Esc | the whole list slides away at once, and the keyboard is back in the window you were typing in |
| 10.1.10 | Super+Shift+Alt+, again, then click on a window or the desktop anywhere off the list | the list closes at once; that click does nothing else (as with the menu or Wi-Fi) |
| 10.1.11 | Second monitor (skip without one): Super+Shift+Alt+,, then click on the other monitor | the list closes |
| 10.1.12 | Without opening the history, `notify-send -a test "plain"`; while it shows, type in a terminal and click a window | the toast takes neither: typing and clicks reach the windows as before |
| 10.1.13 | `notify-send -a test "Entities" "Tom &amp; Jerry, <b>bold</b> then plain, 5 < 6 > 4, it&#39;s"` | the body reads `Tom & Jerry, bold then plain, 5 < 6 > 4, it's`, with only "bold" in bold; the same in the history (Super+Shift+Alt+,) |

### 10.2 Power profile (P4-03)

Needs a battery. Start with the battery island hidden and note
`powerprofilesctl get`.

| # | Do | Expected |
| --- | --- | --- |
| 10.2.1 | Super+Ctrl+P | the battery island slides in from the right edge, the meter only, as before |
| 10.2.2 | Super+Ctrl+P again | the island widens to the left: a column of profile buttons beside the meter (leaf, scales, and a speedometer if `powerprofilesctl list` shows `performance`), the current one filled in the brand color |
| 10.2.3 | Click each button in turn, running `powerprofilesctl get` after each | it prints `power-saver`, `balanced`, `performance` in turn; the filled button follows |
| 10.2.4 | `powerprofilesctl set balanced` in a terminal while the column shows | the balanced button fills within a second |
| 10.2.5 | Super+Ctrl+P a third time | the island slides away |
| 10.2.6 | Super+Ctrl+P, then click the meter; click it again | the first click opens the column, the second folds it back to the meter |
| 10.2.7 | Open the column, keep the pointer on the island for longer than the hide delay, then move it off | it stays while the pointer is on it, and hides about the hide delay after it leaves |
| 10.2.8 | Hover a button that is not the current one | a selection plate, and a hand cursor |
| 10.2.9 | `qs -p ~/.config/quickshell ipc show` | `batteryBar` lists `expand(): void` beside `open`, `toggle` and `close` |
| 10.2.10 | Critical battery (on battery at 20 % or less; skip if you cannot): Super+Ctrl+P twice | the first press opens the column beside the pinned meter, the second folds it; the meter never hides |
| 10.2.11 | Open the profiles and fold them again several times (click the meter), watching the island's left wall | the column slides out from under the wall as the island widens and back under it as it narrows; no button ever shows outside the island, not even half faded |
| 10.2.12 | Super+Ctrl+P twice, then ↑ and ↓ without touching the mouse | a selection plate starts on the current profile (a ring around its fill) and moves with the keys; it stops at the top and bottom buttons |
| 10.2.13 | Move it to another profile and press Enter; then `powerprofilesctl get` | the profiles fold back to the meter, the island hides after `hide_delay`, and `powerprofilesctl get` names the profile you picked |
| 10.2.14 | Open the profiles, hover a button, then press ↓ | the selection follows the pointer, then the key, from where the pointer left it |
| 10.2.15 | Open the profiles, press Esc | the whole island slides away and your typing goes back to the window you were in |
| 10.2.16 | Open the profiles, click on a terminal, then type | the click closes the island instead of reaching the terminal; the typing then goes to the terminal |
| 10.2.17 | Open the profiles with `Super+Ctrl+P` twice and press ↓ straight away, without touching the mouse | the selection moves at once: the island has the keyboard as soon as the profiles show |
| 10.2.18 | Next time the battery reads 25 to 21 on the battery: Super+Ctrl+P | the bottom bar is gold (not a shade of the theme), the three above it are dim, the number is in the brand color |
| 10.2.19 | When it reaches 20 on the battery | the island comes out on its own and stays; the bottom bar and the number are red; it turns red exactly when the number becomes 20 |
| 10.2.20 | While it is pinned: Super+Ctrl+P twice, then Esc | the profiles open and fold away; the meter stays |
| 10.2.21 | Plug in at 20 or less | a red bolt on a gold bottom bar, the number back in the brand color, and the island slides away after `hide_delay` (it used to be able to stay for good). Above 20 the bolt is the usual one |
| 10.2.22 | Unplug again at 20 or less | the island comes back and stays; no bolt |

### 10.3 Clickable workspace pills (P4-08)

Open windows on workspaces 1, 2 and 3, then go to workspace 1.

| # | Do | Expected |
| --- | --- | --- |
| 10.3.1 | Super+2, then put the pointer on the workspace bar before it hides | the bar stays as long as the pointer is on it, and hides about 1.5 s after it leaves |
| 10.3.2 | Super+1; with the bar showing, hover the circle for workspace 3 | a hand cursor and a selection plate around the circle |
| 10.3.3 | Press and hold on it, then release | while held, the circle shrinks a little and fills in the selection color; on release workspace 3 comes up and the bar shows it as the current one (its windows' icons) |
| 10.3.4 | Click each other circle in turn | each switches to its workspace; `hyprctl activeworkspace` agrees |
| 10.3.5 | Hover the current workspace's icons | no hand cursor, nothing on click |
| 10.3.6 | Second monitor (skip without one): click a circle on its bar | that workspace comes up wherever Hyprland keeps it, as Super+<n> would |
| 10.3.7 | Click just below the bar, on a window's title area | the window gets the click; only the bar itself takes clicks |

### 10.4 Hover to open (P4-06)

"Rest" means push the pointer against the edge and keep it still. Start
with every island closed. The install runs `hyprctl reload`, which loads
the new layer rule; if you skipped it, run it once.

| # | Do | Expected |
| --- | --- | --- |
| 10.4.1 | `hyprctl layers \| grep -c quickshell-hot-zone` | 7 per monitor (6 without a battery): one strip per island below; after P4-07, one more on the primary monitor, the network corner (10.5) |
| 10.4.2 | Rest on the top-left corner, first from the top edge, then (after it hides) from the left edge | the workspace bar comes out after about 0.2 s both times, and stays while the pointer is on it |
| 10.4.3 | Rest on the top edge, centre | the time island, as the first Super+Ctrl+T, with the alarm beside the time (10.5b); it stays while the pointer is on it and hides `hide_delay` after it leaves |
| 10.4.4 | Rest on the right edge, middle | the battery meter, as the first Super+Ctrl+P (skip without a battery: nothing opens) |
| 10.4.5 | Rest on the left edge, middle | after about 0.2 s a small column slides out of the edge: a speaker glyph (crossed out and grey if the output is muted) above a sun glyph; it stays while the pointer is on it and goes about 0.2 s after the pointer leaves it |
| 10.4.6 | Rest there again and click the speaker; then once more and click the sun | the speaker opens the volume island with every output device, as Super+Ctrl+A (arrows work, Esc closes it); the sun opens the brightness HUD, as Super+Ctrl+D |
| 10.4.6a | Press a volume or brightness key, and rest on the left edge while that HUD shows; mute the output with the mute key, then open the column | nothing opens while a HUD shows; muted, the speaker is crossed out and grey |
| 10.4.7 | Rest on the bottom-left corner | every toggle (the L), as Super+Ctrl+O |
| 10.4.7a | Hover each toggle in both arms | a plate with a ring under it, the same as the hover pickers' and the same size for every toggle (the language's letters a little wider), about 5 px clear of the island's edges; it does not grow with the icon, and the plates of two neighbours would not overlap. The last toggle of each arm is as far from the arm's end. Caps Lock, which is not a button, gets none |
| 10.4.7c | Change one toggle from the keyboard (night light, the mic) so the small island with that one icon comes up in the corner; then Super+Ctrl+O and watch it grow into the L and back | the small island's top-right corner is a plain quarter circle, as round as its other corners, not a kink; growing, the upright arm rises out of it without the outline crossing itself |
| 10.4.7b | Open the time, the workspace bar, Wi-Fi, Bluetooth and the agents one after another, and the volume island beside them | the top islands are all one depth, the depth the volume island is wide (48 px at the default gaps), with their content in the middle of it; nothing in them is cut off or off centre |
| 10.4.8 | Rest on the bottom edge, centre | the menu picker (10.5a), not the menu itself |
| 10.4.9 | Rest on the bottom-right corner with no toast showing | the notification history, as in 10.1.1 (or "No recent notifications") |
| 10.4.10 | Slide the pointer quickly along each edge and across every corner | nothing opens |
| 10.4.11 | Close an island while the pointer still rests on its edge (rest on the top edge, centre, then Super+Ctrl+T twice) | it does not come back until the pointer leaves the edge and returns |
| 10.4.12 | Click on a window right next to the screen edge (its border, its last row of text), and drag a window's edge to resize it | the window gets the click and the drag; only the outer 2 px of the screen belong to the strips |
| 10.4.13 | Fullscreen a window (Super+F), rest on each edge, click at the very edge; then a video in a browser, fullscreen | nothing opens, the window gets every click; leave fullscreen and hovering works again |
| 10.4.14 | `omarchy-toggle-bar` to show Omarchy's bar, then push the pointer to the top edge over its left end and its centre and click | the bar gets the click and nothing opens; `omarchy-toggle-bar` again to hide it |
| 10.4.15 | Second monitor (skip without one): rest on its edges | the same islands open, on that monitor |
| 10.4.16 | Set `hover_open = false` in `~/.config/quickshell/config.toml` and save | within a second, `hyprctl layers \| grep -c quickshell-hot-zone` prints 0 and no edge opens anything; set it back to `true` and they return |
| 10.4.17 | Keybinds and IPC: Super+Ctrl+T, P, A, O, Super+Space, `qs -p ~/.config/quickshell ipc show` | all as before; no new IPC target |
| 10.4.18 | Idle cost: note `ps -o rss=,nlwp= -p <pid>` (the pid from `nooxshell status`), set `hover_open = false`, wait 5 s, run it again | write both down; the difference is the strips' cost (a few MB, a few threads) |

### 10.5 Network corner (P4-07)

On the primary monitor (the first in `hyprctl monitors`), with both
islands closed.

| # | Do | Expected |
| --- | --- | --- |
| 10.5.1 | Rest on the top-right corner, from the top edge and (after it goes) from the right edge | after about 0.2 s a small island slides down in the corner: the Wi-Fi glyph in the corner, the Bluetooth glyph beside it; each in the brand color if that radio is on, grey if off |
| 10.5.2 | Move onto the island and hover each glyph | a hand cursor and a selection plate; the island stays while the pointer is on it. The plate is the volume and brightness picker's: the same size, about 5 px clear of the screen's top and right edges and of the island's border, and clear of the island's rounded end. The Wi-Fi and Bluetooth glyphs are the robot's size and in the middle of their plates, and are that size again in their own islands (Super+Ctrl+W, Super+Ctrl+B), each still where the picker showed it |
| 10.5.3 | Click the Wi-Fi glyph | the corner island slides away and the Wi-Fi controller expands, exactly as a second Super+Ctrl+W: arrows work, Esc closes it |
| 10.5.4 | Rest on the corner again, click the Bluetooth glyph | the Bluetooth controller expands, as a second Super+Ctrl+B |
| 10.5.5 | Open the corner island, then move the pointer away | it slides away about 0.2 s after the pointer leaves it |
| 10.5.6 | Rest on the far end of the corner's strip (right edge, about 100 px down) without touching the island | it opens and, never entered, goes after `hide_delay` |
| 10.5.7 | Open it, then press Super+Ctrl+W | the corner island goes and the Wi-Fi glance shows, as always |
| 10.5.8 | Open it, then switch Wi-Fi off and on (or reconnect) so the connection glance comes up | the corner island goes and the glance shows; they never overlap |
| 10.5.9 | `rfkill block bluetooth` (or Bluetooth off in its island), then open the corner; `rfkill unblock bluetooth` while it shows | the Bluetooth glyph is grey, and turns to the brand color while it shows |
| 10.5.10 | Second monitor (skip without one): rest on its top-right corner; then expand Wi-Fi from the primary corner and click on the second monitor | nothing opens on the second monitor; the click there closes Wi-Fi (its twin-dismiss window), and the corner island is not in the way |
| 10.5.11 | `hyprctl layers \| grep network-corner` while it shows; then look at its edge over a bright window | `network-corner-main` is listed, and its border is frosted like the other islands' |
| 10.5.12 | Super+Ctrl+W twice and Super+Ctrl+B twice; `qs -p ~/.config/quickshell ipc call wifiBar expand` | unchanged: glance, then controller; the IPC call expands Wi-Fi |

### 10.5a Menu picker

The bottom edge's hover picker, in place of the menu opening whole. Start
with the menu and both grid pickers closed.

| # | Do | Expected |
| --- | --- | --- |
| 10.5a.1 | Rest on the bottom edge, centre | after about 0.2 s a small island grows out of the edge, centred, with four glyphs in a row: Omarchy's mark, a grid, a picture, a palette, all in the brand color and all inside the outline. The menu does not open, and the keyboard stays with the window |
| 10.5a.2 | Hover each glyph | a hand cursor and a selection plate; the island stays while the pointer is on it and goes about 0.2 s after it leaves. The plate is the volume and brightness picker's: the same size, about 5 px clear of the border above and the screen's edge below, and the first and last clear of the island's top corners |
| 10.5a.3 | Click Omarchy's mark | the picker goes and the Omarchy menu opens at its root, as Super+Space: typing searches it, Esc closes it |
| 10.5a.4 | Rest again, click the grid | the menu opens at Apps, as Super+Alt+Space |
| 10.5a.5 | Rest again, click the picture; Esc; rest again, click the palette | the wallpaper picker, as Super+Ctrl+Space; then the theme picker, as Super+Shift+Ctrl+Space |
| 10.5a.6 | With the menu open (Super+Space), and then with a grid picker open, push the pointer to the bottom edge, centre | no picker; after closing, the pointer has to leave the edge and come back before it opens |
| 10.5a.7 | Open the picker, then press Super+Space | the picker goes and the menu opens; they never overlap |
| 10.5a.8 | Change theme (the palette, pick one) and open the picker again | Omarchy's mark and the other three take the new brand color |
| 10.5a.9 | `hyprctl layers \| grep menu-picker` while it shows; then look at its edge over a bright window | `menu-picker-main` is listed, and its border is frosted like the other islands' |
| 10.5a.10 | Second monitor (skip without one): rest on its bottom edge, centre, and click Omarchy's mark | the picker comes out on that monitor, and the menu opens where Super+Space would open it |
| 10.5a.11 | `fc-list \| grep -c omarchy.ttf` | 1: the mark comes from Omarchy's own icon font. Without it the first button would be an empty box |
| 10.5a.12 | Super+Space, Super+Alt+Space, Super+Ctrl+Space, Super+Shift+Ctrl+Space, Super+Ctrl+E; `qs -p ~/.config/quickshell ipc show` | all as before; no new IPC target |

### 10.5b The alarm on the time island

Start with no reminder pending (`omarchy reminder clear`) and the island
closed.

| # | Do | Expected |
| --- | --- | --- |
| 10.5b.1 | Super+Ctrl+T, pointer nowhere near | the time alone, centred, as before; it hides after `hide_delay` |
| 10.5b.2 | Rest on the top edge, centre | the island comes out with the alarm left of the time, the pair centred, the time already in its place (it does not slide sideways as the island grows) |
| 10.5b.3 | Hover the alarm; then the time | on the alarm: a hand cursor, and the alarm grows a little; off it, it is back to size |
| 10.5b.4 | Click the alarm | the reminder input opens beneath the time, exactly as Super+Ctrl+R: the alarm shakes once, typing goes to it, Esc or a click outside puts it away |
| 10.5b.5 | Again, and set one: `1`, Enter, `test`, Enter | the confirmation shows on the island; a minute later the reminder goes off, the alarm rings, and a click anywhere on the island (the alarm too) puts it away and opens nothing |
| 10.5b.5a | Again, with a time two minutes off as the clock shows it (`1:47 PM`), Enter, Enter | "At 1:47 PM" above the message; the reminder goes off as the clock turns 1:47:00 and says "It is 1:47 PM"; `omarchy reminder show` listed it until then |
| 10.5b.5b | `1h 30m`; `1:45` with 1:45 PM gone by; `25:00` | "In 90 minutes"; "At 1:45 AM tomorrow"; "Enter minutes or a time" and the field stays |
| 10.5b.6 | Super+Ctrl+T with the pointer away, then move the pointer onto the island | the island widens once, the alarm fades in and the time moves aside; moving on and off the island does not take it away again |
| 10.5b.7 | Keep the pointer on the island for longer than `hide_delay`, then move it off | it stays as long as the pointer is on it, and goes `hide_delay` after it leaves |
| 10.5b.8 | Let it go after 10.5b.6, then Super+Ctrl+T with the pointer away | the time alone again, no alarm, and no sideways slide as it comes out |
| 10.5b.9 | Click the time (not the alarm), with and without the alarm showing | the date shows, as before; with the date showing, a click on the alarm opens the reminder input in the small island |
| 10.5b.10 | With a reminder pending, Super+Ctrl+T and click the alarm | the reminder input opens (the alarm was there already; it is clickable now) |
| 10.5b.11 | Second monitor (skip without one): bring the island out, put the pointer on it, then focus the other monitor with the keyboard | the island moves to that monitor and hides after `hide_delay`; it is not held by the pointer it left |
| 10.5b.12 | Super+Ctrl+R, Super+Ctrl+T (three presses), the hourly glance (`qs -p ~/.config/quickshell ipc call timeBar hourlyGlance`) | all as before |

### 10.6 Primary monitor (P4-05)

`primary_monitor` in `~/.config/quickshell/config.toml`. An update keeps
your `config.toml`, so the key is not in it: add the line yourself.
`hyprctl monitors` names your monitors (this laptop alone: `eDP-1`).

| # | Do | Expected |
| --- | --- | --- |
| 10.6.1 | Without the key: Super+Ctrl+W, Super+Ctrl+B, `notify-send test` | each opens on the first monitor, as before |
| 10.6.2 | Add `primary_monitor = "DP-9"` (a monitor you do not have) and save; repeat 10.6.1 | the same as 10.6.1: an unknown name keeps the first monitor |
| 10.6.3 | Set it to your own monitor's name (`"eDP-1"` here) and save; repeat 10.6.1 and rest on the top-right corner | the same again, on that monitor |
| 10.6.4 | Second monitor (skip without one): set it to the second monitor's name and save, without restarting | within a second, Wi-Fi, Bluetooth, the network corner and new notifications use the second monitor; expand Wi-Fi there and click on the first: Wi-Fi closes |
| 10.6.5 | Second monitor: unplug the one it names | they move to the first monitor; plug it back and they return |
| 10.6.6 | Remove the line (or comment it out) and save | back to the first monitor |

### 10.7 Agents (P4-09)

Compare with Omarchy's own agents panel on the bar, which draws the same
records.

| # | Do | Expected |
| --- | --- | --- |
| 10.7.1 | Super+Ctrl+I | an island slides down from the top-right corner: "Agents", then a line per agent with limits (here Gemini, Claude, Cursor), each with its mark, name, plan, and a meter per window with its percentage and time to reset; the numbers match the stock panel's (its percentage is on hover) |
| 10.7.2 | Look under Claude's Weekly meter | a meter of its own for the Fable weekly allowance, named Fable, with its percentage and the same time to reset; Cursor likewise lists Auto models and Named models under Monthly |
| 10.7.3 | Look at the header's right corner | "updating" for a few seconds if the records were over 5 minutes old, then "just now"; otherwise how old they are |
| 10.7.4 | Press Esc; open it again and click anywhere off it | each closes it; then type: the keyboard is back where it was |
| 10.7.5 | Open it, then press Super+Ctrl+W | the agents island goes and the Wi-Fi glance shows; Super+Ctrl+I again closes Wi-Fi and brings the agents back |
| 10.7.6 | Rest on the top-right corner | three buttons: Wi-Fi, Bluetooth, and a robot; the robot opens the agents island |
| 10.7.7 | With it open, wait a minute | the times to reset count down; the island stays until closed |
| 10.7.8 | `nooxshell toggle agents`, twice; `qs -p ~/.config/quickshell ipc call agentsBar refresh` while it is open | opens, then closes; the refresh shows "updating", then "just now" |
| 10.7.9 | `hyprctl layers \| grep agents-panel` while it shows; look at its edge over a bright window | `agents-panel-main` is listed, and its border is frosted like the other islands' |
| 10.7.10 | Close it and wait 10 s; `pgrep -af omarchy-agent-usage` | nothing from the shell: no update runs while it is closed (the stock panel's own 15-minute refresh may show up) |
| 10.7.11 | `hyprctl binds \| grep -B1 -A4 agentsToggle` | Super+Ctrl+I is bound to `quickshell:agentsToggle`, and nothing else is on that key |

### 10.8 Liquid motion (after 1.1.0, on `nightly`)

No island slides any more: the screen edge swells into it, and it
bounces. None of this could be run before you do; the shapes were only
rendered off screen. If the bounce is too much or too little, set
`bounce` in `~/.config/quickshell/config.toml` (0 to 1, 0.45 unless set;
it applies when the file is saved) and note the value you settle on.

| # | Do | Expected |
| --- | --- | --- |
| 10.8.1 | Super+Ctrl+T, watching the top edge | the edge dips where the time comes out, at four fifths of the island's width, then deepens into it (it never closes to a point); it goes a few pixels too deep, thins a touch, and settles. The time fades in as it forms. No finished island slides down |
| 10.8.2 | Wait for it to hide | it sinks back into the edge without a bounce, the time fading first, and leaves a flat edge |
| 10.8.3 | Super+Ctrl+T twice (the date) and once more | growing to the date, the island swings slightly past its size, once, and settles; shrinking back it lands on its size without passing it |
| 10.8.3a | Open and close each island a few times, the menu and the expanded Wi-Fi and battery islands above all, watching the sides and corners | nothing of the content (a search field, a selected row, a meter) ever shows outside the outline, coming out, bouncing, resizing or leaving |
| 10.8.4 | Raise the volume, change the brightness, Super+Ctrl+P | each pill swells out of its side edge and bounces. The bounce is not cut off flat on its inner side (brightness is the one to look at) |
| 10.8.5 | Super+Ctrl+W, then again for the panel, then Esc | the glance swells out of the top edge by the corner; the panel grows from it with a small bounce; Esc sends the whole panel back into the edge in one motion, not shrink first and leave after |
| 10.8.6 | The same with Super+Ctrl+B, Super+Ctrl+A (volume, expanded) and Super+Ctrl+I | the same: one motion out, one back |
| 10.8.7 | Super+Alt+Space, then Esc | the menu swells up from the bottom edge, at four fifths of its width, and bounces by no more than about a finger's width; Esc sinks it |
| 10.8.7a | Close the menu with Esc and click a window at once | the click lands on the window: the menu takes no clicks on its way out |
| 10.8.8 | In the menu, go into a submenu with fewer rows and back | the card's height follows with a small bounce |
| 10.8.9 | `notify-send one`, then `notify-send two` while it shows | the tray swells out of the bottom-right corner; the second toast makes it grow with a bounce |
| 10.8.10 | Toggle the mic (the small toggle island), then Super+Ctrl+O for the full L | each arm thickens out of its own screen edge; the L, growing from the small island, lands a little past its size and settles |
| 10.8.11 | Rest on the top-right corner, on the left edge and on the bottom edge's centre, and keep the pointer still on the edge | the hover pickers swell out the same way, are not cut off as they bounce, and stay open under the resting pointer while they do |
| 10.8.12 | Switch workspace | the workspace bar swells out of the top-left corner |
| 10.8.13 | Super+Ctrl+T, and again at once while it is still coming out; then press it while it is going away | it turns round smoothly both times: no jump, no restart from the edge |
| 10.8.14 | Look closely at any island at rest, before and after | at rest it is exactly as it was in 1.1.0: same outline, same corners, same place |
| 10.8.15 | Set `bounce = 0` and save; open the time; then `bounce = 1` | at 0 it arrives without passing its place (the swell stays); at 1 it wobbles several times. Put it back |
| 10.8.16 | Move the pointer over an island as it bounces, and click through beside it | hover and clicks land on the island where it is drawn; nothing beside it is blocked |
| 10.8.17 | On a second monitor: move focus there while the volume or battery pill shows | the pill is on the new monitor in place (it does not replay its entrance) |
| 10.8.18 | Close each island and wait 5 s; `top -b -n1 \| grep -i quickshell` twice, a few seconds apart | the islands instance is idle: nothing keeps animating once an island has settled or gone |
| 10.8.19 | Super+Ctrl+T, then click the time so the day and date show; again with a reminder set, and with one going off | FRIDAY (the day), the date and the reminder lines are still from the first frame while the card grows and bounces around them: no jump of a pixel left and right as it settles. They are centred under the time once it has |

### 10.9 The windows give way (after 1.1.0, on `nightly`)

The screen around an island is shoved ahead of it as it comes out and
springs back as it settles. Hyprland does the bending, live: for the half
second a motion lasts it runs `components/repel.frag` as its screen
shader, which reads where the island is from a column of small cells the
island's window draws at the left screen edge. The shader has been
compiled against Hyprland's own vertex shader on this machine's driver,
and run over a rendered scene in a rig. **It has never run in Hyprland
itself**: whether the Lua switch works, whether the cells come through
Hyprland's frame with their exact colours, and which way up its texture
is are all first seen here. `repel` in `~/.config/quickshell/config.toml`
sets how far (0 to 1, 0.5 unless set, 0 for off; it applies when the file
is saved).

| # | Do | Expected |
| --- | --- | --- |
| 10.9.1 | With text right under the top edge (a terminal, a page), Super+Ctrl+T twice for the date | as the island lands, the lines below and beside it bulge away from its edge, a faint colour fringe on them, and ease back within half a second. The text right at the island's edge stays put; the push is strongest a finger's width out. Nothing black, nothing blank, no flash |
| 10.9.2 | If nothing bends at all: `hyprctl getoption decoration:screen_shader` while holding nothing, then again within a second of opening the time (`sleep 0.2` after the key) | empty at rest; the path of `repel.frag` while it moves. Empty both times means the Lua switch did not run (is the new `quickshell-islands.lua` installed and Hyprland reloaded?). The path, and still no bend, means the shader is on and did not find its cells: say so |
| 10.9.3 | `./bin/nooxshell log -n 80` and `hyprctl rollinglog \| tail -40` after a few motions | no QML warning from `Repel`, and no "Screen shader" error from Hyprland (it would also show as a red bar across the top of the screen) |
| 10.9.4 | Watch the left screen edge, a quarter of the way down, as an island opens | nothing. If a dotted coloured line two pixels wide flickers there, the cells are showing: the shader came on late or not at all |
| 10.9.5 | Play a video in a window next to an island and open the island; type in a terminal next to one as it opens | the video keeps playing and the typing keeps appearing while they are bent. Nothing freezes |
| 10.9.6 | Open the time and switch workspace while it is landing; switch workspaces fast with the workspace bar showing | the incoming workspace bends around the island as it slides. No patch of the old screen anywhere, ever |
| 10.9.7 | Watch an island's own body, border and text as it lands and bounces | the island is not bent, smeared or doubled at any point: only what is around it moves |
| 10.9.8 | Super+Alt+Space over two windows, then Esc | the menu shoves the windows above and beside it as it lands (the most of any island); as it sinks, the windows around it lean in after it and come back |
| 10.9.9 | With the menu open, type a few letters so the list changes length | the card resizes with no shove: the menu only does it opening and closing |
| 10.9.10 | The same look at Wi-Fi (Super+Ctrl+W, then the panel), the battery (Super+Ctrl+P), a notification, the toggles (Super+Ctrl+O), the volume and brightness keys | each shoves what is next to it, in proportion: a pill barely, a panel clearly. The L shoves along both its arms, and its rounded inner corner stays still |
| 10.9.11 | Open Wi-Fi and Bluetooth one after the other quickly, so one leaves as the other comes | both bend the screen at once, and it is back to normal when both are still |
| 10.9.12 | `hyprctl getoption decoration:screen_shader` and `hyprctl getoption debug:damage_tracking` five seconds after the last motion | empty, and 2: Hyprland is as it was. Also after `nooxshell restart` in the middle of a motion |
| 10.9.13 | While an island is open and still: move a window, play a video full screen, take a screenshot | all as before: at rest the shell has no part in Hyprland's rendering |
| 10.9.14 | Rest on the top-right corner, on the middle of the left edge and on the middle of the bottom edge, over a window each time; then move away | each hover picker shoves the screen around it as it comes out, like the island it stands in for, and draws it in a little as it goes; the picker is in the same place as before (the corner, half way down the left edge, the middle of the bottom), and a click beside it still reaches the window under it |
| 10.9.15 | Press a brightness key, wait for the pill to leave; then scroll on it while it is out; then click beside it | the pill is where it was, at the height of the volume pill. Scrolling still changes the brightness, and a click anywhere off the pill goes to the window under it |
| 10.9.16 | Open the time, the menu and Wi-Fi from hidden, watching each island's body as it appears | solid from its first frame, not frosted (the islands take no layer fade from Hyprland); `hyprctl layers \| grep -c namespace` still changes as islands come and go |
| 10.9.17 | Set `repel = 0` and save; open the time; repeat 10.9.2 | no shove, and the screen shader stays empty throughout. Then `repel = 1`: twice as far. Put it back |
| 10.9.18 | On a second monitor, if you have one, at a different scale | the bend is on the monitor the island is on, around the island, and the other monitor is untouched |
| 10.9.19 | With night light on (the toggle bar) | the bend is the same. If it stops with night light on, say so: the cells' colours are being changed before the shader reads them |
| 10.9.20 | Close every island, wait 5 s, `top -b -n1 \| grep -i quickshell` twice | idle, as in 10.8.18 |

### 10.10 The windows on springs (after 1.1.0, on `nightly`)

Written without having been seen: none of this could be run off the
desktop. The install's `hyprctl reload` loads it; `hyprctl configerrors`
must print nothing afterwards.

| # | Do | Expected |
| --- | --- | --- |
| 10.10.1 | `hyprctl animations \| grep -A3 -E 'name: (windows\|windowsIn\|windowsOut)$'`; `hyprctl getoption decoration:wobble:enabled`; `hyprctl getoption decoration:wobble:intensity` | `windows` names `nooxSpring` as its curve, `windowsIn` and `windowsOut` both `nooxPop` with `style: popin 80%`; wobble is on at `0.2` |
| 10.10.2 | On an empty workspace open a terminal, then a second, a third and a fourth | each new one pops up to its size, a little past it and back, and the windows it pushes swing a little past their new places (a finger's width at most for one pushed across half the screen) and settle; no window jumps, and none is left off its place |
| 10.10.3 | Close them one at a time | the closed one shrinks and fades the way it came, on the same spring, and the ones that take its room bounce once as they arrive |
| 10.10.4 | Open four or five as fast as you can press, then close them as fast | the motion bends to the new layout; nothing restarts from a standstill or stalls, and no window seems to wait for the one before it (a terminal takes its own 0.2-0.4 s to start) |
| 10.10.5 | Watch a pushed window's own picture, and its corners and its frosted back, as it moves; drag a floating window (Super+T, then Super+drag) and let go | it gives like jelly and is whole again within a quarter of a second; the blur and the rounded corners stay with the window. Say what does not (a square of blur left behind, a corner cut off): the wobble can be turned down or off |
| 10.10.6 | Swap two tiles, resize one from the keyboard, and move a tile group, with the keys you use for each | the same spring; a group arrives together |
| 10.10.7 | Fullscreen a window and leave fullscreen; switch workspaces | fullscreen does not wobble; the workspace change is as before |
| 10.10.8 | Open an island next to the windows while one of them is still settling | the island's shove (10.9) and the window's own spring do not fight: both come to rest |
| 10.10.9 | Set `bounce = 0` in `~/.config/quickshell/config.toml` and save; open a window | within a second the windows arrive without passing their places (and the islands likewise). `bounce = 1`: about twice the default swing. Put it back |
| 10.10.10 | Add `wobble = 0` and save; move a window | no jelly, `hyprctl getoption decoration:wobble:enabled` is `false`, the springs remain. `wobble = 1`: twice as much. Remove the line |
| 10.10.11 | Add `window_springs = false` and save | Hyprland reloads once, `hyprctl animations` shows `windows` on `easeOutQuint` and `windowsOut` on `linear` again, and windows move as they did before this pass. Set it to `true`: the springs are back without a reload |
| 10.10.12 | `hyprctl reload` | the springs and the wobble are still on afterwards (the module sets them as it loads) |
| 10.10.13 | A game or a video fullscreen for a minute; then `hyprctl configerrors` | no stutter that was not there before, and no config errors |

### 10.11 Hoox (after 1.1.0, on `nightly`)

| # | Do | Expected |
| --- | --- | --- |
| 10.11.1 | Restart the shell with no `~/.local/state/nooxshell/companion`; then `Super+Alt+H`, and wait a few seconds | no Hoox until the key; then he walks in from one end of the bottom edge and looks at you |
| 10.11.2 | Watch him for a few minutes (or click him, then leave him) | he strolls, looks around, sits, gallops and skids; no frame is missing or shimmers, and his feet are on the edge |
| 10.11.3 | `Super+Ctrl+Space` and the other bottom, top and side islands while he is where they come out | a shallow one throws him up and he lands on it, and falls when it goes; from behind a deep one he gallops out |
| 10.11.4 | Wait for him to go round a corner, or throw him at a side | he leaves the one edge whole and comes in on the next, feet to the edge; the bubble and the signs are upright |
| 10.11.5 | Right-click him; right-click again; middle-click | to bed; up again; nothing. A click next to him reaches the window there |
| 10.11.6 | Drag him about, let go; throw him at the right side; put him at the top | he hangs from the pointer, falls, sticks to the side, hangs from the top; he never shows twice |
| 10.11.6a | With two monitors, a window open on one: drag him from one to the other and let go; the same with a fullscreen window on the other | he is whole on the line between them, and falls, sticks and strolls where he was let go; with the fullscreen window he stays on his own monitor |
| 10.11.7 | `notify-send hi`, `notify-send -u critical hi`, Caps Lock, unplug and plug in the charger, play music, change the theme | he takes each his own way, and wears the new theme's brand colour |
| 10.11.8 | Rest the pointer on the bottom centre and the corners with him there | hover to open still works, and he is not in the way of its picker |
| 10.11.9 | Fullscreen a window on his monitor; leave it. Then maximize one | he is gone, `hyprctl layers \| grep companion` prints nothing, and he walks in again; he stays for a maximized one |
| 10.11.10 | With two monitors, work on the other for half a minute | he gallops off and comes in there |
| 10.11.11 | `Super+Alt+H` twice; `nooxshell toggle hoox` twice; restart the shell with him on, then with him off | off and on, with the horse on the toggles island; on stays on, off stays off |
| 10.11.12 | `nooxshell react`; `nooxshell react calm`; `nooxshell react lost "Oh no."` | the moods; he grins; he looks for it and says so |
| 10.11.13 | In `~/.config/quickshell/config.toml` add `companion_coat = "emerald"`, then `"chestnut"`, `companion_size = 94`, `companion_edges = "bottom"`, `companion_talk = false` | each applies on saving; remove the lines |
| 10.11.14 | `top -d 5 -p $(pgrep -f 'qs --no-duplicate' \| head -1)` with him on and asleep, and with him off | no difference to speak of |
| 10.11.15 | Click him in the middle of the bottom edge, then with him on each side and the top | he (drops and) gallops to the bottom left corner; the score comes out of it as an island does, the windows by it giving way, and lifts him; he neighs on top, leaps off in slow motion and runs as he lands. It shows the points and, by a trophy, the best score; what he has passed goes behind it. `Space` or a click on him while he neighs or flies gets on with it; until there is a best score he says what the keys do. A click a little higher than he jumps reaches the window there |
| 10.11.16 | Run with `Space` and `Down`, held and tapped, then with the mouse buttons on the band; type something as soon as he crashes | smooth at the screen's rate; the first letter ends his hold on the keyboard and the next ones reach the window behind |
| 10.11.16a | Crash, and press `Space` while he pants; crash again and leave the keyboard alone until he sleeps, then type; crash again and `Super+Space` at once | he is off again, neigh first, and no space reaches the window behind on the way; typing works from the first letter; the menu opens and has the keyboard |
| 10.11.17 | Let him run into a fence, and into a bird in mid-jump; click him while he lies there, and once he sleeps | he skids, is spent, says the score and sleeps, and the course and the score's island sink away; each click is another go, neigh first |
| 10.11.18 | In a run: a volume key; a notification; `Super+Space`; in another run, lock the screen | he runs on; he runs on; the run ends, the menu has the keyboard at once and he is spent; the same, and unlocking is as ever |
| 10.11.18a | In a run: hold `Right`; let go; hold `Left`; tap both by turns while he jumps | he speeds up and moves up to the middle of the screen and no further; he stays where he is, at that speed; he slows down and drops back to the start; smooth throughout, and the fences pass him evenly |
| 10.11.19 | `companion_size = 94` and `companion_edges = "right"`, and a run with each; `nooxshell react play` | the course is twice as big and nothing of a jump is cut off; he comes down for the run and goes home by himself; it starts |

### 10.12 Skins (after 1.1.0, on `nightly`)

How the shell is drawn comes with the Omarchy theme now
([skins.md](skins.md)). `omarchy theme set` in a terminal and the theme
picker tell the shell in different ways, so both are here. The pictures
were compared in a headless Hyprland; real windows, the blur, two monitors
and the hardware's islands (battery, brightness, Wi-Fi) are yours. "Your
look" below is nooxshell's own, as it was before this pass.

| # | Do | Expected |
| --- | --- | --- |
| 10.12.1 | `./install.sh --yes --skip-deps --theme` with `nooxnpaints` current; then `ls ~/.config/omarchy/themes/wolayta`; `nooxshell status` | nothing of either theme you had is replaced; `nooxshell.toml` is in Wolayta's folder; Nooxnpaints is still current, and the `theme:` line says it wears nooxshell's own skin |
| 10.12.2 | Open every island once | your look, as before: round corners, frosted edges, no line round the screen or the windows |
| 10.12.3 | `omarchy theme set wolayta` in a terminal, all islands closed | with the new colors and wallpaper: no line round the screen and no round corners to it, only the gap, square windows, a red line round the focused one. The first time, not at the second switch |
| 10.12.4 | Open every island | stairs for corners, notched controls, the same frosted edge as in your look, following the stairs, with no yellow line round any island, a hem on the open panels of the top and bottom edges that fits from corner to corner, climbs the stairs at the side of the screen, and has no content on it, stitches for dividers. Wi-Fi, Bluetooth and the menu: a bar at the left of the chosen row, and all its text to be read. The opened clock: the day in Wolaytta, two dates |
| 10.12.5 | `omarchy theme set nooxnpaints` | your look at once, nothing of the stairs, the square windows or the red border left |
| 10.12.6 | Open the clock (Super+Ctrl+T twice), open the battery (Super+Ctrl+P), and switch both ways from a terminal; the same with the Wi-Fi island expanded | each changes where it is: corners, border, hem and depth, with no content outside it at any time; it still closes |
| 10.12.7 | Super+Shift+Ctrl+Space, choose Wolayta; again, choose Nooxnpaints; again, and Esc | the picker opens in the look of the theme that is set, lists both, and lands on the wallpaper with the new look already there; Esc changes nothing |
| 10.12.8 | In Wolayta: `hyprctl reload`; then `hyprctl getoption decoration:rounding` and `general:border_size`. The same in Nooxnpaints | 0 and 2, and no flicker to round corners; `rounding` from `config.toml` and 0 |
| 10.12.9 | In Wolayta, change `rounding` in `~/.config/quickshell/config.toml` and save; change `gaps`; put both back | the islands' stairs get deeper or shallower and the windows stay square; the hem still fits from corner to corner; the frosted edge is as wide as the gap |
| 10.12.10 | One of Omarchy's own themes, light and dark, if any are installed; then a theme of yours that has no `nooxshell.toml` (after Wolayta each time) | your look in their colors |
| 10.12.11 | `mkdir -p ~/.config/omarchy/themes/mixed`, copy the `colors.toml` and `preview.png` of a theme you know into it and write `hem = "checks"` and `window_rounding = 8` to its `nooxshell.toml`; `omarchy theme set mixed` | round islands with a hem on the open panels, and the screen's round corners; windows at 8, no border. A nonsense value (`hem = "rope"`) and the theme set again: no hem. Delete the folder afterwards |
| 10.12.12 | With two monitors, in Wolayta: look at both; open an island on each; move the focus while one leaves; unplug one and plug it in again | no line round either and no round corners, on the monitor that comes back too |
| 10.12.13 | Wolayta with windows tiled next to the edge: open and close the menu and the clock, watching the left edge of the screen | the windows give way as before, and there are no dots at the left edge |
| 10.12.14 | In Wolayta a window fullscreen, then not; Super+Alt+C over an island; the screensaver and the lock screen | as in your look |
| 10.12.15 | Hoox on, in Wolayta: let him walk along the bottom, up a side and over an open island; then `nooxshell react play` | his feet are on the screen's edge, and on an island as in your look; he stands on the score before he leaps |
| 10.12.16 | Hoox standing on an open island: `omarchy theme set nooxnpaints`, and back | he stays where he is, and his coat takes the new color |
| 10.12.17 | `nooxshell switch`; `nooxshell switch wolayta` | `main` and `nightly`; a sentence that Wolayta is a theme now and what to type, and nothing changes |
| 10.12.18 | Restart the shell in Wolayta, and log out and in | it comes up in the look, not first in the other one; the windows too |
| 10.12.19 | `nooxshell log -n 200` after all of it | no warning that was not there before; a theme without `nooxshell.toml` is no warning |

## Static checks run for these passes

- Qt 6 `qmllint` per touched file against the `nightly` baseline. The raw
  counts on BatteryBar (+3), BluetoothBar (+1), GridPicker (+1), ToggleBar
  (+1) and WifiBar (+1) rose by `[missing-property]` lines only: new reads
  of `Theme`, `PopoutCoordinator` and `ToggleState` members, which is the
  no-`qmldir` noise CLAUDE.md describes. With the plan's appendix script
  (a generated `qmldir`) every file and category equals the `nightly`
  baseline of 1476.
- The manifest checks print nothing and `unlisted-ok`; `./bin/nooxshell
  help` runs; `bash -n` passes on every changed shim.
- The changed shims were dry-run with `exec` replaced by `echo` and the
  IPC stubbed: `omarchy` routing, the select fallback args, and the select
  payload with every multi-select flag.
- Pass 2, per commit: no file gained a warning in any category but
  `[missing-property]`, and those are reads of the new `Theme` tokens and
  the new `ToggleState.capsLockKeyPressed`. In qmldir mode the only
  changes from the start of the pass are drops (KeySounds `[required]`,
  Theme `[id-shadows-member]`, ToggleBar `[equality-type-coercion]`, and
  fewer `[unqualified]` in BatteryBar, NotificationPanel and ToggleState)
  plus one `[unresolved-type]` in ToggleBar for the new `GlobalShortcut`.
- P2-03 was checked by substituting each token back: every touched file
  came out identical to its parent commit.
- Pass 3. The installer, uninstaller and `doctor` changes were run as
  copies against a fake `HOME` under `/tmp`, never as the scripts: first
  install, update, dry run, git checkout, a current dest, an outside
  path, a `../` path, a dangling link, nested empty directories,
  uninstall with a restored file, and `doctor` against an old and a new
  layout. `bash -n` passes on all three.
- The move commits are pure renames (100%), apart from the six islands
  whose JS import lines changed (99%). The manifest checks print nothing,
  every `dest` mirrors its `src`, no retired path is a current dest, and
  `rg` finds no old path outside the historical docs.
- With the plan's appendix lint script (synthesized `qmldir` files),
  every file and category after each move commit equals the baseline
  taken just before the move (1460). Negative controls: removing one
  `import qs.services` (12 to 22 warnings in that file), a wrong JS path
  (an `[import]` warning), and `shell.qml` without `import qs.islands`
  (15 `[import]` warnings) are all caught. Plain `qmllint` now reports
  2122, because it cannot resolve `import qs.<dir>` without a `qmldir`.
- What the source says: at the installed Quickshell revision (`2b4501a`)
  the scanner follows `import qs.<dir>` and marks `pragma Singleton`
  files, the engine's import path is `qs:@/`, and the URL interceptor
  maps `qs:@/qs/models/X.js` and `qs:/<absolute path>` to files in the
  config directory. Qt's `QUrl` resolves `../models/X.js` from
  `qs:@/qs/islands/X.qml` to `qs:@/qs/models/X.js`, so the plan's
  fallback (JS beside the islands) was not needed.

- Pass 4, per commit, in qmldir mode against the start of the pass
  (1460): no file gained a warning in any category. The two new files
  carry only `PanelWindow is not creatable` (`components/HotZone.qml`,
  `islands/NetworkCorner.qml`); `[unqualified]` fell in BatteryBar
  (16 to 11), NotificationPanel (27 to 26) and WorkspaceBar (21 to 18).
  The manifest checks, `bash -n`, `luac -p` on the Hyprland module and
  `nooxshell help` pass after every commit. `rg quickshell-hot-zone`
  finds the strip's namespace only in HotZone, its layer rule and these
  steps; `network-corner-main` is in `M.island_namespaces`.
- `NotificationLogic.js` was run under node: history order and cap,
  restored rows, the held-senders sentence, labels and lifetimes.
- Not checked here, because nothing could run on a desktop: everything in
  section 10, and whether Hyprland moves its focused monitor to the
  pointer resting on another monitor's edge (10.4.15).

## Roll back

- **The move block** (P3-03 to P3-06). Pass 4 and what followed it edit
  the moved files, so they go first; on `blitz/next`:

  ```bash
  git revert --no-edit 9fcd9d6..HEAD                     # everything after pass 3, newest first
  git revert --no-edit 018f100 24032ff b2bd78e 9053fc3   # the move block, newest first
  ./install.sh --yes --skip-deps --no-theme
  rm -rf ~/.config/quickshell/{islands,components,services,models,dev}
  ```

  Both reverts were tried in a scratch worktree and apply without a
  conflict. Passes 1 and 2, P3-01, P2-02 and P3-02 stay: the flat layout
  works with them. The
  reverted manifest no longer lists the moved files as retired, so the
  installer puts the top-level files back but leaves the five
  directories. `shell.qml` never imports them, so they are inert; the
  `rm` removes them.
- To the last install of `nightly`: `git switch nightly && ./install.sh
  --yes --skip-deps --no-theme`, then the same `rm -rf` line. `nightly`'s
  installer knows nothing of `retiredFiles`, so the 8 icons come back,
  and the five directories stay until removed. It restores every other
  file these passes touched, and the Hyprland module without the Caps
  Lock binding. The menu's package-list cache in
  `$XDG_RUNTIME_DIR/nooxshell/` is unused by `nightly` and goes at
  logout.
- To stock Omarchy: `./uninstall.sh`.
- To drop one change: `git revert <sha>` on `blitz/next` (the shas are
  in the P0 to P4 tables of the release plan), then install again. A
  move commit reverts cleanly only together with the move commits after
  it. P4-07 (`e92afcb`) needs P4-06 (`d0100be`) and the refactor between
  them (`9a5f058`): revert it first.
- To turn off hover to open alone, no revert: `hover_open = false` in
  `~/.config/quickshell/config.toml`.
