-- Floating island desktop shell for Omarchy.
--
-- Loaded from ~/.config/hypr/hyprland.lua with:
--
--   require("hypr.quickshell-islands")
--
-- The module name must live under the "hypr." prefix: Omarchy's Lua
-- bootstrap only clears package.loaded for the "default.hypr", "hypr" and
-- "omarchy.current.theme" prefixes, so a top-level module would never be
-- re-executed by `hyprctl reload`.
--
-- This file is the single source of truth for everything the islands need
-- from Hyprland. install.sh removes the equivalent hand-written blocks from
-- bindings.lua, looknfeel.lua and autostart.lua so nothing is bound twice.

-- Ensure ~/.local/bin takes precedence over /usr/share/omarchy/bin for custom user shims
local home = os.getenv("HOME")
if home and home ~= "" then
  hl.env("PATH", home .. "/.local/bin:" .. (os.getenv("PATH") or ""))
end

local bin = (home and home ~= "") and (home .. "/.local/bin/") or ""

local M = {}

-- The shell's global shortcuts are registered by the Quickshell instance and
-- dispatched straight into its event loop, so a keypress never spawns a
-- process. Unbinding first drops the Omarchy default for that combination.
--
-- Every key Omarchy binds to a menu route is listed, not only Super+Space.
-- From 4.5 Omarchy dispatches them to its own menu plugin, which the
-- installer disables, so a key left out here opens the stock menu until the
-- Omarchy shell restarts, then nothing at all. On 4.0.x they ran
-- omarchy-menu, which the shim already routes here.
M.bindings = {
  { key = "SUPER + SPACE", desc = "Omarchy menu", dispatch = "quickshell:menuToggle" },
  { key = "SUPER + SHIFT + code:201", desc = "Omarchy menu", dispatch = "quickshell:menuToggle" },
  { key = "SUPER + ALT + SPACE", desc = "Apps menu", dispatch = "quickshell:appsToggle" },
  { key = "SUPER + ESCAPE", desc = "System menu", dispatch = "quickshell:systemToggle" },
  { key = "XF86PowerOff", desc = "Power menu", dispatch = "quickshell:systemToggle", opts = { locked = true } },
  { key = "SUPER + CTRL + C", desc = "Capture menu", dispatch = "quickshell:captureToggle" },
  { key = "SUPER + CTRL + O", desc = "Toggles island", dispatch = "quickshell:toggleBarToggle" },
  { key = "SUPER + CTRL + H", desc = "Hardware menu", dispatch = "quickshell:hardwareToggle" },
  { key = "SUPER + CTRL + S", desc = "Share", dispatch = "quickshell:shareToggle" },
  { key = "SUPER + CTRL + R", desc = "Set reminder", dispatch = "quickshell:reminderSetToggle" },
  { key = "SUPER + CTRL + E", desc = "Emojis", dispatch = "quickshell:emojiToggle" },
  { key = "SUPER + CTRL + W", desc = "Wifi HUD and Panel", dispatch = "quickshell:wifiToggle" },
  { key = "SUPER + CTRL + B", desc = "Bluetooth HUD and Panel", dispatch = "quickshell:bluetoothToggle" },
  { key = "SUPER + CTRL + I", desc = "Agents usage", dispatch = "quickshell:agentsToggle" },
  { key = "SUPER + CTRL + T", desc = "Time HUD and Panel", dispatch = "quickshell:timeToggle" },
  { key = "SUPER + CTRL + P", desc = "Power HUD and Panel", dispatch = "quickshell:batteryToggle" },
  { key = "SUPER + CTRL + D", desc = "Brightness HUD and Panel", dispatch = "quickshell:brightnessToggle" },
  { key = "SUPER + CTRL + A", desc = "Volume HUD and Output devices", dispatch = "quickshell:audioToggle" },
  { key = "SUPER + CTRL + SPACE", desc = "Wallpaper switcher", dispatch = "quickshell:wallpaperToggle" },
  { key = "SUPER + SHIFT + CTRL + SPACE", desc = "Theme switcher", dispatch = "quickshell:themeToggle" },
  { key = "SUPER + ALT + N", desc = "Notification DND toggle", dispatch = "quickshell:notifToggle" },
  { key = "SUPER + ALT + M", desc = "Microphone mute toggle", dispatch = "quickshell:micToggle" },
  { key = "SUPER + ALT + C", desc = "Cursor X-Ray toggle", dispatch = "quickshell:cursorXRayToggle" },
  { key = "SUPER + ALT + I", desc = "Stay awake toggle", dispatch = "quickshell:stayAwakeToggle" },
  { key = "SUPER + ALT + L", desc = "Night light toggle", dispatch = "quickshell:nightLightToggle" },
  { key = "SUPER + ALT + K", desc = "Key sounds toggle", dispatch = "quickshell:keySoundsToggle" },
  { key = "SUPER + ALT + H", desc = "Hoox the horse toggle", dispatch = "quickshell:companionToggle" },
  -- xkbcommon names the key "period"; the upper-case "PERIOD" may not match.
  { key = "SUPER + ALT + period", desc = "Switch input language", dispatch = "quickshell:inputCycle" },
  { key = "XF86RFKill", desc = "Airplane mode toggle", dispatch = "quickshell:airplaneToggle" },
}

