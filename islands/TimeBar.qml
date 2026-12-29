import qs.components
import qs.services
import "../models/ReminderTime.js" as ReminderTime
import Quickshell
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import "../models/Calendar.js" as Calendar

Scope {
    id: root

    property bool hudVisible: false
    property bool isExpanded: false
    readonly property bool hideAll: !hudVisible && !isExpanded
    property real lastToggleTime: 0
    property int lastHourlyNotifiedHour: (new Date()).getHours()

    // ------------------------------------------------------------------
    // Reminders (see services/Reminders.qml)
    // ------------------------------------------------------------------
    // A reminder going off pops the island with the alarm ringing beside
    // the time and the reminder's text beneath it, until clicked or for
    // reminderRingTime. That is the only place a reminder's text shows.
    // Setting or clearing one only pops the island as the hourly glance
    // does, the alarm shaking once as a new one is added. Listing them
    // (`omarchy reminder show`) opens the expanded view, which gives each
    // pending reminder's time and how long is left. While any is pending
    // the alarm sits beside the time.
    readonly property int reminderRingTime: 20000
    property string noticeTitle: ""
    property string noticeBody: ""
    property bool ringing: false
    // Bumped to give the alarm a single shake, for a notice.
    property int nudgeSerial: 0
    property int lastReminderCount: 0
    readonly property bool showNotice: noticeTitle !== "" || noticeBody !== ""
    // The alarm is the way to the reminder input for a pointer: a click on
    // it does what Super+Ctrl+R does. So it is also there, with nothing
    // pending, once the pointer has brought the island out or come onto
    // it. It then stays, and goes away with the island: coming and going
    // with the pointer it would move the time aside each time, and taken
    // away as the island leaves it would slide the time on its way out.
    // So it is dropped only as the island next comes out.
    property bool reminderOffered: false
    // The pointer is on the island. It stays while it is: with something
    // on it to click, it must not go from under the pointer on its way.
    property bool pointerOn: false
    // A Connections, not a handler on the root: with onHideAllChanged
    // there, qmllint gives up on the file's scopes without a word.
    Connections {
        target: root
        function onHideAllChanged() {
            if (root.hideAll) root.pointerOn = false
            else root.reminderOffered = false
        }
    }
    readonly property bool showAlarmIcon: showNotice || inputOpen || reminderOffered || Reminders.count > 0

    // ------------------------------------------------------------------
    // Reminder input (Super+Ctrl+R), beneath the time
    // ------------------------------------------------------------------
    // The same two steps as Omarchy's own reminder window: when, then an
    // optional message, each confirmed with Enter. When is a number of
    // minutes, as in that window, or a time of day (models/ReminderTime.js).
    // An empty first step, Escape or a click outside puts it away. It then
    // runs omarchy-reminder exactly as that window does, or bin/remind-at
    // for a time of day, and the confirmation shows here like any other
    // reminder notice.
    property bool inputOpen: false
    property string inputStep: "when"
    // What the first step came to: { minutes } or { at }, and in words.
    property var inputWhen: null
    property string inputWhenText: ""
    property string inputError: ""
    // Bumped to clear the field: on opening and between the steps.
    property int inputSerial: 0
    readonly property real inputWidth: 260

    function openReminderInput() {
        root.clearNotice()
        root.isExpanded = false
        root.hudVisible = true
        root.inputStep = "when"
        root.inputWhen = null
        root.inputWhenText = ""
        root.inputError = ""
        root.inputOpen = true
        root.inputSerial++
        root.nudgeSerial++
    }

    function closeReminderInput() {
        root.inputOpen = false
        root.inputError = ""
        if (!root.isExpanded) root.hudVisible = false
    }

    // A toggle while the reminder input is open moves the island on without
    // it. Left open it kept exclusive keyboard focus and held off the
    // auto-hide on a view that no longer shows the field.
    function dropReminderInput() {
        root.inputOpen = false
        root.inputError = ""
    }

    // "In 44 minutes", "At 1:45 PM", "At 1:45 AM tomorrow".
    function whenText(when, now) {
        if (when.minutes) return "In " + when.minutes + (when.minutes === 1 ? " minute" : " minutes")
        const at = new Date(when.at)
        return "At " + Qt.formatDateTime(at, "h:mm AP") + (at.getDate() === now.getDate() ? "" : " tomorrow")
    }

    function submitReminderInput(value) {
        var text = String(value || "").trim()
        if (root.inputStep === "when") {
            if (!text) {
                root.closeReminderInput()
                return
            }
            const now = new Date()
            const when = ReminderTime.parse(text, now)
            if (!when) {
                root.inputError = "Enter minutes or a time"
                return
            }
            root.inputWhen = when
            root.inputWhenText = root.whenText(when, now)
            root.inputError = ""
            root.inputStep = "message"
            root.inputSerial++
            return
        }
        var args = root.inputWhen.at
            ? [Quickshell.shellPath("bin/remind-at"), String(root.inputWhen.at / 1000)]
            : ["omarchy-reminder", String(root.inputWhen.minutes)]
        if (text) args.push(text)
        Quickshell.execDetached(args)
        // The island stays up: the confirmation lands on it in a moment.
        root.inputOpen = false
        autoHideTimer.restart()
    }

    Connections {
        target: Reminders
        function onInputRequested() { root.openReminderInput() }
    }

    GlobalShortcut {
        name: "reminderSetToggle"
        description: "Set a reminder on the time island"
        appid: "quickshell"
        onPressed: root.inputOpen ? root.closeReminderInput() : root.openReminderInput()
    }

    function showFiredReminder(message) {
        root.noticeTitle = Reminders.firedTitle
        root.noticeBody = String(message || "")
        root.ringing = true
        if (!root.isExpanded) root.hudVisible = true
        noticeTimer.interval = root.reminderRingTime
        noticeTimer.restart()
    }

    function clearNotice() {
        noticeTimer.stop()
        root.ringing = false
        root.noticeTitle = ""
        root.noticeBody = ""
    }

    Connections {
        target: Reminders
        function onFired(message) { root.showFiredReminder(message) }
        function onNotice(listing) {
            if (root.inputOpen) return
            if (listing) {
                root.isExpanded = true
                root.hudVisible = false
            } else if (!root.isExpanded) {
                root.hudVisible = true
            }
            autoHideTimer.restart()
        }
        // A reminder added: one shake as the alarm appears beside the time.
        function onCountChanged() {
            if (Reminders.count > root.lastReminderCount) root.nudgeSerial++
            root.lastReminderCount = Reminders.count
        }
    }

    Timer {
        id: noticeTimer
        onTriggered: {
            root.clearNotice()
            if (!root.isExpanded) root.hudVisible = false
        }
    }

    onIsExpandedChanged: if (isExpanded) Reminders.refresh()

    function msUntilNextHour() {
        var now = new Date()
        var nextHour = new Date(now.getFullYear(), now.getMonth(), now.getDate(), now.getHours() + 1, 0, 0, 0)
        return Math.max(1000, nextHour.getTime() - now.getTime())
    }

    function triggerHourlyGlance(force) {
        var now = new Date()
        var hr = now.getHours()
        if (!force && root.lastHourlyNotifiedHour === hr) return
        root.lastHourlyNotifiedHour = hr

        // Pop out if forced or at the turn of the hour (within 2 minutes of :00)
        if (force || now.getMinutes() <= 2) {
            if (!root.isExpanded) {
                root.hudVisible = true
            }
            autoHideTimer.restart()
        }
    }

    // Hourly Popout Timer: dynamically schedules to the exact millisecond of the next hour
    Timer {
        id: hourlyTimer
        interval: root.msUntilNextHour()
        repeat: true
        running: true
        onTriggered: {
            root.triggerHourlyGlance()
            interval = root.msUntilNextHour()
        }
    }

    SystemClock {
        id: clock
        precision: root.hideAll ? SystemClock.Minutes : SystemClock.Seconds
        onDateChanged: {
            var d = clock.date
            if (d && d.getMinutes() === 0) {
                root.triggerHourlyGlance()
            }
        }
    }

    readonly property string time: Qt.formatDateTime(clock.date, "hh:mm:ss AP")
    // The day by its name in Wolaytta or in the system's language (day_names
    // in the skin). The date line gives the system's when the headline does
    // not, and the Ethiopian calendar's date is empty in a skin without it.
    readonly property string day: (Skin.wolayttaDays ? Calendar.wolayttaDay(clock.date)
        : Qt.formatDateTime(clock.date, "dddd")).toUpperCase()
    readonly property string date: Qt.formatDateTime(clock.date, Skin.wolayttaDays ? "ddd, MMM dd, yyyy" : "MMM dd, yyyy")
    readonly property string ethiopianDate: Skin.ethiopianDate ? Calendar.ethiopianText(clock.date) : ""

    onHideAllChanged: {
        if (hideAll) {
            isExpanded = false
            hudVisible = false
            clearNotice()
            inputOpen = false
        }
    }

    Component.onCompleted: {
        root.hudVisible = true
    }

    // Auto-hide Timer: Active for both views, auto-collapsing and moving off-screen
    Timer {
        id: autoHideTimer
        interval: Theme.hideDelay
        // A reminder on show keeps the island up on its own timer, and the
        // pointer keeps it up for as long as it is on it.
        running: !root.hideAll && !root.showNotice && !root.inputOpen && !root.pointerOn
        onTriggered: {
            // Restarted by hand (a toggle, a click) under the pointer: the
            // binding starts it again when the pointer leaves.
            if (root.pointerOn) return
            root.isExpanded = false
            root.hudVisible = false
        }
    }

    // The time on the first toggle, the date on the second, closed on the
    // third or while the date shows. The IPC call and the shortcut share it.
    function toggle() {
        dropReminderInput()
        if (hideAll) {
            hudVisible = true
            isExpanded = false
            autoHideTimer.restart()
        } else if (hudVisible && !isExpanded) {
            isExpanded = true
            hudVisible = false
            autoHideTimer.restart()
        } else {
            isExpanded = false
            hudVisible = false
            autoHideTimer.stop()
        }
    }

    // IPC Handler
    IpcHandler {
        target: "timeBar"
        function toggle() {
            root.toggle()
        }
        function open() {
            root.hudVisible = true
            root.isExpanded = false
            autoHideTimer.restart()
        }
        function expand() {
            root.isExpanded = true
            root.hudVisible = false
            autoHideTimer.restart()
        }
        function close() {
            root.isExpanded = false
            root.hudVisible = false
            autoHideTimer.stop()
        }
        function hourlyGlance() {
            root.triggerHourlyGlance(true)
        }
        function remind() {
            root.openReminderInput()
        }
    }

    // Global Shortcut Handler
    GlobalShortcut {
        name: "timeToggle"
        description: "Show Time HUD on first press, expand Date on second press"
        appid: "quickshell"
        onPressed: {
            // Only a duplicate event from one keypress is dropped. The old
            // 250ms guard also swallowed the second press of a quick double
            // tap, so show-then-expand only worked when pressed slowly.
            var now = Date.now()
            if (now - root.lastToggleTime < 40) return
            root.lastToggleTime = now
            root.toggle()
        }
    }

    // Hover to open: the top centre does what the shortcut's first press
    // does, the time, with the alarm beside it to click. Offered after the
    // toggle: coming out is what drops the last offer.
    HotZone {
        edge: "top"
        armed: root.hideAll && !root.inputOpen
        onTriggered: {
            root.toggle()
            root.reminderOffered = true
        }
    }

    // The plugins in the clock (docs/plugins.md): each has a part of the
    // opened view, and its key opens that.
    Connections {
        target: Plugins
        function onClockAsked(what) {
            if (!root.isExpanded && what === "close") return
            root.dropReminderInput()
            root.isExpanded = what === "open" || (what === "toggle" && !root.isExpanded)
            root.hudVisible = false
            autoHideTimer.restart()
        }
    }
    Binding {
        target: Plugins
        property: "clockOpen"
        value: root.isExpanded
    }

    // Main Top-Center Island Window
    BarVariants {
        PanelWindow {
            id: panelWindow
            required property var modelData
            // The island's state, read through this one property: qmllint
            // counts every read of an id outside this delegate.
            readonly property var island: root
            screen: panelWindow.modelData.screen
            visible: !panelWindow.island.hideAll || islandReveal.value > 0 || repel.busy

            // Going out, it stays on the screen it is on; see BarVariants.
            readonly property bool leaving: panelWindow.visible && !islandReveal.shown
            onLeavingChanged: panelWindow.modelData.leaving = panelWindow.leaving

            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true

            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            WlrLayershell.namespace: "time-panel-main"
            WlrLayershell.layer: Theme.islandLayer
            // Typing goes to the reminder input while it is open, and only then.
            WlrLayershell.keyboardFocus: root.inputOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            // Strict mask: only the visible island captures input; 100% click-through
            // elsewhere. While the reminder input is open the whole screen does, so a
            // click outside the island can put it away.
            mask: Region {
                item: root.inputOpen ? null : (!root.hideAll ? cardContainer : null)
                width: root.inputOpen ? panelWindow.width : 0
                height: root.inputOpen ? panelWindow.height : 0
            }

            // The windows around the island give way as it moves.
            Repel { id: repel; around: backgroundShape }

            MouseArea {
                anchors.fill: parent
                enabled: root.inputOpen
                onClicked: root.closeReminderInput()
            }

            // ================================================================
            // Centered Top-Anchored Card Container
            // Its size and its place ride on springs; see Reveal and ScoopV2
            // for how it comes out of the top edge.
            // ================================================================
            Item {
                id: cardContainer
                anchors.horizontalCenter: parent.horizontalCenter
                y: islandReveal.offset

                Reveal {
                    id: islandReveal
                    shown: !root.hideAll
                    travel: cardContainer.height
                }

                IslandHover {
                    id: cardHover
                    around: panelWindow
                    onHoveredChanged: {
                        if (panelWindow.island.hideAll) return
                        panelWindow.island.pointerOn = cardHover.hovered
                        if (cardHover.hovered) panelWindow.island.reminderOffered = true
                    }
                }

                // The content is padded by Theme.unit and keeps its size; the
                // flares on either side take rounding + borderWidth each, so the card
                // widens and narrows with the rounding instead.
                // The time, with room for the alarm beside it while it shows.
                readonly property real headerWidth: timeText.implicitWidth
                    + (root.showAlarmIcon ? Theme.titleSize + Theme.spacing : 0)
                // A long reminder wraps rather than stretching the island.
                readonly property real noticeMaxWidth: 420
                readonly property real noticeWidth: Math.min(noticeMaxWidth,
                    Math.max(noticeTitleText.implicitWidth, noticeBodyText.implicitWidth))

                width: widthSpring.value
                height: heightSpring.value

                Spring {
                    id: widthSpring
                    animated: islandReveal.value > 0
                    held: !islandReveal.shown
                    target: Math.max(cardContainer.headerWidth + Theme.unit + Theme.cornerRoom,
                            root.showNotice ? cardContainer.noticeWidth + Theme.unit * 2 : 0,
                            root.inputOpen ? root.inputWidth + Theme.unit * 2 : 0,
                            root.isExpanded
                                ? Math.max(cardContainer.headerWidth, dayText.implicitWidth, dateText.implicitWidth, ethiopianText.implicitWidth, pluginColumn.implicitWidth, upcomingColumn.implicitWidth) + Theme.unit * 2
                                : 0)
                        + 2 * (Theme.rounding + Theme.borderWidth)
                }

                // The width the columns under the time are laid out in: the
                // one the card is on its way to, not the one it has. Bound to
                // the card's own width they were laid out again at every
                // frame of its spring, and what is centred in them (the day,
                // the date) jumped a pixel to and fro until it settled. Even,
                // and centred without rounding, so they sit on the island's
                // middle, which does not move.
                readonly property real settledWidth: 2 * Math.round((widthSpring.target
                    - 2 * (Theme.rounding + Theme.borderWidth) - Theme.spacing * 4) / 2)

                readonly property real noticeHeight: root.showNotice ? noticeColumn.implicitHeight + Theme.spacing * 2 : 0
                readonly property real inputHeight: root.inputOpen ? inputColumn.implicitHeight + Theme.spacing * 2 : 0

                Spring {
                    id: heightSpring
                    animated: islandReveal.value > 0
                    held: !islandReveal.shown
                    target: summaryHeader.height
                        + cardContainer.noticeHeight
                        + cardContainer.inputHeight
                        + (root.isExpanded ? detailsColumn.implicitHeight + Theme.spacing * 2 : 0)
                        + (root.isExpanded || root.inputOpen || root.showNotice ? Theme.hemDepth : 0)
                        + Theme.borderWidth
                }

                // Unified single-vector background contour (position: topCenter)
                ScoopV2 {
                    id: backgroundShape
                    anchors.fill: parent
                    position: "topCenter"
                    color: Theme.bgc
                    radius: Theme.rounding
                    offset: islandReveal.swing
                }

                // Main Content Container
                Item {
                    id: background
                    anchors.fill: parent
                    anchors.leftMargin: Theme.rounding + Theme.borderWidth
                    anchors.rightMargin: Theme.rounding + Theme.borderWidth
                    anchors.bottomMargin: Theme.borderWidth + backgroundShape.hemRoom
                    clip: true
                    opacity: backgroundShape.contentOpacity

                    // Click to cycle between collapsed and expanded views with timer reset
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.inputOpen) return
                            // A reminder on show is put away by a click.
                            if (root.showNotice) {
                                root.clearNotice()
                                if (!root.isExpanded) root.hudVisible = false
                                return
                            }
                            root.isExpanded = !root.isExpanded
                            autoHideTimer.restart()
                            if (root.isExpanded) {
                                root.hudVisible = false
                            } else {
                                root.hudVisible = true
                            }
                        }
                    }

                    // ====================================================
                    // 1. SUMMARY (Time Header - Always Visible)
                    // ====================================================
                    Item {
                        id: summaryHeader
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        height: Theme.topIslandHeight - Theme.borderWidth

                        Text {
                            id: timeText
                            anchors.horizontalCenter: parent.horizontalCenter
                            // Off centre by half the alarm, so the pair is centred.
                            anchors.horizontalCenterOffset: root.showAlarmIcon ? (alarmIcon.size + Theme.spacing) / 2 : 0
                            // Not while the island is still to show its
                            // content: it comes out with the time in place.
                            Behavior on anchors.horizontalCenterOffset {
                                enabled: backgroundShape.contentOpacity > 0
                                NumberAnimation { duration: Theme.durationXl; easing.type: Easing.OutCubic }
                            }
                            // Centered above the whole border stroke, not just
                            // its outer half: the inner half reads as edge, not
                            // space, and centering on the full fill sat the time
                            // visibly low.
                            anchors.baseline: parent.verticalCenter
                            anchors.baselineOffset: Theme.titleCapHeight / 2 - Theme.borderWidth / 2
                            text: root.time
                            color: Theme.brand
                            font.family: Theme.displayFont
                            font.pixelSize: Theme.titleSize
                            font.weight: Theme.titleWeight
                            font.capitalization: Font.AllUppercase
                        }

                        // Phosphor's alarm, split into its body and its two
                        // bells so they can shake apart when it rings.
                        Item {
                            id: alarmIcon
                            readonly property int size: Theme.titleSize
                            width: size
                            height: size
                            anchors.right: timeText.left
                            anchors.rightMargin: Theme.spacing
                            // Level with the time's capitals; see timeText.
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: -Theme.borderWidth / 2
                            opacity: root.showAlarmIcon ? 1 : 0
                            visible: opacity > 0
                            Behavior on opacity { NumberAnimation { duration: Theme.durationMd; easing.type: Easing.OutCubic } }
                            // On the icon, not on the art the ringing scales.
                            scale: alarmMouse.pressed ? 0.9 : alarmMouse.containsMouse ? 1.15 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.durationXs } }

                            // Padded so the bells are not clipped as they swing.
                            Item {
                                id: alarmArt
                                readonly property real pad: alarmIcon.size / 3
                                anchors.centerIn: parent
                                width: alarmIcon.size + pad * 2
                                height: alarmIcon.size + pad * 2
                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    colorization: 1.0
                                    colorizationColor: Theme.brand
                                }

                                Image {
                                    x: alarmArt.pad
                                    y: alarmArt.pad
                                    width: alarmIcon.size
                                    height: alarmIcon.size
                                    sourceSize.width: alarmIcon.size * 2
                                    sourceSize.height: alarmIcon.size * 2
                                    source: Quickshell.shellPath("decorations/alarm-body.svg")
                                    // About the middle of the dial, not of the square.
                                    transform: Rotation {
                                        id: bodyTilt
                                        origin.x: alarmIcon.size / 2
                                        origin.y: alarmIcon.size * 136 / 256
                                    }
                                }

                                Image {
                                    x: alarmArt.pad
                                    y: alarmArt.pad
                                    width: alarmIcon.size
                                    height: alarmIcon.size
                                    sourceSize.width: alarmIcon.size * 2
                                    sourceSize.height: alarmIcon.size * 2
                                    source: Quickshell.shellPath("decorations/alarm-bells.svg")
                                    transform: [
                                        Rotation {
                                            id: bellTilt
                                            origin.x: alarmIcon.size / 2
                                            origin.y: alarmIcon.size * 136 / 256
                                        },
                                        Translate { id: bellHop }
                                    ]
                                }
                            }

                            // Ringing: the clock jumps, rocks on its feet and
                            // its bells rattle faster than it rocks, then a
                            // breath, and again. Each burst finishes before it
                            // stops, so the alarm always comes to rest upright.
                            SequentialAnimation {
                                running: root.ringing && panelWindow.visible
                                loops: Animation.Infinite
                                alwaysRunToEnd: true

                                ParallelAnimation {
                                    SequentialAnimation {
                                        NumberAnimation { target: alarmArt; property: "scale"; to: 1.25; duration: 110; easing.type: Easing.OutQuad }
                                        PauseAnimation { duration: 420 }
                                        NumberAnimation { target: alarmArt; property: "scale"; to: 1.0; duration: 240; easing.type: Easing.InOutQuad }
                                    }
                                    SequentialAnimation {
                                        NumberAnimation { target: bodyTilt; property: "angle"; to: -12; duration: 60 }
                                        NumberAnimation { target: bodyTilt; property: "angle"; to: 12; duration: 110 }
                                        NumberAnimation { target: bodyTilt; property: "angle"; to: -10; duration: 110 }
                                        NumberAnimation { target: bodyTilt; property: "angle"; to: 10; duration: 110 }
                                        NumberAnimation { target: bodyTilt; property: "angle"; to: -6; duration: 100 }
                                        NumberAnimation { target: bodyTilt; property: "angle"; to: 4; duration: 90 }
                                        NumberAnimation { target: bodyTilt; property: "angle"; to: 0; duration: 80; easing.type: Easing.OutQuad }
                                    }
                                    SequentialAnimation {
                                        SequentialAnimation {
                                            loops: 6
                                            NumberAnimation { target: bellTilt; property: "angle"; to: 16; duration: 50 }
                                            NumberAnimation { target: bellTilt; property: "angle"; to: -16; duration: 50 }
                                        }
                                        NumberAnimation { target: bellTilt; property: "angle"; to: 0; duration: 40 }
                                    }
                                    SequentialAnimation {
                                        loops: 6
                                        NumberAnimation { target: bellHop; property: "y"; to: -alarmIcon.size / 12; duration: 50 }
                                        NumberAnimation { target: bellHop; property: "y"; to: 0; duration: 50 }
                                    }
                                }
                                // A good breath between bursts, so it rings
                                // rather than buzzes: about one every 2.2s.
                                PauseAnimation { duration: 1500 }
                            }

                            // A notice: one small shake.
                            SequentialAnimation {
                                id: nudgeAnim
                                ParallelAnimation {
                                    SequentialAnimation {
                                        NumberAnimation { target: alarmArt; property: "scale"; to: 1.15; duration: 90; easing.type: Easing.OutQuad }
                                        NumberAnimation { target: alarmArt; property: "scale"; to: 1.0; duration: Theme.durationLg; easing.type: Easing.InOutQuad }
                                    }
                                    SequentialAnimation {
                                        NumberAnimation { target: bodyTilt; property: "angle"; to: -10; duration: 60 }
                                        NumberAnimation { target: bodyTilt; property: "angle"; to: 8; duration: 90 }
                                        NumberAnimation { target: bodyTilt; property: "angle"; to: -4; duration: 80 }
                                        NumberAnimation { target: bodyTilt; property: "angle"; to: 0; duration: 70; easing.type: Easing.OutQuad }
                                    }
                                }
                            }

                            Connections {
                                target: root
                                function onNudgeSerialChanged() { if (!root.ringing) nudgeAnim.restart() }
                            }
                        }

                        // A click on the alarm opens the reminder input. Not
                        // while it is open, and not while a reminder shows:
                        // that click, anywhere on the island, puts it away.
                        // It takes the header's whole height and the gaps
                        // beside the icon, which alone is a small thing to
                        // hit, and is no child of the icon, whose scale
                        // would move its edge under a pointer pressing it.
                        MouseArea {
                            id: alarmMouse
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: alarmIcon.horizontalCenter
                            width: alarmIcon.size + 2 * Theme.spacing
                            visible: alarmIcon.visible
                            enabled: !panelWindow.island.inputOpen && !panelWindow.island.showNotice
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panelWindow.island.openReminderInput()
                        }
                    }

                    // ====================================================
                    // 1b. REMINDER (beneath the time while one shows)
                    // ====================================================
                    ColumnLayout {
                        id: noticeColumn
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.alignWhenCentered: false
                        width: cardContainer.settledWidth
                        anchors.top: summaryHeader.bottom
                        spacing: Theme.spacing
                        visible: root.showNotice
                        opacity: root.showNotice ? 1 : 0

                        Behavior on opacity {
                            NumberAnimation { duration: Theme.durationMd; easing.type: Easing.OutCubic }
                        }

                        Divider {
                            Layout.fillWidth: true
                        }

                        Text {
                            id: noticeTitleText
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: root.noticeTitle
                            textFormat: Text.PlainText
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            color: Theme.lightForeground
                            font.family: Theme.displayFont
                            font.pixelSize: 11
                            font.weight: Theme.titleWeight
                            font.capitalization: Font.AllUppercase
                        }

                        // What the reminder says, in the time's colour when
                        // it is going off.
                        Text {
                            id: noticeBodyText
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: root.noticeBody
                            textFormat: Text.PlainText
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            color: root.ringing ? Theme.brand : Theme.foreground
                            // A ringing reminder's note is set in its own face (Theme.noteFont).
                            font.family: root.ringing ? Theme.noteFont : Theme.fontFamily
                            font.pixelSize: root.ringing ? Theme.titleSize : 13
                            font.weight: root.ringing ? Theme.titleWeight : Font.Normal
                        }
                    }

                    // ====================================================
                    // 1c. REMINDER INPUT (Super+Ctrl+R)
                    // ====================================================
                    ColumnLayout {
                        id: inputColumn
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.alignWhenCentered: false
                        width: cardContainer.settledWidth
                        anchors.top: summaryHeader.bottom
                        anchors.topMargin: cardContainer.noticeHeight
                        spacing: Theme.spacing
                        visible: root.inputOpen
                        opacity: root.inputOpen ? 1 : 0

                        Behavior on opacity {
                            NumberAnimation { duration: Theme.durationMd; easing.type: Easing.OutCubic }
                        }

                        Divider {
                            Layout.fillWidth: true
                        }

                        // What was wrong with the last try, or on the message
                        // step when the reminder is for, which is where a time
                        // typed without AM or PM shows which it was taken for.
                        // The first step has only its placeholder.
                        Text {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: root.inputError
                                || (root.inputStep === "message" ? root.inputWhenText : "")
                            textFormat: Text.PlainText
                            horizontalAlignment: Text.AlignHCenter
                            color: root.inputError ? Theme.urgent : Theme.lightForeground
                            font.family: Theme.displayFont
                            font.pixelSize: 11
                            font.weight: Theme.titleWeight
                            font.capitalization: Font.AllUppercase
                        }

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: reminderField.implicitHeight + Theme.spacing

                            TextInput {
                                id: reminderField
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                horizontalAlignment: TextInput.AlignHCenter
                                color: Theme.foreground
                                selectionColor: Theme.brandBgc
                                selectedTextColor: Theme.brightForeground
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                clip: true
                                selectByMouse: true
                                inputMethodHints: root.inputStep === "when" ? Qt.ImhNoPredictiveText : Qt.ImhNone
                                maximumLength: root.inputStep === "when" ? 24 : 200

                                onTextEdited: root.inputError = ""
                                onAccepted: root.submitReminderInput(text)
                                Keys.onEscapePressed: function (event) {
                                    if (text) text = ""
                                    else root.closeReminderInput()
                                    event.accepted = true
                                }

                                Text {
                                    anchors.fill: parent
                                    visible: !reminderField.text
                                    text: root.inputStep === "message" ? "Reminder message..." : "Minutes, or a time like 1:45 PM"
                                    horizontalAlignment: Text.AlignHCenter
                                    color: Theme.darkForeground
                                    font: reminderField.font
                                }

                                Connections {
                                    target: root
                                    function onInputSerialChanged() {
                                        reminderField.text = ""
                                        Qt.callLater(function () { reminderField.forceActiveFocus() })
                                    }
                                }
                            }
                        }
                    }

                    // ====================================================
                    // 2. DETAILS (Day & Date - Visible when expanded)
                    // ====================================================
                    ColumnLayout {
                        id: detailsColumn
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.alignWhenCentered: false
                        width: cardContainer.settledWidth
                        anchors.top: summaryHeader.bottom
                        anchors.topMargin: cardContainer.noticeHeight + cardContainer.inputHeight
                        spacing: Theme.spacing
                        visible: root.isExpanded
                        opacity: root.isExpanded ? 1 : 0

                        Behavior on opacity {
                            NumberAnimation { duration: Theme.durationMd; easing.type: Easing.OutCubic }
                        }

                        Divider {
                            Layout.fillWidth: true
                        }

                        // Day of the Week (Prominent in grey / lightForeground,
                        // a name of its own in the full foreground)
                        Text {
                            id: dayText
                            Layout.alignment: Qt.AlignHCenter
                            text: root.day
                            color: Skin.wolayttaDays ? Theme.foreground : Theme.lightForeground
                            font.family: Theme.displayFont
                            font.pixelSize: Theme.headlineSize
                            font.weight: Theme.titleWeight
                            font.capitalization: Font.AllUppercase
                        }

                        // Formatted Date (matched to the time)
                        Text {
                            id: dateText
                            Layout.alignment: Qt.AlignHCenter
                            text: root.date
                            color: Theme.brand
                            font.family: Theme.displayFont
                            font.pixelSize: Theme.titleSize
                            font.weight: Theme.titleWeight
                            font.capitalization: Font.AllUppercase
                        }

                        // The same day in the Ethiopian calendar.
                        Text {
                            id: ethiopianText
                            Layout.alignment: Qt.AlignHCenter
                            visible: Skin.ethiopianDate
                            text: root.ethiopianDate
                            color: Theme.orange
                            font.family: Theme.displayFont
                            font.pixelSize: Theme.readoutSize
                            font.weight: Theme.titleWeight
                            font.capitalization: Font.AllUppercase
                        }

                        // The plugins' parts, each under a divider. They
                        // are there only while the clock is open.
                        ColumnLayout {
                            id: pluginColumn
                            Layout.fillWidth: true
                            spacing: Theme.spacing
                            visible: Plugins.time.length > 0

                            Repeater {
                                model: panelWindow.island.isExpanded ? Plugins.time : []

                                delegate: ColumnLayout {
                                    id: pluginPart
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: Theme.spacing

                                    Divider {
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        Layout.preferredWidth: 260
                                        visible: pluginPart.modelData.trouble !== ""
                                        horizontalAlignment: Text.AlignHCenter
                                        wrapMode: Text.Wrap
                                        text: pluginPart.modelData.name + " does not work: nooxshell plugin check "
                                            + pluginPart.modelData.pluginId
                                        textFormat: Text.PlainText
                                        color: Theme.darkForeground
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                    }

                                    Item {
                                        Layout.alignment: Qt.AlignHCenter
                                        visible: pluginPart.modelData.trouble === ""
                                        implicitWidth: partLoader.width
                                        implicitHeight: partLoader.height

                                        // A click on it is not one on the
                                        // clock, which would close it.
                                        MouseArea { anchors.fill: parent }

                                        Loader {
                                            id: partLoader
                                            width: Math.min(320, implicitWidth)
                                            sourceComponent: pluginPart.modelData.trouble === "" && pluginPart.modelData.plugin
                                                ? pluginPart.modelData.plugin.content : null
                                        }
                                    }
                                }
                            }
                        }

                        // Pending reminders, soonest first.
                        Divider {
                            Layout.fillWidth: true
                            visible: Reminders.count > 0
                        }

                        ColumnLayout {
                            id: upcomingColumn
                            Layout.alignment: Qt.AlignHCenter
                            spacing: Theme.spacing / 2
                            visible: Reminders.count > 0

                            Repeater {
                                model: Reminders.pending

                                delegate: RowLayout {
                                    id: upcomingRow
                                    required property var modelData
                                    Layout.alignment: Qt.AlignHCenter
                                    spacing: Theme.spacing

                                    Text {
                                        text: upcomingRow.modelData.atTime
                                        textFormat: Text.PlainText
                                        color: Theme.foreground
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                    }

                                    Text {
                                        text: Reminders.remainingText(upcomingRow.modelData.at, clock.date.getTime())
                                        textFormat: Text.PlainText
                                        color: Theme.darkForeground
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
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
