# Quickshell Architecture & System Setup Guide

This document provides a comprehensive technical breakdown of this custom **Quickshell** desktop environment setup: the underlying technologies it is built upon, the external system files it touches, its full dependency graph, and the internal mechanics of how it functions.

---

## Table of Contents
1. [Overview & Core Architecture](#1-overview--core-architecture)
2. [What It Is Built On](#2-what-it-is-built-on)
3. [External Files Touched & Integration Seams](#3-external-files-touched--integration-seams)
4. [System Dependencies & Services](#4-system-dependencies--services)
5. [How It Works (Internal Mechanics)](#5-how-it-works-internal-mechanics)
6. [Component Map & Screen Geometry](#6-component-map--screen-geometry)
7. [Troubleshooting & Maintenance](#7-troubleshooting--maintenance)

---

## 1. Overview & Core Architecture

This setup replaces the default Omarchy desktop shell (`/usr/share/omarchy/shell`) with a native, high-performance, modular desktop shell built directly on **Quickshell**. 

Rather than using a single static top bar, the shell employs an **island-based design language** featuring single-vector curved "scoop" contours anchored to physical screen edges. Every bar and popout operates within a shared in-process QML runtime, delivering instant animations, zero-IPC state coordination, and seamless Wayland layer-shell compositing.

```mermaid
flowchart TD
    subgraph Compositor ["Wayland Compositor (Hyprland 0.57+)"]
        HL_Binds["hyprland.lua / bindings.lua<br/>(Keybinds & Dispatchers)"]
        HL_Layers["looknfeel.lua<br/>(X-Ray Blur Layer Rules)"]
        HL_Autostart["autostart.lua<br/>(qs --no-duplicate)"]
        HL_IPC["Hyprland IPC Socket<br/>(Workspaces, Monitors, Windows)"]
    end

    subgraph Shims ["System Interception Seams (~/.local/bin)"]
        S_Vol["omarchy-audio-output-volume"]
        S_Bri["omarchy-brightness-display"]
        S_Menu["omarchy-menu / omarchy"]
        S_Shell["omarchy-shell"]
    end

    subgraph Core ["Quickshell Engine (qs / Qt6 QML)"]
        Shell["shell.qml (Root Scope)"]
        Theme["services/Theme.qml (Live TOML Colors)"]
        Skin["services/Skin.qml (How It Is Drawn, From the Theme)"]
        Popouts["services/PopoutCoordinator.qml (Mutual Exclusion)"]
        Variants["components/BarVariants.qml (Monitor Targeting)"]
        Scoop["components/ScoopV2.qml / components/ScoopContour.qml (Vector Shapes)"]
    end

    subgraph Panels ["Island Panels & HUDs"]
        WS["islands/WorkspaceBar.qml (Top-Left)"]
        Time["islands/TimeBar.qml (Top-Center)"]
        Wifi["islands/WifiBar.qml (Top-Right)"]
        BT["islands/BluetoothBar.qml (Top-Right)"]
        Audio["islands/AudioBar.qml (Center-Left)"]
        Bat["islands/BatteryBar.qml (Center-Right)"]
        Menu["islands/OmarchyMenu.qml (Bottom-Center)"]
        Notif["islands/NotificationPanel.qml (Bottom-Right)"]
        Picker["islands/WallpaperPicker.qml (Overlay)"]
        Overlay["islands/RoundedOverlay.qml (Screen Corners)"]
    end

    HL_Autostart -->|Spawns| Core
    HL_Binds -->|global shortcuts| Core
    HL_IPC <-->|Events & Queries| WS
    HL_Layers -->|Translucent X-Ray Blur| Panels

    S_Vol -->|qs ipc call audioBar| Audio
    S_Bri -->|qs ipc call brightnessBar| Panels
    S_Menu -->|qs ipc call omarchyMenu| Menu
    S_Shell -->|osd / toggle events| Core

    Shell --> WS & Time & Wifi & BT & Audio & Bat & Menu & Notif & Picker & Overlay
    Theme -->|loadSkin| Skin
    Theme -.-> Panels
    Skin -.-> Panels
    Popouts -.-> Panels
    Variants -.-> Panels
    Scoop -.-> Panels
```

---

## 2. What It Is Built On

The system is constructed on top of several native Linux graphics and Wayland specifications:

### 2.1 Quickshell Runtime (`qs 0.3.2`)
- **Language**: Modern QML (Qt 6.7+ Declarative) with inline JavaScript logic.
- **Process Model**: A single persistent client process (`/usr/bin/qs`) managing all windows, timers, D-Bus listeners, and subprocesses concurrently.
- **Zero-Webview Footprint**: Unlike Electron or web-wrapper bars (such as Waybar with CSS hacks, Eww, or AGS), Quickshell uses native C++ QtQuick scenegraph rendering, achieving sub-millisecond response times and minimal memory usage.

### 2.2 Wayland Layer Shell Protocol (`wlr-layer-shell-unstable-v1`)
- All surfaces are instantiated as `PanelWindow` components bound to `WlrLayershell`.
- Uses `WlrLayer.Overlay` (`Theme.islandLayer`) for every island, panel, menu and picker. `Top` is not enough: Hyprland lets a `Top` surface over a fullscreen window only if it mapped after the window went fullscreen, and pushes every `Top` surface already on screen beneath it, so a pinned island (a critical battery) was covered by any fullscreen app. The `CursorXRay` pointer overlay shares the layer and is kept above the islands by an `order = -1` layer rule. `TileGroups` is the exception: its dots sit on `Top` and its fuse on `Bottom`.
- Uses `ExclusionMode.Ignore` so floating islands do not force window manager resizes or steal layout space from tiled clients.
- Uses `Region { item: ... }` masking to restrict input capture exclusively to the visible vector boundary, ensuring 100% mouse click-through across the rest of the display.

### 2.3 Mathematical Vector Geometry (`QtQuick.Shapes`)
- Panel backgrounds are not sliced bitmaps or rectangular CSS boxes with borders.
- They are generated mathematically via `components/ScoopContour.qml` as one `PathSvg` of lines and arcs, rendered by `Shape.CurveRenderer`. It is one string and not a list of path elements because an element rebuilds the whole path for each coordinate that changes, many times a frame while an island moves.
- Concave curves transition smoothly out of physical screen bezels, and convex curves round the outer corners into a single continuous vector polygon.

### 2.4 Compositor-Level X-Ray Blur
- Hyprland's compositor shader pipeline is harnessed via custom layer rules (`blur = true, xray = true, ignore_alpha = 0.005`).
- Panels specify a hairline border (`Theme.borderWidth`, the `gaps` value from `config.toml`, 4 by default) rendered with near-zero opacity (`Qt.rgba(0, 0, 0, 0.01)`). Hyprland's dual-Kawase blur engine treats this as an X-Ray aperture, creating frosted glass borders without blurring the panel's interior.

---

## 3. External Files Touched & Integration Seams

To integrate cleanly with the host system without fighting existing Omarchy defaults or causing split-brain UI states, specific integration seams are established across the filesystem:

```
~ (HOME)
├── .config/
│   ├── hypr/
│   │   ├── autostart.lua / autostart.conf     <- Launches 'qs --no-duplicate' on login
│   │   ├── bindings.lua / bindings.conf       <- Dispatches global shortcuts (quickshell:*)
│   │   └── looknfeel.lua                     <- Layer rules (xray, blur) for panel namespaces
│   ├── quickshell/                           <- Active configuration workspace (This repo)
│   │   ├── shell.qml                         <- Root Scope entry point, the only QML file at the root
│   │   ├── config.toml                       <- User settings (rounding, app grid, hide delays), shared with Hyprland
│   │   ├── islands/                          <- One file per island (and KeySounds), `import qs.islands`
│   │   ├── components/                       <- Shared pieces (BarVariants, scoops, GridPicker), `import qs.components`
│   │   ├── services/                         <- The seven singletons (Theme: live TOML theme; Skin: how it is drawn), `import qs.services`
│   │   ├── models/                           <- Plain JS, imported as "../models/X.js" from an island
│   │   ├── dev/                              <- ScoopTestPanel, `import qs.dev`
│   │   ├── bin/                              <- Helpers the islands run (pickers, audio outputs, cursor tracker)
│   │   ├── decorations/                      <- Vector SVG glyphs and assets
│   │   └── sounds/                           <- Key and lock sounds
│   └── omarchy/
│       └── extensions/omarchy-menu.jsonc     <- User menu overrides
├── .local/
│   ├── bin/                                  <- Executable shims installed ahead of /usr/bin in $PATH
│   │   ├── omarchy                           <- Pass-through CLI intercepting 'menu' commands
│   │   ├── omarchy-shell                     <- Intercepts OSD show/hide and routes to Quickshell
│   │   ├── omarchy-audio-output-volume       <- Audio key wrapper routing to AudioBar HUD
│   │   ├── omarchy-brightness-display        <- Brightness key wrapper routing to BrightnessBar HUD
│   │   ├── omarchy-menu*                     <- Menu wrappers routing to islands/OmarchyMenu.qml
│   │   ├── omarchy-theme-bg-next             <- Cycles theme and user backgrounds
│   │   └── omarchy-theme-bg-boot-intro       <- Starts the login intro once the Omarchy shell has loaded
│   └── state/
│       └── omarchy/
│           ├── current/theme/colors.toml     <- Read reactively by services/Theme.qml for live palette
│           ├── current/theme/nooxshell.toml  <- The theme's skin, if it has one: services/Skin.qml, and the Hyprland module for the windows
│           ├── current/theme.name            <- Watched by services/Theme.qml to detect theme switches
│           ├── current/background            <- Watched by islands/WallpaperPicker.qml
│           └── notifications.json            <- DND and sound settings for NotificationPanel
└── /usr/share/
    ├── omarchy/default/omarchy/              <- Fallback menu definitions and scripts
    └── applications/                         <- Desktop entries parsed for app icons & classes
```

### 3.1 Hyprland Configuration (`~/.config/hypr/`)
1. **`quickshell-islands.lua`** (installed by `install.sh`):
   - The single source of truth for everything the islands need from Hyprland.
   - Loaded from `hyprland.lua` with `require("hypr.quickshell-islands")`. The `hypr.` prefix is required: Omarchy's Lua bootstrap maps `hypr/x.lua` onto `~/.config/hypr/x.lua`, and only clears `package.loaded` for the `default.hypr`, `hypr` and `omarchy.current.theme` prefixes, so a top-level module name would never re-execute on `hyprctl reload`.
   - Owns the global shortcuts, the hardware keys, the X-Ray layer rule and the autostart of the shell. The wallpaper is Omarchy's own (background plugin + OWE).
   - Holds the Hyprland half of tile groups (§5.8): the global `QsTiles` table with `QsTiles.apply(tree)`, which rebuilds a workspace into a given dwindle tree, and the `SUPER + SHIFT + arrows` binds, which replace Omarchy's window swap with `QsTiles.key_move`.
2. **`autostart.lua` / `autostart.conf`**:
   - Retained for the user's own extra autostart processes. The `qs` launch lives in `quickshell-islands.lua` so it is not started twice.
3. **`bindings.lua` / `bindings.conf`**:
   - Maps physical keybindings to Quickshell's internal `GlobalShortcut` handlers using Hyprland's `hl.dsp.global(...)` dispatcher:
      - `SUPER + SPACE`: `quickshell:menuToggle`
      - `SUPER + ALT + SPACE`: `quickshell:appsToggle`
      - `SUPER + ESCAPE`, `XF86PowerOff`: `quickshell:systemToggle`
      - `SUPER + CTRL + C` / `H` / `S` / `R`: `quickshell:captureToggle` / `hardwareToggle` / `shareToggle` / `reminderSetToggle`
      - `SUPER + CTRL + E`: `quickshell:emojiToggle` (the emoji picker on the menu card)
      - `SUPER + CTRL + O`: `quickshell:toggleBarToggle` (shows the toggles island to read every toggle's state, in place of Omarchy's Toggle menu)
      - Every key Omarchy binds to a menu route is taken over, not just `SUPER + SPACE`: from 4.5 Omarchy dispatches them to its `omarchy.menu` plugin, which the installer disables, so a key left out would open nothing.
      - `SUPER + CTRL + W`: `quickshell:wifiToggle`
      - `SUPER + CTRL + B`: `quickshell:bluetoothToggle`
      - `SUPER + CTRL + I`: `quickshell:agentsToggle` (the agents island)
      - `SUPER + CTRL + T`: `quickshell:timeToggle`
      - `SUPER + CTRL + P`: `quickshell:batteryToggle`
      - `SUPER + CTRL + SPACE`: `quickshell:wallpaperToggle`
      - `SUPER + SHIFT + CTRL + SPACE`: `quickshell:themeToggle`
      - `SUPER + ALT + N`: `quickshell:notifToggle` (Notification DND: hides toasts and mutes app notification sounds via `bin/notification-sounds`)
      - `SUPER + ALT + M`: `quickshell:micToggle` (Microphone mute)
      - `SUPER + ALT + C`: `quickshell:cursorXRayToggle` (Cursor X-Ray mode)
      - `SUPER + ALT + I`: `quickshell:stayAwakeToggle` (Stay awake / idle inhibition). Omarchy's own idle toggle on `SUPER + CTRL + I` is replaced by `quickshell:agentsToggle`.
      - `SUPER + ALT + L`: `quickshell:nightLightToggle` (Night light blue light filter)
      - `XF86RFKill`: `quickshell:airplaneToggle` (Airplane mode all radios)
      - `Caps_Lock`: `quickshell:capsLockChanged`, bound `non_consuming` (the key still locks) from `M.listen_bindings`, which are not unbound first. Not a key for the user: it tells the toggles island to read the Caps Lock LED, which it otherwise polls only every 5 s.
   - Using `global` shortcuts eliminates intermediate shell spawns, routing keystrokes straight to Quickshell's event loop.
4. **`looknfeel.lua`**:
   - Holds the user's own compositor preferences (decoration, opacity).
   - Gaps, blur, `decoration:rounding` and the window opacity (`active_opacity`, `inactive_opacity`) are owned by `quickshell-islands.lua`, which loads after it. They are read from `~/.config/quickshell/config.toml`, so set them there, not here. A theme's skin may give the windows a rounding of their own and a border (`M.rounding()`, `M.border()`, §5.11); `general:border_size` is 0 otherwise.
   - The X-Ray layer rule for the island panels now lives in `quickshell-islands.lua`. It is built from `M.island_namespaces`, one rule per namespace:
      ```lua
      M.island_namespaces = {
        "workspaces-panel-main", "time-panel-main", "wifi-panel-main",
        "bluetooth-panel-main", "audio-panel-main", "brightness-panel-main",
        "battery-panel-main", "notification-panel-main", "toggle-panel-main",
        "cursor-xray-main", "quickshell-omarchy-menu", "scoop-v2-inspector",
        "quickshell",
      }
      -- for each: blur = true, xray = true, ignore_alpha = 0.005
      ```
     Renaming a `WlrLayershell.namespace` without updating this list silently drops that island's blur.
   - The same rule gives the islands `no_anim` and `animation = "none"`. An island's window maps as the island starts out of the screen edge, and Omarchy's layer animation would fade the whole surface in over about 140 ms on top of that: the island is see-through at first, frosted where it should be solid. A renamed namespace loses this too.
   - The full-screen backdrops (`quickshell-wallpaper-grid`) and the transparent twin-dismiss catchers (`components/TwinDismiss.qml`: `wifi-`, `bluetooth-`, `audio-`, `battery-` and `notification-panel-twin-dismiss`) are deliberately excluded: blurring them costs a pass and changes nothing.
   - The picker grids (`quickshell-wallpaper-grid`, `quickshell-theme-grid`) get `no_anim`: they open zoomed into the wallpaper on screen and close zoomed into the new one, so a layer animation of Hyprland's own would show as a frame popping in or fading out over a desktop it already matches.

### 3.2 System Interception Shims (`~/.local/bin/`)
Because Omarchy ships with built-in scripts and hotkeys that target `/usr/share/omarchy/shell`, executable wrapper shims are deployed in `~/.local/bin` (which is placed before `/usr/bin` in `$PATH`):
- **`omarchy-shell`**: Intercepts `osd show` calls generated by hardware media keys or daemons, parsing payload JSON to summon `AudioBar` or `BrightnessBar` rather than the stock on-screen display.
- **`omarchy-audio-output-volume`**: Applies volume adjustments using `pactl` against the active physical sink, then issues `qs ipc call audioBar open`, which re-reads the level.
- **`omarchy-brightness-display` / `omarchy-brightness-display-ddc`**: Applies backlight steps via `brightnessctl` or DDC/CI, then invokes `qs ipc call brightnessBar open`.
- **`omarchy-menu` / `omarchy-menu-input` / `omarchy-menu-select` / `omarchy-menu-emoji`**: Routes menu invocations to `islands/OmarchyMenu.qml`. If `qs` is stopped, it cleanly falls back to `/usr/bin/omarchy-menu`.

### 3.3 Dynamic State & Theme Files (`~/.local/state/omarchy/`)
- **`colors.toml` & `theme.name`**: `services/Theme.qml` attaches `Quickshell.Io.FileView` watchers with a 50ms debounce timer to these paths. Changing themes via the Omarchy CLI immediately updates all colors across every active bar without restarting Quickshell.
- **`nooxshell.toml`**: the skin a theme may carry, in the same directory, read together with the colors (§5.11).
- **`~/.config/quickshell/config.toml`**: `services/Theme.qml` watches this file too. `rounding` (0-20; larger values are capped, since the panels are laid out for radii up to `Theme.unit`) drives `Theme.rounding`, which every scoop, island corner and the screen bezel derive from, and on each load the shell pushes the same value to Hyprland with `hyprctl eval`, so window corners change live. Content sizing (padding, header heights, label sizes) uses the fixed `Theme.unit` instead, so only the curves and the room each panel leaves for them change with the rounding. `quickshell-islands.lua` reads it as well, so a `hyprctl reload` keeps the value. `two_column_app_grid` (`true`/`false`, default `true`) drives `Theme.twoColumnAppGrid`, which switches the apps menu between a two-column grid and the single list; it is shell-only. `hide_delay` (seconds, default 3.5) drives `Theme.hideDelay`, the auto-hide wait of the time, Wi-Fi, Bluetooth, audio, brightness and battery islands; the toggle HUD waits 5/7 of it (`Theme.toggleHideDelay`). `workspace_hide_factor` (0-1, or a percentage above 1, default 0.43) sets the workspace bar's wait as a fraction of it (`Theme.workspaceHideDelay`). The installer ships a default but never overwrites an existing copy.
- **`current/background`**: the pickers read this symlink to open on the wallpaper on screen, and repoint it when they apply one.

### 3.4 The Pickers (`components/GridPicker.qml`)
`islands/WallpaperPicker.qml` and `islands/ThemePicker.qml` share one zooming grid, `components/GridPicker.qml`. It opens zoomed into the wallpaper on screen and pulls back to the cards; choosing a card zooms into it until it fills the screen; cancelling zooms back into the card it opened on, wherever the selection has moved. Each card has a thumbnail for the grid and a still, decoded at screen size, that the zoom lands on, so the hand-off to the real desktop is seamless.

Opening is paced by Qt's image reader, which decodes one picture at a time. The thumbnails are therefore card-size copies (880x496 JPEGs under `~/.cache/nooxshell/thumbnails`, `card_image` in `bin/picker-common.sh`), not the 5K originals, and the grid asks for pictures in the order the opening needs them (`wants()`): the still it opens out of, then the cards in view, which are all it waits for, then the rest once it is on its way. A scan never waits for a copy: it prints the original for a card whose copy is missing or stale and makes the copy behind itself, detached from its output (`build_cards`). So that even the first open finds them, the grid runs its picker's `scanCommand` once shortly after the shell starts and after each theme change (`Theme.revision`), with the output dropped.

The pointer is read in one place, the full-screen `floor` MouseArea under the cards, and the card under it comes from the layout's arithmetic (`cardAt`), not from hover events on the cards: cards that slide under a resting pointer would report it as entering them. Selecting by pointer never scrolls. Scrolling to a hovered card slid the next one under the pointer, which selected it, and the grid ran to its end. The ribbon moves for the pointer only in a strip at each side of the screen (`edgePull`, a `FrameAnimation` that runs while the pointer is in it) and for the wheel; a key takes the selection, centres it, and disarms the pointer until it next moves.

The zoom is the only transition. Omarchy's own would otherwise replay underneath once the grid steps aside, so the pickers apply their choice through helpers in `bin/` that skip it:
- **`picker-set-background`** is `omarchy-theme-bg-set` with `background setInstant` instead of `set`. A background with an intro hands over to OWE (`owe intro --start first-frame`) every time it is set, not only on a theme change as in Omarchy, and the script returns once the video is moving. `omarchy-theme-bg-next` uses it for backgrounds with an intro too.
- **`picker-set-theme`** runs `omarchy-theme-set` with `OMARCHY_THEME_SKIP_BACKGROUND=1` (palette and app themes only, no reveal or intro cover), then sets the theme's background through `picker-set-background`.
- **`picker-themes`** chooses the background a theme lands on the way `omarchy-theme-set` does (the user's backgrounds first, the one the theme was last left on, the next one when re-applying the current theme). A theme card's zoom lands on that background, or on the first frame of its intro, not on the theme's preview.
- **`picker-wallpapers`** lists the current theme's backgrounds. A background with an intro gets the intro's first frame as its landing still, so applying it zooms into that frame and the video takes over from it; opening and cancelling still show the background itself (`openStill`). Both scanners cache the card copies, JPEG-XL conversions and intro frames under `~/.cache/nooxshell/thumbnails`.

---

## 4. System Dependencies & Services

The following core packages, daemons, and system utilities power this setup:

| Dependency | Purpose | How It Is Utilized |
| :--- | :--- | :--- |
| **`quickshell`** (`qs`) | Core UI Engine | Runs the QML desktop shell and manages layer surfaces |
| **`hyprland`** | Display Server | Handles Wayland compositing, window placement, and IPC events |
| **`omarchy`** | System Integration | Provides `omarchy-shell`, `omarchy-menu`, `omarchy-bluetooth-device`, `omarchy-network-band` |
| **`NetworkManager`** | Networking | Backs `Quickshell.Networking` (Wi-Fi scans, signal strength, auth) and `nmcli` rescans |
| **`pipewire` / `wireplumber`** | Audio Subsystem | Sink management and volume control (`pactl` / `wpctl`) |
| **`upower`** | Power Management | Backs `Quickshell.Services.UPower` for battery tracking |
| **`brightnessctl`** | Hardware Backlight | Adjusts internal display panel luminance |
| **`jq`** | JSON Processor | Parses menu JSONC files, network dumps, and notification data |
| **`fontconfig`** (`fc-cache`) | Font Cache | Rebuilds the user font cache after NooxFont is installed or removed |
| **`uwsm`** (`uwsm-app`) | App Session Manager | Launches desktop apps in isolated systemd scopes |
| **`NooxFont`** | Typography | The shell's typeface: island titles and readouts (`Theme.displayFont`). Ships in `fonts/` under the SIL OFL 1.1 and is installed to `~/.local/share/fonts/nooxshell/` (opt-out). Without it `services/Theme.qml` uses the system font |

---

## 5. How It Works (Internal Mechanics)

### 5.1 Root Scope Initialization (`shell.qml`)
```qml
//@ pragma DefaultEnv QS_NO_RELOAD_POPUP=1
//@ pragma DefaultEnv QSG_RENDER_LOOP=threaded
import qs.dev
import qs.islands
import qs.services
import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    // The theme arrives over IPC: omarchy-theme-set replaces the theme
    // directory, which breaks a file watch.
    IpcHandler {
        target: "shell"
        function ping(): string { return "ok" }
        function applyTheme(colorsB64: string, shellB64: string): string { /* Theme.loadColors(...) */ }
    }

    WorkspaceBar{}
    TimeBar{}
    BatteryBar{}
    AudioBar { id: audioBar }
    BrightnessBar { id: brightnessBar }
    // Hover to open for the left edge the two share.
    LevelsPicker {
        audio: audioBar
        brightness: brightnessBar
    }
    WifiBar { id: wifiBar }
    BluetoothBar { id: bluetoothBar }
    AgentsBar { id: agentsBar }
    // The plugins in the same corner, a panel each.
    PluginPanels{}
    // Hover to open for the corner they all share.
    NetworkCorner {
        wifi: wifiBar
        bluetooth: bluetoothBar
        agents: agentsBar
    }
    RoundedOverlay{}
    OmarchyMenu { id: omarchyMenu }
    NotificationPanel{}
    ScoopTestPanel{}
    WallpaperPicker { id: wallpaperPicker }
    ThemePicker { id: themePicker }
    // Hover to open for the bottom edge: the menu, its Apps list and the
    // two pickers, one button each.
    MenuPicker {
        menu: omarchyMenu
        wallpaper: wallpaperPicker
        theme: themePicker
    }
    ToggleBar{}
    CursorXRay{}
    TileGroups{}

    // Only while on: nothing plays and no keys are reported otherwise.
    LazyLoader {
        active: ToggleState.keySounds
        source: Qt.resolvedUrl("islands/KeySounds.qml")
    }
}
```

Pragmas are only honored before the first `import` statement. `Scope` and `LazyLoader` come from Quickshell, `IpcHandler` from Quickshell.Io; `QtQuick` is there for `Qt.atob` and `Qt.resolvedUrl`.

`shell.qml` is the only QML file at the root. The islands come from `import qs.islands`, the test panel from `import qs.dev`, and `ToggleState` and `Theme` from `import qs.services`. Quickshell loads the config through `qs:@/qs/…` URLs, follows each `import qs.<dir>` line in a file's header, and synthesizes a `qmldir` for that directory, listing a file as a singleton when `pragma Singleton` is in its header. Every file reaches a singleton through the one `qs.services` URL, so each singleton exists once. `Qt.resolvedUrl("islands/KeySounds.qml")` keeps the `qs:` URL for a `.qml` file, so KeySounds reaches the same singletons. JS models are imported by a path relative to the importing file (`import "../models/X.js"`), and assets by root-relative paths (`Quickshell.shellPath("decorations/…")`), since a relative URL resolves against the directory of the file that names it.

All components are declared as top-level children of a root `Scope`. They share the same memory space, enabling fast, zero-latency communication via QML singletons (`services/Theme.qml`, `services/PopoutCoordinator.qml`).

---

### 5.2 Single-Vector Scoop Contours (`components/ScoopV2.qml` & `components/ScoopContour.qml`)
Traditional panel shells use rectangular boxes with borders that awkwardly cut off against screen edges. This setup implements single-vector Bezier curves:

```
Screen Top Edge
─────────────────────────────────────────────┐
(0,0)                                        │
  │     Concave Transition (PathArc)         │
  └─╮                                        │
    │                                        │
    │               Main Island Body         │
    │                                        │
    └───────────────────────╮                │
                            │                │
            Convex Corner ──╯                │
```

- **Concave Curves**: `PathArc` with counterclockwise direction anchors flush to the screen edge.
- **Convex Curves**: `PathArc` with clockwise direction rounds the floating corner.
- **Inset Stroke Math**: Non-screen edges are indented by `borderWidth`, and a centered stroke of `2 * borderWidth` is rendered flush with the bounding box, preventing clipping artifacts.
- **Stepped corners** (a skin's `corners = "stepped"`): `outlinePath()` describes the outline with the same arcs and lines, and `woven()` turns that string into a flight of steps, a quarter turn at a time and on whole pixels. The turn at the end of a flare (`cap()`) becomes a step of its own.
- **Positions Supported**: `topLeft`, `topCenter`, `topRight`, `centerLeft`, `centerRight`, `bottomCenter`, `bottomLeft`, `bottomRight`.

#### Coming out of the edge (`components/Spring.qml`, `components/Reveal.qml`)

An island does not slide on screen as a finished piece. Its box still travels (the content, the hover area and the input mask ride on it), but its `ScoopV2` stays on the screen edge and reaches out to the box's far side, so what is seen is the edge swelling into the island.

- **`Spring`** is a value on a damped spring: bind `target`, read `value`. It is stepped by each frame's own time with the exact solution (`FrameAnimation`), so it is the same at any refresh rate, and it carries its velocity, so a target that changes mid-flight bends the motion instead of restarting it. `bounce` (from `Theme.bounce`, `bounce` in `config.toml`) sets the damping; `reach` caps the overshoot in pixels, so a 500 px panel does not wobble ten times as far as a 50 px pill; `calm` is the no-bounce spring for an island going away; `held` freezes the value; `animated: false` makes it follow at once. It asks for frames only while it moves.
- **`Reveal`** is a `Spring` from 0 (gone) to 1 (in place) with `shown` and `travel` (the island's depth). Its `swing` (0 in place, `-travel` gone, above 0 on the bounce) goes to `ScoopV2.offset`; its `offset`, the same stopped at 0, goes to the box (its `y`, `x`, a margin or a `Translate`). So the box never leaves the screen edge and only the outline swings past it: the hover area and the input mask, which are the box, stay under a pointer resting on the edge. It is a fraction so that the hidden position can follow the island's size without lag. Windows stay mapped while `value > 0`.
- **`ScoopV2.offset`** lays the contour from the screen edge to the box's far side. From `progress` (the depth out, as a fraction) it derives the breadth (`leastBreadth`, 0.8 of the island's, at first; what is missing comes off the ends that are free, so a corner island stays in its corner) and the radii: `ScoopContour` draws every arc with separate x and y radii, shrunk to fit while there is little depth and never grown past their own. At `offset: 0` the contour is the item, pixel for pixel what it was before. `contentOpacity` keeps the content back until there is a body to hold it; each island binds its content root's `opacity` to it.
- **Sizes** (`width`, `height`) ride `Spring`s too, with `held: !islandReveal.shown` and `animated: islandReveal.value > 0`: an island leaves at the size it had and comes back already the size it should be.
- Every island's window is the whole screen, the hover pickers' too, with a mask that keeps all of it but the island click-through: a window no bigger than its island would cut the bounce off flat, and has no screen edge for `Repel` to write at.
- **The windows give way** (`components/Repel.qml`, `components/repel.frag`, `QsRepel` in the Hyprland module). See below.
- **The content never shows outside the outline.** Two rules hold that. The outline is formed (full breadth, its own radii) from `ScoopV2.formedAt` of the way on, and `contentOpacity` is 0 before that, so the outline around visible content is the resting one or more. And a `Spring` passes its target only upwards, and once: growing, a box swings past its size and comes back down without dipping under; shrinking, it lands. A box is therefore never smaller than the size its content was laid out for. A render of every position's resting outline over its outline at each stage must show none of the first outside the second.

#### The windows give way (`components/Repel.qml`, `components/repel.frag`, `QsRepel`)

A shell cannot move another window's pixels. Hyprland can bend the whole frame: `decoration:screen_shader` is a fragment shader it runs over every finished frame, after every layer is composited. `components/repel.frag` is that shader, and what it bends is therefore the screen as it is that frame. Nothing is captured and nothing is still: a video beside the island plays on while it is shoved, a workspace slides under it.

Three parts, in three places:

- **`Repel`** (QML, first child of an island's full-screen window) watches its `ScoopV2`'s `outline` (the box around what is drawn, with `onTop`/`onLeft`/… for the sides that lie on a screen edge, and `outlineArm` for the L's second arm) and works out how hard each free side shoves.
- **`repel.frag`** (GLSL ES 3.00, loaded by Hyprland from the installed path, not by Qt) does the bending.
- **`QsRepel`** (Lua, `hypr/quickshell-islands.lua`) puts the shader on and takes it off.

How they meet:

- **At rest there is nothing**: no screen shader in Hyprland, no cells, no ticker. A change of the outline starts a `FrameAnimation`; from then on the outline's box is measured once a frame, in the window's `afterAnimating`, which is after every spring has stepped (measured from its own tick it could be a frame behind, and a frame is 80 px of a panel on its way out).
- **A side moving faster than `wakeSpeed`** (120 px/s; a clock growing a digit is not) wakes it: it takes a slot (`models/RepelSlots.js`, a `.pragma library` shared by every `Repel`, since the shader reads four at the most) and, if it is the first island moving, calls `Hyprland.dispatch("function() if QsRepel then QsRepel.set(true) end end")`, the path the cursor X-Ray uses.
- **`QsRepel.set(true)`** saves `decoration.screen_shader` and `debug.damage_tracking`, sets the first to the installed `components/repel.frag` and the second to 1. `set(false)` puts both back 150 ms later, unless asked again meanwhile; and it puts them back by itself after 4 s, for a shell that died mid-flight. A screen shader of the user's own is left alone, and then nothing is shoved.
- **Why `damage_tracking = 1`.** Hyprland draws only what changed, into a cleared work buffer, and runs the screen shader over that buffer. A shader that reads a pixel from a little way off reads cleared pixels wherever the neighbour was not redrawn: black, around whatever had just changed. Mode 1 draws each frame whole. An island's window is the whole screen and Qt damages all of it at every frame it draws, so this is what an island in motion costs already.
- **Hyprland tells a screen shader nothing.** `time` and the pointer uniforms are zeroed unless damage tracking is off altogether, and there is no way to pass a uniform. So `Repel` writes what the shader needs into the frame: a column of cells, 2 px wide, down the left edge of the island's own window, each a 12-bit number at four bits a channel (colours that are whole fifteenths, which an 8-bit frame keeps exactly). A slot is fourteen cells: two fixed numbers, the screen's width in the shell's pixels (the frame's width over it is the scale), the island's box, its edge flags and radius, the four sides' shove, the spread, and a sum. The cells' place and height are fractions of the screen's height, so the shader finds them at any scale without being told it. A slot that does not add up is no slot, and with no slot the frame passes through untouched. The shader paints the column over with what is beside it.
- **In the island's own window, not one of their own**, because a surface's contents reach the compositor together: the box in the cells is the island's box in that same frame. Written from another window they could be a frame apart, and a frame is 80 px.
- **The cells are drawn from `lead` (40 ms) after waking**, by when the shader is on; before it they would show as a dotted line. The shove takes that long to start anyway.
- **Nothing is read from inside an island, and nothing in it moves.** The frame has the island in it, not what is under it, so unlike a push in the physical sense the screen right at the island's edge stays put: the shove is nothing at the box's edge, whole `seal` away from it (3.2 times the shove, so the screen between is drawn out to less than twice its size where that is steepest, and not into streaks), and falls off over `spread` from there. An edge going in reads from further off instead, which only bunches the screen up, and needs a shorter seal. The L is two slots, and the rounded corner between its arms is in neither box: the shader joins the two with a smooth minimum and holds the fillet still.
- **The shove outlasts the flight.** An island is in place within about 130 ms. So each side keeps its peak speed (`kick`) for `lead` and `grip`, and it wears off over `hold`: `reach * tanh(kick / fullSpeed)`, negative for a side going in. What is seen is the windows giving way as the island lands and coming back. The island's window stays mapped while `busy` (each island's `visible: … || repel.busy`), or the cells would go with an island that leaves and the windows would snap back.
- **It ends** when the island is all but still and the shove is under half a pixel: the slot is given back, and the last island to rest calls `QsRepel.set(false)`. One motion never holds the shader longer than 2 s.
- **Checked off the desktop**: `repel.frag` compiles and links against Hyprland's own vertex shader (`render/shaders/tex300.vert.inc` in its headers) in a surfaceless GLES 3 context on this GPU's driver, and a rig that stands a `ShaderEffect` in for the compositor's last pass runs the same shader body over a rendered scene: no island pixel changes, nothing moves while nothing shoves, the cells never show, at scales 1, 1.25, 1.5 and 2 and at every island position. What Hyprland itself does with it (the Lua switch, the exact colours of the cells in its frame, which way up its texture coordinates are) is only seen on a desktop.
- **What it replaced.** The first version took one screen capture per motion and drew it back bent. The picture went stale whenever the screen changed under it, was announced as a screencast, and showed `no_screen_share` windows black. Hyprland 0.57's blur variants (`decoration:blur:variant`: acrylic, ripple, water, …) are also live and also refract, but the variant is one global setting for every blurred surface, and what drives them (pointer clicks and movement) is inside the compositor.
- **The windows themselves** (`QsMotion` in the Hyprland module) are not the shell's to move, so their motion is set, not drawn: `QsMotion.set(springs, bounce, wobble)` defines a Hyprland curve of type `spring` (`nooxSpring`: a natural period of 0.2 s, shorter than the islands' `Theme.springResponse` because windows are opened several in a row, and the damping ratio at which it passes its target by 6.5% × `bounce` of the way) and puts the `windows` animation on it. `nooxPop` is the same spring with a swing of 13% × `bounce`, for `windowsIn` and `windowsOut` alike (`popin 80%`): a pop travels a fifth of the window, and at the push's share its bounce would be 3 px. `fadeIn` and `fadeOut` are eases timed to it. It also sets `decoration.wobble` (`enabled`, `intensity` = 0.4 × `wobble`, `stiffness` 800, `damping` 26). The wobble's spring matters as much as the windows': Hyprland holds a moving window's picture back by a share of each step and lets it go on that spring, so on its defaults (200 and 12) the picture was still moving at 600 ms where the window had arrived in 280, and windows opened quickly seemed to queue. Hyprland itself never makes one window wait for another's animation. A closing window is a snapshot, which does not wobble. Hyprland's spring runs from 0 to 1 over the way travelled, so the swing is a share of the way and cannot be capped in pixels as `Spring.reach` caps an island's. The module calls it as it loads, with `config.toml`'s values, and `services/Theme.qml` calls it over `hyprctl eval` whenever it reads the file. Hyprland cannot be asked what an animation was, so turning `window_springs` off in a running session runs `hyprctl reload`, which lets Omarchy's own lines stand; the wobble options are read first and put back. `QsMotion.supported()` (is `decoration.wobble.enabled` a known option) guards all of it: `hl.curve` reports an unknown curve type as a config error and does not raise, so a `pcall` would not keep the error bar away on an older Hyprland.
- A window no bigger than its island has no screen around it to write cells at the edge of. The brightness pill's window and the hover pickers' (`components/HoverPicker.qml`) are the whole screen for that reason alone; a mask keeps all of it but the island click-through. A hover picker's window is made as it opens and dropped once it has gone, so its owner waits for `repel.busy` to end as well as for the way out (`unmountIfDone`).

---

### 5.3 Multi-Monitor Variants (`components/BarVariants.qml`)
Quickshell's native `Variants` component is wrapped to provide three monitor modes:
1. **`primaryOnly: true`**: Restricts the panel to the primary monitor, `Theme.primaryScreen`: the one `primary_monitor` in `config.toml` names, else (unset, or not connected) the first screen Quickshell lists (e.g. `WifiBar`, `BluetoothBar`, `NotificationPanel`, `NetworkCorner`). It is also the fallback when Hyprland has not reported a focused monitor.
2. **`allScreens: true`**: Replicates the component across every connected display (e.g. `RoundedOverlay`).
3. **Dynamic Active Screen (Default)**: Tracks `Hyprland.focusedMonitor` to render HUDs (like `AudioBar` and `BrightnessBar`) on the monitor where the cursor and focus currently reside. There is one window, and the screen is a property of its entry (`modelData.screen`): a `Variants` destroys and rebuilds a delegate whose value changes, which cost each focus change eight windows. `modelData.leaving` holds an island on its screen while it goes out, and `pinnedScreen` while it is expanded.
4. **Twin Dismissal** (`components/TwinDismiss.qml`): while a panel is open (Wi-Fi, Bluetooth, volume, battery, the notification history), a transparent full-screen window covers every monitor the panel is not on, and a click there emits `dismissed`, which closes the panel. Each island passes its `<island>-panel-twin-dismiss` namespace and the screens to leave out (its own BarVariants' `targetScreens`, or its pinned screen).

---

### 5.4 Mutually Exclusive Popout Coordination (`services/PopoutCoordinator.qml`)
```qml
pragma Singleton
import QtQuick

QtObject {
    property string active: ""    // "wifi" | "bluetooth" | "agents" | "menu" | "audio" | "plugin:<id>"
    readonly property bool cornerHeld: /* one of the panels in the top-right corner */
    property string activeHud: "" // "audio" | "brightness"

    function claim(name) { active = name }
    function release(name) { if (active === name) active = "" }
    function claimHud(name) { activeHud = name }
    function releaseHud(name) { if (activeHud === name) activeHud = "" }
}
```
- When a user opens `WifiBar`, it calls `PopoutCoordinator.claim("wifi")`.
- `BluetoothBar` and `OmarchyMenu` observe `active` and automatically collapse if another panel claims ownership.
- Fleeting HUDs (Audio and Brightness) are tracked independently via `claimHud()`, allowing volume adjustments without dismissing an open menu.

---

### 5.5 Wayland Input Masking
```qml
PanelWindow {
    exclusionMode: ExclusionMode.Ignore
    mask: Region {
        item: root.isExpanded ? null : cardContainer
    }
}
```
- When collapsed, only `cardContainer` intercepts mouse pointer events. The entire surrounding screen remains transparent to pointer clicks.
- When expanded, `mask` is set to `null` (capturing full-screen input) so clicking outside the island dismisses the panel.

---

### 5.6 Keyboard-First Navigation & The 75ms Focus-Prime
Directly requesting keyboard focus on a Wayland layer surface can trigger race conditions against compositor focus policies. To resolve this:
1. When a popout opens, it requests `WlrKeyboardFocus.Exclusive` for 75ms via `focusPrimeTimer`.
2. This forces Hyprland to cleanly transfer keyboard input to Quickshell without flicker.
3. Once the 75ms timer fires, it transitions to `WlrKeyboardFocus.OnDemand`.
4. Inside the panel, a `FocusScope` captures <kbd>Tab</kbd>, <kbd>Shift+Tab</kbd>, arrow keys, <kbd>Enter</kbd>, and <kbd>Esc</kbd>.

---

### 5.7 Asynchronous Subprocess Execution (`Quickshell.Io`)
All system commands run asynchronously using Quickshell's native `Process` and `StdioCollector` / `SplitParser` primitives. This ensures the 60fps render loop never stutters, even during long-running operations like Wi-Fi network scans or icon tree indexing. Polling guards (`if (!proc.running) proc.running = true`) prevent process stampedes under rapid key repeats.

### 5.8 Tile Groups (`islands/TileGroups.qml`, `models/TileTree.js`)
Dwindle keeps each workspace as a binary tree of splits, but its own commands only act on the parent of one window, so a branch of several windows cannot be moved. Tile groups move whole branches.

- **Reading the tree.** `TileTree.build` works the tree out from the window rects in `Hyprland.toplevels`: every dwindle split is a straight line from edge to edge of its box, so finding such a line through the gaps and recursing gives the tree back. Where two lines would do (a 2×2 grid), the tree the shell last built on that workspace decides, then the line nearest the middle.
- **Dots.** One per split except the root, at the middle of its line (`TileTree.handles`), drawn on a full-screen `WlrLayer.Top` surface (`quickshell-tile-groups`). Its input mask is 24 fixed `Region`s that follow the dots (regions created on the fly are not picked up reliably), so the dots win the pointer over Hyprland's border resize grab while the rest of the screen stays click-through.
- **Picking.** Hover picks for exactly as long as the hover; a click pins. `QsTiles.armed` in Hyprland mirrors the pick, so the `SUPER + SHIFT + arrows` binds call back into the shell (`quickshell:tilesMove*`) instead of swapping a window. A key move keeps the pick while Super is held; a one-shot `input.keyboard.key` listener in Lua reports the release (`quickshell:tilesHoldEnd`). Super is recognised by elimination (any release but Shift or an arrow), so a remapped Super works.
- **Moving.** `TileTree.neighbour` finds what a group trades places with one step over, `TileTree.swapped` builds the new tree, and `QsTiles.apply` rebuilds the workspace into it in one Lua call: float every window but the first, then tile each back with `preselect`, unfloat and `splitratio … exact`, the same path dwindle takes for a new window.
- **The joined look.** A second surface on `WlrLayer.Bottom` (`quickshell-tile-groups-fuse`), under the windows, fills the picked group's inner gaps and the window corners that face into the group (`TileTree.fusion`) in `Theme.background` at Hyprland's window opacity, so the group reads as one piece. Being underneath, nothing it draws can cover a window, and nothing reaches under one either: the windows are see-through, and a fill behind them darkens them. Where an inner seam meets the group's edge it ends in a round-tipped notch.

### 5.9 Key Sounds (`islands/KeySounds.qml`)
A switch sound on every key press and release, and a lock sound as the screen locks, through the built-in speaker only.

- **Keys.** Hyprland sees every key; the shell does not. While the sounds are on, `QsKeys.set(true)` adds an `input.keyboard.key` listener in Lua that dispatches `quickshell:keySound<Name>` for each event. The name is the sound, never the key: `R0`-`R4` by keyboard row, `Space`, `Enter`, `Backspace`, and `Up*` for releases. `Super+W` on its own (it closes the window) sounds as `Enter`, and its release as `UpEnter`. Off, there is no listener at all. A Hyprland reload starts with none, so the shell asks again on `configreloaded`.
- **Lock.** Omarchy's own shell locks the screen, from any path (key, menu, idle, lid), and announces it nowhere a client can listen: Hyprland has no lock event and logind is not involved. Its lock service does log each step to the plain-text `log.log` of its Quickshell instance, among them `omarchy lock <time> session-locked=true`, once per lock, as the lock screen covers the display (about 500 ms after the request, which waits for the screens to settle). `islands/KeySounds.qml` follows that file with `tail -F` and plays `sounds/lock/lock_sound.wav` on that line, so the click lands with the lock screen. The instance is the newest link in `$XDG_RUNTIME_DIR/quickshell/by-shell/<md5 of $OMARCHY_PATH/shell/shell.qml>/` (finished instances leave theirs behind), looked for again every 5 s so a restarted Omarchy shell is picked up. If Omarchy changes that log line, the lock goes silent and nothing else breaks.
- **Loading.** `shell.qml` holds `islands/KeySounds.qml` in a `LazyLoader` that is active only while `ToggleState.keySounds` is on, so with the sounds off nothing is listening and nothing plays. The toggle is kept in `~/.local/state/nooxshell/key-sounds`.
- **Playback.** Each sound is its own `pw-play --target <speaker>` process, started with `Quickshell.execDetached`; PipeWire mixes the overlapping ones. The speaker is the best `alsa_output.pci-*` sink from `pactl list short sinks`, read again whenever `pactl subscribe` reports a sink added or removed: HDMI and DisplayPort never count, a sink named for the speaker beats an analog one, which beats anything else. With no such sink nothing plays. At most 40 sounds start in any second. The samples are 48 kHz mono WAV in `sounds/keys`, see its `LICENSE`; Enter's pistol shot is a Pixabay clip under the Pixabay Content License, also noted there.
- **Why not Qt Multimedia.** The first version played `SoundEffect`s inside the shell. Qt 6.12's audio backends, PipeWire and PulseAudio both, handle an audio device going away (a WirePlumber restart on resume, a Bluetooth disconnect) on a background thread and can leave the main thread polling a closed socket: the shell froze at full CPU, logged `QSocketNotifier: Invalid socket` millions of times and filled `/run/user` until nothing could start. Repeated WirePlumber restarts reproduce it with a bare `SoundEffect`. A `pw-play` that hits trouble takes only itself down, and the shell never loads Qt Multimedia.

### 5.10 Hoox, the Companion (`islands/Hoox.qml`)

- **Place.** He is at `u` along one of the four edges and `v` in from it (`models/HorseGround.js`). `u` runs once around the screen, so walking, corners and the islands under him are the same arithmetic on every edge, and only `toScreen` and the angle he is drawn at differ.
- **Windows.** The band (`companion-main`, Top layer, under the islands) lies along the one edge he is on, 174 px deep at his default size: Hyprland redraws that and not the screen. It is unmapped, turned and mapped again while he is past the end of an edge, where nothing of him shows. A second window, the whole screen, exists only while he is carried or thrown, and while he is carried there is one on every monitor without a fullscreen window, so that he is whole between two of them. Their input masks are empty; the drag goes on in the band, which holds the pointer from the press, so the band stays on the monitor he was picked up on until he is let go (`rehome`). Hyprland holds the pointer there only while some window has the keyboard: on a desktop with none focused he cannot be dragged. Neither window takes the strip that hover to open needs, and the band takes the keyboard (`Exclusive`) and the pointer all along it only during his run.
- **Pictures.** `src/hoox/build.js` (Node, no packages) draws every pose and writes one indexed PNG strip for each, and their sizes and timings to `models/HooxSprites.js`. Neither is edited by hand. `components/HorseStrip.qml` shows a frame by moving the strip behind a hole of a frame's size. `bin/hoox-coat` dyes a coat by rewriting the palettes into `~/.cache/nooxshell/hoox/`.
- **Time.** A pose's clock is a `Timer` set to the length of the frame on show, so a held frame is no wakeups. Walking is a 24 Hz timer, one art pixel a step. `FrameAnimation` runs only for a gallop, a jump, a fall, a throw and his run. All of it stops with no window, and after 15 idle minutes.
- **Plans.** What he is at is a list of steps with a rank (`models/HorseMind.js`: 0 his own idea to 4 a hand on him); something new takes over only from the same rank or a lower one. `next()` adds what lies between two steps: getting up, sitting down, coming into view.
- **Ground.** Every `Repel` already measures its island's outline as it moves, and tells `services/Companion.qml`. An island up to 64 px deep is walked on; from behind a deeper one he runs out.
- **His run.** A click makes a plan of it (`toStart`): off the side he is on (`drop`), to the corner (`go`), up on the score as it comes out under him (`mount`, `score.top`), `rear`, and off it (`leap`), an arc of half a second whose clock slows to a sixth at the top (`glide`). Asked again meanwhile, he skips to the next of these. While `called` is true nothing else may give him one. `components/HorseCourse.qml` is loaded into the band by `mount()` and gone 3 seconds after the crash, or as he gives the keyboard back; it has the keys and the pointer, and hands back the points, how far up the screen he is (`along`), how high (`lift`) and what he does (`gait`), so he is still drawn by the same `HorseSprite`. A frame moves one item with everything on it, and what comes takes one of a fixed number of places in it. The rules are `models/HorseRun.js`, plain JavaScript in art pixels and seconds: after changing them run `node src/hoox/test-run.js`, in which a bot has to get through 300 runs. He has a slowest and a fastest speed, both rising over 75 s, and his place between the start and the middle of the screen is his speed between the two; the gap after a thing is a jump at the fastest speed and some to spare, so any speed gets through. A bird's way to its place depends on the distance and not on the time, so a run is as fair on an ultrawide screen as on a laptop's. After a crash he keeps the keyboard while he pants (`breathless`), for `Space` to be another go, and through the way back to the start if it is; any other key, sleep or 12 s end that (`handOver`). For the first 0.7 s no key counts, as those are the jumps still being pressed. The score is an island like any other, `islands/HooxScore.qml` in the bottom left corner (`companion-score-main`), in front of which he starts (`startAt`) and which is not ground to him otherwise (`Repel.ground`); being a window as large as the screen it is given the points some eight times a second and not at every frame. Losing the keyboard (`Window.active`), or an island coming out where he is, ends the run (`over(false)`).
- **Senses.** `components/HorseSenses.qml` listens to the services the shell has anyway. Only `/proc/stat` (every 10 s) and `/proc/meminfo` (every minute) are read on a timer, and not while he sleeps. To have him react to something new: `Companion.tell("<kind>")` where it happens, and an entry for the kind in `HorseMind.reactions`.
- **Loading.** A `LazyLoader` in `shell.qml`, active only while `ToggleState.companion` is on (`~/.local/state/nooxshell/companion`; missing is off).

### 5.11 Skins (`services/Skin.qml`)

The look belongs to the Omarchy theme. A theme may carry `nooxshell.toml` beside its `colors.toml`; one that does not, Omarchy's or custom, wears nooxshell's own look. `docs/skins.md` has every key, for whoever makes a theme.

**From the theme to the shell:**

1. `omarchy theme set` lays Omarchy's theme of that name, if there is one, and the user's (`~/.config/omarchy/themes/<name>`) into one directory and puts it in place of `~/.local/state/omarchy/current/theme`. Then it writes `theme.name`. A theme cloned from a repository loses its Lua files, terminal configurations and symbolic links on the way; `nooxshell.toml` is not among them.
2. The shell hears of it in one or both of two ways: `theme.name` changes, which `services/Theme.qml` watches (the directory itself is replaced, which would break a watch on the file in it), or Omarchy calls `shell applyTheme`, which `shims/omarchy-shell` passes on. A theme set with its wallpaper transition is handed to the stock shell alone, so there it is `theme.name` that counts; the theme picker's way brings both.
3. Both call `Theme.loadSkin()` before the colors are read. It reads the file in one go (`blockLoading`) and hands its keys to `Skin.apply()`, with an empty object when there is no file. Each key is matched against a list of values, or held within bounds, and whatever is missing or unknown is nooxshell's own: a key left out by the new theme goes back to the default and does not keep the old theme's. It is data only; nothing in it is ever run or opened.
4. The properties of `Skin` change, and everything drawn is bound to them, or to the tokens `Theme` derives from them. Islands that are open change where they are.

**From the theme to the windows.** Their corners and border are Hyprland's. When `window_rounding` or `window_border` differs from the last theme's, `loadSkin()` runs `loadConfig()` again, whose `hyprctl eval` sends `decoration.rounding` (the skin's, or `rounding` from `config.toml`) and `general.border_size` with the rest. A `hyprctl reload`, which Omarchy runs after a change of theme anyway, starts from the Lua: `hypr/quickshell-islands.lua` reads the same two keys from the same file into `M.skin`, by the same rules, so the two agree. The border's colors are Omarchy's (`hyprland_active_border` and `hyprland_inactive_border` in `colors.toml`).

**The drawing.** Islands ask for a trait (`Skin.stepped`, `hemmed`, `stitched`, `barred`, `hidden`, `wolayttaDays`, `ethiopianDate`), never for a theme's name, and mostly do not ask at all, because these do:

| Component | In the default look | In a skin |
| :--- | :--- | :--- |
| `components/ScoopContour.qml` | arcs, a near-invisible border | stairs (`stepped`), with the same border |
| `components/ScoopV2.qml` | the island | places a `Hem` in it when it is on the top or bottom edge, not an L, and deeper than a bar (`hemmed`); the content gets out of its way by `hemRoom` |
| `components/Hem.qml` | not shown | three rows of checks, `Theme.thread` and `Theme.weft`, from corner to corner: an odd number of them, the odd pixels shared out along the band, so that every hem ends as it began. The inner rows follow a corner outwards, and at the screen's side the band climbs the flare's stairs with the border. `ScoopV2` gives it the contour's own radii, rounded as the contour rounds them |
| `components/Plate.qml` | a `Rectangle`, corner by corner | a `Shape` with its corners cut out in steps (`stepped`), loaded only then; a bar for `mark` (`barred`) |
| `components/Divider.qml` | a 1 px `Rectangle` in `Theme.selection` | a dashed 2 px line in `Theme.dividerColor` (`stitched`), loaded only then |
| `islands/RoundedOverlay.qml` | the screen's round corners | not there (`stepped`) |

`Theme` holds what the traits come to in pixels: `hemDepth` (an island that opens is that much deeper), `cornerRoom` (what stands at an island's end keeps that much more from it) and `markRoom` (what a chosen row keeps clear for its bar). All are 0 in the default look, so the islands add them without asking.

**Two themes come with the shell** (`themes` in `manifest.json`): Nooxnpaints, from its own repository, and Wolayta, from `theme/wolayta`. `install.sh --theme` installs them.

### 5.12 Plugins (`services/Plugins.qml`)

`docs/plugins.md` is for whoever uses or makes one: the folder, the interface, the rules. This is how the shell carries them.

**From the folder to the screen:**

1. `services/Plugins.qml` watches `~/.config/nooxshell/plugins.toml`. Without that file nothing of this runs.
2. It runs `bin/plugins scan --bind`, once as the shell starts and again when the file is saved, when `nooxshell plugin` says so (`plugins reload` over IPC) and after Hyprland's `configreloaded`. That reads the folders (the user's, and `plugins/` beside the shell), checks them against the rules, settles who gets which key, and prints what is on as JSON. The command uses the same program, so the two never disagree.
3. Each plugin that is on has an `Entry`, which lasts for as long as it is on. A sound one has its `Main.qml` made with `Qt.createComponent` and given its entry as `host`. A `LazyLoader` will not do: it takes a component that is still loading, as one from outside the shell is at first, for one that is ready, and its errors only reach the log.
4. `islands/PluginPanels.qml` makes a `CornerPanel` for each one in the corner, and a global shortcut (`plugin-<id>`) for every one. `NetworkCorner` adds their buttons, and `TimeBar` the parts in the clock. Whatever is wrong with a plugin is `Entry.trouble`, which its panel or its part shows in place of its content.

**Why the imports work.** A plugin is loaded from `file:///…`, outside the config root. `import qs.<dir>` is looked up on the engine's import path (`qs:@/`) whichever file asks, so it gets the shell's own types and the same singletons. Only directories the shell itself imports are there: Quickshell synthesizes a `qmldir` for those alone. Omarchy's build of Quickshell has a patch that moves its own plugins onto `qs:` URLs, behind the `OmarchyLoadPatch` pragma; nooxshell does not set it (it also pins `QtQuick` to 6.11) and does not need it.

**`components/CornerPanel.qml`** is a panel in the top-right corner without what it says: the window, `Reveal` and `Spring`s, `Repel`, the focus, Esc, the click outside, `TwinDismiss` and the `PopoutCoordinator` slot. The agents island is one too. Its content exists only while it is on screen. `yielding` gives the keyboard and the clicks to another window (polkit's dialog) without closing it. Esc is a `Shortcut`, which comes before whatever has the focus, so no content can hold on to it.

**Keys.** Lua cannot list Hyprland's bindings, so it cannot tell a free key. `bin/plugins` reads `hyprctl binds -j` and hands `QsPlugins.set()` in `hypr/quickshell-islands.lua` what to bind; a reload starts that file anew, without them, and the shell binds them again. One layer namespace, `plugin-panel-main`, serves every plugin.

---

## 6. Component Map & Screen Geometry

The following diagram illustrates the screen positions of each component in this setup:

```
┌─────────────────────────────────────────────────────────────────────────────┐
│ ┌──────────────┐             ┌─────────────┐             ┌────────────────┐ │
│ │ WorkspaceBar │             │   TimeBar   │             │ Wifi/Bluetooth │ │
│ │  (topLeft)   │             │ (topCenter) │             │   (topRight)   │ │
│ └──────────────┘             └─────────────┘             └────────────────┘ │
│                                                                             │
│ ┌──────────┐                                                   ┌──────────┐ │
│ │ AudioBar │                                                   │BatteryBar│ │
│ │(cntrLeft)│                                                   │(cntrRight│ │
│ └──────────┘                                                   └──────────┘ │
│                                                                             │
│                                                                             │
│                                                                             │
│                                ┌─────────────┐               ┌────────────┐ │
│                                │ OmarchyMenu │               │Notification│ │
│                                │(bottomCenter│               │(bottomRight│ │
│                                └─────────────┘               └────────────┘ │
└─────────────────────────────────────────────────────────────────────────────┘
  * RoundedOverlay runs on all 4 corners of every display, and not at all in a stepped skin.
  * WallpaperPicker opens as a centered modal surface over the active screen.
```

| Component | Position | Trigger / Reveal Mechanism |
| :--- | :--- | :--- |
| [`islands/WorkspaceBar.qml`](islands/WorkspaceBar.qml) | `topLeft` | Auto-reveals on workspace/window switch in full-width mode; auto-hides, but holds while hovered; a click on another workspace's circle switches to it (`hl.dsp.focus`) |
| [`islands/TimeBar.qml`](islands/TimeBar.qml) | `topCenter` | Hourly glance, `SUPER + CTRL + T`, IPC (`timeBar toggle`), or an Omarchy reminder: `SUPER + CTRL + R` opens the reminder input beneath the time, which takes minutes (`omarchy-reminder`) or a time of day (`models/ReminderTime.js`, set by `bin/remind-at` as a calendar timer Omarchy lists as its own), `services/Reminders.qml` takes reminder notifications off the toast stack; the island rings the alarm when one goes off and lists pending ones when expanded. The alarm is also the pointer's way to the reminder input: it shows once the top edge's hot zone has brought the island out or the pointer has come onto it (`reminderOffered`, dropped as the island next comes out), a click on it calls `openReminderInput()`, and the island stays while the pointer is on it (`pointerOn`) |
| [`islands/WifiBar.qml`](islands/WifiBar.qml) | `topRight` | `SUPER + CTRL + W`, IPC (`wifiBar toggle`), or connecting state |
| [`islands/BluetoothBar.qml`](islands/BluetoothBar.qml) | `topRight` | `SUPER + CTRL + B` or IPC (`bluetoothBar toggle`) |
| [`islands/AgentsBar.qml`](islands/AgentsBar.qml) | `topRight` | `SUPER + CTRL + I`, IPC (`agentsBar toggle`), or the network corner: each AI agent with limits, a meter, percentage and reset time per window. A display of Omarchy's usage records (`~/.local/state/omarchy/agents/usage/*.json`, read with one `jq` call on open and every 30 s while open; `models/AgentsModel.js` applies the stock agents panel's window rules, except that a model's own allowance, such as Fable Weekly, is a meter of its own under its window rather than a tick on it); runs `omarchy-agent-usage-update --limits-only` once per opening when the newest record is over 5 minutes old. Claims `agents` in `PopoutCoordinator`; Exclusive keyboard while open (Esc), full-screen click-to-close, `TwinDismiss` on other monitors; primary screen only. Nothing runs while closed |
| [`islands/NetworkCorner.qml`](islands/NetworkCorner.qml) | `topRight` | Hovering the top-right corner (the three islands above share it): a `components/HoverPicker.qml` row with a Wi-Fi and a Bluetooth glyph coloured by radio state and the agents' robot; a click calls that bar's `expand()` or `AgentsBar.show()`. Takes the three as required properties from `shell.qml`; primary screen only, like them |
| [`islands/AudioBar.qml`](islands/AudioBar.qml) | `centerLeft` | Hardware volume keys via shim or `omarchy audio` commands; `Super+Ctrl+A` (or a click on the meter) expands one column per output device, read by `bin/audio-outputs` |
| [`islands/BrightnessBar.qml`](islands/BrightnessBar.qml) | `centerLeft` | Hardware brightness keys via shim, or `SUPER + CTRL + D` |
| [`islands/LevelsPicker.qml`](islands/LevelsPicker.qml) | `centerLeft` | Hovering the middle of the left edge (the two bars above share it): a `components/HoverPicker.qml` column with the volume glyph (muted state) and the brightness glyph; a click calls `AudioBar.cycle()` or `BrightnessBar.open()`, their shortcuts' functions |
| [`islands/BatteryBar.qml`](islands/BatteryBar.qml) | `centerRight` | Power state changes, critical battery level, or `SUPER + CTRL + P`; a second press (or a click on the meter) adds the power-profile column (`PowerProfiles`), which holds the keyboard (Exclusive) and the whole screen while it shows, as AudioBar does (a click off it closes it, twin-dismiss windows on other monitors, pinned to its monitor): Up/Down, Enter, Escape; stays hidden and ignores the keybind on machines without a battery |
| [`islands/OmarchyMenu.qml`](islands/OmarchyMenu.qml) | `bottomCenter` | `SUPER + SPACE`, `SUPER + ALT + SPACE`, or `omarchy menu`; `SUPER + CTRL + E` or `omarchy menu emoji` opens it as the emoji picker |
| [`islands/MenuPicker.qml`](islands/MenuPicker.qml) | `bottomCenter` | Hovering the middle of the bottom edge: a `components/HoverPicker.qml` row of four glyphs, so that a resting pointer does not open the whole menu. Omarchy's mark (`U+E900` in the `omarchy` font, as on Omarchy's bar) calls `OmarchyMenu.toggle("root")`, the grid `toggle("apps")`, the picture `WallpaperPicker.toggle()`, the palette `ThemePicker.toggle()`: the four Space shortcuts' functions. Takes the three as required properties from `shell.qml`; blocked while the menu is open or a grid picker is mapped |
| [`islands/NotificationPanel.qml`](islands/NotificationPanel.qml) | `bottomRight` | Incoming desktop notifications, or `SUPER + SHIFT + ALT + comma` for the session's history (the last 20, the newest 6 shown); when Do Not Disturb goes off it offers what it held back; supports the `action-icons` hint (icon-only action buttons: a Nerd Font glyph from `models/NotificationLogic.js`, else an Adwaita symbolic icon, else the text label; the label is the hover tooltip). IPC `notifications invokeLastAction <id>` runs a button on the newest toast |
| [`islands/WallpaperPicker.qml`](islands/WallpaperPicker.qml) | Center Modal | `SUPER + CTRL + SPACE` |
| [`islands/ThemePicker.qml`](islands/ThemePicker.qml) | Center Modal | `SUPER + SHIFT + CTRL + SPACE` |
| [`islands/CursorXRay.qml`](islands/CursorXRay.qml) | Dynamic Follower | `SUPER + ALT + C` or IPC (`cursorXRay toggle`); takes the real cursor's shape (arrow, hand, text beam, resize arrows…) from the Phosphor paths in `models/CursorGlyphs.js`. Hyprland exposes the shape nowhere, so while X-Ray is on the real cursor is drawn from a blank theme (`nooxshell-xray`, written by the tracker; swapped in and out by `QsCursor` in `hypr/quickshell-islands.lua`) whose image width is the shape number, and `bin/cursor-tracker` (`src/cursor_tracker.c`, built by `src/build-cursor-tracker.sh`) reads that width, the position and whether the cursor is hidden from an `ext-image-copy-capture-v1` cursor session. No pixels are read and nothing is polled. A cursor an application draws itself stays as it is and the glass stands back. The glass stays on screen when the real cursor hides (typing), so it is in screenshots taken with a key; `stayWhenHidden: false` makes it hide too. IPC `cursorXRay getShape`, `cursorXRay preview <css-name>` |
| [`islands/ToggleBar.qml`](islands/ToggleBar.qml) | `bottomLeftCorner` (an L) | `SUPER + CTRL + O` shows every toggle (DND, mic, X-Ray, stay awake, Fn lock, Caps Lock, airplane, night light, key sounds, input language); changing one (`SUPER + ALT + N/M/C/I/L/K`, `SUPER + ALT + period`, `XF86RFKill`, IPC `toggleBar …`) shows only that toggle, large, in the corner. State lives in the `services/ToggleState.qml` singleton |
| [`islands/TileGroups.qml`](islands/TileGroups.qml) | Window Splits | Dots on tiled workspaces with three or more windows; hover, click or drag, `SUPER + SHIFT + arrows` |
| [`islands/KeySounds.qml`](islands/KeySounds.qml) | No Surface | `SUPER + ALT + K`, the toggle island, or IPC (`toggleBar toggleKeySounds`) |
| [`islands/Hoox.qml`](islands/Hoox.qml) | Any edge | Off by default; `SUPER + ALT + H`, the toggle island, or IPC (`toggleBar toggleCompanion`; `companion react <mood>`) |
| [`islands/HooxScore.qml`](islands/HooxScore.qml) | `bottomLeft` | Hoox's run, from him getting up on it until 2.4 s after the end: the points and the best score. No input |
| [`islands/RoundedOverlay.qml`](islands/RoundedOverlay.qml) | All Corners | Persistent inward bezel rounding across all connected monitors; none in a stepped skin (§5.11) |

Hover to open: `components/HotZone.qml` puts a 2 px strip (`Theme.hotZoneDepth`) on the edge where an island comes out, on the Top layer beneath the islands, on every screen (or BarVariants' primary one). Resting on it for `Theme.hotZoneDwell` calls the function the island's shortcut calls. Each island owns its zone and arms it only while closed; `hover_open = false` in `config.toml` removes them all. Edges: workspaces (top-left), time (top), network corner (top-right), battery (right), levels picker (left), toggles (bottom-left), menu picker (bottom), notification history (bottom-right). Where islands share an edge, or one is too much to open for a pointer at rest (the menu), `components/HoverPicker.qml` puts a small island of buttons there instead (`topRight`, `centerLeft` or `bottomCenter`), one per island; a button's glyph is a font glyph (in another font if the entry names one), or one of the two corner shapes. A button is its plate, `Theme.plateSize` (34 px) square with `Theme.plateRadius`, in a column or a row, `Theme.spacing / 2` apart, and a row keeps `Theme.platePad` from the island's inside across and at both ends; `islands/ToggleBar.qml` gives its toggles the same plate (`HoverPlate`) and spaces them for it. That works because every bar is one depth: `Theme.topIslandHeight` is `Theme.sidePanelWidth` (48 px at the default gaps), so a plate has the same room off any edge.

### 6.6 Bluetooth Bar Keys

The Bluetooth controller follows bluetui's keybindings. The legend at the
bottom of the expanded card shows them.

| Key | Action |
| :--- | :--- |
| `↑` / `↓` | Move through the device list. Up from the first row escapes to the header rather than wrapping |
| `s` | Scan on/off |
| `u` | Unpair the selected device |
| `↵` | Disconnect or connect the selected device |
| `t` | Trust or untrust the selected device |
| `f` | Mark the selected device as a favorite |
| `e` | Rename the selected device |
| `⇥` | Move between the header and the device list |

Device actions go through the Quickshell Bluetooth API
(`connect()`, `disconnect()`, `forget()`, `pair()`, and the writable
`name` alias) rather than shelling out. The packaged
`omarchy-bluetooth-device` needs `bluetoothctl` and swallows every
error, so a machine without it showed buttons that did nothing.

Trust is the one exception: BlueZ's `Trusted` property is writable, but
Quickshell only exposes it read-only, so it goes through the system bus
with the device's own object path. Favorites are this shell's own
property and live in `~/.local/state/nooxshell/bluetooth-favorites`.

---

## 7. Troubleshooting & Maintenance

### 7.1 Inspecting Live Logs
To follow this shell's reload events, warnings, or binding issues, or to read the most recent lines:
```bash
nooxshell log -f
nooxshell log -n 200
```
The CLI names this instance for you. With `qs` directly, always name the config path; a bare `qs log` reads the stock Omarchy instance:
```bash
qs log -p ~/.config/quickshell -f
```

### 7.2 Triggering Components via IPC
Any component exposing an `IpcHandler` can be summoned, toggled, or tested directly from the terminal. Two Quickshell instances run, so the config path must be named:
```bash
qs ipc -p ~/.config/quickshell call timeBar toggle
qs ipc -p ~/.config/quickshell call wifiBar toggle
qs ipc -p ~/.config/quickshell call bluetoothBar toggle
qs ipc -p ~/.config/quickshell call audioBar open
qs ipc -p ~/.config/quickshell call omarchyMenu toggle root
```

`qs ipc call` always exits 0, even when it prints `Target not found.` or `Function not found.` — read the reply text, not the exit status. The `nooxshell toggle <module>` wrapper handles both the target names and this distinction.

### 7.3 Verifying Shim Routing
Verify that `~/.local/bin` takes precedence in `$PATH`:
```bash
which omarchy omarchy-shell omarchy-audio-output-volume
# Expected: ~/.local/bin/...
```

### 7.4 Diagnosing Doubled Panels
If every panel appears twice — once in the live theme colors and once in
the default palette — a second Quickshell instance is drawing the same
panels. The stray runs with a `HOME` that has no
`~/.local/state/omarchy/current/theme/colors.toml`, so `services/Theme.qml` falls
back to its hardcoded palette.

```bash
nooxshell doctor        # lists strays and checks the theme file
nooxshell doctor --fix  # stops the strays
```

To see the instances directly:
```bash
qs list --all
```
