pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

QtObject {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string colorsPath: home + "/.local/state/omarchy/current/theme/colors.toml"
    readonly property string themeNamePath: home + "/.local/state/omarchy/current/theme.name"
    // The theme's skin, if it has one (services/Skin.qml).
    readonly property string skinPath: home + "/.local/state/omarchy/current/theme/nooxshell.toml"
    // User settings shared with the Hyprland module (see config.toml).
    readonly property string configPath: Quickshell.shellPath("config.toml")

    // Theme Mode ("dark" | "light")
    property string mode: "dark"
    // Goes up each time the theme's colours are read: what must redo work
    // when the theme changes watches this, since a theme can keep any one
    // colour of the last.
    property int revision: 0
    readonly property bool isLight: mode === "light"

    // Primary Accents
    property color accent: "#82FB9C"
    property color brand: accent
    // What a meter's empty bar is filled with: a quarter of the accent, or
    // the theme's orange thinned to brown (meters in the skin), as a quarter
    // of a yellow is a sour olive.
    readonly property color brandBgc: Skin.hidden ? mix(bgc, orange, isLight ? 0.25 : 0.32)
        : Qt.rgba(accent.r, accent.g, accent.b, isLight ? 0.2 : 0.25)

    // Full Palette Colors
    property color red: "#50f872"
    property color yellow: "#50f7d4"
    property color orange: "#50f7a3"
    property color green: "#00946d"
    property color cyan: "#7cf8f7"
    property color blue: "#829dd4"
    property color magenta: "#86a7df"
    property color brown: "#287b51"

    // Surfaces & Depth: Dynamic theme background color
    property color themeBackground: isLight ? "#ffffff" : "#0B0C16"
    readonly property color bgc: themeBackground
    readonly property color background: bgc
    property color darkBackground: isLight ? "#f0f0f0" : "#080910"
    property color darkerBackground: isLight ? "#e5e5e5" : "#06060c"
    property color lighterBackground: isLight ? "#f8f8f8" : "#151828"
    property color surface: lighterBackground
    property color selection: isLight ? "#e2e8f0" : "#1f253a"

    // Text & Hierarchy
    property color foreground: isLight ? "#1a1a1a" : "#ddf7ff"
    readonly property color fgc: foreground
    property color brightForeground: isLight ? "#000000" : "#ddf7ff"
    property color lightForeground: isLight ? "#4a5568" : "#b5c5db"
    property color darkForeground: isLight ? "#718096" : "#6a6e95"
    property color muted: isLight ? "#a0aec0" : "#2d3450"
    property color urgent: red

    // The two warnings that mean the same in every theme: gold for a low
    // charge, red for a critical one. They are fixed, not taken from the
    // palette: a theme is free to make its "red" and "orange" shades of
    // its accent (a monochrome theme does), and a warning that blends into
    // the meter it is drawn on warns of nothing.
    readonly property color caution: "#ffa500"
    readonly property color danger: "#ff0000"

    // The one selection state every island shares: whatever the keyboard
    // cursor or the pointer is on sits on a plate of selectedFill edged in
    // selectedBorder. A plain item (a row, a neutral button) takes the plate
    // as its own fill and border. A control whose fill means something (a
    // switch that is on, a Connect button) keeps that fill, and the plate
    // shows as a halo around it instead; see components/SelectionHalo.qml.
    readonly property color selectedFill: selection
    readonly property color selectedBorder: Skin.threaded ? thread : darkForeground
    readonly property real selectedBorderWidth: Skin.threaded ? 2 : 1
    readonly property real selectedHaloPad: spacing / 2
    // The plate under an icon in a bar (the hover pickers, the toggles):
    // plateSize square, the width of the side islands' meters, and rounded
    // as the meters' ends are, a little rounder than the island's own
    // corner seen from platePad inside it. Across a bar it keeps platePad
    // from the island's inside on both sides, the screen's edge included,
    // and the plate at a bar's end plateEndPad from that. Every bar is
    // deep enough for one (see topIslandHeight).
    readonly property int plateSize: 34
    readonly property real platePad: (topIslandHeight - borderWidth - plateSize) / 2
    readonly property real plateEndPad: platePad + cornerRoom
    readonly property real plateRadius: Math.max(4, rounding - spacing)

    // What the skin draws with (services/Skin.qml).
    //   thread     the accent: the line round the screen and the islands, the
    //              bar beside a chosen row
    //   weft       the theme's red: the checks of a hem
    //   edgeColor  the islands' border: the thread, or the hairline
    //   divider    the line between two parts of a panel
    readonly property color thread: accent
    readonly property color weft: red
    readonly property color edgeColor: Skin.threaded ? thread : hairline
    readonly property color dividerColor: Skin.stitched ? mix(red, bgc, 0.5) : selection
    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1)
    }
    // A check of the hem, and the notch cut out of each corner of a control:
    // one size, so the small steps answer each other and the big ones of the
    // islands' corners, which are twice that.
    readonly property int check: 4
    // The hem is three checks deep, with one more left clear above it. An
    // island that opens adds this to its depth; 0 without a hem.
    readonly property int hemDepth: Skin.hemmed ? 4 * check : 0
    // What a stepped corner cuts deeper into an island than a round one: the
    // content keeps this much more from it. 0 with round corners.
    readonly property int cornerRoom: Skin.stepped ? 2 * check : 0
    // What a chosen row's content keeps clear for the bar down its left end.
    readonly property int markRoom: Skin.barred ? 5 : 0
    // An icon or a name with a colour of its own, on a chosen row: a plate
    // that comes with a bar is a strong colour, and only the foreground is
    // sure to read on it.
    function onChosen(chosen, c) { return chosen && Skin.barred ? foreground : c }

    // Shades and tints that carry no theme colour of their own.
    //   hairline   the near-invisible scoop border Hyprland's X-Ray blur
    //              uses as its aperture (see components/ScoopV2.qml)
    //   cardEdge   the edge of a picker card that is not selected
    //   scrim(a)   black at opacity a, behind a dialog or a cursor
    //   tint(c, a) a palette colour at opacity a
    readonly property color hairline: Qt.rgba(0, 0, 0, 0.01)
    readonly property color cardEdge: Qt.rgba(1, 1, 1, 0.12)
    function scrim(alpha) { return Qt.rgba(0, 0, 0, alpha) }
    function tint(c, alpha) { return Qt.rgba(c.r, c.g, c.b, alpha) }

    // The animation durations the islands share, in ms. Only these five
    // values are tokens; a duration used once or twice stays a literal.
    readonly property int durationXs: 120
    readonly property int durationSm: 150
    readonly property int durationMd: 180
    readonly property int durationLg: 220
    readonly property int durationXl: 250

    // The springs the islands move on (components/Spring.qml).
    //
    // bounce is bounce in config.toml, 0-1: how far an island swings past
    // where it is going as it comes out or changes size. 0 arrives without
    // passing it. bounceReach is the most that swing may be, in pixels,
    // however far the island travels; it grows with bounce.
    property real bounce: 0.45
    readonly property real bounceReach: 6 + 14 * bounce
    // Seconds for one swing. An island on its way in or changing size
    // takes springResponse, which gets it to its place in about the 130 ms
    // the old ease did and leaves the rest for the bounce. One on its way
    // out takes the shorter springCalmResponse and does not bounce.
    readonly property real springResponse: 0.3
    readonly property real springCalmResponse: 0.2
    // What the windows around an island do as it moves (components/Repel.qml).
    // repel is repel in config.toml, 0-1: how far they are shoved out of
    // its way before they give in. repelReach is the most that is, in
    // pixels, for the fastest edge. 0 turns it off.
    property real repel: 0.5
    readonly property real repelReach: 40 * repel
    // How long an island on its way out takes to be gone, in ms, for the
    // windows that are unmounted on a timer once theirs has left.
    readonly property int leaveDuration: Math.round(springCalmResponse * 1500)

    // The layer every island, panel and picker sits on. Overlay, not Top:
    // Hyprland lets a Top surface over a fullscreen window only if it
    // mapped after the window went fullscreen, and pushes every Top surface
    // already on screen beneath it (in the scrolling layout, on more
    // occasions still). So a pinned island, like a critical battery, was
    // covered by any fullscreen app, and on a scrolling workspace every
    // island was. Overlay is always drawn above fullscreen windows. The
    // cursor X-Ray shares the layer and is kept on top of the islands by a
    // layer rule in hypr/quickshell-islands.lua.
    readonly property int islandLayer: WlrLayer.Overlay

    // Dimensions
    //
    // borderWidth is gaps in config.toml: the same value is pushed to
    // Hyprland as gaps_out, with gaps_in at half of it, so the scoops are
    // drawn with the same border as the gap between two windows and the
    // gap to the screen edge, and the islands and the windows sit in one
    // rhythm. It is kept even (gaps_in has to be a whole pixel) and within
    // minGaps-maxGaps; see clampGaps.
    //
    // rounding comes from config.toml and is pushed to Hyprland's
    // decoration:rounding, so window corners follow the islands. It is
    // capped at unit: the panels are laid out so their scoops fit at any
    // radius up to it, and a wider curve would outgrow the content.
    property int rounding: 20
    // two_column_app_grid in config.toml: the apps menu two to a line, or
    // the single list every other menu uses.
    property bool twoColumnAppGrid: true

    // hide_delay in config.toml, in seconds: how long an island that popped
    // up on its own (time, Wi-Fi, Bluetooth, audio, brightness, battery)
    // stays before it slides away.
    property int hideDelay: 3500
    // workspace_hide_factor: the workspace bar leaves sooner, this fraction
    // of hideDelay (1.5s of the default 3.5s).
    property real workspaceHideFactor: 1500 / 3500
    readonly property int workspaceHideDelay: Math.max(100, Math.round(hideDelay * workspaceHideFactor))

    // Hover to open: the strips on the screen edges that open an island
    // when the pointer rests on them (components/HotZone.qml). hover_open
    // in config.toml turns them all off.
    property bool hoverOpen: true

    // primary_monitor in config.toml: the connector name (`hyprctl
    // monitors`: eDP-1, DP-1, HDMI-A-1) of the monitor the primary-only
    // islands use: Wi-Fi, Bluetooth, the network corner and the
    // notifications. Unset, or naming a monitor that is not connected,
    // keeps the first screen Quickshell lists, as before the key existed,
    // so unplugging that monitor moves them rather than losing them.
    property string primaryMonitor: ""
    readonly property var primaryScreen: {
        const screens = Quickshell.screens
        if (!screens || screens.length === 0) return null
        for (let i = 0; i < screens.length; i++) {
            if (screens[i].name === root.primaryMonitor) return screens[i]
        }
        return screens[0]
    }
    // How long the pointer rests on a strip before its island opens, so a
    // pointer passing along the edge, or crossing to another monitor,
    // opens nothing.
    readonly property int hotZoneDwell: 200
    // How far a strip reaches in from the edge: the narrowest gap a window
    // keeps from it (gaps is never below minGaps), so no window lies under
    // one. A pointer pushed against the edge stops on its last pixel, so a
    // deeper strip would be no easier to hit.
    readonly property int hotZoneDepth: minGaps
    // Along the edge: a centred strip (time, menu), and each arm of a
    // corner (workspaces, toggles, notifications). The strips on the sides
    // (volume, battery) run the height of their island, sidePanelHeight.
    readonly property int hotZoneLength: 12 * unit
    readonly property int hotZoneCorner: 6 * unit
    // Top, under the islands on Overlay, so an open island always takes its
    // own edge; and under a fullscreen window (see islandLayer), so a game
    // or a video keeps the screen edge.
    readonly property int hotZoneLayer: WlrLayer.Top

    // key_sound_volume in config.toml, as a fraction: how loud the key
    // sounds play on the built-in speaker, on top of its own volume.
    property real keySoundVolume: 0.8

    // The companion (islands/Hoox.qml): how tall he stands, in pixels;
    // his coat, one of bin/hoox-coat's names, a colour, or "theme" for the
    // theme's brand colour; the edges he goes to; and whether he says anything.
    property int companionSize: 47
    property string companionCoat: "theme"
    property string companionEdges: "all"
    property bool companionTalk: true

    // The toggle HUD keeps its own shorter wait, 2.5s of the default 3.5s,
    // and follows hide_delay in the same proportion.
    readonly property int toggleHideDelay: Math.max(100, Math.round(hideDelay * 2500 / 3500))
    // Layout unit for island content: padding, header heights and label
    // sizes. The islands were laid out against a fixed 20px radius, so
    // this keeps their content the same size whatever rounding is. Only
    // the room a panel leaves for its scoop curves (rounding + borderWidth
    // margins) follows rounding.
    readonly property int unit: 20
    readonly property real spacing: 6
    property int borderWidth: 4
    readonly property int minGaps: 2
    readonly property int maxGaps: 12
    // Radius of the off-screen turn that ends each scoop flare (see
    // ScoopContour). On screen it leaves the border running on along the
    // screen edge for sqrt((c + d)^2 - c^2) px past the flare, which at
    // 1.5 * borderWidth is 2 * borderWidth. scoopCapOverhang is how far that
    // reaches past the scoop's own bounds, plus a pixel for antialiasing;
    // panels whose window is no bigger than the scoop pad by it.
    readonly property real scoopCapRadius: borderWidth * 1.5
    readonly property int scoopCapOverhang: Math.ceil(Math.sqrt(Math.pow(scoopCapRadius + borderWidth, 2) - scoopCapRadius * scoopCapRadius) - borderWidth) + 1
    // Typography
    //
    // NooxFont is the shell's typeface: the display face cut from the
    // Nooxshell wordmark, shipped in fonts/ and installed by install.sh.
    // Every island title and readout is set in it. The install can opt out
    // of it, so it is looked up among the installed families, and a
    // machine without it sets titles in the system font.
    readonly property string displayFontName: "NooxFont"
    readonly property bool hasDisplayFont: Qt.fontFamilies().indexOf(displayFontName) >= 0
    readonly property string displayFont: hasDisplayFont ? displayFontName : fontFamily
    // The note shown while a reminder rings is the one text set in another
    // face: Nuuxfont, a personal typeface that is not distributed. Where it
    // is not installed the note is set like every other title.
    readonly property string noteFont: Qt.fontFamilies().indexOf("Nuuxfont") >= 0 ? "Nuuxfont" : displayFont
    // The system font: "monospace", which fontconfig resolves to the font
    // `omarchy font set` chose.
    readonly property string fontFamily: "monospace"

    // Island titles: the time, the Wi-Fi and Bluetooth names and the slider
    // readouts, all set in displayFont. The monospace fallback is heavier
    // than NooxFont at the same pixel size, so it is set smaller and lighter
    // to read at the same weight.
    readonly property int titleSize: hasDisplayFont ? 16 : 13
    // The day name in the expanded time island.
    readonly property int headlineSize: hasDisplayFont ? 22 : 17
    readonly property int titleWeight: hasDisplayFont ? Font.Bold : Font.DemiBold
    // The battery, volume and brightness readouts. NooxFont's figures are
    // wide (0.77 em each), so "100" only fits the 34px column of bars at 13.
    readonly property int readoutSize: hasDisplayFont ? 13 : titleSize
    // Height of a capital at titleSize. NooxFont and the fallback sit at
    // different heights inside their line boxes, so a title is aligned by
    // its baseline, half a cap height below the centre it should sit on.
    readonly property real titleCapHeight: titleCaps.tightBoundingRect.height
    // Height of a title line. NooxFont's own line box is 1.2 em, to leave
    // room for accents over capitals; a title is one line of capitals and
    // figures, so it is given 0.9 em, which keeps the islands as compact
    // as the face they were first drawn around.
    readonly property real titleLineHeight: hasDisplayFont ? titleSize * 0.9 : titleCaps.height
    // Body height shared by the islands on the top and bottom edges
    // (time, workspaces, Wi-Fi, Bluetooth, agents, the toggles' arms, the
    // row pickers), so their edges line up. It is the side islands'
    // width: an island is as deep off whichever edge it comes out of, and
    // a plateSize plate has the same room in all of them. One title line
    // padded by unit, plus the border, was 9 px less, and a plate in it
    // had 3 px to spare; it is still the least, for a face taller than
    // the display font. It excludes the scoop flares, which the corner
    // islands add below it along the screen edge.
    readonly property int topIslandHeight: Math.max(Math.ceil(titleLineHeight) + unit + borderWidth, sidePanelWidth)
    // The battery, volume and brightness panels share one height: four
    // bars of sideSegmentHeight, each with a gap, and one readout line,
    // plus the flares above and below (sidePanelPad each) and
    // room for the scoop's edge caps.
    readonly property int sideSegmentHeight: 18
    // Their width: a plateSize column of bars, the spacing on the inner
    // side and the border on both, 48 at the default gaps. The column keeps
    // its width and the island grows with the border, as every other
    // island does.
    readonly property int sidePanelWidth: plateSize + spacing + 2 * borderWidth
    readonly property int sidePanelHeight: 4 * (sideSegmentHeight + spacing / 2) + Math.ceil(titleLineHeight)
        + 2 * sidePanelPad + 2 * scoopCapOverhang
    // From the panel's end to its column: past the flare.
    readonly property real sidePanelPad: rounding + spacing * 2 + cornerRoom
    property TextMetrics titleCaps: TextMetrics {
        font.family: root.displayFont
        font.pixelSize: root.titleSize
        font.weight: root.titleWeight
        text: "H"
    }

    function parseToml(raw) {
        // No prototype: a theme's file may have any key, __proto__ too.
        var map = Object.create(null)
        var lines = String(raw || "").split("\n")
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim()
            if (!line || line.startsWith("#") || line.startsWith("[")) continue
            var idx = line.indexOf("=")
            if (idx === -1) continue
            var k = line.substring(0, idx).trim()
            var rawVal = line.substring(idx + 1).trim()
            var match = rawVal.match(/^["']([^"']*)["']/)
            var v = match ? match[1] : rawVal.split("#")[0].trim()
            map[k] = v
        }
        return map
    }

    function loadColors(text) {
        if (!text) return
        var d = parseToml(text)
        if (d.mode) {
            root.mode = d.mode.toLowerCase()
        }

        if (d.accent) root.accent = d.accent
        if (d.background) root.themeBackground = d.background
        if (d.dark_background) root.darkBackground = d.dark_background
        if (d.darker_background) root.darkerBackground = d.darker_background
        if (d.lighter_background) root.lighterBackground = d.lighter_background
        if (d.selection) root.selection = d.selection
        if (d.foreground) root.foreground = d.foreground
        if (d.bright_foreground) root.brightForeground = d.bright_foreground
        if (d.light_foreground) root.lightForeground = d.light_foreground
        if (d.dark_foreground) root.darkForeground = d.dark_foreground
        if (d.muted) root.muted = d.muted
        if (d.red) root.red = d.red
        if (d.yellow) root.yellow = d.yellow
        if (d.orange) root.orange = d.orange
        if (d.green) root.green = d.green
        if (d.cyan) root.cyan = d.cyan
        if (d.blue) root.blue = d.blue
        if (d.magenta) root.magenta = d.magenta
        if (d.brown) root.brown = d.brown
        root.revision += 1
    }

    // The skin of the theme that is set. Read in one go with its colours, so
    // no frame has the one theme's shapes in the other's palette. Without a
    // file, which is most themes, text() is empty and the look nooxshell's.
    property bool bordered: false
    function loadSkin() {
        const windows = Skin.windowRounding + " " + Skin.windowBorder
        root.skinFile.reload()
        // reload() alone leaves the last theme's file in text(), and in
        // loaded, until it has read this one's.
        root.skinFile.waitForJob()
        Skin.apply(root.parseToml(root.skinFile.loaded ? root.skinFile.text() : ""))
        // Hyprland is told of the windows' corners and border with the rest.
        if (windows !== Skin.windowRounding + " " + Skin.windowBorder) root.loadConfig(root.configFile.text())
    }

    function loadConfig(text) {
        if (!text) return
        var d = parseToml(text)

        // Percent, 0-100. Missing or unreadable keeps 80.
        var keyVolume = parseFloat(d.key_sound_volume)
        root.keySoundVolume = isFinite(keyVolume)
            ? Math.min(100, Math.max(0, keyVolume)) / 100 : 0.8

        // A missing or unreadable value keeps the default (true).
        var twoColumns = String(d.two_column_app_grid || "").toLowerCase()
        root.twoColumnAppGrid = twoColumns !== "false"

        // A missing or unreadable value keeps the default (true).
        root.hoverOpen = String(d.hover_open || "").toLowerCase() !== "false"

        // 0-1. Missing or unreadable keeps 0.45.
        var bounce = parseFloat(d.bounce)
        root.bounce = isFinite(bounce) ? Math.min(1, Math.max(0, bounce)) : 0.45

        // 0-1. Missing or unreadable keeps 0.5.
        var repel = parseFloat(d.repel)
        root.repel = isFinite(repel) ? Math.min(1, Math.max(0, repel)) : 0.5

        // Pixels, 40 to 280. Missing or unreadable keeps 47.
        var size = parseInt(d.companion_size, 10)
        root.companionSize = isFinite(size) ? Math.min(280, Math.max(40, size)) : 47
        root.companionCoat = String(d.companion_coat || "theme").trim().toLowerCase()
        root.companionEdges = String(d.companion_edges || "all").trim()
        root.companionTalk = String(d.companion_talk || "").toLowerCase() !== "false"

        // A connector name; missing or empty keeps the first screen.
        root.primaryMonitor = String(d.primary_monitor || "").trim()

        // Seconds, decimals allowed; 0.5 to 60. Missing or unreadable keeps 3.5.
        var delay = parseFloat(d.hide_delay)
        root.hideDelay = isFinite(delay) && delay > 0
            ? Math.round(Math.min(60, Math.max(0.5, delay)) * 1000) : 3500

        // A fraction of hide_delay, 0-1; a value above 1 is read as a
        // percentage (43 = 0.43). Missing or unreadable keeps 1.5 / 3.5.
        var factor = parseFloat(d.workspace_hide_factor)
        if (isFinite(factor) && factor > 1) factor = factor / 100
        root.workspaceHideFactor = isFinite(factor) && factor > 0
            ? Math.min(1, factor) : 1500 / 3500

        // Pushed to Hyprland on every load, not only on a change: the file
        // may have been edited while the shell was down, and Hyprland only
        // rereads it on a reload. The Hyprland module reads the same values
        // the same way (hypr/quickshell-islands.lua), so a reload agrees.
        var decoration = []

        // A missing or unreadable rounding keeps what the shell has.
        var r = parseInt(d.rounding, 10)
        if (isFinite(r) && r >= 0) {
            r = Math.min(r, root.unit)
            root.rounding = r
        }
        // The windows' corners are the islands', or the skin's own.
        decoration.push("rounding = " + (Skin.windowRounding >= 0 ? Skin.windowRounding : root.rounding))

        // How see-through windows are, focused and not: 0.3-1, 1 for solid.
        // Missing or unreadable is 0.87.
        decoration.push("active_opacity = " + windowOpacity(d.active_opacity))
        decoration.push("inactive_opacity = " + windowOpacity(d.inactive_opacity))

        // Missing or unreadable is the default 4, as in the Hyprland module.
        var g = clampGaps(parseInt(d.gaps, 10)) || 4
        root.borderWidth = g

        // The line round the windows is told only for a skin that has one,
        // and once more to take it away: without, a border_size of the
        // user's own in Hyprland's config is not the shell's to change.
        var general = "gaps_in = " + (g / 2) + ", gaps_out = " + g
        if (Skin.windowBorder > 0 || root.bordered) general += ", border_size = " + Skin.windowBorder
        root.bordered = Skin.windowBorder > 0

        Quickshell.execDetached(["hyprctl", "eval", "hl.config({ decoration = { " + decoration.join(", ")
            + " }, general = { " + general + " } })"])

        // The windows' own motion is Hyprland's: its spring takes bounce,
        // and its wobble takes wobble (0-1; missing or unreadable is 0.5).
        // window_springs = false leaves Omarchy's window animations as
        // they are. QsMotion is in the Hyprland module, and is not there
        // in a session that loaded an older one.
        var wobble = parseFloat(d.wobble)
        wobble = isFinite(wobble) ? Math.min(1, Math.max(0, wobble)) : 0.5
        var springs = String(d.window_springs || "").toLowerCase() !== "false"
        Quickshell.execDetached(["hyprctl", "eval", "if QsMotion and QsMotion.set then QsMotion.set("
            + springs + ", " + root.bounce + ", " + wobble + ") end"])
    }

    // gaps from config.toml as the shell uses it, or 0 when unreadable. Kept
    // even so gaps_in, half of it, is a whole pixel and two windows sit
    // exactly one gap apart: an odd value rounds down (5 is 4). Held within
    // minGaps-maxGaps, the widths the islands are laid out for. The Hyprland
    // module (hypr/quickshell-islands.lua) applies the same rule.
    function clampGaps(g) {
        if (!isFinite(g) || g < 0) return 0
        g = Math.min(root.maxGaps, Math.max(root.minGaps, g))
        return g - g % 2
    }

    function windowOpacity(value) {
        var o = parseFloat(value)
        return isFinite(o) ? Math.min(1, Math.max(0.3, o)) : 0.87
    }

    property FileView configFile: FileView {
        id: configFile
        path: root.configPath
        watchChanges: true
        printErrors: false
        onLoaded: root.loadConfig(text())
        onFileChanged: reload()
    }

    // No ids on these two: an id named like the property shadows it. They
    // are reached as root.themeNameFile and root.colorsFile.
    property FileView themeNameFile: FileView {
        path: root.themeNamePath
        watchChanges: true
        printErrors: false
        onLoaded: colorsReloadTimer.restart()
        onFileChanged: {
            reload()
            colorsReloadTimer.restart()
        }
    }

    property Timer colorsReloadTimer: Timer {
        id: colorsReloadTimer
        interval: 50
        repeat: false
        onTriggered: {
            root.loadSkin()
            root.colorsFile.reload()
            root.colorsFile.waitForJob()
            if (root.colorsFile.text()) {
                root.loadColors(root.colorsFile.text())
            }
        }
    }

    // Not watched: it is there or not with the theme, whose name is.
    property FileView skinFile: FileView {
        path: root.skinPath
        blockLoading: true
        printErrors: false
    }

    property FileView colorsFile: FileView {
        path: root.colorsPath
        watchChanges: true
        printErrors: false
        onLoaded: root.loadColors(text())
        onFileChanged: {
            reload()
            if (text()) {
                root.loadColors(text())
            }
        }
    }

    Component.onCompleted: {
        root.loadSkin()
        root.themeNameFile.reload()
        root.colorsFile.reload()
        if (root.colorsFile.text()) {
            root.loadColors(root.colorsFile.text())
        }
    }
}
