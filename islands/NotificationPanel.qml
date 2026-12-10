import qs.components
import qs.services
import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications

import "../models/NotificationLogic.js" as Logic

// Notification daemon and toast stack for this config.
//
// This process owns org.freedesktop.Notifications, so every sender on the bus --
// omarchy-notification-send, libnotify apps, hooks, reminders -- lands here. The
// built-in omarchy.notifications plugin must be disabled for that to work:
//
//   omarchy plugin disable omarchy.notifications
//
// Toasts are a passive surface: Overlay layer, no keyboard focus, no exclusion,
// click-through everywhere except the cards themselves. They must never steal
// input from the focused application.
Scope {
    id: root

    readonly property string home: Quickshell.env("HOME")

    readonly property bool doNotDisturb: ToggleState.dnd

    // Live Notification objects by originalId. Deliberately a JS map and not a
    // ListModel role: a QObject stored in a model role becomes a dangling
    // pointer the moment the server destroys it, and the next read of that role
    // segfaults in QQmlListModel::data. A JS map holds a wrapper, which degrades
    // to a catchable error instead.
    property var liveRefs: ({})

    // ------------------------------------------------------------------
    // Snapshot
    // ------------------------------------------------------------------

    function snapshotOf(notification) {
        var id = notification.id
        var expireTimeout = Number(notification.expireTimeout)
        if (!isFinite(expireTimeout) || expireTimeout < 0) expireTimeout = 0

        var desktopEntry = Logic.desktopEntryFrom(notification)
        var imagePath = Logic.extractImagePath(notification.image, notification.hints, notification.appIcon, notification.body, notification.summary)
        var actionsJson = JSON.stringify(root.actionListOf(notification))

        return {
            id: id,
            originalId: id,
            app: String(notification.appName || ""),
            appIcon: String(notification.appIcon || ""),
            summary: String(notification.summary || ""),
            body: String(notification.body || ""),
            image: String(notification.image || ""),
            glyph: Logic.glyphFromHints(notification.hints),
            execArgv: Logic.execArgvFromHints(notification.hints),
            urgency: notification.urgency,
            expireTimeout: expireTimeout,
            desktopEntry: desktopEntry,
            imagePath: imagePath,
            actionsJson: actionsJson,
            timestamp: Date.now(),
            // "" for a live toast; restored and shell-written rows say what
            // they are (see Logic.restoredRow, Logic.shellRow).
            kind: "",
            ephemeral: Logic.isEphemeral(notification)
        }
    }

    // A replaces_id update lands on the same object rather than firing a second
    // onNotification, so the row is refreshed in place -- keeping the original id
    // AND timestamp so nothing that keys off either has to change.
    function replacementSnapshot(notification, originalId, timestamp) {
        var next = snapshotOf(notification)
        next.id = originalId
        next.originalId = originalId
        next.timestamp = timestamp
        return next
    }

    readonly property var popupRoles: ["app", "appIcon", "summary", "body", "image", "glyph", "execArgv", "urgency", "expireTimeout", "desktopEntry", "imagePath", "actionsJson"]

    function popupRowChanged(before, after) {
        if (!before || !after) return false
        var roles = root.popupRoles
        for (var i = 0; i < roles.length; i++) {
            var role = roles[i]
            if (String(before[role] === undefined ? "" : before[role]) !== String(after[role] === undefined ? "" : after[role])) {
                return true
            }
        }
        return false
    }

    // ------------------------------------------------------------------
    // Ingest
    // ------------------------------------------------------------------

    property var updateSignals: [
        "summaryChanged", "bodyChanged", "appNameChanged", "appIconChanged",
        "imageChanged", "urgencyChanged", "expireTimeoutChanged", "hintsChanged",
        "desktopEntryChanged", "actionsChanged", "hasActionIconsChanged"
    ]

    function handleNotification(notification) {
        // Omarchy's reminders are shown on the time island, not as toasts,
        // and DND does not hold them back: they were set on purpose. Left
        // untracked, so the object is freed once the island has its text.
        if (Reminders.claims(notification)) {
            Reminders.take(notification.summary, notification.body)
            return
        }

        root.dismissTimer.stop()
        if (root.isDismissing) {
            popupModel.clear()
            root.isDismissing = false
        }

        // Without this the Notification object is destroyed the moment this
        // handler returns, taking the reference the cards need with it.
        notification.tracked = true

        var snapshot = root.snapshotOf(notification)
        root.liveRefs[snapshot.originalId] = notification

        notification.closed.connect(function () {
            if (root.liveRefs[snapshot.originalId] === notification) {
                delete root.liveRefs[snapshot.originalId]
            }
            for (var i = 0; i < popupModel.count; i++) {
                var row = popupModel.get(i)
                if (row && row.originalId === snapshot.originalId) {
                    root.removePopup(i, "closed")
                    break
                }
            }
        })

        if (root.doNotDisturb && !Logic.shouldBypassDnd(notification)) {
            // Nothing shows or acts on a silenced notification, so the object
            // is let go at once. Kept tracked and in liveRefs, every one
            // received under DND stayed alive for the rest of the session.
            // Only the plain snapshot is kept, and not for ephemeral ones.
            const ephemeral = Logic.isEphemeral(notification)
            if (root.liveRefs[snapshot.originalId] === notification) {
                delete root.liveRefs[snapshot.originalId]
            }
            notification.tracked = false
            if (ephemeral) return
            root.silenced.push(snapshot)
            if (root.silenced.length > 20) root.silenced = root.silenced.slice(1)
            root.history = Logic.addToHistory(root.history, Object.assign({ held: true }, snapshot))
            return
        }

        root.watchForUpdates(notification, snapshot)
        popupModel.insert(0, snapshot)
    }

    // Notifications held back by DND, so they can be surfaced rather than lost.
    property var silenced: []

    // ------------------------------------------------------------------
    // History
    // ------------------------------------------------------------------

    // Plain snapshots of what left the screen and what DND held back,
    // newest first, for the session (Logic.addToHistory). A live toast is
    // recorded as it goes, so an updated one is kept as it last read and
    // nothing still on screen is replayed beside itself.
    property var history: []

    // What DND held back, offered once when DND goes off (offerHeld).
    property var held: []

    function recordRow(index) {
        const row = popupModel.get(index)
        if (!row || row.kind !== "" || row.ephemeral) return
        const entry = {}
        for (let i = 0; i < root.popupRoles.length; i++) entry[root.popupRoles[i]] = row[root.popupRoles[i]]
        entry.timestamp = row.timestamp
        root.history = Logic.addToHistory(root.history, entry)
    }

    // Brings back the last few (Super+Shift+Alt+comma, Omarchy's "Open
    // notification history"). A second call replaces the first one's rows
    // rather than stacking them; with nothing recorded it says so, since
    // nothing at all would look like a dead key.
    function showHistory() {
        if (root.presentRows(root.history.slice(0, Logic.HISTORY_REPLAY).map(Logic.restoredRow),
                Logic.shellRow("notice", "Notifications", "No recent notifications", "", "\u{f009a}",
                    NotificationUrgency.Low, [], Date.now())))
            root.listOpen = true
    }

    // A list asked for (the history, or what DND held back) is a panel like
    // the others: it takes the keyboard, and Escape or a click anywhere off
    // it closes everything on it at once. A toast that arrives on its own
    // never does either, so it cannot take a keystroke or a click meant for
    // a window. It ends when the stack empties, however that happens.
    property bool listOpen: false
    onIsPresentedChanged: if (!root.isPresented) root.listOpen = false

    // DND going off with something held back offers it, once, as one toast;
    // "Show" (or a click) lists them. Ignored, they stay in the history.
    onDoNotDisturbChanged: if (!root.doNotDisturb) root.offerHeld()

    function offerHeld() {
        if (root.silenced.length === 0) return
        root.held = root.silenced.slice().reverse()
        root.silenced = []
        root.presentRows([Logic.shellRow("offer", "Do Not Disturb",
            Logic.heldSummary(root.held.length), Logic.heldSenders(root.held), "\u{f009b}",
            NotificationUrgency.Normal, [{ identifier: "show-held", text: "Show" }], Date.now())], null)
    }

    function showHeld() {
        const entries = root.held.map(function (e) { return Logic.restoredRow(Object.assign({ held: true }, e)) })
        root.held = []
        if (root.presentRows(entries, null)) root.listOpen = true
    }

    // Puts rows the shell wrote on top of the stack, in place of any it
    // wrote before; `empty` stands in when there are none. False when there
    // was nothing to put there.
    function presentRows(rows, empty) {
        const list = rows.length > 0 ? rows : (empty ? [empty] : [])
        if (list.length === 0) return false
        root.dismissTimer.stop()
        if (root.isDismissing) {
            popupModel.clear()
            root.isDismissing = false
        }
        const stale = []
        for (let i = 0; i < popupModel.count; i++) {
            if (popupModel.get(i).kind !== "") stale.push(i)
        }
        for (let j = list.length - 1; j >= 0; j--) popupModel.insert(0, list[j])
        for (let k = stale.length - 1; k >= 0; k--) popupModel.remove(stale[k] + list.length)
        return true
    }

    function watchForUpdates(notification, snapshot) {
        for (var i = 0; i < root.updateSignals.length; i++) {
            (function (signalName) {
                notification[signalName].connect(function () {
                    root.refreshPopup(notification, snapshot.originalId, snapshot.timestamp)
                })
            })(root.updateSignals[i])
        }
    }

    function refreshPopup(notification, originalId, timestamp) {
        if (root.liveRefs[originalId] !== notification) return

        var updated = root.replacementSnapshot(notification, originalId, timestamp)
        for (var i = 0; i < popupModel.count; i++) {
            var row = popupModel.get(i)
            if (!row || row.originalId !== originalId || row.timestamp !== timestamp) continue
            // Bail unless something visible actually changed, so a burst of hint
            // updates does not rewrite the row repeatedly.
            if (!root.popupRowChanged(row, updated)) return
            // ListModel.get() hands back a read-only view: assigning to its
            // roles throws "Cannot assign to read-only property". Write each
            // role through setProperty instead, which is also what keeps the
            // delegate from being recreated.
            for (var r = 0; r < root.popupRoles.length; r++) {
                popupModel.setProperty(i, root.popupRoles[r], updated[root.popupRoles[r]])
            }
            return
        }
    }

    // ------------------------------------------------------------------
    // Lifecycle
    // ------------------------------------------------------------------

    function dismissPopup(index) { root.removePopup(index, "dismiss") }

    function expirePopup(index) { root.removePopup(index, "expire") }

    function removePopup(index, reason) {
        if (index < 0 || index >= popupModel.count || root.isDismissing) return
        root.recordRow(index)
        var originalId = popupModel.get(index) ? popupModel.get(index).originalId : -1
        var ref = originalId >= 0 ? root.liveRefs[originalId] : null

        if (ref) {
            // Guarded: the server may have destroyed the object between the last
            // read and this call.
            try {
                if (ref.tracked) {
                    if (reason === "expire" && typeof ref.expire === "function") ref.expire()
                    else ref.dismiss()
                }
            } catch (e) { }
        }

        if (popupModel.count <= 1) {
            root.isDismissing = true
            root.dismissTimer.restart()
        } else if (index >= 0 && index < popupModel.count) {
            popupModel.remove(index)
        }
    }

    function clearPopups() {
        if (popupModel.count === 0 || root.isDismissing) return
        for (var i = 0; i < popupModel.count; i++) {
            root.recordRow(i)
            var row = popupModel.get(i)
            var ref = row && row.originalId >= 0 ? root.liveRefs[row.originalId] : null
            if (ref) {
                try {
                    if (ref.tracked) ref.dismiss()
                } catch (e) { }
            }
        }
        root.isDismissing = true
        root.dismissTimer.restart()
    }

    // The action buttons, with each icon-only action's icon resolved: a glyph
    // from Logic's map, else a symbolic icon (tinted to the theme where it is
    // drawn) from the icon theme or Adwaita's set, else none, which leaves
    // the text label.
    function actionListOf(notification) {
        var actionIcons = !!notification.hasActionIcons
        try {
            if (!actionIcons && notification.hints && notification.hints["action-icons"]) actionIcons = true
        } catch (e) { }
        var list = Logic.actionListFrom(notification.actions, actionIcons)
        for (var i = 0; i < list.length; i++) {
            var a = list[i]
            if (!a.iconic || a.glyph) continue
            var name = a.identifier.replace(/-symbolic$/, "")
            root.listAdwaitaOnce()
            a.iconSource = Quickshell.iconPath(name + "-symbolic", true)
                || root.adwaitaSymbolic[name]
                || ""
        }
        return list
    }

    // Adwaita's symbolic icons by name (without "-symbolic"), listed once.
    // The configured icon theme often has no symbolic action icons, or is
    // not installed at all, and Qt falls back only to hicolor; Adwaita comes
    // with GTK 4, so it is there on nearly every system. Listed on the first
    // notification that needs it rather than at every shell start; the
    // toasts already up are then resolved again (refreshPopup).
    property var adwaitaSymbolic: ({})
    property bool adwaitaRequested: false

    function listAdwaitaOnce() {
        if (root.adwaitaRequested) return
        root.adwaitaRequested = true
        adwaitaSymbolicList.running = true
    }

    function reresolveActionIcons() {
        for (let i = 0; i < popupModel.count; i++) {
            const row = popupModel.get(i)
            const ref = row ? root.liveRefs[row.originalId] : null
            if (ref) root.refreshPopup(ref, row.originalId, row.timestamp)
        }
    }

    property Process adwaitaSymbolicList: Process {
        command: ["find", "/usr/share/icons/Adwaita/symbolic", "-name", "*-symbolic.svg"]
        stdout: StdioCollector {
            onStreamFinished: {
                var map = {}
                var lines = text.split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var path = lines[i].trim()
                    if (!path) continue
                    var name = path.substring(path.lastIndexOf("/") + 1).replace(/-symbolic\.svg$/, "")
                    map[name] = "file://" + path
                }
                root.adwaitaSymbolic = map
                root.reresolveActionIcons()
            }
        }
    }

    function resolveIcon(icon) {
        if (!icon || icon.length === 0) return ""
        if (icon.indexOf("/") !== -1) {
            return icon.startsWith("file://") ? icon : ("file://" + icon)
        }
        var resolved = Quickshell.iconPath(icon, true)
        if (resolved && resolved.length > 0) return resolved
        return ""
    }

    function focusAppCandidates(entry) {
        var candidates = Logic.focusCandidatesFor(entry)
        if (!candidates || candidates.length === 0) return

        var script = [
            'for cand in "$@"; do',
            '  [[ -n "$cand" ]] || continue',
            '  match=$(hyprctl clients -j 2>/dev/null | jq -r --arg pattern "$cand" \'',
            '    def matches($v): ($v // "") | test($pattern; "i");',
            '    first(.[] | select(matches(.class) or matches(.initialClass) or matches(.title))) |',
            '    "\\(.workspace.id // .workspace.name // "") \\(.address // "")"',
            '  \')',
            '  if [[ -n "$match" && "$match" != " " ]]; then',
            '    read -r ws addr <<< "$match"',
            '    if [[ -n "$ws" ]]; then',
            '      hyprctl dispatch "hl.dsp.focus({ workspace = \\"$ws\\" })" >/dev/null 2>&1 || \\',
            '        hyprctl dispatch workspace "$ws" >/dev/null 2>&1',
            '    fi',
            '    if [[ -n "$addr" ]]; then',
            '      hyprctl dispatch "hl.dsp.focus({ window = \\"address:$addr\\" })" >/dev/null 2>&1 || \\',
            '        hyprctl dispatch focuswindow "address:$addr" >/dev/null 2>&1',
            '    fi',
            '    exit 0',
            '  fi',
            'done',
            'exit 1'
        ].join('\n')

        Quickshell.execDetached(["bash", "-c", script, "bash"].concat(candidates))
    }

    function openMediaFile(filePath, isScreenshot) {
        if (!filePath) return
        var script = [
            'file="$1"',
            'is_screen="$2"',
            'if [[ "$is_screen" == "true" ]]; then',
            '  editor="${OMARCHY_SCREENSHOT_EDITOR:-tensaku-edit}"',
            '  if command -v "$editor" >/dev/null 2>&1; then',
            '    exec "$editor" "$file"',
            '  fi',
            'fi',
            'exec xdg-open "$file"'
        ].join('\n')

        Quickshell.execDetached(["bash", "-c", script, "bash", filePath, isScreenshot ? "true" : "false"])
    }

    function invokePopupDefault(index) {
        if (index < 0 || index >= popupModel.count) return "none"
        var entry = popupModel.get(index)
        if (!entry) return "none"
        if (entry.kind === "offer") {
            root.showHeld()
            return "ok"
        }
        if (entry.kind === "notice") {
            root.dismissPopup(index)
            return "ok"
        }

        // 1. omarchy-supplied argv (e.g. omarchy-capture-screenshot --exec)
        var argv = Logic.parseExecArgv(entry.execArgv)
        if (argv) {
            Quickshell.execDetached(["bash", "-c", 'exec "$@"', "bash"].concat(argv))
            root.dismissPopup(index)
            return "ok"
        }

        // 2. Primary action in ref.actions (default, open, view, etc.)
        var ref = entry.originalId >= 0 ? root.liveRefs[entry.originalId] : null
        var actionInvoked = false
        try {
            if (ref && ref.actions && ref.actions.length > 0) {
                var action = Logic.findPrimaryAction(ref.actions)
                if (action) {
                    action.invoke()
                    actionInvoked = true
                }
            }
        } catch (e) { }

        // 3. Media / screenshot file fallback
        var imagePath = String(entry.imagePath || "")
        var isScreenshot = Logic.isScreenshotNotification(entry)
        if (imagePath && (isScreenshot || !actionInvoked)) {
            root.openMediaFile(imagePath, isScreenshot)
        }

        // 4. Focus sending window in Hyprland
        root.focusAppCandidates(entry)

        root.dismissPopup(index)
        return "ok"
    }

    function invokePopupAction(index, actionId) {
        if (index < 0 || index >= popupModel.count) return "none"
        var entry = popupModel.get(index)
        if (!entry) return "none"
        if (entry.kind === "offer" && actionId === "show-held") {
            root.showHeld()
            return "ok"
        }

        var ref = entry.originalId >= 0 ? root.liveRefs[entry.originalId] : null
        try {
            if (ref && ref.actions) {
                for (var i = 0; i < ref.actions.length; i++) {
                    var action = ref.actions[i]
                    if (action && action.identifier === actionId) {
                        action.invoke()
                        break
                    }
                }
            }
        } catch (e) { }

        root.focusAppCandidates(entry)
        root.dismissPopup(index)
        return "ok"
    }

    // ------------------------------------------------------------------
    // Do Not Disturb
    // ------------------------------------------------------------------

    function setDoNotDisturb(value) {
        ToggleState.setDnd(value)
    }

    // ------------------------------------------------------------------
    // Daemon
    // ------------------------------------------------------------------

    NotificationServer {
        id: server
        // True, unlike the stock service: this is the process that owns the bus
        // name, and a QML reload must not drop it and re-race the handover.
        keepOnReload: true
        imageSupported: true
        actionsSupported: true
        // Action identifiers may be icon names (the action-icons hint);
        // those buttons are drawn as icons. See Logic.actionListFrom.
        actionIconsSupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        persistenceSupported: true

        onNotification: function (notification) { root.handleNotification(notification) }
    }

    ListModel { id: popupModel }

    // Aliased rather than referenced as `root.popupModel` from the per-screen
    // delegate below: a bare id is not reachable through the root object from
    // inside a Variants delegate, which is the same scope trap that bit
    // `root.cardContainer` in the menu and `forgetConfirm` in the bluetooth bar.
    property alias popups: popupModel
    property bool isDismissing: false
    readonly property bool isPresented: popupModel.count > 0 && !isDismissing

    property Timer dismissTimer: Timer {
        id: dismissTimer
        interval: 260
        onTriggered: {
            popupModel.clear()
            root.isDismissing = false
        }
    }

    // Hover to open: the bottom-right corner, with no toast showing, does
    // what Omarchy's history binding does.
    HotZone {
        edge: "bottom"
        align: "end"
        armed: popupModel.count === 0 && !root.isDismissing
        onTriggered: root.showHistory()
    }

    // ------------------------------------------------------------------
    // IPC -- same target and method names the stock service exposed, so
    // omarchy-notification-dismiss, the DND toggle and the hypr keybindings
    // keep working unchanged.
    // ------------------------------------------------------------------

    IpcHandler {
        target: "notifications"

        function dndState(): string { return root.doNotDisturb ? "on" : "off" }

        function isDnd(): string { return dndState() }

        function toggleDnd(): string {
            root.setDoNotDisturb(!root.doNotDisturb)
            return dndState()
        }

        function setDnd(value: string): string {
            var text = String(value === undefined || value === null ? "" : value).toLowerCase()
            root.setDoNotDisturb(text === "true" || text === "1" || text === "on" || text === "yes")
            return dndState()
        }

        function showHistory(): string {
            root.showHistory()
            return "ok"
        }

        function dismissAll(): string { root.clearPopups(); return "ok" }

        function dismissOne(): string {
            if (popupModel.count === 0) return "none"
            root.dismissPopup(0)
            return "ok"
        }

        function invokeLast(): string {
            if (popupModel.count === 0) return "none"
            return root.invokePopupDefault(0)
        }

        // Runs one of the newest toast's action buttons, as a click does.
        function invokeLastAction(actionId: string): string {
            if (popupModel.count === 0) return "none"
            return root.invokePopupAction(0, actionId)
        }

        // Case-sensitive substring, iterating backwards so removals do not shift
        // the indices still to be checked.
        function dismiss(summary: string): string {
            var needle = String(summary === undefined || summary === null ? "" : summary)
            if (!needle) return "none"
            for (var i = 0; i < popupModel.count; i++) {
                var row = popupModel.get(i)
                if (row && String(row.summary).indexOf(needle) !== -1) {
                    root.dismissPopup(i)
                    return "ok"
                }
            }
            for (var j = popupModel.count - 1; j >= 0; j--) {
                var older = popupModel.get(j)
                if (older && String(older.summary).indexOf(needle) !== -1) {
                    root.dismissPopup(j)
                    return "ok"
                }
            }
            return "none"
        }

        function inspectLast(): string {
            if (popupModel.count === 0) return "{}"
            var r = popupModel.get(0)
            return JSON.stringify({
                app: r.app,
                appIcon: r.appIcon,
                summary: r.summary,
                body: r.body,
                image: r.image,
                glyph: r.glyph,
                execArgv: r.execArgv,
                desktopEntry: r.desktopEntry,
                imagePath: r.imagePath,
                actionsJson: r.actionsJson
            })
        }

        function ping(): string { return "ok" }
    }

    // ------------------------------------------------------------------
    // Window
    // ------------------------------------------------------------------

    // Other monitors get a click-to-dismiss overlay while a list is open, as
    // the Wi-Fi and volume panels do, so a click there closes it too and
    // gives the keyboard back.
    BarVariants {
        id: twinVariants
        allScreens: true
        model: root.listOpen
            ? twinVariants.targetScreens
                .filter(function (s) { return toastVariants.targetScreens.indexOf(s) < 0 })
                .map(function (s) { return { screen: s, panel: root } })
            : []

        PanelWindow {
            id: twin
            required property var modelData
            screen: twin.modelData.screen

            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.namespace: "notification-panel-twin-dismiss"
            WlrLayershell.layer: Theme.islandLayer
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: twin.modelData.panel.clearPopups()
            }
        }
    }

    BarVariants {
        id: toastVariants
        primaryOnly: true

        PanelWindow {
            id: toastWindow
            required property var modelData
            // The panel's state, read through this one property: qmllint
            // counts every read of an id outside this delegate.
            readonly property var island: root
            screen: modelData
            visible: toastWindow.island.popups.count > 0 || toastWindow.island.isDismissing

            anchors { top: true; bottom: true; left: true; right: true }

            WlrLayershell.namespace: "notification-panel-main"
            WlrLayershell.layer: Theme.islandLayer
            WlrLayershell.keyboardFocus: toastWindow.island.listOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            // Only the tray is an interactive region; the rest of the
            // full-screen overlay stays click-through so a toast never eats a
            // click meant for the window beneath. A list that was asked for
            // takes the whole screen, for the click that closes it.
            mask: Region {
                item: toastWindow.island.listOpen ? null : tray
                width: toastWindow.island.listOpen ? toastWindow.width : 0
                height: toastWindow.island.listOpen ? toastWindow.height : 0
            }

            // Behind the tray: a click anywhere off it closes the list.
            MouseArea {
                anchors.fill: parent
                enabled: toastWindow.island.listOpen
                acceptedButtons: Qt.AllButtons
                onPressed: toastWindow.island.clearPopups()
            }

            // Escape closes the list. It has the keyboard only while a list
            // is open (see keyboardFocus).
            Item {
                id: keyCatcher
                focus: true
                Keys.onEscapePressed: toastWindow.island.clearPopups()

                Connections {
                    target: toastWindow.island
                    function onListOpenChanged() {
                        if (toastWindow.island.listOpen)
                            Qt.callLater(function () { keyCatcher.forceActiveFocus() })
                    }
                }
            }

            // One container docked into the corner holding every live
            // notification as a list, rather than a stack of separate cards.
            // The Omarchy bar sits at the top, so the bottom-right corner is
            // free and nothing needs to clear it.
            Item {
                id: tray

                width: 400 + Theme.borderWidth
                height: list.height + (Theme.rounding + Theme.spacing) + (Theme.borderWidth + Theme.spacing)

                Behavior on height {
                    enabled: root.isPresented
                    NumberAnimation { duration: Theme.durationLg; easing.type: Easing.OutCubic }
                }

                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.bottomMargin: -(height + 60)

                NumberAnimation {
                    id: traySlideAnim
                    target: tray
                    property: "anchors.bottomMargin"
                    duration: Theme.durationLg
                    easing.type: Easing.OutCubic
                }

                Connections {
                    target: root
                    function onIsPresentedChanged() {
                        if (root.isPresented) {
                            traySlideAnim.stop()
                            tray.anchors.bottomMargin = -(tray.height + 60)
                            traySlideAnim.from = -(tray.height + 60)
                            traySlideAnim.to = 0
                            traySlideAnim.start()
                        } else {
                            traySlideAnim.stop()
                            traySlideAnim.from = tray.anchors.bottomMargin
                            traySlideAnim.to = -(tray.height + 60)
                            traySlideAnim.start()
                        }
                    }
                }

                Component.onCompleted: {
                    if (root.isPresented) {
                        tray.anchors.bottomMargin = 0
                    }
                }

                // Hovering anywhere on the tray holds every toast on screen,
                // not just the row under the pointer, so nothing expires and
                // reflows the list while it is being read. A HoverHandler is
                // passive, so it sees the pointer over the rows and their
                // action buttons without taking events from them.
                HoverHandler {
                    id: trayHover
                }

                ScoopV2 {
                    anchors.fill: parent
                    position: "bottomRight"
                    color: Theme.bgc
                    radius: Theme.rounding
                    cornerRadius: Theme.rounding
                    borderWidth: Theme.borderWidth
                }

                // The label of the icon-only action button under the
                // pointer, shown above it. Drawn here rather than as a
                // Controls ToolTip, which a layer-shell overlay never shows,
                // and outside the list so its clip cannot cut it off.
                Rectangle {
                    id: actionTip
                    property Item target: null
                    property string label: ""
                    readonly property point at: target
                        ? target.mapToItem(tray, target.width / 2, 0)
                        : Qt.point(0, 0)

                    function show(item, text) {
                        target = item
                        label = text
                        actionTipDelay.restart()
                    }
                    function hide(item) {
                        if (target !== item) return
                        actionTipDelay.stop()
                        shown = false
                        target = null
                    }
                    property bool shown: false

                    z: 10
                    visible: opacity > 0
                    opacity: shown && target ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.durationXs } }
                    width: actionTipText.implicitWidth + 14
                    height: actionTipText.implicitHeight + 8
                    radius: 6
                    x: Math.max(0, Math.min(tray.width - width, at.x - width / 2))
                    y: at.y - height - 4
                    color: Theme.surface
                    border.width: Theme.selectedBorderWidth
                    border.color: Theme.selectedBorder

                    Text {
                        id: actionTipText
                        anchors.centerIn: parent
                        text: actionTip.label
                        color: Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                    }

                    Timer {
                        id: actionTipDelay
                        interval: 300
                        onTriggered: actionTip.shown = true
                    }
                }

                ListView {
                    id: list
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: Theme.rounding + Theme.spacing * 2
                    anchors.rightMargin: Theme.borderWidth + Theme.spacing * 2
                    anchors.topMargin: Theme.rounding + Theme.spacing
                    height: Math.min(contentHeight, 460)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: contentHeight > height
                    model: root.popups

                    // Only the container is interactive; the rest of the
                    // full-screen overlay stays click-through so a toast never
                    // eats a click meant for the window beneath.
                    // Only there when the list overflows: an idle scroll bar is
                    // invisible but still sits over the right edge of the rows,
                    // taking the pointer from the close buttons.
                    ScrollBar.vertical: ScrollBar {
                        id: listScroll
                        policy: ScrollBar.AsNeeded
                        visible: list.contentHeight > list.height
                    }

                    delegate: Item {
                        id: row
                        required property int index
                        required property string app
                        required property string appIcon
                        required property string summary
                        required property string body
                        required property string image
                        required property string glyph
                        required property string execArgv
                        required property int urgency
                        required property int expireTimeout

                        required property string desktopEntry
                        required property string imagePath
                        required property string actionsJson
                        required property string kind
                        required property real timestamp

                        readonly property var actionList: {
                            try {
                                return row.actionsJson ? JSON.parse(row.actionsJson) : []
                            } catch (e) {
                                return []
                            }
                        }

                        readonly property real lifetime: Logic.rowDuration(row.kind, row.urgency, row.expireTimeout, NotificationUrgency.Critical)
                        readonly property bool ticking: row.lifetime > 0 && !trayHover.hovered && !root.isDismissing
                        readonly property color accent: row.urgency === NotificationUrgency.Critical
                            ? Theme.red
                            : (row.urgency === NotificationUrgency.Low ? Qt.darker(Theme.foreground, 1.4) : Theme.brand)

                        // Narrowed while the scroll bar shows, so it never
                        // covers the close button.
                        width: list.width - (listScroll.visible ? listScroll.width : 0)
                        height: rowColumn.height + Theme.spacing * 3

                        // One timer per lifetime, not a 50 ms tick (1200
                        // wake-ups a minute per toast): nothing draws the time
                        // left. It stops while the tray is hovered and starts a
                        // full lifetime when the pointer leaves (ticking turns
                        // true again), so a toast is never cut short just after
                        // the pointer moves away; a content update hands back a
                        // full lifetime too.
                        Timer {
                            id: expiry
                            interval: Math.max(1, row.lifetime)
                            running: row.ticking
                            onTriggered: root.expirePopup(row.index)
                        }

                        onSummaryChanged: if (expiry.running) expiry.restart()
                        onBodyChanged: if (expiry.running) expiry.restart()

                        // Hairline between entries so the list reads as one
                        // surface rather than a pile of cards.
                        Rectangle {
                            visible: row.index > 0
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 1
                            color: Theme.tint(Theme.muted, 0.6)
                        }

                        Rectangle {
                            visible: row.urgency !== NotificationUrgency.Low
                            width: 3
                            height: row.height - Theme.spacing * 3
                            anchors.left: parent.left
                            anchors.leftMargin: -Theme.spacing
                            anchors.verticalCenter: parent.verticalCenter
                            radius: 1.5
                            color: row.accent
                        }

                        Row {
                            id: rowColumn
                            anchors.left: parent.left
                            anchors.right: parent.right
                            // Clear of the close button in the corner.
                            anchors.rightMargin: closeBtn.width + Theme.spacing
                            anchors.top: parent.top
                            anchors.topMargin: Theme.spacing * 1.5
                            spacing: Theme.spacing

                            readonly property bool showIcon: row.glyph.length > 0 || row.image.length > 0 || row.appIcon.length > 0

                            // omarchy-notification-send passes its glyph through
                            // a custom hint rather than app_icon, so the glyph is
                            // the slot that actually gets used in practice.
                            Rectangle {
                                width: 28
                                height: 28
                                visible: rowColumn.showIcon
                                radius: 8
                                color: Theme.surface
                                anchors.verticalCenter: parent.verticalCenter
                                clip: true

                                Text {
                                    anchors.fill: parent
                                    visible: row.glyph.length > 0
                                    text: row.glyph
                                    color: row.accent
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 15
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }

                                Image {
                                    anchors.fill: parent
                                    anchors.margins: row.image.length > 0 ? 0 : 5
                                    visible: row.glyph.length === 0 && (row.image.length > 0 || row.appIcon.length > 0)
                                    source: row.image.length > 0 ? row.image : root.resolveIcon(row.appIcon)
                                    asynchronous: true
                                    fillMode: row.image.length > 0 ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                                    sourceSize: Qt.size(64, 64)
                                }
                            }

                            Column {
                                width: Math.max(0, parent.width - (rowColumn.showIcon ? 28 + Theme.spacing : 0))
                                spacing: 3

                                Text {
                                    width: parent.width
                                    text: Logic.rowLabel(row.app, row.kind, Qt.formatDateTime(new Date(row.timestamp), "hh:mm AP")).toUpperCase()
                                    color: Theme.darkForeground
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 9
                                    font.bold: true
                                    font.letterSpacing: 1.2
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    text: row.summary
                                    color: Theme.foreground
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    visible: text.length > 0
                                    text: Logic.sanitizeBody(row.body)
                                    textFormat: Text.StyledText
                                    color: Theme.lightForeground
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 4
                                    elide: Text.ElideRight
                                }

                                Flow {
                                    width: parent.width
                                    spacing: 6
                                    visible: row.actionList && row.actionList.length > 0

                                    Repeater {
                                        model: row.actionList
                                        delegate: Rectangle {
                                            id: actionBtn
                                            required property var modelData
                                            // An icon-only action (action-icons hint)
                                            // with an icon to draw; otherwise its label.
                                            readonly property bool iconic: !!modelData.iconic
                                                && (!!modelData.glyph || !!modelData.iconSource)
                                            readonly property color inkColor: actionBtnMouse.containsMouse ? Theme.foreground : Theme.darkForeground
                                            width: iconic ? 30 : btnText.implicitWidth + 14
                                            height: iconic ? 24 : 22
                                            radius: 6
                                            color: actionBtnMouse.containsMouse ? Theme.selectedFill : Theme.tint(Theme.surface, 0.9)
                                            border.width: Theme.selectedBorderWidth
                                            border.color: actionBtnMouse.containsMouse ? Theme.selectedBorder : Theme.tint(Theme.muted, 0.6)

                                            Text {
                                                id: btnText
                                                visible: !actionBtn.iconic
                                                anchors.centerIn: parent
                                                text: actionBtn.modelData.text
                                                color: Theme.foreground
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 11
                                                font.bold: true
                                            }

                                            Text {
                                                visible: actionBtn.iconic && !!actionBtn.modelData.glyph
                                                anchors.centerIn: parent
                                                text: actionBtn.modelData.glyph || ""
                                                color: actionBtn.inkColor
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 15
                                            }

                                            Image {
                                                id: actionThemeIcon
                                                visible: false
                                                anchors.centerIn: parent
                                                width: 14
                                                height: 14
                                                source: actionBtn.iconic && !actionBtn.modelData.glyph ? actionBtn.modelData.iconSource : ""
                                                sourceSize: Qt.size(28, 28)
                                                fillMode: Image.PreserveAspectFit
                                            }

                                            MultiEffect {
                                                visible: actionBtn.iconic && !actionBtn.modelData.glyph
                                                anchors.fill: actionThemeIcon
                                                source: actionThemeIcon
                                                colorization: 1.0
                                                colorizationColor: actionBtn.inkColor
                                            }

                                            MouseArea {
                                                id: actionBtnMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onContainsMouseChanged: {
                                                    if (containsMouse && actionBtn.iconic) actionTip.show(actionBtn, actionBtn.modelData.text)
                                                    else actionTip.hide(actionBtn)
                                                }
                                                onClicked: {
                                                    actionTip.hide(actionBtn)
                                                    root.invokePopupAction(row.index, actionBtn.modelData.identifier)
                                                }
                                            }

                                            Component.onDestruction: actionTip.hide(actionBtn)
                                        }
                                    }
                                }
                            }
                        }

                        // Dismisses this toast. Drawn from two bars rather than
                        // a glyph so it looks the same in every theme font.
                        Rectangle {
                            id: closeBtn
                            width: 18
                            height: 18
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.topMargin: Theme.spacing * 1.5 - 2
                            radius: 5
                            color: closeMouse.containsMouse ? Theme.selectedFill : "transparent"
                            border.color: Theme.selectedBorder
                            border.width: closeMouse.containsMouse ? Theme.selectedBorderWidth : 0

                            Repeater {
                                model: [45, -45]
                                delegate: Rectangle {
                                    required property var modelData
                                    anchors.centerIn: parent
                                    width: 10
                                    height: 1.5
                                    radius: 0.75
                                    rotation: modelData
                                    antialiasing: true
                                    color: closeMouse.containsMouse ? Theme.foreground : Theme.darkForeground
                                }
                            }

                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                enabled: !root.isDismissing
                                onClicked: root.dismissPopup(row.index)
                            }
                        }

                        // Left click acts, right click dismisses. Hovering the
                        // tray holds the countdown (see trayHover).
                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            z: -1
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: !root.isDismissing
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: function (mouse) {
                                if (mouse.button === Qt.RightButton) root.dismissPopup(row.index)
                                else root.invokePopupDefault(row.index)
                            }
                        }
                    }
                }
            }
        }
    }
}
