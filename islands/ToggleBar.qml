import qs.components
import qs.services
import Quickshell
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io

Scope {
    id: root

    // Corner island: hidden by default, pops up on trigger, auto-hides like other HUD bars
    property bool hideBar: true
    property string lastTriggered: "none" // "notif" | "mic" | "none"
    property bool _initialized: false

    // The toggle in the corner is drawn the size of the workspace island's
    // app icon tiles, and the ones in the lists smaller, inside a slot of
    // that size. One that is on is filled in the brand color; one that is
    // off is outlined in grey. The one that just changed grows to
    // triggeredScale, so it stands out among the rest.
    readonly property real iconSize: 24
    readonly property real listIconSize: 16
    readonly property real triggeredScale: 1.35

    // The plate a toggle gets under the pointer, as the buttons of the
    // other islands do: Theme.plateSize across an arm, whatever the
    // toggle's own slot is, which leaves it Theme.platePad from the
    // island's inside on both sides. A toggle shrinks and grows with the
    // pointer; its plate does not.
    component HoverPlate: SelectionHalo {
        id: plate
        pad: plate.host ? (Theme.plateSize - plate.host.height) / 2 : 0
        radius: Theme.plateRadius
        scale: plate.host && plate.host.scale > 0 ? 1 / plate.host.scale : 1
    }

    // The toggle shown large in the island's corner: the one that last
    // changed. Unlike lastTriggered it is kept while the island slides
    // away, and it is empty when the island was only opened to look.
    property string spotlight: ""

    // What the corner shows for it: an icon from decorations/ or a text,
    // and whether that toggle is on. At this size the outlined icons read
    // better than the filled ones the lists use, so on and off differ by
    // color alone: the brand color, or grey.
    readonly property var spotlightIcon: {
        switch (root.spotlight) {
        case "notif": return { name: ToggleState.dnd ? "bell-slash" : "bell", on: !ToggleState.dnd }
        case "mic": return { name: ToggleState.micMuted ? "microphone-slash" : "microphone", on: !ToggleState.micMuted }
        case "awake": return { name: "coffee", on: ToggleState.stayAwake }
        case "airplane": return { name: "airplane", on: ToggleState.airplaneMode }
        case "nightlight": return { name: "moon", on: ToggleState.nightLight }
        case "fnlock": return { name: "function", on: ToggleState.fnLock }
        case "capslock": return { name: "capslock", on: ToggleState.capsLock }
        case "input": return { text: ToggleState.inputShortLabel, on: true }
        case "cursor": return { name: "cursor", on: ToggleState.cursorXRay }
        case "keys": return { name: "keyboard", on: ToggleState.keySounds }
        case "companion": return { name: "horse", on: ToggleState.companion }
        }
        return null
    }

    // A toggle that changes shows only itself, large, on a small island in
    // the corner. Super+Ctrl+O shows the whole L with every toggle; a toggle
    // changed while that is up shows in its corner. The form is kept while
    // the island slides away. Asked for while the small island is up, the L
    // grows out of it around the toggle already showing, which stays.
    property bool expanded: false

    function reveal(triggerSource) {
        var toggled = !!triggerSource && triggerSource !== "none"
        var growing = !toggled && !root.hideBar && !root.expanded
        // Night light has no event to follow: hyprsunset is set by Omarchy's
        // own toggle and by schedules outside the shell. Read it whenever the
        // whole island is asked for.
        if (!toggled) ToggleState.refreshNightLight()
        if (root.hideBar) {
            root.expanded = !toggled
        } else if (!toggled) {
            root.expanded = true
        }
        if (!growing) {
            root.lastTriggered = toggled ? triggerSource : "none"
            root.spotlight = toggled ? triggerSource : ""
        }
        root.hideBar = false
        autoHideTimer.restart()
    }

    Timer {
        id: autoHideTimer
        interval: Theme.toggleHideDelay
        onTriggered: {
            root.hideBar = true
            root.lastTriggered = "none"
        }
    }

    // Super+Ctrl+O: shows the whole island to read every toggle's state
    // without changing any, hiding again like a reveal does; pressed while
    // the whole island is showing, it hides it at once.
    function toggleShown() {
        if (root.hideBar || !root.expanded) {
            root.reveal("none")
        } else {
            autoHideTimer.stop()
            root.hideBar = true
            root.lastTriggered = "none"
        }
        return root.hideBar ? "closed" : "open"
    }

    function toggleNotif() {
        ToggleState.toggleDnd()
        root.reveal("notif")
    }

    function toggleMic() {
        ToggleState.toggleMic()
        root.reveal("mic")
    }

    function toggleCursor() {
        ToggleState.toggleCursorXRay()
        root.reveal("cursor")
    }

    function toggleAwake() {
        ToggleState.toggleStayAwake()
        root.reveal("awake")
    }

    function toggleFnLock() {
        ToggleState.toggleFnLock()
        root.reveal("fnlock")
    }

    function toggleAirplane() {
        ToggleState.toggleAirplane()
        root.reveal("airplane")
    }

    function toggleNightLight() {
        ToggleState.toggleNightLight()
        root.reveal("nightlight")
    }

    function toggleKeySounds() {
        ToggleState.toggleKeySounds()
        root.reveal("keys")
    }

    function toggleCompanion() {
        ToggleState.toggleCompanion()
        root.reveal("companion")
    }

    // Super+Alt+. switches to the next input language (English, Sera, ...).
    function cycleInput() {
        if (!ToggleState.cycleInput(false)) return "not running"
        root.reveal("input")
        return "ok"
    }

    // Fcitx keeps a language per window, so the reading also changes as
    // focus moves between windows typing in different ones. Only a change
    // within one window is a switch (a trigger key pressed in it, or a
    // click on the island) and pops the island up.
    property var _inputWindow: null
    property string _inputPrevious: ""

    Connections {
        target: ToggleState
        function onMicMutedChanged() {
            if (root._initialized) {
                root.reveal("mic")
            }
        }
        function onDndChanged() {
            if (root._initialized) {
                root.reveal("notif")
            }
        }
        function onCursorXRayChanged() {
            if (root._initialized) {
                root.reveal("cursor")
            }
        }
        function onStayAwakeChanged() {
            if (root._initialized) {
                root.reveal("awake")
            }
        }
        function onFnLockChanged() {
            if (root._initialized && ToggleState.fnLockAvailable) {
                root.reveal("fnlock")
            }
        }
        function onCapsLockChanged() {
            if (root._initialized) {
                root.reveal("capslock")
            }
        }
        function onAirplaneModeChanged() {
            if (root._initialized) {
                root.reveal("airplane")
            }
        }
        function onNightLightChanged() {
            if (root._initialized) {
                root.reveal("nightlight")
            }
        }
        function onKeySoundsChanged() {
            if (root._initialized) {
                root.reveal("keys")
            }
        }
        // Read from its file as the shell starts, which is no change.
        function onCompanionChanged() {
            if (root._initialized && ToggleState.companionRead) {
                root.reveal("companion")
            }
        }
        function onInputMethodChanged() {
            var window = Hyprland.activeToplevel
            var switched = root._inputPrevious !== "" && ToggleState.inputMethod !== ""
                && window === root._inputWindow
            root._inputWindow = window
            root._inputPrevious = ToggleState.inputMethod
            if (root._initialized && switched && ToggleState.inputAvailable) {
                root.reveal("input")
            }
        }
    }

    Component.onCompleted: {
        Qt.callLater(function() {
            root._initialized = true
        })
    }

    // ------------------------------------------------------------------
    // Global Shortcuts
    // ------------------------------------------------------------------
    GlobalShortcut {
        name: "toggleBarToggle"
        description: "Show or hide the toggles island"
        appid: "quickshell"
        onPressed: root.toggleShown()
    }

    GlobalShortcut {
        name: "notifToggle"
        description: "Toggle notifications Do Not Disturb"
        appid: "quickshell"
        onPressed: root.toggleNotif()
    }

    GlobalShortcut {
        name: "micToggle"
        description: "Toggle microphone mute"
        appid: "quickshell"
        onPressed: root.toggleMic()
    }

    GlobalShortcut {
        name: "cursorXRayToggle"
        description: "Toggle Cursor X-Ray mode"
        appid: "quickshell"
        onPressed: root.toggleCursor()
    }

    GlobalShortcut {
        name: "stayAwakeToggle"
        description: "Toggle stay awake idle inhibition"
        appid: "quickshell"
        onPressed: root.toggleAwake()
    }

    GlobalShortcut {
        name: "airplaneToggle"
        description: "Toggle airplane mode"
        appid: "quickshell"
        onPressed: root.toggleAirplane()
    }

    GlobalShortcut {
        name: "nightLightToggle"
        description: "Toggle night light blue light filter"
        appid: "quickshell"
        onPressed: root.toggleNightLight()
    }

    GlobalShortcut {
        name: "keySoundsToggle"
        description: "Toggle key sounds"
        appid: "quickshell"
        onPressed: root.toggleKeySounds()
    }

    GlobalShortcut {
        name: "companionToggle"
        description: "Toggle Hoox, the horse on the screen edges"
        appid: "quickshell"
        onPressed: root.toggleCompanion()
    }

    GlobalShortcut {
        name: "inputCycle"
        description: "Switch to the next input language"
        appid: "quickshell"
        onPressed: root.cycleInput()
    }

    // Not a key for the user: Hyprland sends it on every Caps Lock press
    // through a non-consuming bind, so the lock's LED is read only when it
    // can have changed (ToggleState.capsLockKeyPressed).
    GlobalShortcut {
        name: "capsLockChanged"
        description: "Caps Lock was pressed (re-reads the lock for the toggles island)"
        appid: "quickshell"
        onPressed: ToggleState.capsLockKeyPressed()
    }

    // Hover to open: the bottom-left corner does what Super+Ctrl+O does,
    // every toggle.
    HotZone {
        edge: "bottom"
        align: "start"
        armed: root.hideBar
        onTriggered: root.toggleShown()
    }

    // ------------------------------------------------------------------
    // IPC Handler
    // ------------------------------------------------------------------
    IpcHandler {
        target: "toggleBar"

        function toggle(): string {
            return root.toggleShown()
        }

        function open(): string {
            root.reveal("none")
            return "open"
        }

        function close(): string {
            root.hideBar = true
            return "closed"
        }

        function toggleNotif(): string {
            root.toggleNotif()
            return ToggleState.dnd ? "dnd_on" : "dnd_off"
        }

        function toggleMic(): string {
            root.toggleMic()
            return ToggleState.micMuted ? "muted" : "live"
        }

        function toggleCursor(): string {
            root.toggleCursor()
            return ToggleState.cursorXRay ? "on" : "off"
        }

        function toggleAwake(): string {
            root.toggleAwake()
            return ToggleState.stayAwake ? "awake_on" : "awake_off"
        }

        function toggleFnLock(): string {
            root.toggleFnLock()
            return ToggleState.fnLock ? "fnlock_on" : "fnlock_off"
        }

        function toggleAirplane(): string {
            root.toggleAirplane()
            return ToggleState.airplaneMode ? "airplane_on" : "airplane_off"
        }

        function toggleNightLight(): string {
            root.toggleNightLight()
            return ToggleState.nightLight ? "nightlight_on" : "nightlight_off"
        }

        function toggleKeySounds(): string {
            root.toggleKeySounds()
            return ToggleState.keySounds ? "keys_on" : "keys_off"
        }

        function toggleCompanion(): string {
            root.toggleCompanion()
            return ToggleState.companion ? "companion_on" : "companion_off"
        }

        function cycleInput(): string {
            return root.cycleInput()
        }

        function revealInput(): string {
            root.reveal("input")
            return "ok"
        }

        function inputStatus(): string {
            return ToggleState.inputMethod
        }

        function revealMic(): string {
            root.reveal("mic")
            return "ok"
        }

        function revealNotif(): string {
            root.reveal("notif")
            return "ok"
        }

        function revealCursor(): string {
            root.reveal("cursor")
            return "ok"
        }

        function revealAwake(): string {
            root.reveal("awake")
            return "ok"
        }

        function revealFnLock(): string {
            root.reveal("fnlock")
            return "ok"
        }

        function revealAirplane(): string {
            root.reveal("airplane")
            return "ok"
        }

        function revealNightLight(): string {
            root.reveal("nightlight")
            return "ok"
        }

        function notifStatus(): string {
            return ToggleState.dnd ? "dnd_on" : "dnd_off"
        }

        function micStatus(): string {
            return ToggleState.micMuted ? "muted" : "live"
        }

        function cursorStatus(): string {
            return ToggleState.cursorXRay ? "on" : "off"
        }

        function awakeStatus(): string {
            return ToggleState.stayAwake ? "awake_on" : "awake_off"
        }

        function capsLockStatus(): string {
            return ToggleState.capsLock ? "capslock_on" : "capslock_off"
        }

        function fnLockStatus(): string {
            return ToggleState.fnLock ? "fnlock_on" : "fnlock_off"
        }

        function airplaneStatus(): string {
            return ToggleState.airplaneMode ? "airplane_on" : "airplane_off"
        }

        function nightLightStatus(): string {
            return ToggleState.nightLight ? "nightlight_on" : "nightlight_off"
        }

        function keySoundsStatus(): string {
            return ToggleState.keySounds ? "keys_on" : "keys_off"
        }

        function companionStatus(): string {
            return ToggleState.companion ? "companion_on" : "companion_off"
        }

        function status(): string {
            return JSON.stringify({
                notifDnd: ToggleState.dnd,
                micMuted: ToggleState.micMuted,
                cursorXRay: ToggleState.cursorXRay,
                stayAwake: ToggleState.stayAwake,
                fnLock: ToggleState.fnLock,
                fnLockAvailable: ToggleState.fnLockAvailable,
                fnLockSource: ToggleState.fnLockSource,
                capsLock: ToggleState.capsLock,
                capsLockAvailable: ToggleState.capsLockAvailable,
                airplaneMode: ToggleState.airplaneMode,
                nightLight: ToggleState.nightLight,
                keySounds: ToggleState.keySounds,
                companion: ToggleState.companion,
                inputMethod: ToggleState.inputMethod,
                inputMethods: ToggleState.inputMethods,
                visible: !root.hideBar,
                expanded: root.expanded,
                lastTriggered: root.lastTriggered
            })
        }
    }

    // ------------------------------------------------------------------
    // Panel Window (Bottom-Left Corner)
    // ------------------------------------------------------------------
    BarVariants {
        PanelWindow {
            id: panelWindow
            required property var modelData
            screen: panelWindow.modelData.screen

            // Mapped until the island is back in the corner.
            visible: !root.hideBar || islandReveal.value > 0 || repel.busy

            // Going out, it stays on the screen it is on; see BarVariants.
            readonly property bool leaving: panelWindow.visible && !islandReveal.shown
            onLeavingChanged: panelWindow.modelData.leaving = panelWindow.leaving

            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true

            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            WlrLayershell.namespace: "toggle-panel-main"
            WlrLayershell.layer: Theme.islandLayer
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // Only the two arms take input; the space inside the L lets
            // clicks through to the windows behind.
            mask: Region {
                item: root.expanded ? verticalArmArea : cardContainer
                Region { item: root.expanded ? horizontalArmArea : null }
            }

            // The windows around the island give way as it moves.
            Repel { id: repel; around: backgroundShape }

            Item {
                id: verticalArmArea
                anchors.left: cardContainer.left
                anchors.top: cardContainer.top
                anchors.bottom: cardContainer.bottom
                width: cardContainer.band + Theme.borderWidth
            }

            Item {
                id: horizontalArmArea
                anchors.left: cardContainer.left
                anchors.right: cardContainer.right
                anchors.bottom: cardContainer.bottom
                height: cardContainer.band + Theme.borderWidth
            }

            // Bottom-Left Anchored Card Container
            Item {
                id: cardContainer
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                // The L comes in and goes out diagonally, through the
                // screen's corner, by an arm's thickness: its full size
                // would leave it off screen for most of the way. Each arm
                // thickens out of its own screen edge as it does; see Reveal
                // and ScoopV2. A window built while the island is up starts
                // with it in place.
                readonly property real travel: band + Theme.borderWidth
                anchors.leftMargin: islandReveal.offset
                anchors.bottomMargin: islandReveal.offset

                Reveal {
                    id: islandReveal
                    shown: !root.hideBar
                    travel: cardContainer.travel
                }
                // The toggles fade in as the arms take their thickness.
                readonly property real contentOpacity: Math.min(1, Math.max(0, islandReveal.value * 1.6 - 0.4))

                // How thick each arm is, the padding around a toggle across
                // it, the space between toggles, and the corner slot both
                // groups start past. edge is the flare and border beyond
                // an arm's end.
                // The arms are as thick as the islands on the top edge are
                // tall, so the shell's islands share one size.
                readonly property real band: Theme.topIslandHeight - Theme.borderWidth
                readonly property real slot: root.iconSize
                readonly property real pad: (band - slot) / 2
                // Slots as far apart as their plates need: a plate's
                // width and the gap the side islands' bars keep.
                readonly property real gap: Theme.plateSize + Theme.spacing / 2 - slot
                // What a list keeps from its arm's end: its last plate is
                // Theme.plateEndPad from the island's inside there.
                readonly property real tail: Theme.plateEndPad + (Theme.plateSize - slot) / 2
                // The groups start one more gap out than the grid's next
                // slot, leaving room around the large icon in the corner.
                readonly property real cornerSlot: pad + root.iconSize + gap * 2
                // The corner's middle, measured from either screen edge:
                // halfway along the diagonal from the screen's corner to the
                // rounded inside corner of the L, which reaches further in
                // than the arms are thick.
                readonly property real cornerCenter: (band + Theme.rounding * (1 - Math.SQRT1_2)) / 2
                // The small island's inside: one band high, and as wide as
                // the changed toggle with the padding the lists end on.
                property real compactWidth: spotlightSlot.width + Theme.spacing * 4
                readonly property real edge: Theme.rounding + Theme.borderWidth
                // The L's inside: as wide and as tall as its two lists
                // reach from the corner.
                property real fullWidth: cornerSlot + inputGroup.implicitWidth + tail
                readonly property real fullHeight: tail + systemGroup.implicitHeight + cornerSlot

                // The island grows from the small one into the L and back:
                // 0 is the small island, 1 the L. The outline is the L's all
                // along, with an upright arm that stands no higher than the
                // lower one while the island is small. Not animated while
                // the island is off screen, so it comes in already formed.
                // It rides a spring, so the L lands a little past its size
                // and settles; short of the small island it is held, since
                // that one has no height to give.
                readonly property real form: Math.max(0, formSpring.value)
                Spring {
                    id: formSpring
                    animated: islandReveal.value > 0
                    held: !islandReveal.shown
                    target: root.expanded ? 1 : 0
                    reach: Theme.bounceReach / Math.max(1, cardContainer.fullHeight - cardContainer.band)
                    precision: 0.0005
                }

                width: compactWidth + (fullWidth - compactWidth) * form + edge
                height: band + (fullHeight - band) * form + edge

                // For a toggle that comes or goes, and for the changed
                // toggle turning from an icon into the language's letters.
                Behavior on fullWidth {
                    enabled: panelWindow.visible
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                }
                Behavior on compactWidth {
                    enabled: panelWindow.visible
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                }

                IslandHover {
                    around: panelWindow
                    onHoveredChanged: {
                        if (hovered) {
                            autoHideTimer.stop()
                        } else {
                            autoHideTimer.restart()
                        }
                    }
                }

                // An L in the corner: the system toggles stand up the left
                // screen edge, the input ones run along the bottom, and the
                // two arms meet in the corner. Both arms are band thick and
                // laid out on one grid of slots; the corner slot, which
                // neither group uses, shows the toggle that just changed.
                ScoopV2 {
                    id: backgroundShape
                    anchors.fill: parent
                    position: "bottomLeftCorner"
                    armRight: cardContainer.band
                    armTop: cardContainer.height - cardContainer.band
                    color: Theme.bgc
                    radius: Theme.rounding
                    cornerRadius: Theme.rounding
                    borderWidth: Theme.borderWidth
                    offset: islandReveal.swing
                    sideOffset: islandReveal.swing
                }

                // The corner slot: the toggle that just changed, on its own
                // so it is clear at a glance which one it was and what it is
                // now. It pops each time it changes.
                Item {
                    id: spotlightSlot
                    // In the L it sits on the corner's diagonal; alone, in
                    // the middle of the small island. It moves from one to
                    // the other as the island changes form.
                    x: cardContainer.compactWidth / 2
                        + (cardContainer.cornerCenter - cardContainer.compactWidth / 2) * cardContainer.form
                        - width / 2
                    y: cardContainer.height - cardContainer.band / 2
                        - (cardContainer.cornerCenter - cardContainer.band / 2) * cardContainer.form
                        - height / 2
                    width: icon && icon.text ? spotlightText.implicitWidth : size
                    height: size
                    visible: root.spotlightIcon !== null
                    opacity: cardContainer.contentOpacity

                    readonly property var icon: root.spotlightIcon
                    readonly property real size: root.iconSize
                    readonly property color tint: icon && icon.on ? Theme.brand : Theme.darkForeground

                    Connections {
                        target: root
                        function onSpotlightIconChanged() {
                            if (root.spotlightIcon !== null) spotlightPop.restart()
                        }
                    }

                    NumberAnimation {
                        id: spotlightPop
                        target: spotlightSlot
                        property: "scale"
                        from: 0.6
                        to: 1
                        duration: Theme.durationLg
                        easing.type: Easing.OutBack
                    }

                    Image {
                        id: spotlightRawIcon
                        anchors.centerIn: parent
                        width: spotlightSlot.size
                        height: spotlightSlot.size
                        sourceSize.width: 96
                        sourceSize.height: 96
                        source: spotlightSlot.icon && spotlightSlot.icon.name
                            ? Quickshell.shellPath("decorations/" + spotlightSlot.icon.name + ".svg") : ""
                        fillMode: Image.PreserveAspectFit
                        visible: false
                    }

                    MultiEffect {
                        anchors.fill: spotlightRawIcon
                        source: spotlightRawIcon
                        visible: spotlightRawIcon.source.toString() !== ""
                        colorization: 1.0
                        colorizationColor: spotlightSlot.tint
                    }

                    Text {
                        id: spotlightText
                        anchors.centerIn: parent
                        visible: text !== ""
                        text: spotlightSlot.icon && spotlightSlot.icon.text ? spotlightSlot.icon.text : ""
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.family: Theme.displayFont
                        font.bold: true
                        font.pixelSize: Theme.titleSize
                        color: spotlightSlot.tint
                    }
                }

                // The lists stay where they are in the L while the island
                // changes form, each cut off at its arm's end, so an arm
                // uncovers its toggles as it grows and covers them again as
                // it draws back.
                Item {
                    id: systemArm
                    y: cardContainer.edge
                    width: cardContainer.band
                    height: cardContainer.height - cardContainer.edge
                    clip: true
                    visible: cardContainer.form > 0
                    opacity: Math.min(1, cardContainer.form * 2) * cardContainer.contentOpacity

                    // System: notifications, mic, idle, radios, screen.
                    Column {
                        id: systemGroup
                        x: cardContainer.pad
                        y: parent.height - cardContainer.cornerSlot - height
                        spacing: cardContainer.gap


                        // 1. Notification DND Toggle (No button background, no border)
                        Item {
                            id: notifButton
                            width: root.iconSize
                            height: root.iconSize

                            readonly property bool isDnd: ToggleState.dnd
                            readonly property bool isTriggered: root.lastTriggered === "notif"
                            readonly property bool isHovered: notifMouse.containsMouse

                            scale: isTriggered ? root.triggeredScale : (isHovered ? 1.1 : 0.9)

                            Behavior on scale { NumberAnimation { duration: Theme.durationMd; easing.type: Easing.OutCubic } }

                            HoverPlate { active: notifButton.isHovered }

                            Image {
                                id: notifRawIcon
                                anchors.centerIn: parent
                                width: root.listIconSize
                                height: root.listIconSize
                                sourceSize.width: 48
                                sourceSize.height: 48
                                source: notifButton.isDnd ? Quickshell.shellPath("decorations/bell-slash.svg") : Quickshell.shellPath("decorations/bell-fill.svg")
                                fillMode: Image.PreserveAspectFit
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: notifRawIcon
                                source: notifRawIcon
                                colorization: 1.0
                                colorizationColor: !notifButton.isDnd
                                    ? Theme.brand
                                    : (notifButton.isHovered ? Theme.brightForeground : Theme.darkForeground)
                                Behavior on colorizationColor { ColorAnimation { duration: Theme.durationSm } }
                            }

                            MouseArea {
                                id: notifMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleNotif()
                            }
                        }

                        // 2. Microphone Mute Toggle (No button background, no border)
                        Item {
                            id: micButton
                            width: root.iconSize
                            height: root.iconSize

                            readonly property bool isMuted: ToggleState.micMuted
                            readonly property bool isTriggered: root.lastTriggered === "mic"
                            readonly property bool isHovered: micMouse.containsMouse

                            scale: isTriggered ? root.triggeredScale : (isHovered ? 1.1 : 0.9)

                            Behavior on scale { NumberAnimation { duration: Theme.durationMd; easing.type: Easing.OutCubic } }

                            HoverPlate { active: micButton.isHovered }

                            Image {
                                id: micRawIcon
                                anchors.centerIn: parent
                                width: root.listIconSize
                                height: root.listIconSize
                                sourceSize.width: 48
                                sourceSize.height: 48
                                source: micButton.isMuted ? Quickshell.shellPath("decorations/microphone-slash.svg") : Quickshell.shellPath("decorations/microphone-fill.svg")
                                fillMode: Image.PreserveAspectFit
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: micRawIcon
                                source: micRawIcon
                                colorization: 1.0
                                colorizationColor: !micButton.isMuted
                                    ? Theme.brand
                                    : (micButton.isHovered ? Theme.brightForeground : Theme.darkForeground)
                                Behavior on colorizationColor { ColorAnimation { duration: Theme.durationSm } }
                            }

                            MouseArea {
                                id: micMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleMic()
                            }
                        }

                        // 3. Stay Awake (Idle Inhibition) Toggle (No button background, no border)
                        Item {
                            id: awakeButton
                            width: root.iconSize
                            height: root.iconSize

                            readonly property bool isAwake: ToggleState.stayAwake
                            readonly property bool isTriggered: root.lastTriggered === "awake"
                            readonly property bool isHovered: awakeMouse.containsMouse

                            scale: isTriggered ? root.triggeredScale : (isHovered ? 1.1 : 0.9)

                            Behavior on scale { NumberAnimation { duration: Theme.durationMd; easing.type: Easing.OutCubic } }

                            HoverPlate { active: awakeButton.isHovered }

                            Image {
                                id: awakeRawIcon
                                anchors.centerIn: parent
                                width: root.listIconSize
                                height: root.listIconSize
                                sourceSize.width: 48
                                sourceSize.height: 48
                                source: awakeButton.isAwake ? Quickshell.shellPath("decorations/coffee-fill.svg") : Quickshell.shellPath("decorations/coffee.svg")
                                fillMode: Image.PreserveAspectFit
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: awakeRawIcon
                                source: awakeRawIcon
                                colorization: 1.0
                                colorizationColor: awakeButton.isAwake
                                    ? Theme.brand
                                    : (awakeButton.isHovered ? Theme.brightForeground : Theme.darkForeground)
                                Behavior on colorizationColor { ColorAnimation { duration: Theme.durationSm } }
                            }

                            MouseArea {
                                id: awakeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleAwake()
                            }
                        }

                        // 4. Airplane Mode Toggle (No button background, no border)
                        Item {
                            id: airplaneButton
                            width: root.iconSize
                            height: root.iconSize

                            readonly property bool isAirplane: ToggleState.airplaneMode
                            readonly property bool isTriggered: root.lastTriggered === "airplane"
                            readonly property bool isHovered: airplaneMouse.containsMouse

                            scale: isTriggered ? root.triggeredScale : (isHovered ? 1.1 : 0.9)

                            Behavior on scale { NumberAnimation { duration: Theme.durationMd; easing.type: Easing.OutCubic } }

                            HoverPlate { active: airplaneButton.isHovered }

                            Image {
                                id: airplaneRawIcon
                                anchors.centerIn: parent
                                width: root.listIconSize
                                height: root.listIconSize
                                sourceSize.width: 48
                                sourceSize.height: 48
                                source: airplaneButton.isAirplane ? Quickshell.shellPath("decorations/airplane-fill.svg") : Quickshell.shellPath("decorations/airplane.svg")
                                fillMode: Image.PreserveAspectFit
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: airplaneRawIcon
                                source: airplaneRawIcon
                                colorization: 1.0
                                colorizationColor: airplaneButton.isAirplane
                                    ? Theme.brand
                                    : (airplaneButton.isHovered ? Theme.brightForeground : Theme.darkForeground)
                                Behavior on colorizationColor { ColorAnimation { duration: Theme.durationSm } }
                            }

                            MouseArea {
                                id: airplaneMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleAirplane()
                            }
                        }

                        // 5. Night Light Toggle (No button background, no border)
                        Item {
                            id: nightLightButton
                            width: root.iconSize
                            height: root.iconSize

                            readonly property bool isNightLight: ToggleState.nightLight
                            readonly property bool isTriggered: root.lastTriggered === "nightlight"
                            readonly property bool isHovered: nightLightMouse.containsMouse

                            scale: isTriggered ? root.triggeredScale : (isHovered ? 1.1 : 0.9)

                            Behavior on scale { NumberAnimation { duration: Theme.durationMd; easing.type: Easing.OutCubic } }

                            HoverPlate { active: nightLightButton.isHovered }

                            Image {
                                id: nightLightRawIcon
                                anchors.centerIn: parent
                                width: root.listIconSize
                                height: root.listIconSize
                                sourceSize.width: 48
                                sourceSize.height: 48
                                source: nightLightButton.isNightLight ? Quickshell.shellPath("decorations/moon-fill.svg") : Quickshell.shellPath("decorations/moon.svg")
                                fillMode: Image.PreserveAspectFit
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: nightLightRawIcon
                                source: nightLightRawIcon
                                colorization: 1.0
                                colorizationColor: nightLightButton.isNightLight
                                    ? Theme.brand
                                    : (nightLightButton.isHovered ? Theme.brightForeground : Theme.darkForeground)
                                Behavior on colorizationColor { ColorAnimation { duration: Theme.durationSm } }
                            }

                            MouseArea {
                                id: nightLightMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleNightLight()
                            }
                        }
                    }
                }

                Item {
                    id: inputArm
                    y: cardContainer.height - cardContainer.band
                    width: cardContainer.width - cardContainer.edge
                    height: cardContainer.band
                    clip: true
                    visible: cardContainer.form > 0
                    opacity: Math.min(1, cardContainer.form * 2) * cardContainer.contentOpacity

                    // Input: Fn lock, Caps Lock, input language, and the two
                    // touches on input, cursor X-Ray and key sounds; and Hoox.
                    Row {
                        id: inputGroup
                        x: cardContainer.cornerSlot
                        y: cardContainer.pad
                        spacing: cardContainer.gap


                        // 6. Fn Lock Toggle (No button background, no border)
                        Item {
                            id: fnLockButton
                            width: root.iconSize
                            height: root.iconSize
                            visible: ToggleState.fnLockAvailable

                            readonly property bool isFnLock: ToggleState.fnLock
                            readonly property bool isTriggered: root.lastTriggered === "fnlock"
                            readonly property bool isHovered: fnLockMouse.containsMouse

                            scale: isTriggered ? root.triggeredScale : (isHovered ? 1.1 : 0.9)

                            Behavior on scale { NumberAnimation { duration: Theme.durationMd; easing.type: Easing.OutCubic } }

                            HoverPlate { active: fnLockButton.isHovered }

                            Image {
                                id: fnLockRawIcon
                                anchors.centerIn: parent
                                width: root.listIconSize
                                height: root.listIconSize
                                sourceSize.width: 48
                                sourceSize.height: 48
                                source: fnLockButton.isFnLock ? Quickshell.shellPath("decorations/function-fill.svg") : Quickshell.shellPath("decorations/function.svg")
                                fillMode: Image.PreserveAspectFit
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: fnLockRawIcon
                                source: fnLockRawIcon
                                colorization: 1.0
                                colorizationColor: fnLockButton.isFnLock
                                    ? Theme.brand
                                    : (fnLockButton.isHovered ? Theme.brightForeground : Theme.darkForeground)
                                Behavior on colorizationColor { ColorAnimation { duration: Theme.durationSm } }
                            }

                            MouseArea {
                                id: fnLockMouse
                                anchors.fill: parent
                                // A Dell's Fn lock can only be shown; Fn+Esc sets it.
                                enabled: ToggleState.fnLockSettable
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleFnLock()
                            }
                        }

                        // 7. Caps Lock indicator. It only shows the lock, which
                        // the shell cannot set (see ToggleState), and pops the
                        // island up when it changes, for keys without a light.
                        Item {
                            id: capsLockButton
                            width: root.iconSize
                            height: root.iconSize
                            visible: ToggleState.capsLockAvailable

                            readonly property bool isCapsLock: ToggleState.capsLock
                            readonly property bool isTriggered: root.lastTriggered === "capslock"

                            scale: isTriggered ? root.triggeredScale : 0.9

                            Behavior on scale { NumberAnimation { duration: Theme.durationMd; easing.type: Easing.OutCubic } }

                            Image {
                                id: capsLockRawIcon
                                anchors.centerIn: parent
                                width: root.listIconSize
                                height: root.listIconSize
                                sourceSize.width: 48
                                sourceSize.height: 48
                                source: capsLockButton.isCapsLock ? Quickshell.shellPath("decorations/capslock-fill.svg") : Quickshell.shellPath("decorations/capslock.svg")
                                fillMode: Image.PreserveAspectFit
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: capsLockRawIcon
                                source: capsLockRawIcon
                                colorization: 1.0
                                colorizationColor: capsLockButton.isCapsLock
                                    ? Theme.brand
                                    : Theme.darkForeground
                                Behavior on colorizationColor { ColorAnimation { duration: Theme.durationSm } }
                            }
                        }

                        // 8. Input language: the language being typed, as two or
                        // three letters, always lit: it is a reading, not an on
                        // and off. A click switches to the next one. Shown
                        // only with more than one language set up in Fcitx.
                        Item {
                            id: inputButton
                            width: Math.max(root.iconSize, inputText.implicitWidth + 6)
                            height: root.iconSize
                            visible: ToggleState.inputAvailable

                            readonly property bool isTriggered: root.lastTriggered === "input"
                            readonly property bool isHovered: inputMouse.containsMouse

                            scale: isTriggered ? root.triggeredScale : (isHovered ? 1.1 : 0.9)

                            Behavior on scale { NumberAnimation { duration: Theme.durationMd; easing.type: Easing.OutCubic } }

                            HoverPlate { active: inputButton.isHovered }

                            Text {
                                id: inputText
                                anchors.centerIn: parent
                                text: ToggleState.inputShortLabel
                                font.family: Theme.displayFont
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.brand
                            }

                            MouseArea {
                                id: inputMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.cycleInput()
                            }
                        }

                        // 9. Cursor X-Ray Toggle (No button background, no border)
                        Item {
                            id: cursorButton
                            width: root.iconSize
                            height: root.iconSize

                            readonly property bool isXRay: ToggleState.cursorXRay
                            readonly property bool isTriggered: root.lastTriggered === "cursor"
                            readonly property bool isHovered: cursorMouse.containsMouse

                            scale: isTriggered ? root.triggeredScale : (isHovered ? 1.1 : 0.9)

                            Behavior on scale { NumberAnimation { duration: Theme.durationMd; easing.type: Easing.OutCubic } }

                            HoverPlate { active: cursorButton.isHovered }

                            Image {
                                id: cursorRawIcon
                                anchors.centerIn: parent
                                width: root.listIconSize
                                height: root.listIconSize
                                sourceSize.width: 48
                                sourceSize.height: 48
                                source: cursorButton.isXRay ? Quickshell.shellPath("decorations/cursor-fill.svg") : Quickshell.shellPath("decorations/cursor.svg")
                                fillMode: Image.PreserveAspectFit
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: cursorRawIcon
                                source: cursorRawIcon
                                colorization: 1.0
                                colorizationColor: cursorButton.isXRay
                                    ? Theme.brand
                                    : (cursorButton.isHovered ? Theme.brightForeground : Theme.darkForeground)
                                Behavior on colorizationColor { ColorAnimation { duration: Theme.durationSm } }
                            }

                            MouseArea {
                                id: cursorMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleCursor()
                            }
                        }

                        // 10. Key Sounds Toggle (No button background, no border)
                        Item {
                            id: keysButton
                            width: root.iconSize
                            height: root.iconSize

                            readonly property bool isKeys: ToggleState.keySounds
                            readonly property bool isTriggered: root.lastTriggered === "keys"
                            readonly property bool isHovered: keysMouse.containsMouse

                            scale: isTriggered ? root.triggeredScale : (isHovered ? 1.1 : 0.9)

                            Behavior on scale { NumberAnimation { duration: Theme.durationMd; easing.type: Easing.OutCubic } }

                            HoverPlate { active: keysButton.isHovered }

                            Image {
                                id: keysRawIcon
                                anchors.centerIn: parent
                                width: root.listIconSize
                                height: root.listIconSize
                                sourceSize.width: 48
                                sourceSize.height: 48
                                source: keysButton.isKeys ? Quickshell.shellPath("decorations/keyboard-fill.svg") : Quickshell.shellPath("decorations/keyboard.svg")
                                fillMode: Image.PreserveAspectFit
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: keysRawIcon
                                source: keysRawIcon
                                colorization: 1.0
                                colorizationColor: keysButton.isKeys
                                    ? Theme.brand
                                    : (keysButton.isHovered ? Theme.brightForeground : Theme.darkForeground)
                                Behavior on colorizationColor { ColorAnimation { duration: Theme.durationSm } }
                            }

                            MouseArea {
                                id: keysMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleKeySounds()
                            }
                        }

                        // 11. Companion Toggle (No button background, no border)
                        Item {
                            id: companionButton
                            width: root.iconSize
                            height: root.iconSize

                            readonly property bool isCompanion: ToggleState.companion
                            readonly property bool isTriggered: root.lastTriggered === "companion"
                            readonly property bool isHovered: companionMouse.containsMouse

                            scale: isTriggered ? root.triggeredScale : (isHovered ? 1.1 : 0.9)

                            Behavior on scale { NumberAnimation { duration: Theme.durationMd; easing.type: Easing.OutCubic } }

                            HoverPlate { active: companionButton.isHovered }

                            Image {
                                id: companionRawIcon
                                anchors.centerIn: parent
                                width: root.listIconSize
                                height: root.listIconSize
                                sourceSize.width: 48
                                sourceSize.height: 48
                                source: companionButton.isCompanion ? Quickshell.shellPath("decorations/horse-fill.svg") : Quickshell.shellPath("decorations/horse.svg")
                                fillMode: Image.PreserveAspectFit
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: companionRawIcon
                                source: companionRawIcon
                                colorization: 1.0
                                colorizationColor: companionButton.isCompanion
                                    ? Theme.brand
                                    : (companionButton.isHovered ? Theme.brightForeground : Theme.darkForeground)
                                Behavior on colorizationColor { ColorAnimation { duration: Theme.durationSm } }
                            }

                            MouseArea {
                                id: companionMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleCompanion()
                            }
                        }
                    }
                }
            }
        }
    }
}
