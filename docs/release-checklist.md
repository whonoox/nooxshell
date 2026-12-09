# Release checklist: `blitz/next`

The manual test for the work on `blitz/next`, written to take about ten
minutes on the live desktop. It grows with each pass of
[the release plan](release-plan.md). Stop at the first failure, keep
`nooxshell log -n 200`, and note the step number.

**Built so far: pass 1, the P0 rows** (every ticked P0 row; P0-18 and
P0-19 were not ticked). Not built yet: P1 (idle cost), P2 (refactor), P3
(directory move), P4 (features) and the release commit. The version is
still `1.1.0-nightly.1`.

## 1. Install this branch (2 min)

```bash
cd ~/Projects/quickshell
git switch blitz/next
git log --oneline -1          # the newest commit of this pass, or later
./install.sh --yes --skip-deps --no-theme
```

- Install from this clone. `NOOXSHELL_REPO_REF=blitz/next` does not work:
  it fetches from GitHub, and this branch is not pushed.
- `fonts/NooxFont-Regular.ttf` is modified in this tree, so the install
  copies that working copy of the font, and `nooxshell version` reports
  the commit as `<sha>-dirty`. Both are expected.
- The installer restarts the shell at the end (`post_install`: `hyprctl
  reload`, `nooxshell restart`).
- **Stale files:** none from this pass. No file was added, moved or
  removed from the manifest, so `~/.config/quickshell` holds the same
  file list as before.

**Expected:** the summary ends with "All manifest entries verified".

## 2. Start (1 min)

| # | Do | Expected |
| --- | --- | --- |
| 2.1 | `nooxshell version` | `1.1.0-nightly.1 (blitz/next, <sha>-dirty)`, with the sha from step 1 |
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
| 6.3 | Super+Shift+Ctrl+Space, pick a theme | it applies and every island changes colour, as before | P0-20 |
| 6.4 | Laptops: Super+Ctrl+P | the pill looks as before at normal charge. Critical and low charge now use the theme's red and orange; check it when you next run low | P0-24 |

## Static checks run for this pass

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

## Roll back

- To the last install of `nightly`: `git switch nightly && ./install.sh
  --yes --skip-deps --no-theme`. This pass adds and removes no installed
  file, so that restores every file it touched.
- To stock Omarchy: `./uninstall.sh`.
- To drop one fix: `git revert <sha>` on `blitz/next` (the shas are in the
  P0 table of the release plan), then install again.
