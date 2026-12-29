import qs.services
import Quickshell
import Quickshell.Wayland
import QtQuick

// A panel out of the top-right corner: a card with a title, whose height
// follows its content. It is everything of such an island but what it says:
// the window and its layer, the way in and out, the windows around it giving
// way, the keyboard, Esc, a click anywhere off it, the overlays on the other
// monitors, and PopoutCoordinator's slot, so that only one panel holds the
// corner. The agents (islands/AgentsBar.qml) and every plugin's panel
// (islands/PluginPanels.qml) are one of these.
//
// It opens on the primary monitor. The content exists only while the panel
// is on screen: it is made as the panel opens and destroyed once it has
// gone, with whatever runs in it.
Scope {
    id: root

    // PopoutCoordinator's name for it.
    required property string slot
    // Its layer-shell namespace, which must be in M.island_namespaces
    // (hypr/quickshell-islands.lua) for the islands' blur, and the one of the
    // overlays on the other monitors, which must not.
    required property string namespace
    required property string twinNamespace

    property string title: ""
    // A few words at the right end of the title.
    property string status: ""
    // A control at the title's right end, after the status; none by default.
    property Component action: null
    // The body. It is given the panel's width, and its height is its own.
    property Component content: null
    property int panelWidth: 360

    // Another window needs the keyboard and the pointer (a password dialog):
    // the panel stays, and lets go of both. Only the card itself still takes
    // clicks.
    property bool yielding: false
    // Asked before Esc closes the panel: true if there was something else
    // for it to undo (a field to clear).
    property var back: function () { return false }

    property bool open: false
    // Still mounted while it slides away.
    property bool shown: false

    signal opened()
    signal closed()

    function show() {
        PopoutCoordinator.claim(root.slot)
        root.open = true
        root.shown = true
        unmount.stop()
        root.opened()
    }

    function close() {
        if (!root.open) return
        root.open = false
        PopoutCoordinator.release(root.slot)
        unmount.restart()
        root.closed()
    }

    function toggle() {
        if (root.open) root.close()
        else root.show()
    }

    function goBack() {
        if (!root.back()) root.close()
    }

    Connections {
        target: PopoutCoordinator
        function onActiveChanged() {
            if (PopoutCoordinator.active !== "" && PopoutCoordinator.active !== root.slot) root.close()
        }
    }

    Timer {
        id: unmount
        interval: Theme.leaveDuration
        onTriggered: if (!root.open) root.shown = false
    }

    // One that is taken away while open (a plugin switched off) must not
    // leave the slot held.
    Component.onDestruction: PopoutCoordinator.release(root.slot)

    // Other monitors get a click-to-close overlay while it is open.
    TwinDismiss {
        active: root.open && !root.yielding
        exclude: variants.targetScreens
        namespace: root.twinNamespace
        onDismissed: root.close()
    }

    BarVariants {
        id: variants
        primaryOnly: true
        // Each window gets the panel through its model entry, so it reads
        // its state without reaching outside its delegate.
        model: root.shown
            ? variants.targetScreens.map(function (s) { return { screen: s, owner: root } })
            : []

        PanelWindow {
            id: panel
            required property var modelData
            readonly property var owner: panel.modelData.owner
            // Set a moment after it maps, so the card slides in.
            property bool ready: false
            readonly property bool out: panel.ready && panel.owner.open
            readonly property bool holding: panel.owner.open && !panel.owner.yielding

            screen: panel.modelData.screen
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.namespace: panel.owner.namespace
            WlrLayershell.layer: Theme.islandLayer
            // Held for as long as it is open, as the volume island does: an
            // Exclusive burst that then settles on OnDemand does not move
            // the keyboard to a window already on screen.
            WlrLayershell.keyboardFocus: panel.holding ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            // Open, it takes every click, so one anywhere off it closes it;
            // sliding away or yielding, only the card.
            mask: Region {
                item: panel.holding ? null : card
                width: panel.holding ? panel.width : 0
                height: panel.holding ? panel.height : 0
            }

            // The windows around the island give way as it moves.
            Repel { around: scoop }

            Component.onCompleted: Qt.callLater(function () { panel.ready = true })

            MouseArea {
                anchors.fill: parent
                enabled: panel.holding
                acceptedButtons: Qt.AllButtons
                onPressed: panel.owner.close()
            }

            // Keys go to the content.
            Item {
                id: keyScope
                anchors.fill: parent
                Component.onCompleted: keyScope.takeFocus()

                function takeFocus() {
                    Qt.callLater(function () { bodyLoader.forceActiveFocus() })
                }

                // A Shortcut, which comes before whatever has the focus:
                // nothing in the content can keep Esc from closing the panel.
                Shortcut {
                    sequence: "Escape"
                    enabled: panel.holding
                    onActivated: panel.owner.goBack()
                }

                // Reopened while it was still sliding away (the same
                // window), or given the keyboard back.
                Connections {
                    target: panel
                    function onHoldingChanged() { if (panel.holding) keyScope.takeFocus() }
                }

                Item {
                    id: card
                    anchors.right: parent.right
                    width: panel.owner.panelWidth + Theme.borderWidth
                    height: heightSpring.value
                    y: islandReveal.offset

                    readonly property real chrome: Theme.rounding + Theme.borderWidth + Theme.hemDepth
                    // Content taller than the screen scrolls in the panel.
                    readonly property real most: panel.height - Theme.topIslandHeight
                    readonly property bool scrolls: body.implicitHeight + card.chrome > card.most

                    // Out of the top edge and back; see Reveal and ScoopV2.
                    Reveal {
                        id: islandReveal
                        shown: panel.out
                        travel: card.height
                    }
                    Spring {
                        id: heightSpring
                        animated: islandReveal.value > 0
                        held: !islandReveal.shown
                        target: card.scrolls && card.most > 0 ? card.most : body.implicitHeight + card.chrome
                    }

                    ScoopV2 {
                        id: scoop
                        anchors.fill: parent
                        position: "topRight"
                        color: Theme.bgc
                        radius: Theme.rounding
                        cornerRadius: Theme.rounding
                        offset: islandReveal.swing
                    }

                    Item {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.rounding + Theme.borderWidth
                        anchors.bottomMargin: Theme.rounding + Theme.borderWidth + scoop.hemRoom
                        clip: true
                        opacity: scoop.contentOpacity

                        // A click on the card stays on the card.
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.AllButtons
                        }

                        Flickable {
                            anchors.fill: parent
                            contentWidth: width
                            contentHeight: body.height
                            boundsBehavior: Flickable.StopAtBounds
                            interactive: card.scrolls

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
                                        anchors.right: statusText.left
                                        anchors.rightMargin: Theme.spacing
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: panel.owner.title
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        color: Theme.foreground
                                        font.family: Theme.displayFont
                                        font.pixelSize: Theme.titleSize
                                        font.weight: Theme.titleWeight
                                    }

                                    Text {
                                        id: statusText
                                        anchors.right: actionLoader.left
                                        anchors.rightMargin: actionLoader.width > 0 ? Theme.spacing : 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: panel.owner.status
                                        textFormat: Text.PlainText
                                        color: Theme.darkForeground
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                    }

                                    Loader {
                                        id: actionLoader
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        sourceComponent: panel.owner.action
                                    }
                                }

                                Loader {
                                    id: bodyLoader
                                    width: body.width
                                    focus: true
                                    sourceComponent: panel.owner.content
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
