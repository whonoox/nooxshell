pragma Singleton
import qs.api
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// The plugins that are on (docs/plugins.md): reads what bin/plugins says of
// them, makes each one's Main.qml, and holds what became of it. The islands
// show them: islands/PluginPanels.qml the ones in the controls corner,
// islands/TimeBar.qml the ones in the clock.
//
// Without a ~/.config/nooxshell/plugins.toml nothing here runs. With one,
// bin/plugins runs once as the shell starts, when the file is saved, when the
// command says so and when Hyprland has reloaded, which forgets their keys.
//
// A plugin that is not sound (bin/plugins found something, or its QML does
// not load) keeps its place, with what is wrong in it. The others and the
// shell do not notice.
QtObject {
    id: root

    // One Entry for each plugin that is on, in the order of plugins.toml.
    property list<QtObject> entries: []
    readonly property var controls: root.entries.filter(function (e) { return e.area === "controls" })
    readonly property var time: root.entries.filter(function (e) { return e.area === "time" })
    // A plugin's panel is on screen, its way out included.
    readonly property bool panelUp: root.entries.some(function (e) { return e.shown })

    // The clock is open, which TimeBar says: the ones in it are too.
    property bool clockOpen: false

    // The clock is asked to "toggle", "open" or "close", for a plugin in it.
    signal clockAsked(what: string)

    component Entry: QtObject {
        property string pluginId
        property string name
        property string area
        property string dir
        property var settings: ({})
        // Commands it needs that are not here: [{ command, package }].
        property var missing: []
        // Why it cannot be used, or empty.
        property string problem: ""
        // The plugin itself, a ControlsPlugin or a TimePlugin, or null.
        property var plugin: null
        // What to say in its place: the above in full, or empty.
        readonly property string trouble: problem !== "" ? problem
            : missing.length === 0 ? ""
            : "It needs " + missing.map(function (m) { return m.command }).join(", ")
                + ". Install with: omarchy pkg add "
                + missing.map(function (m) { return m.package })
                    .filter(function (p, i, all) { return all.indexOf(p) === i }).join(" ")
        // On screen, and still on its way out. The island it is in says so.
        property bool open: false
        property bool shown: false
        // Its Main.qml has been read, or is being; and it was switched off since.
        property bool tried: false
        property bool gone: false

        signal toggleAsked()
        signal openAsked()
        signal closeAsked()

        onOpenChanged: {
            if (!plugin) return
            if (open) plugin.opened()
            else plugin.closed()
        }
    }
    onClockOpenChanged: root.syncClock()
    onEntriesChanged: root.syncClock()
    function syncClock() {
        for (const e of root.time) e.open = root.clockOpen
    }
    property Component entryComponent: Component { Entry {} }

    function entry(id) {
        return root.entries.find(function (e) { return e.pluginId === id }) || null
    }

    function toggle(id) {
        const e = root.entry(id)
        if (!e) return false
        e.toggleAsked()
        return true
    }

    // Asked of a plugin in the clock, it is the clock that answers. One in
    // the corner has a panel that listens (islands/PluginPanels.qml).
    function clockAnswers(e) {
        e.toggleAsked.connect(function () { root.clockAsked("toggle") })
        e.openAsked.connect(function () { root.clockAsked("open") })
        e.closeAsked.connect(function () { root.clockAsked("close") })
    }

    // The picker in the corner is coming out.
    function peek() {
        for (const e of root.controls)
            if (e.plugin) e.plugin.peek()
    }

    // What is wrong with each one that something is wrong with.
    function problems() {
        const out = {}
        for (const e of root.entries)
            if (e.problem !== "") out[e.pluginId] = e.problem
        return out
    }

    function read() {
        // Asked again while it reads: once more when it is done.
        if (root.scanner.running) root.scanAgain = true
        else root.scanner.running = true
    }

    property bool scanAgain: false
    property Process scanner: Process {
        command: [Quickshell.shellPath("bin/plugins"), "scan", "--bind"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.take(this.text)
        }
        onExited: {
            if (!root.scanAgain) return
            root.scanAgain = false
            Qt.callLater(root.read)
        }
    }

    function take(text) {
        let said = null
        try { said = JSON.parse(text) } catch (e) { console.warn("plugins: bin/plugins said nothing of use") }
        // A plugins.toml in the middle of an edit: what is on stays on.
        if (!said || said.error) {
            if (said) console.warn("plugins: " + said.error)
            return
        }
        const old = root.entries.slice()
        const next = []
        for (const p of said.plugins) {
            // The same plugin keeps its entry, and with it whatever it is in
            // the middle of. Its code is read once: a changed Main.qml takes
            // a restart, as Qt keeps what it has loaded.
            let e = old.find(function (o) { return o.pluginId === p.id && o.dir === p.dir && o.area === p.area })
            if (!e) {
                e = root.entryComponent.createObject(root, { pluginId: p.id, area: p.area, dir: p.dir })
                if (p.area === "time") root.clockAnswers(e)
            }
            e.name = p.name
            if (JSON.stringify(e.settings) !== JSON.stringify(p.settings)) e.settings = p.settings
            if (JSON.stringify(e.missing) !== JSON.stringify(p.missing)) e.missing = p.missing
            // One that did not load is not tried again until it is switched
            // off and on: it would only say the same.
            if (!e.tried) {
                e.problem = p.problems.join("\n")
                if (e.problem === "") root.load(e)
            }
            next.push(e)
        }
        // Assigned only when it differs: every island that shows them makes
        // them again when it does.
        if (next.length !== old.length || next.some(function (e, i) { return e !== old[i] })) root.entries = next
        for (const e of old) {
            if (next.indexOf(e) >= 0) continue
            // Closed first, so it hears of it, and gone once nothing shows it.
            e.open = false
            e.gone = true
            const plugin = e.plugin
            e.plugin = null
            if (plugin) plugin.destroy()
            // Not at once: its Main.qml may still be on its way in.
            e.destroy(10000)
        }
    }

    // Not a LazyLoader: it takes a component that is still loading for one
    // that is ready, as one from outside the shell is at first, and what is
    // wrong only goes to the log.
    function load(e) {
        const url = "file://" + e.dir.split("/").map(encodeURIComponent).join("/") + "/Main.qml"
        const made = Qt.createComponent(url, Component.Asynchronous)
        e.tried = true
        const done = function () {
            if (made.status === Component.Loading) return
            if (e.gone) return
            if (made.status === Component.Error) {
                // In the plugin's own terms: its folder is known.
                e.problem = made.errorString().trim().split(url.slice(0, -"Main.qml".length)).join("")
                console.warn("plugins: " + e.pluginId + " does not load: " + e.problem)
                return
            }
            const kind = e.area === "time" ? "TimePlugin" : "ControlsPlugin"
            const plugin = made.createObject(root, { host: e })
            const right = e.area === "time" ? plugin instanceof TimePlugin : plugin instanceof ControlsPlugin
            if (!right) {
                if (plugin) plugin.destroy()
                e.problem = plugin ? "Main.qml is not a " + kind + ", as its area \"" + e.area + "\" needs"
                    : made.errorString().trim() || "Main.qml could not be made"
                console.warn("plugins: " + e.pluginId + ": " + e.problem)
                return
            }
            e.plugin = plugin
        }
        if (made.status === Component.Loading) made.statusChanged.connect(done)
        else done()
    }

    // The file that says which are on. One that is not there is no plugins.
    property FileView settingsFile: FileView {
        path: Quickshell.env("HOME") + "/.config/nooxshell/plugins.toml"
        watchChanges: true
        printErrors: false
        onLoaded: root.read()
        onLoadFailed: if (root.entries.length > 0) root.take('{ "plugins": [] }')
        onFileChanged: reload()
    }

    property Connections hyprland: Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded" && root.entries.length > 0) root.read()
        }
    }
}
