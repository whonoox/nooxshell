pragma ComponentBehavior: Bound
import qs.components
import qs.services
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "../models/AgentsModel.js" as AgentsModel

// The agents island (Super+Ctrl+I, or the network corner): every AI agent
// with usage limits, and how much of each window is gone, as a meter and
// a percentage, with the time until it resets.
//
// It is a display of Omarchy's own agent usage records, the ones the stock
// agents panel draws: omarchy-agent-usage-update writes one JSON file per
// agent to ~/.local/state/omarchy/agents/usage/. The island reads them when
// it opens, and runs that command once (limits only) when the newest is
// more than five minutes old, so it is current with or without the stock
// panel on the bar. Nothing runs while it is closed.
//
// It comes out of the top-right corner, which it shares with Wi-Fi and
// Bluetooth, on the primary monitor. The panel itself is a CornerPanel; this
// is what it says.
Scope {
    id: root

    readonly property bool open: panel.open
    readonly property bool shown: panel.shown
    property var lines: []
    property bool loaded: false
    // When the records were last written, in ms (0: never).
    property real updatedAt: 0
    property real nowMs: Date.now()
    // The update runs once per opening at most, not on every re-read.
    property bool updateAsked: false

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/omarchy/agents"
    readonly property int staleAfterMs: 5 * 60 * 1000

    function show() { panel.show() }
    function close() { panel.close() }
    function toggle() { panel.toggle() }

    function read() {
        if (!reader.running) reader.running = true
    }

    function update() {
        root.updateAsked = true
        if (!updater.running) updater.running = true
    }

    function parse(text) {
        const out = String(text || "").split("\n")
        let order = []
        let records = []
        try { order = JSON.parse(out[0] || "[]") } catch (e) { order = [] }
        try { records = JSON.parse(out[1] || "[]") } catch (e) { records = [] }
        root.nowMs = Date.now()
        root.lines = AgentsModel.lines(records, order, root.nowMs)
        root.updatedAt = AgentsModel.newestUpdate(records)
        root.loaded = true
        if (root.open && !root.updateAsked && root.nowMs - root.updatedAt > root.staleAfterMs)
            root.update()
    }

    // "updated 12m ago" for the header; the update itself while it runs.
    readonly property string freshness: {
        if (updater.running) return "updating"
        if (!(root.updatedAt > 0)) return ""
        const minutes = Math.floor((root.nowMs - root.updatedAt) / 60000)
        if (minutes < 1) return "just now"
        if (minutes < 60) return minutes + "m ago"
        if (minutes < 24 * 60) return Math.floor(minutes / 60) + "h ago"
        return Math.floor(minutes / 1440) + "d ago"
    }

    // The times left count down, and a record another process rewrites
    // shows up, while the island is open.
    Timer {
        interval: 30000
        repeat: true
        running: root.open
        onTriggered: root.read()
    }

    // The stock panel's drag order on the first line, the records on the
    // second, as one call of jq: only the fields the island draws.
    Process {
        id: reader
        command: ["sh", "-c",
            "d=\"$1\"\n"
            + "order=$(jq -c 'if type == \"array\" then . else [] end' \"$d/order.json\" 2>/dev/null)\n"
            + "printf '%s\\n' \"${order:-[]}\"\n"
            + "set -- \"$d\"/usage/*.json\n"
            + "[ -e \"$1\" ] || { echo '[]'; exit 0; }\n"
            + "jq -cs 'map({id, name, tierLabel, limits, limitsStale, usageStatusText, updatedAt})' \"$@\" 2>/dev/null || echo '[]'\n",
            "sh", root.stateDir]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.parse(this.text)
        }
    }

    // Omarchy's collectors, limits only: they reuse the last transcript
    // scan, so this is a few network probes, not a rescan of every agent's
    // history. Missing (an Omarchy without agents), it exits and the
    // island shows the records as they are.
    Process {
        id: updater
        command: ["omarchy-agent-usage-update", "--limits-only"]
        onExited: root.read()
    }

    IpcHandler {
        target: "agentsBar"
        function toggle(): void { root.toggle() }
        function open(): void { if (!root.open) root.show() }
        function close(): void { root.close() }
        function refresh(): void { root.update() }
    }

    GlobalShortcut {
        name: "agentsToggle"
        description: "Agents: usage limits of every AI agent"
        appid: "quickshell"
        onPressed: root.toggle()
    }

    CornerPanel {
        id: panel
        slot: "agents"
        namespace: "agents-panel-main"
        twinNamespace: "agents-panel-twin-dismiss"
        title: "Agents"
        status: root.freshness

        onOpened: {
            root.updateAsked = false
            root.nowMs = Date.now()
            root.read()
        }

        content: Component {
            Column {
                spacing: Theme.spacing

                Text {
                    visible: root.loaded && root.lines.length === 0
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "No agent with usage limits yet. Omarchy's agents panel lists them once an agent's CLI is signed in."
                    color: Theme.darkForeground
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                }

                Repeater {
                    model: root.lines.map(function (l, i) {
                        return Object.assign({ first: i === 0 }, l)
                    })

                    delegate: Column {
                        id: agentLine
                        required property var modelData
                        width: parent ? parent.width : 0
                        spacing: Theme.spacing / 2

                        Divider {
                            visible: !agentLine.modelData.first
                            width: agentLine.width
                        }

                        Item {
                            width: agentLine.width
                            height: 22

                            // Omarchy's own mark for the agent, a
                            // dark one on a light theme; none where
                            // it ships none.
                            Image {
                                id: mark
                                property bool fallback: false
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                sourceSize.width: 32
                                sourceSize.height: 32
                                fillMode: Image.PreserveAspectFit
                                source: "file:///usr/share/omarchy/shell/plugins/agents/assets/"
                                    + agentLine.modelData.id + (Theme.isLight && !mark.fallback ? "-light" : "") + ".svg"
                                onStatusChanged: if (mark.status === Image.Error && Theme.isLight) mark.fallback = true
                                visible: mark.status === Image.Ready
                            }

                            Row {
                                anchors.left: mark.visible ? mark.right : parent.left
                                anchors.leftMargin: mark.visible ? Theme.spacing : 0
                                anchors.right: statusNote.left
                                anchors.rightMargin: Theme.spacing
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.spacing
                                clip: true

                                Text {
                                    id: agentName
                                    text: agentLine.modelData.name
                                    color: Theme.foreground
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    anchors.baseline: agentName.baseline
                                    text: agentLine.modelData.plan
                                    color: Theme.darkForeground
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                }
                            }

                            // The meters are the last known ones.
                            Text {
                                id: statusNote
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: agentLine.modelData.status
                                color: Theme.caution
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }
                        }

                        Repeater {
                            model: agentLine.modelData.windows

                            delegate: Item {
                                id: meterRow
                                required property var modelData
                                readonly property real percent: meterRow.modelData.percent
                                width: parent ? parent.width : 0
                                height: 20

                                Text {
                                    id: windowName
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    // Room for "Named models", the
                                    // longest a collector sends.
                                    width: 86
                                    elide: Text.ElideRight
                                    text: meterRow.modelData.title
                                    color: Theme.lightForeground
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                }

                                Plate {
                                    id: track
                                    anchors.left: windowName.right
                                    anchors.right: percentLabel.left
                                    anchors.rightMargin: Theme.spacing
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 4
                                    radius: 2
                                    color: Skin.hidden ? Theme.brandBgc : Theme.selection

                                    Plate {
                                        width: Math.max(meterRow.percent > 0 ? 2 : 0, track.width * meterRow.percent)
                                        height: parent.height
                                        radius: parent.radius
                                        color: meterRow.percent >= 0.9 ? Theme.danger
                                            : meterRow.percent >= 0.75 ? Theme.caution
                                            : Theme.brand
                                    }
                                }

                                Text {
                                    id: percentLabel
                                    anchors.right: resetLabel.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 36
                                    horizontalAlignment: Text.AlignRight
                                    text: AgentsModel.percentText(meterRow.percent)
                                    color: Theme.foreground
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    id: resetLabel
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 56
                                    horizontalAlignment: Text.AlignRight
                                    text: AgentsModel.untilText(meterRow.modelData.resetAt, root.nowMs)
                                    color: Theme.darkForeground
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
