import qs.components
import qs.services
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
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
// Bluetooth, on the primary monitor, and claims PopoutCoordinator's slot
// so one of them open closes the other.
Scope {
    id: root

    property bool open: false
    // Still mounted while it slides away.
    property bool shown: false
    property var lines: []
    property bool loaded: false
    // When the records were last written, in ms (0: never).
    property real updatedAt: 0
    property real nowMs: Date.now()
    // The update runs once per opening at most, not on every re-read.
    property bool updateAsked: false

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/omarchy/agents"
    readonly property int staleAfterMs: 5 * 60 * 1000
    readonly property int cardWidth: 360

    function show() {
        PopoutCoordinator.claim("agents")
        root.updateAsked = false
        root.nowMs = Date.now()
        root.open = true
        root.shown = true
        unmount.stop()
        root.read()
    }

    function close() {
        if (!root.open) return
        root.open = false
        PopoutCoordinator.release("agents")
        unmount.restart()
    }

    function toggle() {
        if (root.open) root.close()
        else root.show()
    }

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

    Connections {
        target: PopoutCoordinator
        function onActiveChanged() {
            if (PopoutCoordinator.active !== "" && PopoutCoordinator.active !== "agents") root.close()
        }
    }

    Timer {
        id: unmount
        interval: Theme.durationLg
        onTriggered: if (!root.open) root.shown = false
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

    // Other monitors get a click-to-close overlay while it is open.
    TwinDismiss {
        active: root.open
        exclude: agentsVariants.targetScreens
        namespace: "agents-panel-twin-dismiss"
        onDismissed: root.close()
    }

    BarVariants {
        id: agentsVariants
        primaryOnly: true
        // Each window gets the island through its model entry, so it reads
        // its state without reaching outside its delegate.
        model: root.shown
            ? agentsVariants.targetScreens.map(function (s) { return { screen: s, island: root } })
            : []

        PanelWindow {
            id: panel
            required property var modelData
            readonly property var island: panel.modelData.island
            // Set a moment after it maps, so the card slides in.
            property bool ready: false
            readonly property bool out: panel.ready && panel.island.open

            screen: panel.modelData.screen
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.namespace: "agents-panel-main"
            WlrLayershell.layer: Theme.islandLayer
            // Held for as long as it is open, as the volume island does: an
            // Exclusive burst that then settles on OnDemand does not move
            // the keyboard to a window already on screen.
            WlrLayershell.keyboardFocus: panel.island.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            // Open, it takes every click, so one anywhere off it closes it;
            // sliding away, only the card.
            mask: Region {
                item: panel.island.open ? null : card
                width: panel.island.open ? panel.width : 0
                height: panel.island.open ? panel.height : 0
            }

            Component.onCompleted: Qt.callLater(function () { panel.ready = true })

            MouseArea {
                anchors.fill: parent
                enabled: panel.island.open
                acceptedButtons: Qt.AllButtons
                onPressed: panel.island.close()
            }

            Item {
                id: keyScope
                focus: true
                Keys.onEscapePressed: panel.island.close()
                Component.onCompleted: Qt.callLater(function () { keyScope.forceActiveFocus() })

                // Reopened while it was still sliding away: the same window.
                Connections {
                    target: panel.island
                    function onOpenChanged() {
                        if (panel.island.open) Qt.callLater(function () { keyScope.forceActiveFocus() })
                    }
                }
            }

            Item {
                id: card
                anchors.right: parent.right
                width: panel.island.cardWidth + Theme.borderWidth
                height: body.implicitHeight + Theme.rounding + Theme.borderWidth
                y: panel.out ? 0 : -(card.height + 30)

                Behavior on y {
                    NumberAnimation { duration: Theme.durationLg; easing.type: Easing.OutCubic }
                }
                Behavior on height {
                    NumberAnimation { duration: Theme.durationXl; easing.type: Easing.OutCubic }
                }

                ScoopV2 {
                    anchors.fill: parent
                    position: "topRight"
                    color: Theme.bgc
                    radius: Theme.rounding
                    cornerRadius: Theme.rounding
                }

                Item {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.rounding + Theme.borderWidth
                    anchors.bottomMargin: Theme.rounding + Theme.borderWidth
                    clip: true

                    // A click on the card stays on the card.
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.AllButtons
                    }

                    Column {
                        id: body
                        x: Theme.spacing * 2
                        width: parent.width - Theme.spacing * 4
                        bottomPadding: Theme.spacing
                        spacing: Theme.spacing

                        Item {
                            width: body.width
                            height: Theme.topIslandHeight - Theme.borderWidth

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Agents"
                                color: Theme.foreground
                                font.family: Theme.displayFont
                                font.pixelSize: Theme.titleSize
                                font.weight: Theme.titleWeight
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: panel.island.freshness
                                color: Theme.darkForeground
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }
                        }

                        Text {
                            visible: panel.island.loaded && panel.island.lines.length === 0
                            width: body.width
                            wrapMode: Text.WordWrap
                            text: "No agent with usage limits yet. Omarchy's agents panel lists them once an agent's CLI is signed in."
                            color: Theme.darkForeground
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                        }

                        Repeater {
                            // Each line carries the island, so a delegate
                            // reaches it without reaching outside.
                            model: panel.island.lines.map(function (l, i) {
                                return Object.assign({ island: panel.island, first: i === 0 }, l)
                            })

                            delegate: Column {
                                id: agentLine
                                required property var modelData
                                width: parent ? parent.width : 0
                                spacing: Theme.spacing / 2

                                Rectangle {
                                    visible: !agentLine.modelData.first
                                    width: agentLine.width
                                    height: 1
                                    color: Theme.selection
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
                                    model: agentLine.modelData.windows.map(function (w) {
                                        return Object.assign({ island: agentLine.modelData.island }, w)
                                    })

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
                                            width: 64
                                            elide: Text.ElideRight
                                            text: meterRow.modelData.title
                                            color: Theme.lightForeground
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 11
                                        }

                                        Rectangle {
                                            id: track
                                            anchors.left: windowName.right
                                            anchors.right: percentLabel.left
                                            anchors.rightMargin: Theme.spacing
                                            anchors.verticalCenter: parent.verticalCenter
                                            height: 4
                                            radius: 2
                                            color: Theme.selection

                                            Rectangle {
                                                width: Math.max(meterRow.percent > 0 ? 2 : 0, track.width * meterRow.percent)
                                                height: parent.height
                                                radius: parent.radius
                                                color: meterRow.percent >= 0.9 ? Theme.danger
                                                    : meterRow.percent >= 0.75 ? Theme.caution
                                                    : Theme.brand
                                            }

                                            // A model's own allowance on the
                                            // same clock (Claude's Fable
                                            // weekly): a tick where it stands.
                                            Repeater {
                                                model: meterRow.modelData.scoped

                                                delegate: Rectangle {
                                                    id: tick
                                                    required property var modelData
                                                    visible: tick.modelData.percent > 0
                                                    x: Math.round((parent ? parent.width : 0) * tick.modelData.percent) - 1
                                                    y: -3
                                                    width: 2
                                                    height: (parent ? parent.height : 0) + 6
                                                    radius: 1
                                                    color: Theme.foreground
                                                }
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
                                            text: AgentsModel.untilText(meterRow.modelData.resetAt, meterRow.modelData.island.nowMs)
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
    }
}