-- Keys the shell only listens to. They are non-consuming, so the key still
-- does its job, and they are bound without unbinding first, so a binding of
-- the user's own on the same key is kept.
--   Caps_Lock      the toggles island reads the lock's LED when the key is
--                  pressed instead of polling it five times a second.
M.listen_bindings = {
  { key = "Caps_Lock", desc = "Caps Lock state", dispatch = "quickshell:capsLockChanged", opts = { non_consuming = true, ignore_mods = true } },
}

-- Omarchy keys the shell has moved elsewhere, dropped so they do nothing.
-- None today: Super+Ctrl+I, Omarchy's idle lock toggle (stay awake is
-- Super+Alt+I, on the toggles island), now opens the agents island, and
-- M.bindings unbinds a key before binding it.
M.unbindings = {
}

-- Hardware keys. Omarchy binds these to the same command names by default;
-- the shims in ~/.local/bin shadow the packaged binaries, so the islands HUD
-- answers instead of the stock OSD.
--
-- Mute has to be taken over too: Omarchy binds it to its shell's own
-- audio.mute-toggle shortcut, which never runs a command a shim could catch
-- and shows the stock OSD. A toggle does not repeat while held.
M.hardware_bindings = {
  { key = "XF86AudioRaiseVolume", desc = "Volume up", cmd = bin .. "omarchy-audio-output-volume +10" },
  { key = "XF86AudioLowerVolume", desc = "Volume down", cmd = bin .. "omarchy-audio-output-volume -10" },
  { key = "XF86AudioMute", desc = "Mute", cmd = bin .. "omarchy-audio-output-volume mute-toggle", repeating = false },
  { key = "XF86MonBrightnessUp", desc = "Brightness up", cmd = bin .. "omarchy-brightness-display +10%" },
  { key = "XF86MonBrightnessDown", desc = "Brightness down", cmd = bin .. "omarchy-brightness-display 10%-" },
  { key = "XF86AudioMicMute", desc = "Microphone mute toggle", cmd = "omarchy-audio-input-mute" },
}

-- Panel surfaces that get the compositor-level X-Ray blur: a hairline border
-- rendered at near-zero opacity acts as an aperture, so only the frosted
-- edge around each island is blurred and the interior stays crisp.
--
-- Only the panel surfaces are listed. The full-screen backdrops
-- (quickshell-wallpaper-grid), the invisible twin-dismiss catchers
-- (*-panel-twin-dismiss: wifi, bluetooth, agents, plugin, audio, battery, notification) and the hover
-- strips (quickshell-hot-zone) are deliberately excluded: they are opaque
-- or fully transparent, so blurring them does nothing but costs a pass.
M.island_namespaces = {
  "workspaces-panel-main",
  "time-panel-main",
  "wifi-panel-main",
  "bluetooth-panel-main",
  "agents-panel-main",
  "network-corner-main",
  "plugin-panel-main",
  "audio-panel-main",
  "brightness-panel-main",
  "levels-picker-main",
  "battery-panel-main",
  "notification-panel-main",
  "toggle-panel-main",
  "cursor-xray-main",
  "quickshell-omarchy-menu",
  "menu-picker-main",
  "companion-score-main",
  "scoop-v2-inspector",
  "quickshell",
}

local function escape_pattern(text)
  -- Hyprland matches namespaces with a regular expression, so only the
  -- characters that are metacharacters there need escaping. The namespace
  -- names here are plain lowercase and dashes.
  return (text:gsub("([%.%+%[%]%(%)%^%$%|%?%*%\\])", "%%%1"))
end

-- The shell's user settings live in config.toml next to the QML. The shell
-- watches the file and pushes changes to Hyprland live; reading it here as
-- well keeps a `hyprctl reload` from reverting them. Only flat
-- `key = number` lines (whole or decimal) and `key = true|false` lines are
-- needed, so this is not a full TOML parser.
M.config_path = (home or "") .. "/.config/quickshell/config.toml"

-- The skin the current Omarchy theme carries, if it does (nooxshell.toml
-- beside its colors.toml; services/Skin.qml in the shell). Only what it says
-- of the windows is read here, for the same reason.
M.skin_path = (home or "") .. "/.local/state/omarchy/current/theme/nooxshell.toml"

local function read_config(path)
  local config = {}
  local file = io.open(path, "r")
  if not file then
    return config
  end
  for line in file:lines() do
    local key, value = line:match("^%s*([%w_]+)%s*=%s*(%-?%d*%.?%d+)")
    if key and tonumber(value) then
      config[key] = tonumber(value)
    else
      key, value = line:match("^%s*([%w_]+)%s*=%s*(%a+)")
      if key and (value == "true" or value == "false") then
        config[key] = value == "true"
      end
    end
  end
  file:close()
  return config
end

M.config = read_config(M.config_path)
M.skin = read_config(M.skin_path)

-- The skin's window_rounding, or else rounding in config.toml, as
-- services/Theme.qml reads them: whole pixels, capped at 20, the most the
-- islands are laid out for. Missing or negative gives 20.
function M.rounding()
  local own = tonumber(M.skin.window_rounding)
  local r = own and own >= 0 and own or tonumber(M.config.rounding)
  if not r or r < 0 then
    return 20
  end
  return math.floor(math.min(r, 20))
end

-- The skin's window_border, the line round each window: 0-6 px, and none
-- without a skin that asks for one.
function M.border()
  local b = tonumber(M.skin.window_border)
  return b and math.floor(math.min(math.max(b, 0), 6)) or 0
end

