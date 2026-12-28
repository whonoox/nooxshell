import qs.components
import qs.services
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Scope {
    id: root

    property bool hudVisible: false
    // The pointer is on the bar (any screen): the auto-hide waits, so a
    // pill can be aimed at and clicked.
    property bool hovered: false
    onHoveredChanged: if (!hovered && hudVisible) autoHideTimer.restart()
    property var workspacesData: []
    // What the bar draws of it, to tell a list that is new from one that is not.
    property string workspacesDrawn: ""
    property var windowClassByAddress: ({})
    property string currentActiveAddress: ""
    property int currentWorkspaceId: -1

    function normAddr(a) {
        return String(a || "").toLowerCase().replace(/^0x/, "").trim()
    }

    function isFullWidthMode() {
        var fw = Hyprland.focusedWorkspace
        if (!fw) return false
        if (fw.hasFullscreen || (fw.lastIpcObject && fw.lastIpcObject.hasfullscreen)) {
            return true
        }
        if (fw.toplevels) {
            var tops = fw.toplevels.values
            for (var i = 0; i < tops.length; i++) {
                var t = tops[i]
                if (t.lastIpcObject && (t.lastIpcObject.fullscreen !== 0 || t.lastIpcObject.fullscreenClient !== 0)) {
                    return true
                }
            }
        }
        return false
    }

    // The icons come from IconIndex, and a name's answer is kept until the next
    // scan: each refresh asks again for every window, and a name with no icon
    // costs a dozen lookups in the icon theme.
    property var iconAnswers: ({})
    // Window classes that already had their one rescan for a missing icon.
    property var iconRescanTried: ({})

    Connections {
        target: IconIndex
        function onIndexed() {
            root.iconAnswers = ({})
            root.updateWorkspaces()
        }
    }

    // A window with no icon: its app may have just been installed.
    Timer {
        id: missingIconTimer
        interval: 1000
        onTriggered: IconIndex.scan()
    }

    function lookupIcon(name) {
        var asked = String(name || "")
        var answer = root.iconAnswers[asked]
        if (typeof answer !== "string") {
            answer = root.findIcon(asked)
            root.iconAnswers[asked] = answer
        }
        return answer
    }

    function findIcon(name) {
        var rawKey = String(name || "").trim()
        if (rawKey.length === 0) return ""
        if (rawKey.indexOf("file://") === 0 || rawKey.indexOf("image://") === 0) return rawKey
        if (rawKey.charAt(0) === "/") return "file://" + rawKey

        var key = rawKey.toLowerCase()

        // 1. Direct match in icon file index
        if (IconIndex.foldedFiles[key]) return "file://" + IconIndex.foldedFiles[key]

        // 2. Desktop file mapping (e.g. helium -> helium-browser, zen -> /path/to/icon)
        if (IconIndex.entryIcons[key]) {
            var mapped = IconIndex.entryIcons[key]
            if (mapped.charAt(0) === "/") return "file://" + mapped
            var mappedLower = mapped.toLowerCase()
            if (IconIndex.foldedFiles[mappedLower]) return "file://" + IconIndex.foldedFiles[mappedLower]
            var themedMapped = Quickshell.iconPath(mapped, true)
            if (themedMapped && themedMapped.length > 0) return themedMapped
        }

        // 3. System theme icon lookup
        var themed = Quickshell.iconPath(key, true)
        if (themed && themed.length > 0) return themed

        // 4. Common suffix / prefix fallbacks
        var suffixes = ["-browser", "-desktop", "-bin", "-gui", "-client"]
        for (var s = 0; s < suffixes.length; s++) {
            var suff = suffixes[s]
            var withSuff = key + suff
            if (IconIndex.foldedFiles[withSuff]) return "file://" + IconIndex.foldedFiles[withSuff]
            if (IconIndex.entryIcons[withSuff]) {
                var mapSuff = IconIndex.entryIcons[withSuff]
                if (mapSuff.charAt(0) === "/") return "file://" + mapSuff
                if (IconIndex.foldedFiles[mapSuff.toLowerCase()]) return "file://" + IconIndex.foldedFiles[mapSuff.toLowerCase()]
            }
            var themedSuff = Quickshell.iconPath(withSuff, true)
            if (themedSuff && themedSuff.length > 0) return themedSuff

            // If key already ends with suffix, try stripping it
            if (key.length > suff.length && key.slice(-suff.length) === suff) {
                var stripped = key.slice(0, -suff.length)
                if (IconIndex.foldedFiles[stripped]) return "file://" + IconIndex.foldedFiles[stripped]
                if (IconIndex.entryIcons[stripped]) {
                    var mapStrip = IconIndex.entryIcons[stripped]
                    if (mapStrip.charAt(0) === "/") return "file://" + mapStrip
                    if (IconIndex.foldedFiles[mapStrip.toLowerCase()]) return "file://" + IconIndex.foldedFiles[mapStrip.toLowerCase()]
                }
                var themedStrip = Quickshell.iconPath(stripped, true)
                if (themedStrip && themedStrip.length > 0) return themedStrip
            }
        }

        return ""
    }

    function resolveAppInfo(windowClass, title, initialTitle) {
        var cls = String(windowClass || "").trim()
        var tit = String(title || "").trim()
        var initTit = String(initialTitle || "").trim()

        // 1. Terminal / TUI Application Detection (Ghostty, Alacritty, Kitty, Foot)
        var isTerminal = (cls === "com.mitchellh.ghostty" || cls === "ghostty" || 
                          cls === "Alacritty" || cls === "kitty" || cls === "foot" ||
                          cls.indexOf("org.omarchy.") === 0)
        
        if (isTerminal) {
            // Check Herdr explicitly anywhere in title/class
            if (tit.toLowerCase().indexOf("herdr") !== -1 || initTit.toLowerCase().indexOf("herdr") !== -1 || cls.toLowerCase().indexOf("herdr") !== -1) {
                var herdrIcon = root.lookupIcon("herdr")
                if (herdrIcon) return { iconUrl: herdrIcon, glyph: "" }
            }

            // Check Omarchy TUI app id prefix (e.g. org.omarchy.btop -> btop)
            if (cls.indexOf("org.omarchy.") === 0) {
                var tuiApp = cls.replace(/^org\.omarchy\./, "").toLowerCase()
                var iconTuiApp = root.lookupIcon(tuiApp)
                if (iconTuiApp) return { iconUrl: iconTuiApp, glyph: "" }
            }

            // Check initialTitle (e.g. btop, cliamp, lazygit, nvim)
            if (initTit.length > 0 && initTit.toLowerCase() !== "ghostty" && initTit.toLowerCase() !== "terminal") {
                var icon1 = root.lookupIcon(initTit)
                if (icon1) return { iconUrl: icon1, glyph: "" }
            }

            // Extract command from window title (e.g. "nuuxpc: btop", "user@host: ~/dir -> btop")
            var cleanTitle = tit.replace(/^[^:]+:\s*/, "").trim()
            var parts = cleanTitle.split(/\s+/)
            if (parts.length > 0) {
                var cmd = parts[0].toLowerCase()
                if (cmd.length > 0 && cmd !== "~" && cmd !== "bash" && cmd !== "zsh" && cmd !== "fish") {
                    var icon2 = root.lookupIcon(cmd)
                    if (icon2) return { iconUrl: icon2, glyph: "" }
                }
            }

            // Fallback for generic terminal shell
            var termIcon = root.lookupIcon(cls) || root.lookupIcon("com.mitchellh.ghostty") || root.lookupIcon("ghostty")
            return { iconUrl: termIcon, glyph: "" }
        }

        // 2. Webapp (PWA) Detection (e.g. "chrome-github.com__-Default", "chromium-youtube.com__-Default")
        if (cls.indexOf("chrome-") === 0 || cls.indexOf("chromium-") === 0) {
            // Check initialTitle (e.g. "GitHub", "YouTube", "WhatsApp", "Basecamp", "Discord", "X")
            if (initTit.length > 0) {
                var iconWeb1 = root.lookupIcon(initTit)
                if (iconWeb1) return { iconUrl: iconWeb1, glyph: "" }
            }

            // Parse domain name from class: chrome-github.com__-Default -> github
            var stripped = cls.replace(/^(?:chrome|chromium)-(?:https?___)?/, "").replace(/__.*$/, "")
            var domainParts = stripped.split(".")
            for (var d = 0; d < domainParts.length; d++) {
                var part = domainParts[d].toLowerCase()
                if (part.length > 0 && part !== "com" && part !== "org" && part !== "net" && part !== "app" && part !== "web" && part !== "default") {
                    var iconWeb2 = root.lookupIcon(part)
                    if (iconWeb2) return { iconUrl: iconWeb2, glyph: "" }
                }
            }

            // Check title keywords for webapps
            var lowerTitle = tit.toLowerCase()
            if (lowerTitle.indexOf("github") !== -1) {
                var iconGh = root.lookupIcon("github")
                if (iconGh) return { iconUrl: iconGh, glyph: "" }
            }
            if (lowerTitle.indexOf("youtube") !== -1) {
                var iconYt = root.lookupIcon("youtube")
                if (iconYt) return { iconUrl: iconYt, glyph: "" }
            }
            if (lowerTitle.indexOf("whatsapp") !== -1) {
                var iconWa = root.lookupIcon("whatsapp")
                if (iconWa) return { iconUrl: iconWa, glyph: "" }
            }
        }

        // 3. Direct class lookup
        var direct = root.lookupIcon(cls)
        if (direct) return { iconUrl: direct, glyph: "" }

        // 4. Dot-separated / hyphen-separated fallbacks
        var dotParts = cls.split(".")
        for (var i = dotParts.length - 1; i >= 0; i--) {
            var p = dotParts[i]
            if (p) {
                var iconDot = root.lookupIcon(p)
                if (iconDot) return { iconUrl: iconDot, glyph: "" }
            }
        }

        var hyphens = cls.split("-")
        for (var k = hyphens.length - 1; k >= 0; k--) {
            var h = hyphens[k]
            if (h) {
                var iconHyphen = root.lookupIcon(h)
                if (iconHyphen) return { iconUrl: iconHyphen, glyph: "" }
            }
        }

        // 5. Title / initialTitle lookup fallback
        if (initTit.length > 0) {
            var iconInit = root.lookupIcon(initTit)
            if (iconInit) return { iconUrl: iconInit, glyph: "" }
        }

        // 6. Title suffix fallback (e.g. "Page Title - Helium" or "Document - AppName")
        if (tit.length > 0 && tit.indexOf(" - ") !== -1) {
            var dashParts = tit.split(" - ")
            var lastPart = dashParts[dashParts.length - 1].trim()
            if (lastPart.length > 0) {
                var iconLast = root.lookupIcon(lastPart)
                if (iconLast) return { iconUrl: iconLast, glyph: "" }
            }
        }

        return { iconUrl: "", glyph: "" }
    }

    // Auto-hide Timer (1.5 seconds)
    Timer {
        id: autoHideTimer
        interval: Theme.workspaceHideDelay
        repeat: false
        onTriggered: {
            if (!root.hovered) root.hudVisible = false
        }
    }

    // Fast trigger delay timer (60ms)
    Timer {
        id: triggerDelayTimer
        interval: 60
        repeat: false
        onTriggered: {
            Hyprland.refreshWorkspaces()
            Hyprland.refreshToplevels()
            root.updateWorkspaces()
        }
    }

    // Secondary settling timer (200ms) for newly created client windows
    Timer {
        id: secondaryDelayTimer
        interval: 200
        repeat: false
        onTriggered: {
            Hyprland.refreshWorkspaces()
            Hyprland.refreshToplevels()
            root.updateWorkspaces()
        }
    }

    function getWorkspaceId(w) {
        if (!w) return -1
        if (w.lastIpcObject && w.lastIpcObject.id !== undefined && w.lastIpcObject.id > 0) {
            return w.lastIpcObject.id
        }
        var parsed = parseInt(w.name)
        if (!isNaN(parsed) && parsed > 0) return parsed
        return w.id > 0 ? w.id : -1
    }

    function formatToplevel(rt) {
        if (!rt) return null
        var appClass = ""
        if (rt.lastIpcObject && (rt.lastIpcObject.class || rt.lastIpcObject.initialClass)) {
            appClass = rt.lastIpcObject.class || rt.lastIpcObject.initialClass
        } else if (rt.address && root.windowClassByAddress[rt.address]) {
            appClass = root.windowClassByAddress[rt.address]
        } else if (rt.wayland && rt.wayland.appId) {
            // HyprlandToplevel has no appId of its own; the Wayland toplevel
            // does, and unlike lastIpcObject and the openwindow cache it is
            // filled in for windows that predate this shell (or a reload).
            appClass = rt.wayland.appId
        }

        var initialTitle = rt.lastIpcObject ? (rt.lastIpcObject.initialTitle || "") : ""
        var appInfo = root.resolveAppInfo(appClass, rt.title || "", initialTitle)

        // A class with no icon gets one rescan (it may have just been
        // installed). One that still has none afterwards is not retried until
        // another window of it opens (handleEvent): every scan ends in
        // updateWorkspaces(), so a window without an icon used to rescan
        // every second for as long as it was open.
        var missKey = String(appClass || "")
        if ((!appInfo.iconUrl || appInfo.iconUrl.length === 0) && !root.iconRescanTried[missKey]) {
            root.iconRescanTried[missKey] = true
            if (!IconIndex.scanning && !missingIconTimer.running) missingIconTimer.restart()
        }

        return {
            title: rt.title || "",
            initialTitle: initialTitle,
            address: rt.address || "",
            appClass: appClass,
            iconUrl: appInfo.iconUrl,
            glyph: appInfo.glyph,
            lastIpcObject: rt.lastIpcObject
        }
    }

    // Refresh & Compute Workspaces List
    function updateWorkspaces() {
        var ws = Hyprland.workspaces.values
        var focused = Hyprland.focusedWorkspace
        var focusedId = root.getWorkspaceId(focused)
        var list = []
        var seen = {}

        // 1. Always evaluate active workspace
        if (focusedId > 0) {
            var focusedTops = []
            for (var i = 0; i < ws.length; i++) {
                if (root.getWorkspaceId(ws[i]) === focusedId && ws[i].toplevels) {
                    var rawTops = ws[i].toplevels.values
                    for (var k = 0; k < rawTops.length; k++) {
                        var ft = root.formatToplevel(rawTops[k])
                        if (ft) focusedTops.push(ft)
                    }
                    break
                }
            }
            list.push({
                id: focusedId,
                isActive: true,
                toplevels: focusedTops,
                count: focusedTops.length
            })
            seen[focusedId] = true
        }

        // 2. Include other workspaces only if they have >= 1 open window
        for (var j = 0; j < ws.length; j++) {
            var w = ws[j]
            var id = root.getWorkspaceId(w)
            if (id <= 0 || seen[id]) continue
            var tops = w.toplevels ? w.toplevels.values : []
            if (tops.length > 0) {
                // Its pill shows how many windows it has, not which.
                list.push({
                    id: id,
                    isActive: false,
                    toplevels: [],
                    count: tops.length
                })
                seen[id] = true
            }
        }

        // Sort ascending by Workspace ID
        list.sort(function(a, b) { return a.id - b.id })

        // A new list makes every pill and icon again. A workspace switch
        // refreshes three times in its first 200 ms, as the bar slides in, and
        // the later ones mostly find what the first did: the list is replaced
        // only when the bar would draw something else.
        var drawn = JSON.stringify(list.map(function (entry) {
            return [entry.id, entry.isActive, entry.count,
                entry.toplevels.map(function (t) { return [t.iconUrl, t.glyph] })]
        }))
        if (drawn === root.workspacesDrawn) return
        root.workspacesDrawn = drawn
        root.workspacesData = list
    }

    function refreshNow() {
        Hyprland.refreshWorkspaces()
        Hyprland.refreshToplevels()
        root.updateWorkspaces()
    }

    // Event & Full-Width Mode Handler
    function handleEvent(eventName, eventData) {
        // Cache newly opened window class immediately from IPC event data
        if (eventName === "openwindow" && eventData) {
            var parts = String(eventData).split(",")
            if (parts.length >= 3) {
                var addr = parts[0].trim()
                var cls = parts[2].trim()
                if (addr.length > 0 && cls.length > 0) {
                    root.windowClassByAddress[addr] = cls
                }
                // Another window of a class with no icon: look again. One
                // that has its icon needs no scan, and an app that was just
                // installed brings one of its own (IconIndex).
                delete root.iconRescanTried[cls]
            }
        }

        // Hidden, the bar draws nothing, so a burst of events gets one
        // refresh 60 ms after its first event (triggerDelayTimer, started but
        // not restarted) instead of three per event: now, at 60 ms and at
        // 200 ms. Every path below that reveals the bar refreshes at once.
        if (root.hudVisible) root.refreshNow()
        else if (!triggerDelayTimer.running) triggerDelayTimer.start()

        // 1. Workspace switch: always reveal for 1.5s
        if (eventName === "workspace" || eventName === "focusedmon") {
            var wsId = parseInt(eventData) || (Hyprland.focusedWorkspace ? root.getWorkspaceId(Hyprland.focusedWorkspace) : -1)
            if (wsId !== root.currentWorkspaceId) {
                root.currentWorkspaceId = wsId
                if (!root.hudVisible) root.refreshNow()
                root.hudVisible = true
                autoHideTimer.restart()
                triggerDelayTimer.restart()
                secondaryDelayTimer.restart()
            }
            return
        }

        // 2. Window focus switch: only reveal if transitioning to a different window in full-width mode!
        if (eventName === "activewindowv2") {
            var nextAddr = root.normAddr(eventData)
            // If the address didn't change (e.g. running command in terminal, browser tab opening, video playing), ignore!
            if (nextAddr.length > 0 && nextAddr === root.currentActiveAddress) {
                return
            }
            root.currentActiveAddress = nextAddr

            // Only reveal if the newly focused window is in full-width mode
            if (nextAddr.length > 0 && root.isFullWidthMode()) {
                if (!root.hudVisible) root.refreshNow()
                root.hudVisible = true
                autoHideTimer.restart()
                triggerDelayTimer.restart()
                secondaryDelayTimer.restart()
            } else {
                root.hudVisible = false
                autoHideTimer.stop()
            }
            return
        }

        // 3. Fullscreen / full-width toggle (SUPER + ALT + F)
        if (eventName === "fullscreen") {
            var isFs = (String(eventData).trim() === "1") || root.isFullWidthMode()
            if (isFs) {
                if (!root.hudVisible) root.refreshNow()
                root.hudVisible = true
                autoHideTimer.restart()
                triggerDelayTimer.restart()
            } else {
                root.hudVisible = false
                autoHideTimer.stop()
            }
            return
        }

        // 4. Structural window updates: refresh internal models without toggling visibility
        if (root.hudVisible) {
            triggerDelayTimer.restart()
            secondaryDelayTimer.restart()
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            var name = String(event.name || "")
            var data = String(event.data || "")
            if (name === "activewindowv2" || 
                name === "workspace" || name === "focusedmon" || 
                name === "fullscreen" || name === "openwindow" || 
                name === "closewindow" || name === "movewindow") {
                root.handleEvent(name, data)
            }
        }
    }

    // Hover to open: the top-left corner shows the bar the way a workspace
    // change does. The bar has no shortcut of its own.
    function reveal() {
        if (!root.hudVisible) root.refreshNow()
        root.hudVisible = true
        autoHideTimer.restart()
    }

    HotZone {
        edge: "top"
        align: "start"
        armed: !root.hudVisible
        onTriggered: root.reveal()
    }

    Component.onCompleted: {
        Hyprland.refreshWorkspaces()
        Hyprland.refreshToplevels()
        root.updateWorkspaces()
    }

    // Top-Left Panel Window
    BarVariants {
        PanelWindow {
            id: panelWindow
            required property var modelData
            // The bar's state, read through this one property: qmllint
            // counts every read of an id outside this delegate.
            readonly property var island: root
            screen: panelWindow.modelData.screen
            visible: panelWindow.island.hudVisible || islandReveal.value > 0 || repel.busy

            // Going out, it stays on the screen it is on; see BarVariants.
            readonly property bool leaving: panelWindow.visible && !islandReveal.shown
            onLeavingChanged: panelWindow.modelData.leaving = panelWindow.leaving

            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true

            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            WlrLayershell.namespace: "workspaces-panel-main"
            WlrLayershell.layer: Theme.islandLayer
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            mask: Region {
                item: panelWindow.island.hudVisible ? cardContainer : null
            }

            // The windows around the island give way as it moves. This one
            // comes with a change of workspace, and what gives way is the
            // workspace sliding in under it: the bend is the compositor's,
            // on the frame as it is.
            Repel { id: repel; around: backgroundShape }

            // Top-Left Anchored Card Container
            Item {
                id: cardContainer
                anchors.left: parent.left
                y: islandReveal.offset

                width: widthSpring.value
                height: Theme.topIslandHeight + Theme.rounding

                // Out of the top edge and back; see Reveal and ScoopV2.
                Reveal {
                    id: islandReveal
                    shown: panelWindow.island.hudVisible
                    travel: cardContainer.height
                }
                Spring {
                    id: widthSpring
                    animated: islandReveal.value > 0
                    held: !islandReveal.shown
                    // The row's left margin, and what it keeps from the far
                    // end: a stepped corner cuts in there, as in every bar.
                    target: contentRow.implicitWidth + Theme.rounding + Theme.spacing * 2.5
                        + (Skin.stepped ? Theme.plateEndPad : Theme.spacing * 1.5) + Theme.borderWidth
                }

                IslandHover {
                    id: cardHover
                    around: panelWindow
                    onHoveredChanged: panelWindow.island.hovered = cardHover.hovered
                }

                // Unified single-vector background contour (position: topLeft)
                ScoopV2 {
                    id: backgroundShape
                    anchors.fill: parent
                    position: "topLeft"
                    color: Theme.bgc
                    radius: Theme.rounding
                    cornerRadius: Theme.rounding
                    offset: islandReveal.swing
                }

                // Main Content Container
                Item {
                    id: background
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.rounding + Theme.borderWidth
                    height: Theme.topIslandHeight - Theme.borderWidth
                    clip: true
                    opacity: backgroundShape.contentOpacity

                    RowLayout {
                        id: contentRow
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: Theme.spacing * 2.5
                        spacing: Theme.spacing * 1.5

                        Repeater {
                            model: panelWindow.island.workspacesData

                            RowLayout {
                                id: workspaceGroup
                                required property var modelData
                                required property int index
                                spacing: Theme.spacing * 1.5

                                // 1. Workspace Content
                                RowLayout {
                                    spacing: Theme.spacing

                                    // Active Workspace: Flex Row of App Icons (or circled Workspace Number if empty)
                                    RowLayout {
                                        visible: modelData.isActive
                                        spacing: Theme.spacing

                                        Repeater {
                                            model: modelData.toplevels

                                            Plate {
                                                required property var modelData
                                                required property int index

                                                width: 24
                                                height: 24
                                                radius: 6
                                                color: Theme.surface

                                                Image {
                                                    id: appImg
                                                    anchors.centerIn: parent
                                                    width: 18
                                                    height: 18
                                                    source: modelData.iconUrl
                                                    visible: status === Image.Ready
                                                    sourceSize.width: 18
                                                    sourceSize.height: 18
                                                    fillMode: Image.PreserveAspectFit
                                                    asynchronous: true
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    // Not while the icon loads: it would flash.
                                                    visible: appImg.status === Image.Null || appImg.status === Image.Error
                                                    text: modelData.glyph && modelData.glyph.length > 0 ? modelData.glyph : "󰀻"
                                                    color: Theme.brand
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 14
                                                }
                                            }
                                        }

                                        // Empty Active Workspace Badge: Circled Workspace Number
                                        Plate {
                                            visible: modelData.toplevels.length === 0
                                            width: 24
                                            height: 24
                                            radius: 12
                                            // A shield, where corners are stepped.
                                            steps: 3
                                            notch: 2
                                            color: Theme.surface
                                            border.color: Theme.brand
                                            border.width: Skin.threaded ? 2 : 1

                                            Text {
                                                anchors.centerIn: parent
                                                text: String(modelData.id === 10 ? "0" : modelData.id)
                                                color: Theme.brand
                                                font.family: Theme.displayFont
                                                font.pixelSize: 13
                                                font.weight: Font.Bold
                                                font.capitalization: Font.AllUppercase
                                            }
                                        }
                                    }

                                    // Inactive Workspace: Compact Circle Badge (or Shield) with App Count.
                                    // A click switches to it, the same Lua dispatch
                                    // Omarchy's own workspace bindings use. The active
                                    // workspace's pill is already there: no click.
                                    Plate {
                                        visible: !modelData.isActive
                                        width: 24
                                        height: 24
                                        radius: 12
                                        steps: 3
                                        notch: 2
                                        color: pillMouse.pressed ? Theme.selectedFill : Theme.surface
                                        border.color: pillMouse.pressed ? Theme.selectedBorder
                                            : Skin.threaded ? Theme.muted : Theme.selection
                                        border.width: Skin.threaded ? 2 : 1
                                        scale: pillMouse.pressed ? 0.92 : 1
                                        Behavior on scale { NumberAnimation { duration: Theme.durationXs } }

                                        SelectionHalo {
                                            active: pillMouse.containsMouse && !pillMouse.pressed
                                        }

                                        MouseArea {
                                            id: pillMouse
                                            anchors.fill: parent
                                            anchors.margins: -Theme.selectedHaloPad
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + workspaceGroup.modelData.id + "\" })")
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            text: String(modelData.count)
                                            color: Theme.lightForeground
                                            font.family: Theme.displayFont
                                            font.pixelSize: 13
                                            font.weight: Font.Bold
                                            font.capitalization: Font.AllUppercase
                                        }
                                    }
                                }

                                // 2. Sleek Vertical Divider Between Workspace Sections
                                Divider {
                                    visible: index < root.workspacesData.length - 1
                                    vertical: true
                                    height: 18
                                    Layout.alignment: Qt.AlignVCenter
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
