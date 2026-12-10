import qs.components
import qs.services
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import Quickshell.Io


Scope{  
    id: root
    readonly property var battery: UPower.displayDevice
    
    property bool hideBar: true

    // Desktops and machines running straight off the mains still get a
    // display device from UPower, just one that is not present and reads 0%.
    // Without this, that 0% counts as critical and pins the bar on screen.
    // Waiting for ready keeps the bar from flashing up as critical before
    // the first reading arrives on a laptop too.
    readonly property bool hasBattery: !!battery && battery.ready && battery.isPresent

    readonly property int batteryState: UPower.displayDevice.state
    // Running off the battery, as opposed to the mains. A worn-out battery
    // on the charger can sit at a few percent as "not charging", "pending
    // charge" or even "fully charged", so the charge state alone cannot
    // tell a draining battery from one that is just plugged in.
    //
    // Not named onBattery: QML takes a name of "on" and a capital for a
    // signal handler, and such a property keeps its first value (false, as
    // the battery is not ready yet) for good, so the bolt never left and
    // the bar was never pinned on a critical battery.
    readonly property bool runningOnBattery: hasBattery && UPower.onBattery
    // The charge as the readout shows it. The thresholds below are taken
    // on this, not on the raw reading, so the colours change with the
    // number: at 20.4% the island reads 20, and is critical.
    readonly property int percent: battery ? Math.round(battery.percentage * 100) : 0
    // Only a draining battery is critical: a low reading on the mains is not
    // going to run out, and pinning the bar for it would never let go.
    readonly property bool criticalBattery: runningOnBattery && percent <= 20
    readonly property bool lowBattery: percent <= 25
    readonly property bool mediumBattery: percent <= 50
    readonly property bool highBattery: percent <= 75

    onCriticalBatteryChanged: {
        if (criticalBattery) {
            root.hideBar = false
            // Pinned. A wait the unplugging started just before (see
            // reveal) would only fold the profiles, and none are open.
            if (!root.isExpanded) autoHide.stop()
        } else if (!root.hideBar) {
            // Plugged in: the pin lets go, after the usual wait. UPower
            // sends the charge state and "on the mains" separately; when
            // the state came first, reveal() ran while this was still
            // critical, started no wait, and the island stayed for good.
            autoHide.restart()
        }
    }

    // A battery that goes away (or never turns out to be there) takes the
    // bar with it, critical or not.
    onHasBatteryChanged: {
        if (!hasBattery) {
            autoHide.stop()
            root.isExpanded = false
            root.hideBar = true
        }
    }

    // ------------------------------------------------------------------
    // Power profile
    // ------------------------------------------------------------------
    // Expanded, the island adds a column beside the meter with the power
    // profiles power-profiles-daemon offers, the current one filled. That
    // is all the panel shows (owner's call: the profile, nothing else).
    // PowerProfiles talks to the daemon over D-Bus: no process, and a
    // change made elsewhere (powerprofilesctl, Omarchy's menu) shows at once.
    property bool isExpanded: false
    // The pointer is over the island on some screen: the auto-hide waits.
    property bool hovered: false

    readonly property real columnWidth: Theme.sidePanelWidth - Theme.spacing - 2 * Theme.borderWidth
    // Room for the column, and for the selection halo around its buttons
    // inside the island's wall.
    readonly property real expandedWidth: Theme.sidePanelWidth + root.columnWidth + Theme.spacing + Theme.selectedHaloPad

    // Performance only where the daemon knows one (it needs a platform or
    // CPU driver that has it). Each entry carries the count and this
    // island, so a button sizes itself and reaches the selection without
    // reaching outside its delegate.
    readonly property var profiles: {
        const list = [
            { profile: PowerProfile.PowerSaver, glyph: "\u{f032a}" },
            { profile: PowerProfile.Balanced, glyph: "\u{f05d1}" }
        ]
        if (PowerProfiles.hasPerformanceProfile)
            list.push({ profile: PowerProfile.Performance, glyph: "\u{f04c5}" })
        for (let i = 0; i < list.length; i++) {
            list[i].count = list.length
            list[i].island = root
        }
        return list
    }

    // The keyboard, while the profiles show. The selection starts on the
    // current profile; the pointer moves it too, so keys and pointer agree.
    property int selectedIndex: 0
    // Expanded, the island is a panel like the volume island: it holds the
    // keyboard (Exclusive) until it folds or closes, and takes the whole
    // screen so a click anywhere off it closes it. An Exclusive burst that
    // then settled on OnDemand (the Wi-Fi island's way) did not move the
    // keyboard to a window that was already on screen. It stays on its
    // monitor while expanded, as the volume island does, so the other
    // monitors' click-to-close overlays know where it is.
    property var pinnedScreen: null

    onIsExpandedChanged: {
        if (root.isExpanded) {
            root.selectedIndex = root.currentIndex()
            root.pinnedScreen = batteryVariants.activeScreen
        } else {
            // Closing folds the island and then slides it off (close() and
            // autoHide set hideBar just after this), so it stays on its
            // screen until slideAnim has it gone; folding alone unpins now.
            Qt.callLater(function () {
                if (!root.isExpanded && !root.hideBar) root.pinnedScreen = null
            })
        }
    }

    function currentIndex() {
        for (let i = 0; i < root.profiles.length; i++) {
            if (root.profiles[i].profile === PowerProfiles.profile) return i
        }
        return 0
    }

    // Up and Down pick, Enter switches to the pick and folds the profiles
    // away (as Enter does on the volume island), Escape closes the island.
    // Any of them restarts the auto-hide.
    function handleKey(event) {
        switch (event.key) {
            case Qt.Key_Up:
                root.selectedIndex = Math.max(0, root.selectedIndex - 1)
                break
            case Qt.Key_Down:
                root.selectedIndex = Math.min(root.profiles.length - 1, root.selectedIndex + 1)
                break
            case Qt.Key_Return:
            case Qt.Key_Enter:
                PowerProfiles.profile = root.profiles[root.selectedIndex].profile
                root.isExpanded = false
                break
            case Qt.Key_Escape:
                root.close()
                event.accepted = true
                return
            default:
                return
        }
        autoHide.restart()
        event.accepted = true
    }

    function expand() {
        if (!hasBattery) return
        hideBar = false
        isExpanded = true
        autoHide.restart()
    }

    function close() {
        isExpanded = false
        if (!criticalBattery) {
            hideBar = true
            autoHide.stop()
        }
    }

    // A click on the meter: the profiles, or back to the meter alone.
    function toggleExpanded() {
        if (isExpanded) {
            isExpanded = false
            autoHide.restart()
        } else {
            expand()
        }
    }

    // The pointer leaving restarts the wait it held off.
    onHoveredChanged: if (!hovered && !hideBar) autoHide.restart()

    function reveal() {
        if (hasBattery && !criticalBattery) {
            root.hideBar = false
            autoHide.restart()
        }
    }

    onBatteryStateChanged: {
        root.reveal()
    }

    onHideBarChanged: {
        if (!root.hideBar && !criticalBattery) {
            autoHide.restart()
        } else {
            autoHide.stop()
        }
    }

    // Expanded, it also runs on a critical battery, and then only folds
    // the profiles away: the pill stays.
    Timer {
        id: autoHide
        interval: Theme.hideDelay
        onTriggered: {
            if (root.hovered) return
            root.isExpanded = false
            if (!root.criticalBattery) root.hideBar = true
        }
    }

    // The IPC call and the shortcut share it: the pill, then the power
    // profiles, then closed. A critical battery keeps the pill up, so there
    // the presses only open and fold the profiles.
    function toggle() {
        if (!hasBattery) return
        if (hideBar) reveal()
        else if (!isExpanded) expand()
        else close()
    }

    // IPC Handler
    IpcHandler {
        target: "batteryBar"
        function toggle() {
            root.toggle()
        }
        function open() {
            root.reveal()
        }
        function expand() {
            root.expand()
        }
        function close() {
            root.close()
        }
    }

    GlobalShortcut {
        name: "batteryToggle"
        description: "Show the battery, then the power profiles"
        appid: "quickshell"
        onPressed: root.toggle()
    }

    Component.onCompleted: {
        if (criticalBattery) {
            root.hideBar = false
        }
    }

    // Hover to open: the right edge does what the shortcut's first press
    // does, the meter.
    HotZone {
        edge: "right"
        length: Theme.sidePanelHeight
        armed: root.hideBar && root.hasBattery
        onTriggered: root.toggle()
    }

    // Other monitors get a click-to-close overlay while the profiles show,
    // as the volume island's twins, so a click there gives the keyboard back.
    TwinDismiss {
        active: root.isExpanded && !root.hideBar && !!root.pinnedScreen
        exclude: [root.pinnedScreen]
        namespace: "battery-panel-twin-dismiss"
        onDismissed: root.close()
    }

    BarVariants {
        id: batteryVariants
        // Pinned while expanded; otherwise the focused monitor, as before.
        model: root.pinnedScreen ? [root.pinnedScreen] : batteryVariants.targetScreens

        PanelWindow {
            id: panelWindow
            required property var modelData
            // The island's state, read through this one property: qmllint
            // counts every read of an id outside this delegate.
            readonly property var island: root

            screen: modelData
            visible: false

            // The whole screen, like the volume island: collapsed, the mask
            // keeps all of it but the pill click-through; expanded, it takes
            // every click so one anywhere off the island closes it.
            anchors { top: true; bottom: true; left: true; right: true }

            WlrLayershell.namespace: "battery-panel-main"
            WlrLayershell.layer: Theme.islandLayer
            WlrLayershell.keyboardFocus: panelWindow.island.isExpanded && !panelWindow.island.hideBar
                ? WlrKeyboardFocus.Exclusive
                : WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore

            // Behind the island: a click anywhere else closes it.
            MouseArea {
                anchors.fill: parent
                enabled: panelWindow.island.isExpanded && !panelWindow.island.hideBar
                acceptedButtons: Qt.AllButtons
                onPressed: panelWindow.island.close()
            }

            // Takes the keys while the profiles show (see keyboardFocus).
            Item {
                id: keyScope
                focus: true
                Keys.onPressed: function (event) {
                    if (panelWindow.island.isExpanded) panelWindow.island.handleKey(event)
                }

                Connections {
                    target: panelWindow.island
                    function onIsExpandedChanged() {
                        if (panelWindow.island.isExpanded) Qt.callLater(function () { keyScope.forceActiveFocus() })
                    }
                }
            }

            color: "transparent"

            mask: Region {
                item: panelWindow.island.isExpanded ? null : (!panelWindow.island.hideBar ? pillContainer : null)
                width: panelWindow.island.isExpanded ? panelWindow.width : 0
                height: panelWindow.island.isExpanded ? panelWindow.height : 0
            }

            // Held to the right edge, so expanding grows it leftwards. The
            // slide moves its right margin; it is set once rather than bound,
            // since slideAnim owns it and the width changes as it expands.
            Item {
                id: pillContainer
                anchors.right: parent.right
                width: panelWindow.island.isExpanded ? panelWindow.island.expandedWidth : Theme.sidePanelWidth
                // Same height as the other side panels (see
                // Theme.sidePanelHeight), centred on the right edge.
                height: Theme.sidePanelHeight - 2 * Theme.scoopCapOverhang
                y: Math.round((parent.height - height) / 2)

                Behavior on width {
                    NumberAnimation { duration: Theme.durationXl; easing.type: Easing.OutCubic }
                }

                Component.onCompleted: {
                    if (!panelWindow.island.hideBar) {
                        panelWindow.visible = true
                        pillContainer.anchors.rightMargin = 0
                    } else {
                        pillContainer.anchors.rightMargin = -(pillContainer.width + 10)
                    }
                }

                HoverHandler {
                    id: pillHover
                    onHoveredChanged: panelWindow.island.hovered = pillHover.hovered
                }

                // A window that goes while the pointer is on it (focus
                // moved to another monitor) never reports the pointer
                // leaving, and the island would wait on it for good.
                Component.onDestruction: {
                    if (pillHover.hovered && panelWindow.island) panelWindow.island.hovered = false
                }

                NumberAnimation {
                    id: slideAnim
                    target: pillContainer
                    property: "anchors.rightMargin"
                    duration: Theme.durationXl
                    easing.type: Easing.OutCubic
                    onFinished: {
                        if (panelWindow.island.hideBar) {
                            panelWindow.visible = false
                            panelWindow.island.pinnedScreen = null
                        }
                    }
                }

                Connections {
                    target: panelWindow.island
                    function onHideBarChanged() {
                        slideAnim.stop()
                        slideAnim.from = pillContainer.anchors.rightMargin
                        if (!panelWindow.island.hideBar) {
                            panelWindow.visible = true
                            slideAnim.to = 0
                        } else {
                            slideAnim.to = -(pillContainer.width + 10)
                        }
                        slideAnim.start()
                    }
                }

                // Unified single-vector background contour (position: centerRight)
                ScoopV2 {
                    id: backgroundShape
                    anchors.fill: parent
                    position: "centerRight"
                    color: Theme.bgc
                    radius: Theme.rounding
                    cornerRadius: Theme.rounding
                    borderWidth: Theme.borderWidth
                }

                FlexboxLayout {
                    id: batteryFlex
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    anchors.topMargin: Theme.rounding + Theme.spacing * 2
                    anchors.bottomMargin: Theme.rounding + Theme.spacing * 2
                    anchors.rightMargin: Theme.borderWidth
                    width: Theme.sidePanelWidth - Theme.spacing - 2 * Theme.borderWidth
                    direction: FlexboxLayout.Column
                    alignItems: FlexboxLayout.AlignCenter
                    gap: Theme.spacing / 2

                    Rectangle {
                        topLeftRadius: Theme.rounding
                        topRightRadius: Theme.rounding
                        bottomLeftRadius: 4
                        bottomRightRadius: 4
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: root.highBattery ? Theme.brandBgc : Theme.brand
                        Behavior on color { ColorAnimation { duration: Theme.durationXs } }
                    }
                    Rectangle {
                        radius: 4
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: root.mediumBattery ? Theme.brandBgc : Theme.brand
                        Behavior on color { ColorAnimation { duration: Theme.durationXs } }
                    }
                    Text {
                        text: root.percent
                        color: root.criticalBattery ? Theme.danger : Theme.brand
                        font.family: Theme.displayFont
                        font.pixelSize: Theme.readoutSize
                        font.weight: Theme.titleWeight
                        font.capitalization: Font.AllUppercase
                    }
                    Rectangle {
                        radius: 4
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: root.lowBattery ? Theme.brandBgc : Theme.brand
                        Behavior on color { ColorAnimation { duration: Theme.durationXs } }
                    }
                    Rectangle {
                        id: batteryBottom
                        topLeftRadius: 4
                        topRightRadius: 4
                        bottomLeftRadius: Theme.rounding
                        bottomRightRadius: Theme.rounding
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: root.criticalBattery ? Theme.danger : root.lowBattery ? Theme.caution : Theme.brand
                        Behavior on color { ColorAnimation { duration: Theme.durationXs } }
                    }
                }

                Image {
                    id: chargingIcon
                    anchors.bottom: batteryFlex.bottom
                    anchors.bottomMargin: Theme.spacing / 2
                    anchors.horizontalCenter: batteryFlex.horizontalCenter
                    // On the mains, charging or not, so a battery that never
                    // charges past a few percent still shows it is plugged in.
                    visible: root.hasBattery && !root.runningOnBattery
                    // Red while the charge is still at the critical mark.
                    // Not criticalBattery: that is never true on the
                    // mains, the only place the bolt shows, so the red
                    // bolt had been unreachable.
                    source: root.percent <= 20 ? Quickshell.shellPath("decorations/lightning-fill-red.svg") : Quickshell.shellPath("decorations/lightning-fill.svg")
                    width: 14
                    height: 14
                    sourceSize.width: 14
                    sourceSize.height: 14
                    fillMode: Image.PreserveAspectFit
                }

                // A click on the meter opens the profiles, or folds them.
                MouseArea {
                    anchors.fill: batteryFlex
                    cursorShape: Qt.PointingHandCursor
                    onClicked: panelWindow.island.toggleExpanded()
                }

                // The profiles, beside the meter and as tall as it, the
                // current one filled in the brand color. Clipped at the
                // island's left wall and faded with its width: the width
                // eases out fast, so a column fading on a timer of its own
                // hung outside the island while it narrowed. Now it slides
                // out from under the wall as the island widens, and back
                // under as it narrows.
                Item {
                    id: profileClip
                    readonly property real reveal: Math.max(0, Math.min(1,
                        (pillContainer.width - Theme.sidePanelWidth) / (panelWindow.island.expandedWidth - Theme.sidePanelWidth)))

                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: batteryFlex.left
                    // The wall's whole outline: ScoopV2 strokes it twice the
                    // border width deep.
                    anchors.leftMargin: 2 * Theme.borderWidth
                    clip: true
                    opacity: profileClip.reveal
                    visible: profileClip.reveal > 0

                    Column {
                        id: profileColumn
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        anchors.topMargin: batteryFlex.anchors.topMargin
                        anchors.bottomMargin: batteryFlex.anchors.bottomMargin
                        anchors.rightMargin: Theme.spacing
                        width: batteryFlex.width
                        spacing: Theme.spacing / 2

                        Repeater {
                            model: panelWindow.island.profiles
                            delegate: Rectangle {
                                id: profileButton
                                required property var modelData
                                required property int index
                                readonly property bool current: PowerProfiles.profile === modelData.profile
                                readonly property bool first: index === 0
                                readonly property bool last: index === modelData.count - 1

                                width: parent.width
                                // The column's spacing: qmllint takes parent for the Repeater.
                                height: (parent.height - Theme.spacing / 2 * (modelData.count - 1)) / modelData.count
                                topLeftRadius: first ? Theme.rounding : 4
                                topRightRadius: first ? Theme.rounding : 4
                                bottomLeftRadius: last ? Theme.rounding : 4
                                bottomRightRadius: last ? Theme.rounding : 4
                                readonly property bool selected: profileButton.modelData.island.selectedIndex === profileButton.index

                                color: current ? Theme.brand : "transparent"
                                border.width: current ? 0 : Theme.selectedBorderWidth
                                border.color: Theme.tint(Theme.muted, 0.6)
                                Behavior on color { ColorAnimation { duration: Theme.durationXs } }

                                // The selection, for the arrow keys and the
                                // pointer alike; a halo, so the current
                                // profile keeps its fill.
                                SelectionHalo {
                                    id: halo
                                    active: profileButton.selected
                                    // Concentric with each of the button's own
                                    // corners, which differ top to bottom.
                                    topLeftRadius: profileButton.topLeftRadius + halo.pad
                                    topRightRadius: profileButton.topRightRadius + halo.pad
                                    bottomLeftRadius: profileButton.bottomLeftRadius + halo.pad
                                    bottomRightRadius: profileButton.bottomRightRadius + halo.pad
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: profileButton.modelData.glyph
                                    color: profileButton.current ? Theme.bgc : Theme.foreground
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 16
                                }

                                MouseArea {
                                    id: profileMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onContainsMouseChanged: {
                                        if (profileMouse.containsMouse) profileButton.modelData.island.selectedIndex = profileButton.index
                                    }
                                    onClicked: PowerProfiles.profile = profileButton.modelData.profile
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
