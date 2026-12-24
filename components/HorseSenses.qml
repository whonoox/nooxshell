pragma ComponentBehavior: Bound
import qs.services
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import Quickshell.Wayland
import QtQuick
import "../models/AgentsModel.js" as AgentsModel
import "../models/HorseMind.js" as Mind

// What the companion notices of the system. `noticed` says that something
// happened, by the names in models/HorseMind.js; the properties say what is
// so just now, for his own ideas.
//
// It listens to what the shell already hears (UPower, MPRIS, the network,
// Hyprland, the toggles, the notifications) and starts no process. The one
// thing that is read on a timer is the processor's load, from /proc every
// ten seconds, and only while `attentive`: not while he sleeps or is away.
Scope {
    id: root

    property bool attentive: true

    signal noticed(string kind, var data)

    // Not in the first moments: everything reports as the shell starts, and
    // none of it has just happened.
    property bool settled: false
    Timer {
        interval: 6000
        running: true
        onTriggered: root.settled = true
    }
    function notice(kind, data) {
        if (root.settled) root.noticed(kind, data === undefined ? null : data)
    }

    // ---- What the shell tells

    Connections {
        target: Companion
        function onHappened(kind, data) { root.notice(kind, data) }
    }
    Connections {
        target: Reminders
        function onFired(message) { root.notice("reminder", { text: message }) }
    }
    Connections {
        target: ToggleState
        function onDndChanged() { root.notice(ToggleState.dnd ? "quiet" : "unquiet") }
        function onStayAwakeChanged() { if (ToggleState.stayAwake) root.notice("coffee") }
        function onNightLightChanged() { if (ToggleState.nightLight) root.notice("dusk") }
        function onCapsLockChanged() { if (ToggleState.capsLock) root.notice("caps") }
        function onAirplaneModeChanged() { if (ToggleState.airplaneMode) root.notice("airplane") }
        function onCursorXRayChanged() { if (ToggleState.cursorXRay) root.notice("xray") }
    }

    // A theme arrives in several steps, and a reading of the same one again
    // is no news.
    readonly property string look: Theme.accent + " " + Theme.bgc
    property string knownLook: ""
    onLookChanged: lookTimer.restart()
    Timer {
        id: lookTimer
        interval: 900
        running: true
        onTriggered: {
            if (root.knownLook !== "" && root.knownLook !== root.look) root.notice("look")
            root.knownLook = root.look
        }
    }

    // ---- The battery

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: !!battery && battery.ready && battery.isPresent
    readonly property bool draining: hasBattery && UPower.onBattery
    readonly property int percent: hasBattery ? Math.round(battery.percentage * 100) : 100
    readonly property bool low: draining && percent <= 25
    readonly property bool critical: draining && percent <= 20
    readonly property bool full: hasBattery && !draining && percent >= 100
    readonly property bool saver: PowerProfiles.profile === PowerProfile.PowerSaver
    onDrainingChanged: if (hasBattery) notice(draining ? "unplugged" : "charging")
    onLowChanged: if (low && !critical) notice("low", { percent: percent })
    onCriticalChanged: if (critical) notice("critical", { percent: percent })
    onFullChanged: if (full) notice("full")

    // ---- Music

    readonly property var player: {
        const list = Mpris.players ? Mpris.players.values : []
        for (let i = 0; i < list.length; i++) if (list[i].isPlaying) return list[i]
        return null
    }
    readonly property bool music: player !== null
    readonly property string track: player ? String(player.trackTitle || "") : ""
    onTrackChanged: if (music) trackTimer.restart()
    onMusicChanged: if (music) trackTimer.restart()
    // The title comes a moment after the player says it plays.
    Timer {
        id: trackTimer
        interval: 1200
        onTriggered: if (root.music) root.notice("music", { title: root.track })
    }

    // ---- The network

    readonly property bool connected: {
        const list = Networking.devices ? Networking.devices.values : []
        for (let i = 0; i < list.length; i++) if (list[i].connected) return true
        return false
    }
    property bool cutOff: false
    onConnectedChanged: networkTimer.restart()
    // Changing networks is not losing them.
    Timer {
        id: networkTimer
        interval: 5000
        onTriggered: {
            if (root.connected === !root.cutOff) return
            root.cutOff = !root.connected
            if (!ToggleState.airplaneMode) root.notice(root.cutOff ? "offline" : "online")
        }
    }

    // ---- The user

    readonly property bool away: idle.isIdle
    onAwayChanged: if (!away) notice("back")
    IdleMonitor {
        id: idle
        timeout: 180
        respectInhibitors: true
    }
    readonly property bool work: {
        const top = Hyprland.activeToplevel
        return !!top && !!top.wayland && Mind.isWork(top.wayland.appId)
    }

    Connections {
        target: Hyprland
        // "screencast>>1,…": something has begun to record the screen.
        function onRawEvent(event) {
            if (event.name === "screencast" && String(event.data).charAt(0) === "1") root.notice("live")
        }
    }

    // ---- The agents

    // Omarchy's usage records (see islands/AgentsBar.qml), followed as
    // files; the ones that keep a limit worth running out of.
    Instantiator {
        model: ["claude", "codex"]
        delegate: FileView {
            id: record
            required property string modelData
            property bool spent: false
            path: Quickshell.env("HOME") + "/.local/state/omarchy/agents/usage/" + modelData + ".json"
            watchChanges: true
            printErrors: false
            onFileChanged: reload()
            onLoaded: {
                let data = null
                try { data = JSON.parse(text()) } catch (e) { return }
                const now = AgentsModel.windows(data, Date.now()).some(function (w) { return w.percent >= 0.98 })
                if (now && !record.spent) root.notice("tokens", { agent: String(data.name || record.modelData) })
                record.spent = now
            }
        }
    }

    // ---- The machine

    property bool busy: false
    property int hot: 0
    property int cool: 0
    property real lastIdle: -1
    property real lastTotal: 0
    property int round: 0
    property bool cramped: false

    Timer {
        interval: 10000
        repeat: true
        running: root.attentive
        onTriggered: {
            stat.reload()
            if (root.round++ % 6 === 0) memory.reload()
        }
        // What was counted while he slept is not the last ten seconds.
        onRunningChanged: root.lastIdle = -1
    }
    FileView {
        id: stat
        path: "/proc/stat"
        printErrors: false
        onLoaded: root.readLoad(text())
    }
    FileView {
        id: memory
        path: "/proc/meminfo"
        printErrors: false
        onLoaded: root.readMemory(text())
    }

    // The share of the processor in use since the last reading. Busy is
    // most of it for half a minute, and it takes as long to be over.
    function readLoad(text) {
        const n = String(text).split("\n", 1)[0].trim().split(/\s+/).slice(1, 9).map(Number)
        if (n.length < 5) return
        const idle = n[3] + n[4]
        const total = n.reduce(function (a, b) { return a + b }, 0)
        const known = root.lastIdle >= 0 && total > root.lastTotal
        const load = known ? 1 - (idle - root.lastIdle) / (total - root.lastTotal) : 0
        root.lastIdle = idle
        root.lastTotal = total
        if (!known) return
        root.hot = load > 0.75 ? root.hot + 1 : 0
        root.cool = load < 0.4 ? root.cool + 1 : 0
        if (!root.busy && root.hot >= 3) {
            root.busy = true
            root.notice("busy")
        } else if (root.busy && root.cool >= 2) {
            root.busy = false
            root.notice("calm")
        }
    }

    function readMemory(text) {
        const total = /MemTotal:\s+(\d+)/.exec(text)
        const free = /MemAvailable:\s+(\d+)/.exec(text)
        if (!total || !free) return
        const left = Number(free[1]) / Number(total[1])
        if (!root.cramped && left < 0.08) {
            root.cramped = true
            root.notice("cramped")
        } else if (left > 0.15) {
            root.cramped = false
        }
    }
}