-- active_opacity and inactive_opacity in config.toml, as services/Theme.qml reads
-- them: 0.3-1, 1 for solid windows. Missing or unreadable gives 0.87, the
-- see-through that lets the blur and grain show behind every window.
function M.opacity(key)
  local value = M.config[key]
  if not value then
    return 0.87
  end
  return math.min(1, math.max(0.3, value))
end

-- gaps in config.toml as Theme.clampGaps reads it: within 2-12 and even,
-- an odd value rounding down, so gaps_in is a whole pixel. Missing or
-- unreadable gives the default 4.
function M.gaps()
  local g = M.config.gaps
  if not g or g < 0 then
    return 4
  end
  g = math.min(12, math.max(2, g))
  return g - g % 2
end

-- The X-Ray effect needs the global decoration blur.
--
-- A layer rule asking for xray does nothing while
-- decoration:blur:enabled is false, which is Omarchy's default. The layer
-- rule below would then be applied and produce no visible effect at all.
--
-- The shell therefore owns these settings rather than depending on the
-- user's look'n'feel: without them the islands render flat, which is the
-- single most visible difference between the shell working and not.
--
-- The values match the ones this desktop was tuned with, so on a machine
-- that already has them the result is identical. The rounding and the gaps
-- come from the same config.toml as Theme.rounding and Theme.borderWidth,
-- so the island corners and borders line up with the windows.
function M.decorations()
  local gaps = M.gaps()
  hl.config({
    general = {
      -- The gaps are part of the same calculation as the shell's own
      -- border. The scoops are drawn with a border of gaps_out, and the
      -- gap between two windows is the same again (gaps_in on each side),
      -- so the islands and the windows sit in one rhythm.
      gaps_in = math.floor(gaps / 2),
      gaps_out = gaps,
      border_size = M.border(),
    },
    decoration = {
      rounding = M.rounding(),

      -- How see-through windows are, focused and not. Omarchy leaves most
      -- windows solid, which hides the blur and its grain; these let them
      -- show behind every window. Omarchy's own per-app opacity rules
      -- (terminals, Glassy mode) multiply on top.
      active_opacity = M.opacity("active_opacity"),
      inactive_opacity = M.opacity("inactive_opacity"),

      blur = {
        enabled = true,
        size = 10,
        passes = 2,
        noise = 0.15,
        contrast = 0.75,
      },
    },
  })
end

function M.apply()
  for _, key in ipairs(M.unbindings) do
    hl.unbind(key)
  end

  for _, binding in ipairs(M.bindings) do
    hl.unbind(binding.key)
    o.bind(binding.key, binding.desc, hl.dsp.global(binding.dispatch), binding.opts)
  end

  for _, binding in ipairs(M.listen_bindings) do
    o.bind(binding.key, binding.desc, hl.dsp.global(binding.dispatch), binding.opts)
  end

  for _, binding in ipairs(M.hardware_bindings) do
    hl.unbind(binding.key)
    o.bind(binding.key, binding.desc, binding.cmd, { locked = true, repeating = binding.repeating ~= false })
  end

  local namespaces = {}
  for _, namespace in ipairs(M.island_namespaces) do
    table.insert(namespaces, escape_pattern(namespace))
  end

  -- No layer animation of Hyprland's own: an island comes out of the screen
  -- edge by itself (components/Reveal.qml), and its window maps as it
  -- starts. Faded in by the compositor as well, the island is see-through
  -- for its first tenth of a second: frosted, where it should be solid.
  hl.layer_rule({
    match = { namespace = "^(" .. table.concat(namespaces, "|") .. ")$" },
    blur = true,
    xray = true,
    ignore_alpha = 0.005,
    no_anim = true,
    animation = "none",
  })

  -- The islands and the cursor X-Ray share the Overlay layer (see
  -- Theme.islandLayer). Within a layer Hyprland draws higher orders first,
  -- so a lower order lands on top: keep the X-Ray cursor above an island
  -- that opens after it.
  hl.layer_rule({
    match = { namespace = "^cursor-xray-main$" },
    order = -1,
  })

  -- The hover strips (components/HotZone.qml) share the Top layer with
  -- Omarchy's own bar and anything else docked to an edge. A higher order
  -- is drawn first, so they go under all of it and never take a click
  -- meant for one. They are invisible, so no animation either.
  hl.layer_rule({
    match = { namespace = "^quickshell-hot-zone$" },
    order = 1,
    no_anim = true,
    animation = "none",
  })

  -- Hoox (islands/Hoox.qml) walks into view by himself, and his window
  -- is taken down and put up again each time he goes round a corner. No
  -- blur: he has no frosted edge, and each of his frames would pay for it.
  hl.layer_rule({
    match = { namespace = "^companion-main$" },
    no_anim = true,
    animation = "none",
  })

  -- The pickers animate themselves: they open zoomed into the wallpaper on
  -- screen and close zoomed into the new one, so any layer animation of
  -- Hyprland's own shows up as a frame that pops in or fades out over a
  -- desktop it already matches.
  hl.layer_rule({
    match = { namespace = "^(quickshell-wallpaper-grid|quickshell-theme-grid)$" },
    no_anim = true,
    animation = "none",
  })
end

-- The shell is started here so the islands come up with the session.
-- --no-duplicate keeps a second launcher from spawning a rival instance.
-- The wallpaper is Omarchy's own (its background plugin and OWE), which
-- Omarchy starts itself.
function M.autostart()
  o.launch_on_start("qs --no-duplicate")
end

-- The plugins' keys. bin/plugins works out which plugin gets which key and
-- tells it here, whenever the shell reads its plugins and after every reload,
-- which starts this file anew with none. A key a plugin only suggests has
-- been found free by then; one the user chose for it (force) is taken from
-- whatever had it, until the next reload gives that back.
QsPlugins = QsPlugins or {}
M.plugins = QsPlugins
QsPlugins.bound = {}

function QsPlugins.set(list)
  for _, bind in ipairs(QsPlugins.bound) do
    pcall(function()
      bind:remove()
    end)
  end
  QsPlugins.bound = {}
  for _, plugin in ipairs(list) do
    pcall(function()
      if plugin.force then
        hl.unbind(plugin.key)
      end
      local bind = hl.bind(plugin.key, hl.dsp.global("quickshell:plugin-" .. plugin.id), { description = plugin.desc })
      table.insert(QsPlugins.bound, bind)
    end)
  end
end

-- Tile groups: moving a whole branch of the dwindle tree at once.
--
-- Dwindle keeps a binary tree of splits, but its own commands only ever act
-- on the parent of one window, so a branch of several windows cannot be
-- moved. The shell (islands/TileGroups.qml) works the tree out from the window
-- geometry, draws a dot on each split, and decides what the new tree should
-- be. This side then rebuilds the workspace into exactly that tree.
--
-- The rebuild floats every window but the first, then tiles them back one at
-- a time: each window is opened next to the window it was split from, with
-- the side preselected and the ratio set right after, which is the same path
-- dwindle takes for a new window. It all runs inside one call, so the
-- compositor never draws the windows half rebuilt, only the windows sliding
-- from their old places to the new ones.
--
-- A tree is { a = "<address>" } for a window, or
-- { s = "v" | "h", r = <ratio>, c = { first, second } } for a split, where
-- "v" puts the children side by side and "h" stacks them. The ratio is
-- dwindle's own, where 1 is an even split.
QsTiles = QsTiles or {}
M.tiles = QsTiles

-- Set by the shell while a dot is hovered or picked, so Super+Shift+arrows
-- moves that group instead of the active window.
QsTiles.armed = false

-- A reload must not leave the previous Super listener behind.
if QsTiles.super_watch then
  pcall(function()
    QsTiles.super_watch:remove()
  end)
  QsTiles.super_watch = nil
end

local function window_selector(address)
  return "address:" .. address
end

local function first_window(node)
  while node.c do
    node = node.c[1]
  end
  return node.a
end

local function tree_windows(node, out)
  out = out or {}
  if node.c then
    tree_windows(node.c[1], out)
    tree_windows(node.c[2], out)
  else
    table.insert(out, node.a)
  end
  return out
end

local function tile_branch(node, window)
  if not node.c then
    return
  end

  local other = first_window(node.c[2])
  hl.dispatch(hl.dsp.focus({ window = window_selector(window) }))
  hl.dispatch(hl.dsp.layout("preselect " .. (node.s == "v" and "r" or "d")))
  hl.dispatch(hl.dsp.window.float({ action = "disable", window = window_selector(other) }))
  hl.dispatch(hl.dsp.focus({ window = window_selector(window) }))
  hl.dispatch(hl.dsp.layout(string.format("splitratio %.4f exact", node.r or 1)))

  tile_branch(node.c[1], window)
  tile_branch(node.c[2], other)
end

-- Rebuild the workspace of the tree's windows into `tree`. The tree has to
-- hold exactly that workspace's tiled windows; anything else means the shell
-- worked from an old picture, and the call fails rather than guess.
--
-- Dwindle takes layout messages for the focused monitor's workspace only;
-- focusing the tree's windows on the way makes that the right one.
function QsTiles.apply(tree)
  if type(tree) ~= "table" then
    error("qs-tiles: nothing to rebuild")
  end

  local windows = tree_windows(tree)
  local anchor = hl.get_window(window_selector(windows[1]))
  local workspace = anchor and anchor.workspace
  if not workspace or not workspace.visible then
    error("qs-tiles: the workspace is not on screen")
  end
  if workspace.has_fullscreen then
    error("qs-tiles: the workspace has a fullscreen window")
  end

  local wanted = {}
  for _, address in ipairs(windows) do
    wanted[address] = true
  end

  local tiled = 0
  for _, window in ipairs(hl.get_workspace_windows(workspace.id)) do
    if window.mapped and not window.floating then
      if window.group then
        error("qs-tiles: tabbed groups are not supported")
      end
      if not wanted[window.address] then
        error("qs-tiles: the tree is out of date")
      end
      tiled = tiled + 1
    end
  end
  if tiled ~= #windows then
    error("qs-tiles: the tree is out of date")
  end

  local active = hl.get_active_window()
  local cursor = hl.get_cursor_pos()

  for index = 2, #windows do
    hl.dispatch(hl.dsp.window.float({ action = "enable", window = window_selector(windows[index]) }))
  end
  tile_branch(tree, windows[1])

  -- Focusing each window on the way warps the pointer; put both back.
  if active then
    hl.dispatch(hl.dsp.focus({ window = window_selector(active.address) }))
  end
  if cursor then
    hl.dispatch(hl.dsp.cursor.move({ x = cursor.x, y = cursor.y }))
  end
end

-- A group moved with the keys slides out from under the pointer, which would
-- drop the pick at once. The shell keeps it while Super is held and is told
-- here when Super comes up. The key listener only exists for that stretch.
--
-- Super is recognised by elimination, so a remapped Super (Caps Lock as
-- Super, say) works too: during a key move only Super, Shift and the arrows
-- are held, so a release of anything but Shift or an arrow is Super's.
local KEEP_HOLD_KEYCODES = {
  [50] = true, -- Shift_L
  [62] = true, -- Shift_R
  [111] = true, -- Up
  [113] = true, -- Left
  [114] = true, -- Right
  [116] = true, -- Down
}

local function watch_super_release()
  if QsTiles.super_watch then
    return
  end
  QsTiles.super_watch = hl.on("input.keyboard.key", function(keycode, _, state)
    if state ~= 0 or KEEP_HOLD_KEYCODES[keycode] then
      return
    end
    local watch = QsTiles.super_watch
    QsTiles.super_watch = nil
    if watch then
      pcall(function()
        watch:remove()
      end)
    end
    hl.dispatch(hl.dsp.global("quickshell:tilesHoldEnd"))
  end)
end

-- Super+Shift+arrows swaps the active window, as in Omarchy, unless a group
-- is armed: then the shell moves the group.
function QsTiles.key_move(dir)
  if QsTiles.armed then
    watch_super_release()
    local names = { l = "Left", r = "Right", u = "Up", d = "Down" }
    hl.dispatch(hl.dsp.global("quickshell:tilesMove" .. names[dir]))
  else
    hl.dispatch(hl.dsp.window.swap({ direction = dir }))
  end
end

function M.tile_bindings()
  local directions = {
    { key = "LEFT", dir = "l", desc = "left" },
    { key = "RIGHT", dir = "r", desc = "right" },
    { key = "UP", dir = "u", desc = "up" },
    { key = "DOWN", dir = "d", desc = "down" },
  }

  for _, direction in ipairs(directions) do
    local key = "SUPER + SHIFT + " .. direction.key
    hl.unbind(key)
    o.bind(key, "Swap window or tile group " .. direction.desc, function()
      QsTiles.key_move(direction.dir)
    end)
  end
end

-- Key sounds. While the shell has them on, every key press and release is
-- sent to it as the name of the sound to play, never as the key: one of the
-- five rows (keySoundR0 for the number row to keySoundR4 for the bottom),
-- Space, Enter or Backspace, and keySoundUp* for a release. The shell turns
-- the listener on and off with QsKeys.set, and again after a reload, which
-- starts with it off. With the sounds off there is no listener at all.
QsKeys = QsKeys or {}
M.keys = QsKeys

if QsKeys.watch then
  pcall(function()
    QsKeys.watch:remove()
  end)
  QsKeys.watch = nil
end

-- XKB keycodes (evdev + 8), as the key event reports them. Anything not
-- listed, such as the modifiers and the arrows, sounds as the bottom row.
local KEY_SOUNDS = { [65] = "Space", [36] = "Enter", [104] = "Enter", [22] = "Backspace" }
do
  local function span(sound, first, last)
    for code = first, last do
      KEY_SOUNDS[code] = sound
    end
  end
  local function each(sound, codes)
    for _, code in ipairs(codes) do
      KEY_SOUNDS[code] = sound
    end
  end
  span("R0", 10, 21) -- 1 to =
  span("R0", 67, 76) -- F1 to F10
  each("R0", { 9, 49, 95, 96, 119 }) -- Esc, `, F11, F12, Delete
  span("R1", 23, 35) -- Tab, Q to ]
  each("R1", { 51 }) -- \
  span("R2", 38, 48) -- A to '
  each("R2", { 66 }) -- Caps Lock
  span("R3", 52, 61) -- Z to /
  each("R3", { 50, 62 }) -- the Shifts
end

local KEY_RELEASES = { Space = "UpSpace", Enter = "UpEnter", Backspace = "UpBackspace" }

-- Super+W closes the window, so it fires the same shot as Enter. Only
-- Super on its own: Super+Shift+W and Super+Ctrl+W do other things.
local W, SUPERS = 25, { 133, 134 }
local OTHER_MODS = { 37, 105, 50, 62, 64, 108 } -- Ctrl, Shift, Alt

local function closesWindow(pressed)
  if not (pressed[SUPERS[1]] or pressed[SUPERS[2]]) then
    return false
  end
  for _, code in ipairs(OTHER_MODS) do
    if pressed[code] then
      return false
    end
  end
  return true
end

-- Keys that go down (or up) within CHORD_MS of each other sound as one.
-- Laptop firmware sends some function keys as shortcuts, Super+P,
-- Super+Shift+S or Ctrl+Alt+Tab, two or three keys within 1-5 ms of each
-- other, and a click for each stacked into a buzz. Two keys a person
-- presses are at least about 10 ms apart, and closer than that two clicks
-- would be heard as one anyway.
local CHORD_MS = 8

-- How long after the press a key that reports no release of its own
-- sounds as coming up (see QsKeys.set).
local TAP_MS = 100

function QsKeys.set(on)
  if QsKeys.watch then
    pcall(function()
      QsKeys.watch:remove()
    end)
    QsKeys.watch = nil
  end
  -- A real switch is silent while held. A held key arrives as a release
  -- and a press over and over, each pair carrying the time of the first
  -- press, so an event with the time of its key's press is a repeat. Each
  -- event can also arrive twice, so a press already sounded at that time,
  -- or a release of a key not down, is skipped too. pressed[keycode] is
  -- the time of the key's press while it is down.
  --
  -- Some hardware keys (brightness, mic mute, airplane mode on an IdeaPad)
  -- send their press and release together, with the same time, the moment
  -- the key goes down; nothing comes when it is let go. A release with its
  -- press's time is therefore held back for TAP_MS: a held key's repeat
  -- press follows it at once and cancels it, and otherwise it sounds as
  -- the key coming up, about as long after the press as a real tap. A
  -- press with a new time always sounds, whatever pressed[] says.
  QsKeys.pressed = {}
  QsKeys.downSound = {}
  QsKeys.upSeq = (QsKeys.upSeq or 0) + 1
  QsKeys.pendingUp = {}
  QsKeys.lastDown = nil
  QsKeys.lastUp = nil
  if not on then
    return
  end
  QsKeys.watch = hl.on("input.keyboard.key", function(keycode, time, state)
    local pressed = QsKeys.pressed
    -- A release sounds like its press: the shot's own up click after
    -- Super+W, even when Super came up first.
    local sound = QsKeys.downSound[keycode] or KEY_SOUNDS[keycode] or "R4"
    if state == 0 then
      if pressed[keycode] == nil then
        return
      end
      if pressed[keycode] == time then
        QsKeys.upSeq = QsKeys.upSeq + 1
        local seq = QsKeys.upSeq
        QsKeys.pendingUp[keycode] = seq
        hl.timer(function()
          if QsKeys.pendingUp[keycode] ~= seq then
            return
          end
          QsKeys.pendingUp[keycode] = nil
          QsKeys.pressed[keycode] = nil
          QsKeys.downSound[keycode] = nil
          hl.dispatch(hl.dsp.global("quickshell:keySound" .. (KEY_RELEASES[sound] or "Up")))
        end, { timeout = TAP_MS, type = "oneshot" })
        return
      end
      pressed[keycode] = nil
      QsKeys.downSound[keycode] = nil
      QsKeys.pendingUp[keycode] = nil
      -- Events can arrive a millisecond out of order, hence math.abs.
      local chord = QsKeys.lastUp ~= nil and math.abs(time - QsKeys.lastUp) < CHORD_MS
      QsKeys.lastUp = time
      if chord then
        return
      end
      sound = KEY_RELEASES[sound] or "Up"
    else
      if pressed[keycode] == time then
        QsKeys.pendingUp[keycode] = nil
        return
      end
      pressed[keycode] = time
      QsKeys.pendingUp[keycode] = nil
      sound = (keycode == W and closesWindow(pressed)) and "Enter" or (KEY_SOUNDS[keycode] or "R4")
      QsKeys.downSound[keycode] = sound
      local chord = QsKeys.lastDown ~= nil and math.abs(time - QsKeys.lastDown) < CHORD_MS
      QsKeys.lastDown = time
      if chord then
        return
      end
    end
    hl.dispatch(hl.dsp.global("quickshell:keySound" .. sound))
  end)
end

-- The X-Ray cursor. The shell draws it, in the shape the real cursor would
-- have, and Hyprland has no way to ask for that shape. So while X-Ray is on
-- the real cursor is drawn from a theme of blank images, nooxshell-xray,
-- which bin/cursor-tracker writes: the size of each image is the number of
-- its shape, and the tracker reads the size back through the cursor capture
-- protocol. The real cursor is on screen the whole time, only transparent.
--
-- QsCursor.set swaps that theme in and out. Hyprland keeps the image it is
-- showing when the theme changes, so the cursor is hidden for a moment and
-- shown again, which makes it draw the image anew from the new theme. It
-- looks at cursor.invisible twice a second, hence the wait. The shell bridges
-- the gap with its own cursor, so nothing is seen of it.
--
-- The blank theme is kept out of GSettings, where Hyprland would otherwise
-- copy its name for the applications to load.
QsCursor = QsCursor or {}
M.cursor = QsCursor

local XRAY_CURSOR = "nooxshell-xray"

-- A little over the half second between Hyprland's looks at cursor.invisible.
local CURSOR_HIDDEN_MS = 550

-- The cursor to go back to: the one the session started with, as Hyprland
-- itself picks it.
local function session_cursor()
  local hyprcursor = hl.get_config("cursor.enable_hyprcursor") and os.getenv("HYPRCURSOR_THEME")
  if hyprcursor == "" then
    hyprcursor = nil
  end
  local theme = hyprcursor or os.getenv("XCURSOR_THEME")
  if not theme or theme == "" or theme == XRAY_CURSOR or theme == "omarchy-startup" then
    theme = "default"
  end
  local size = tonumber((hyprcursor and os.getenv("HYPRCURSOR_SIZE")) or os.getenv("XCURSOR_SIZE")) or 24
  if size <= 0 then
    size = 24
  end
  return theme, math.floor(size)
end

function QsCursor.set(on)
  on = on and true or false
  if (QsCursor.on or false) == on then
    return
  end
  QsCursor.on = on
  QsCursor.seq = (QsCursor.seq or 0) + 1
  QsCursor.swapped = os.time()
  local seq = QsCursor.seq

  if on then
    if QsCursor.sync == nil then
      QsCursor.sync = hl.get_config("cursor.sync_gsettings_theme")
    end
    hl.config({ cursor = { invisible = true, sync_gsettings_theme = false } })
    -- The tracker reads the shape off an image loaded at size 24.
    hl.exec_cmd("hyprctl setcursor " .. XRAY_CURSOR .. " 24")
  else
    local theme, size = session_cursor()
    hl.config({ cursor = { invisible = true } })
    hl.exec_cmd("hyprctl setcursor '" .. theme:gsub("'", "'\\''") .. "' " .. size)
  end

  hl.timer(function()
    -- Toggled again meanwhile: that call's own timer shows the cursor.
    if QsCursor.seq ~= seq then
      return
    end
    hl.config({ cursor = { invisible = false } })
    if not on and QsCursor.sync ~= nil then
      hl.config({ cursor = { sync_gsettings_theme = QsCursor.sync } })
      QsCursor.sync = nil
    end
  end, { timeout = CURSOR_HIDDEN_MS, type = "oneshot" })
end

-- The real cursor back, for a shell that is stopping. One that is already
-- on its way back is left to it: showing it now, before Hyprland has seen it
-- hidden, would leave the blank image on screen.
function QsCursor.restore()
  if QsCursor.on then
    QsCursor.set(false)
  elseif os.time() - (QsCursor.swapped or 0) > 2 then
    hl.config({ cursor = { invisible = false } })
  end
end

-- The windows around an island giving way as it moves. The shell cannot
-- move another window's pixels, but Hyprland can bend the whole frame: its
-- screen shader runs over every finished frame, live. components/repel.frag
-- is that shader. It reads where the island is and how hard it shoves out
-- of the frame itself (components/Repel.qml writes it there, as a column of
-- cells in the island's own window) and with nothing written it passes the
-- frame through untouched.
--
-- It is on only while an island is moving: QsRepel.set(true) as the first
-- one sets off, QsRepel.set(false) when the last has come to rest. The
-- rest of the time Hyprland has no screen shader and does none of this.
--
-- While it is on, each frame is drawn whole (debug.damage_tracking = 1).
-- Hyprland otherwise draws only what changed, into an empty frame, and a
-- shader that reads a pixel from a little way off would read nothing there:
-- black, around whatever had just changed. That is no more than an island's
-- window asks for anyway, being the whole screen and redrawn as it moves.
--
-- A screen shader of the user's own is left alone, and then nothing is
-- shoved: Hyprland has room for one.
QsRepel = QsRepel or {}
M.repel = QsRepel
M.repel_shader = (home or "") .. "/.config/quickshell/components/repel.frag"

-- Off a little after the last island has come to rest, so that one turning
-- round does not put it off and on again; and off by itself in the end, for
-- a shell that died mid-flight and will never say so.
local REPEL_LINGER_MS = 150
local REPEL_LONGEST_MS = 4000

local function repel_off()
  if not QsRepel.on then
    return
  end
  QsRepel.on = false
  hl.config({
    decoration = { screen_shader = QsRepel.shader or "" },
    debug = { damage_tracking = QsRepel.tracking or 2 },
  })
  QsRepel.shader = nil
  QsRepel.tracking = nil
end

function QsRepel.set(on)
  QsRepel.seq = (QsRepel.seq or 0) + 1
  local seq = QsRepel.seq

  if on and not QsRepel.on then
    local shader = hl.get_config("decoration.screen_shader")
    if type(shader) ~= "string" or shader == "[[EMPTY]]" or shader == M.repel_shader then
      shader = ""
    end
    if shader ~= "" then
      return
    end
    local tracking = hl.get_config("debug.damage_tracking")
    QsRepel.on = true
    QsRepel.shader = shader
    QsRepel.tracking = type(tracking) == "number" and tracking or 2
    hl.config({
      decoration = { screen_shader = M.repel_shader },
      debug = { damage_tracking = math.min(QsRepel.tracking, 1) },
    })
  end

  if not QsRepel.on then
    return
  end
  hl.timer(function()
    -- Asked again meanwhile: that call's own timer sees to it.
    if QsRepel.seq == seq then
      repel_off()
    end
  end, { timeout = on and REPEL_LONGEST_MS or REPEL_LINGER_MS, type = "oneshot" })
end

-- The windows on springs. The islands come out of the screen edge on a
-- spring and the windows beside them give way; a window that opens or
-- closes in a tiled layout really does push the others, and with Omarchy's
-- eases they slide to their new places and stop dead. Here they ride a
-- spring of Hyprland's own instead (a curve of type "spring", 0.57 on): a
-- window that is pushed swings a little past its new place and settles,
-- and each carries its speed if the layout changes again mid-flight. One
-- that opens pops up to its size, one that closes pops back the same way:
-- one spring, one style, the fades in time with it.
--
-- The spring is of the islands' kind (components/Spring.qml), with `bounce`
-- in config.toml for how far it swings past, but quicker: windows are
-- opened several in a row, and each one pushes all the others. Hyprland's
-- spring works in parts of the way travelled, not in pixels, so the swing
-- cannot be capped as an island's is: it is a share of the way, about 3% at
-- the default, 23 px for a window pushed across half a 1536 px screen. A pop
-- travels a fifth of the window, so it has a spring of its own that swings
-- by a larger share; with the push's a new window's bounce was 3 px.
--
-- With `wobble` above 0 a window also gives as it is moved, like jelly:
-- Hyprland's decoration.wobble, which bends the window's own picture on a
-- mesh. That is the shell's `repel` for the windows themselves. It holds
-- the picture back by a share of each step and lets go on a spring of its
-- own, so that spring says when a window looks to have arrived. On
-- Hyprland's own (stiffness 200, damping 12) the picture moved for 600 ms
-- where the window was there in 280, and windows opened quickly seemed to
-- wait for one another. It is kept as quick as the windows' spring.
--
-- window_springs = false leaves Omarchy's window animations alone, and
-- wobble = 0 Hyprland's wobble as the user has it.
QsMotion = QsMotion or {}
M.motion = QsMotion
M.spring_name = "nooxSpring"
M.pop_name = "nooxPop"
M.fade_name = "nooxFade"

-- Seconds for one swing; the islands take 0.3 (Theme.springResponse).
local SPRING_RESPONSE = 0.2
-- The share of the way a window swings past its place, at bounce = 1: one
-- that is pushed, and one that opens or closes.
local SPRING_SWING = 0.065
local POP_SWING = 0.13
-- The size a window opens from and closes to.
local POP_STYLE = "popin 80%"
-- Tenths of a second. In, it is over while the window still grows, so the
-- bounce is seen; out, it lasts until the window has shrunk.
local FADE_IN = 1
local FADE_OUT = 1.4
-- decoration.wobble.intensity at wobble = 1; Hyprland's own default is 0.2.
local WOBBLE_INTENSITY = 0.4
-- The wobble's spring: one swing in 0.22 s, and still soon after the window.
local WOBBLE_STIFFNESS = 800
local WOBBLE_DAMPING = 26

local function unit(value, default)
  if type(value) ~= "number" or value ~= value then
    return default
  end
  return math.min(1, math.max(0, value))
end

-- The spring for a bounce of 0-1: the damping ratio at which a spring let
-- go at rest passes its target by `most` * bounce of the way (the push's
-- share unless told otherwise), and none at all at 0.
function M.window_spring(bounce, most)
  local omega = 2 * math.pi / SPRING_RESPONSE
  local swing = (most or SPRING_SWING) * unit(bounce, 0.45)
  local ratio = 1
  if swing > 0.0005 then
    local l = -math.log(swing)
    ratio = l / math.sqrt(math.pi * math.pi + l * l)
  end
  return { type = "spring", mass = 1, stiffness = omega * omega, damping = 2 * ratio * omega }
end

-- A Hyprland from before springs has no wobble either, and would put up an
-- error bar for a curve type it does not know: hl.curve reports, it does
-- not raise, so a pcall would not catch it.
function QsMotion.supported()
  return hl.get_config("decoration.wobble.enabled") ~= nil
end

-- springs: whether the windows ride the spring. bounce, wobble: 0-1. The
-- shell calls this with config.toml's values whenever it reads the file
-- (services/Theme.qml), and the module with the same ones as it loads.
function QsMotion.set(springs, bounce, wobble)
  if not QsMotion.supported() then
    return
  end

  if springs then
    hl.curve(M.spring_name, M.window_spring(bounce))
    -- speed is asked for and not used: a spring takes the time it takes.
    hl.animation({ leaf = "windows", enabled = true, speed = 3, spring = M.spring_name })
    hl.curve(M.pop_name, M.window_spring(bounce, POP_SWING))
    hl.animation({ leaf = "windowsIn", enabled = true, speed = 3, spring = M.pop_name, style = POP_STYLE })
    hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, spring = M.pop_name, style = POP_STYLE })
    -- A fade is not on a spring: it would swing past opaque and past gone.
    hl.curve(M.fade_name, { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
    hl.animation({ leaf = "fadeIn", enabled = true, speed = FADE_IN, bezier = M.fade_name })
    hl.animation({ leaf = "fadeOut", enabled = true, speed = FADE_OUT, bezier = M.fade_name })
    QsMotion.springs = true
  elseif QsMotion.springs then
    -- Hyprland cannot be asked what an animation was before, so there is
    -- nothing to put back: a reload runs Omarchy's own lines again, and
    -- this module then leaves them be.
    QsMotion.springs = false
    hl.exec_cmd("hyprctl reload")
  end

  wobble = unit(wobble, 0.5)
  if wobble > 0 then
    if not QsMotion.wobble then
      local enabled = hl.get_config("decoration.wobble.enabled")
      QsMotion.wobble = {
        enabled = enabled == true or enabled == 1,
        intensity = tonumber(hl.get_config("decoration.wobble.intensity")) or 0.2,
        stiffness = tonumber(hl.get_config("decoration.wobble.stiffness")) or 200,
        damping = tonumber(hl.get_config("decoration.wobble.damping")) or 12,
      }
    end
    hl.config({
      decoration = {
        wobble = {
          enabled = true,
          intensity = WOBBLE_INTENSITY * wobble,
          stiffness = WOBBLE_STIFFNESS,
          damping = WOBBLE_DAMPING,
        },
      },
    })
  elseif QsMotion.wobble then
    hl.config({ decoration = { wobble = QsMotion.wobble } })
    QsMotion.wobble = nil
  end
end

-- A reload has just put every option and animation back to the config's
-- own, so nothing of ours is on and there is nothing saved to restore.
QsMotion.springs = false
QsMotion.wobble = nil

function M.motion_apply()
  QsMotion.set(M.config.window_springs ~= false, M.config.bounce, M.config.wobble)
end

M.decorations()
M.apply()
M.tile_bindings()
M.autostart()
M.motion_apply()

return M
