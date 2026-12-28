import qs.services
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// The zooming grid the wallpaper and theme pickers share.
//
// The grid opens zoomed into the background on screen and pulls back to
// the cards; choosing a card zooms into it until it fills the screen, and
// the picker steps aside once the real background underneath matches it.
// Cancelling zooms back into the card the picker opened on, wherever the
// selection has moved since.
//
// A card shows its thumbnail in the grid. The image a zoom lands on is the
// card's still (or, for the card the picker opened on, its openStill),
// decoded at screen size so the hand-off is seamless. The theme picker
// uses this to zoom into the background a theme lands on rather than its
// preview.
//
// The picker owns the data and the side effects: it fills in the list on
// openRequested and calls present(), and on applyRequested it hands
// runApply() the command that applies the choice. Each item is
//   { name, label, thumbnail, still, openStill, path, isAnimated }
// where only thumbnail is required.
//
// The pointer selects the card it is on and never scrolls by doing so:
// scrolling to a hovered card slid the next one under the pointer, which
// selected that one, and the grid ran to its end. The ribbon moves for the
// pointer only at the screen's left and right edges, and for the wheel.
Scope {
    id: root

    property string namespace: "quickshell-grid-picker"
    // The picker's IPC target, "wallpaperPicker" or "themePicker". Both
    // answer the same functions, served by the handler below.
    required property string ipcTarget
    // The command that lists the picker's items, which the picker runs on
    // openRequested. The grid runs it as well, ahead of need (see Warming).
    property var scanCommand: []

    signal openRequested()
    signal applyRequested(var item, int index)

    // ---- Geometry ----
    property real monitorWidth: (Quickshell.screens && Quickshell.screens.length > 0 && Quickshell.screens[0].width > 0) ? Quickshell.screens[0].width : 1920
    property real monitorHeight: (Quickshell.screens && Quickshell.screens.length > 0 && Quickshell.screens[0].height > 0) ? Quickshell.screens[0].height : 1080

    // The grid is laid out for a 1920x1080 screen and scaled to fit the
    // one it is on, so it fills the same share of the screen whatever the
    // monitor's resolution or scale. A higher monitor scale shrinks the
    // logical screen, and fixed sizes would swell with it.
    readonly property real referenceWidth: 1920
    readonly property real referenceHeight: 1080
    readonly property real ui: Math.min(monitorWidth / referenceWidth, monitorHeight / referenceHeight)

    readonly property real cardWidth: 440 * ui
    readonly property real cardHeight: 248 * ui
    readonly property real colGap: 36 * ui
    readonly property real rowGap: 28 * ui
    readonly property real colStep: cardWidth + colGap
    readonly property real rowStep: cardHeight + rowGap
    readonly property real staggerY: (cardHeight + rowGap) / 2
    readonly property real baseY: 70 * ui
    readonly property real centerMargin: Math.max(0, (monitorWidth - (3 * cardWidth + 2 * colGap)) / 2)
    readonly property real cardRadius: 10 * ui

    readonly property int revealDuration: 300
    readonly property int applyDuration: 300
    readonly property int cancelDuration: 260

    // ---- State ----
    // closed     nothing on screen
    // loading    the picker is gathering its list
    // preparing  the list is in; waiting for the opening still and the
    //            card thumbnails to decode
    // revealing  zooming out of the background into the grid
    // browsing   the grid is interactive
    // applying   zooming into the chosen card while the picker applies it
    // dismissing zooming back into the card the picker opened on
    property string phase: "closed"
    readonly property bool shown: phase === "revealing" || phase === "browsing" || phase === "applying" || phase === "dismissing"
    // The window is mapped, empty and transparent, from the moment the
    // picker is asked to open: mapping a layer surface takes a few frames,
    // which would otherwise swallow the start of the reveal.
    readonly property bool mapped: phase !== "closed"
    readonly property bool busy: phase !== "closed" && phase !== "browsing"

    property var items: []
    property int selectedIndex: 0
    property int initialIndex: 0

    // The card the camera zooms into, and the image it lands on. During a
    // cancel this is the card the picker opened on, not the selected one.
    property int focusIndex: 0
    property string focusStill: ""

    // 0 = grid, 1 = the focus card fills the screen.
    property real zoomProgress: 0.0
    property real cameraScale: 1.0
    property real targetTx: 0.0
    property real targetTy: 0.0

    // scrollX is where the ribbon is and scrollGoal where it is going: a
    // step (a key, a wheel notch) glides there, while the pointer's own
    // scrolling (a touchpad, the screen's edges) sets both at once.
    property real scrollX: 0.0
    property real scrollGoal: 0.0
    property bool scrollGlides: true
    readonly property real maxScroll: items.length > 0 ? scrollFor(items.length - 1) : 0
    Behavior on scrollX {
        enabled: root.phase === "browsing" && root.scrollGlides
        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
    }

    // Where the pointer is in the window, x below 0 while it is elsewhere.
    // It steers (selects, and scrolls at the edges) only once it has moved
    // since the grid opened or a key was last used: the grid opens around a
    // pointer that is standing still, and a key must not have its
    // selection taken back by a pointer that happens to rest on a card.
    property point pointer: Qt.point(-1, -1)
    property bool pointerArmed: false
    property point pointerOrigin: Qt.point(-1, -1)

    // The strip at each side of the screen where the pointer pulls the
    // ribbon along, as wide as the part of a card that shows there, and
    // how hard it pulls: 0 at the strip's inner edge, 1 at the screen's.
    readonly property real edgeZone: Math.min(240 * ui, monitorWidth / 4)
    readonly property real edgeSpeed: 2200 * ui
    readonly property real edgePull: {
        if (phase !== "browsing" || !pointerArmed || pointer.x < 0 || edgeZone <= 0) return 0
        if (pointer.x < edgeZone) return scrollX > 0 ? pointer.x / edgeZone - 1 : 0
        if (pointer.x > monitorWidth - edgeZone) return scrollX < maxScroll ? 1 - (monitorWidth - pointer.x) / edgeZone : 0
        return 0
    }

    function disarmPointer() {
        pointerArmed = false
        pointerOrigin = pointer
    }

    function pointerAt(x, y) {
        pointer = Qt.point(x, y)
        if (!pointerArmed) {
            if (pointerOrigin.x < 0) {
                pointerOrigin = pointer
                return
            }
            if (Math.abs(x - pointerOrigin.x) + Math.abs(y - pointerOrigin.y) <= 4) return
            pointerArmed = true
        }
        selectUnderPointer(scrollX)
    }

    function pointerLeft() {
        pointer = Qt.point(-1, -1)
    }

    // The card at a point of the window with the ribbon at the given
    // scroll, or -1 between cards.
    function cardAt(x, y, scroll) {
        const rx = x + scroll - centerMargin
        if (rx < 0) return -1
        const col = Math.floor(rx / colStep)
        if (rx - col * colStep > cardWidth) return -1
        const ry = y - baseY - (col % 2 === 1 ? staggerY : 0)
        if (ry < 0) return -1
        const row = Math.floor(ry / rowStep)
        if (row > 2 || ry - row * rowStep > cardHeight) return -1
        const index = col * 3 + row
        return index < items.length ? index : -1
    }

    function selectUnderPointer(scroll) {
        if (phase !== "browsing" || pointer.x < 0) return
        const index = cardAt(pointer.x, pointer.y, scroll)
        if (index >= 0) selectedIndex = index
    }

    function scrollTo(x, glide) {
        const goal = Math.max(0, Math.min(maxScroll, x))
        scrollGlides = glide
        scrollGoal = goal
        scrollX = goal
        scrollGlides = true
    }

    // A wheel notch is a column, glided to; a touchpad moves the ribbon by
    // what the fingers moved. Either way the selection goes to the card
    // that ends up under the pointer.
    function wheelScrolled(pixel, angle) {
        if (phase !== "browsing") return
        const fine = pixel.x !== 0 || pixel.y !== 0
        const delta = fine
            ? (Math.abs(pixel.x) > Math.abs(pixel.y) ? pixel.x : pixel.y)
            : (Math.abs(angle.x) > Math.abs(angle.y) ? angle.x : angle.y) / 120 * colStep
        if (delta === 0) return
        scrollTo((fine ? scrollX : scrollGoal) - delta, !fine)
        pointerArmed = true
        selectUnderPointer(scrollGoal)
    }

    FrameAnimation {
        running: root.edgePull !== 0
        onTriggered: {
            const pull = root.edgePull
            // Eased in, so the inner part of the strip only creeps.
            root.scrollTo(root.scrollX + pull * Math.abs(pull) * root.edgeSpeed * Math.min(frameTime, 0.05), false)
            root.selectUnderPointer(root.scrollX)
        }
    }

    property bool focusReady: false
    property int thumbsPending: 0

    property bool zoomDone: false
    property bool applyDone: false
    property int settleMs: 0

    readonly property var selectedItem: (items && selectedIndex >= 0 && selectedIndex < items.length) ? items[selectedIndex] : null
    readonly property string selectedName: selectedItem ? (selectedItem.label || selectedItem.name || "") : ""

    function fileUrl(path) {
        if (!path) return ""
        return path.indexOf("file://") === 0 ? path : "file://" + path
    }

    // ---- Layout math ----
    function cardX(index) {
        return centerMargin + Math.floor(index / 3) * colStep
    }

    function cardY(index) {
        var col = Math.floor(index / 3)
        return baseY + (col % 2 === 1 ? staggerY : 0) + (index % 3) * rowStep
    }

    function scrollFor(index) {
        var col = Math.floor(index / 3)
        return col > 1 ? (col - 1) * colStep : 0
    }

    // Whether any of a card shows at the current scroll.
    function inView(index) {
        const x = cardX(index) - scrollX
        return x < monitorWidth && x + cardWidth > 0
    }

    // Whether a card loads its thumbnail yet. Qt decodes one picture at a
    // time, so they go in the order the opening needs them: the still it
    // opens out of, then the cards in view, and the rest once the grid is
    // on its way.
    function wants(index) {
        return phase !== "preparing" || (focusReady && inView(index))
    }

    // Points the camera at a card as it sits on screen at the current scroll.
    function aimCamera(index) {
        if (!items || index < 0 || index >= items.length) {
            cameraScale = 1.0
            targetTx = 0.0
            targetTy = 0.0
            return
        }
        var px = cardX(index) - scrollX + cardWidth / 2
        var py = cardY(index) + cardHeight / 2
        // Cover the screen: the card is a hair wider than 16:9.
        var scale = Math.max(monitorWidth / cardWidth, monitorHeight / cardHeight)
        cameraScale = scale
        targetTx = monitorWidth / 2 - px * scale
        targetTy = monitorHeight / 2 - py * scale
    }

    // ---- Navigation ----
    // A key takes the selection from the pointer and brings its card back
    // to the middle, wherever the pointer had scrolled to.
    function moveVertical(dir) {
        if (phase !== "browsing" || !items.length) return
        var row = selectedIndex % 3 + dir
        var next = Math.floor(selectedIndex / 3) * 3 + row
        if (row >= 0 && row <= 2 && next < items.length) selectedIndex = next
        disarmPointer()
        scrollTo(scrollFor(selectedIndex), true)
    }

    function moveHorizontal(dir) {
        if (phase !== "browsing" || !items.length) return
        var col = Math.floor(selectedIndex / 3) + dir
        if (col >= 0 && col < Math.ceil(items.length / 3))
            selectedIndex = Math.min(col * 3 + selectedIndex % 3, items.length - 1)
        disarmPointer()
        scrollTo(scrollFor(selectedIndex), true)
    }

    // ---- Flow ----
    function open() {
        if (phase !== "closed") return
        phase = "loading"
        loadTimeout.restart()
        openRequested()
    }

    function toggle() {
        if (phase === "browsing") cancel()
        else if (phase === "closed") open()
    }

    // Called by the picker with its list and the card for what is on
    // screen now. The grid appears once that card's still has decoded, so
    // the first frame matches the desktop under it, and the thumbnails of
    // the cards in view with it, so they do not pull back empty. The cards
    // out of view load once the grid is on its way, and hold nothing up.
    function present(list, currentIndex) {
        if (phase !== "loading") return
        loadTimeout.stop()
        if (!list || list.length === 0) {
            phase = "closed"
            return
        }
        var idx = Math.max(0, Math.min(currentIndex, list.length - 1))
        zoomAnim.stop()
        // Everything the cards read is set before the cards exist: a
        // thumbnail still in the image cache reports ready as it is created.
        phase = "preparing"
        pointerArmed = false
        pointer = Qt.point(-1, -1)
        pointerOrigin = Qt.point(-1, -1)
        zoomProgress = 1.0
        selectedIndex = idx
        initialIndex = idx
        focusIndex = idx
        focusStill = list[idx].openStill || list[idx].still || ""
        focusReady = !focusStill
        scrollX = scrollFor(idx)
        scrollGoal = scrollX
        var inSight = 0
        for (let i = 0; i < list.length; ++i) {
            if (inView(i)) inSight++
        }
        thumbsPending = inSight
        items = list
        aimCamera(idx)
        prepareTimeout.restart()
        maybeReveal()
    }

    function focusStillReady() {
        focusReady = true
        maybeReveal()
    }

    function thumbSettled() {
        thumbsPending = Math.max(0, thumbsPending - 1)
        maybeReveal()
    }

    function maybeReveal() {
        if (phase === "preparing" && focusReady && thumbsPending === 0) beginReveal()
    }

    function beginReveal() {
        prepareTimeout.stop()
        phase = "revealing"
        runZoom(0.0, revealDuration, Easing.OutCubic)
    }

    function applySelected() {
        if (phase !== "browsing" || !selectedItem) return
        focusIndex = selectedIndex
        focusStill = selectedItem.still || ""
        aimCamera(selectedIndex)
        zoomDone = false
        applyDone = false
        phase = "applying"
        applyRequested(selectedItem, selectedIndex)
        runZoom(1.0, applyDuration, Easing.InOutCubic)
    }

    // Called by the picker once the choice is on screen underneath. settle
    // is how long the background still needs to draw, in ms.
    function applyFinished(settle) {
        if (phase !== "applying") return
        settleMs = settle === undefined ? 180 : settle
        applyDone = true
        maybeClose()
    }

    function cancel() {
        if (phase !== "browsing") return
        focusIndex = initialIndex
        var item = items[initialIndex]
        focusStill = item ? (item.openStill || item.still || "") : ""
        aimCamera(initialIndex)
        phase = "dismissing"
        runZoom(1.0, cancelDuration, Easing.InOutCubic)
    }

    // The picker could not apply the choice, so the old background is still
    // underneath and landing on the chosen card would end on a jump back.
    // Pull out to the grid instead, with the choice still selected.
    function applyFailed() {
        if (phase !== "applying") return
        settleTimer.stop()
        zoomDone = false
        applyDone = false
        phase = "revealing"
        runZoom(0.0, revealDuration, Easing.OutCubic)
    }

    // Escape outside browsing: there is no grid to zoom back from yet
    // (loading, preparing) or a zoom is already under way. The window holds
    // the keyboard from the moment it maps, so Escape has to work in every
    // phase; an apply in flight still finishes underneath.
    function abort() {
        if (phase === "browsing") cancel()
        else if (phase !== "closed") close()
    }

    function maybeClose() {
        if (phase === "applying" && zoomDone && applyDone) settleTimer.restart()
    }

    // Dropping the list and the still on close lets every card's thumbnail
    // and the screen-size still go; kept, they stayed decoded between opens.
    // The window is already unmapped, so nothing on screen changes, and the
    // next open fills both in again.
    function close() {
        settleTimer.stop()
        prepareTimeout.stop()
        loadTimeout.stop()
        zoomAnim.stop()
        phase = "closed"
        zoomDone = false
        applyDone = false
        items = []
        focusStill = ""
    }

    function runZoom(to, duration, easing) {
        zoomAnim.stop()
        zoomAnim.from = zoomProgress
        zoomAnim.to = to
        zoomAnim.duration = duration
        zoomAnim.easing.type = easing
        zoomAnim.start()
    }

    NumberAnimation {
        id: zoomAnim
        target: root
        property: "zoomProgress"
        onFinished: {
            if (root.phase === "revealing") {
                root.phase = "browsing"
            } else if (root.phase === "applying") {
                root.zoomDone = true
                root.maybeClose()
            } else if (root.phase === "dismissing") {
                root.close()
            }
        }
    }

    // An image that never decodes must not keep the picker from opening.
    // The cards in view are card-size copies and the still is one picture,
    // so this is only met by a scan that could not make the copies.
    Timer {
        id: prepareTimeout
        interval: 400
        onTriggered: if (root.phase === "preparing") root.beginReveal()
    }

    // A scan that never answers must not leave an empty window holding the
    // keyboard. The first scan can build thumbnails, so this is generous.
    Timer {
        id: loadTimeout
        interval: 30000
        onTriggered: if (root.phase === "loading") root.close()
    }

    Timer {
        id: settleTimer
        interval: root.settleMs
        onTriggered: root.close()
    }

    // ---- Warming ----
    // A scan leaves behind the card-size copies and intro frames it found
    // missing, so one runs shortly after the shell starts and after each
    // theme change, and an open has nothing to make. One shot each time:
    // nothing here runs while the theme stays as it is.
    Process {
        id: warmProc
        // Read and dropped: with nothing reading, the scan dies on its
        // first line.
        stdout: StdioCollector {}
    }

    Timer {
        id: warmTimer
        interval: 6000
        running: true
        onTriggered: {
            // An open picker has just scanned; look again when it is gone.
            if (root.phase !== "closed" || warmProc.running) {
                warmTimer.restart()
            } else if (root.scanCommand.length > 0) {
                warmProc.command = root.scanCommand
                warmProc.running = true
            }
        }
    }

    Connections {
        target: Theme
        function onRevisionChanged() { warmTimer.restart() }
    }

    // ---- Apply and IPC ----
    // Run on applyRequested with the picker's apply script.
    function runApply(command) {
        applyProc.command = command
        applyProc.running = true
    }

    Process {
        id: applyProc
        stdout: StdioCollector { id: applyOut; waitForEnd: true }
        // An intro is already moving when the script returns, so the grid
        // steps aside at once; a still needs a moment to draw. A failure
        // leaves the old background, so the grid pulls back out instead.
        onExited: function(exitCode) {
            if (exitCode !== 0) root.applyFailed()
            else root.applyFinished(String(applyOut.text || "").indexOf("INTRO") !== -1 ? 0 : 180)
        }
    }

    // Every call names root: a bare toggle() here is the handler's own.
    IpcHandler {
        target: root.ipcTarget
        function toggle(): string { root.toggle(); return "ok" }
        function open(): string { root.open(); return "ok" }
        function close(): string { root.cancel(); return "ok" }
        function moveRight(): string { root.moveHorizontal(1); return "ok" }
        function moveLeft(): string { root.moveHorizontal(-1); return "ok" }
        function moveUp(): string { root.moveVertical(-1); return "ok" }
        function moveDown(): string { root.moveVertical(1); return "ok" }
        function select(): string { root.applySelected(); return "ok" }
        function getSelected(): string { return root.selectedName }
        function getPhase(): string { return root.phase }
        function refresh(): string { return "ok" }
        function ping(): string { return "ok" }
    }

    // ---- Window ----
    BarVariants {
        PanelWindow {
            id: panel
            required property var modelData

            screen: panel.modelData.screen
            visible: root.mapped
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.namespace: root.namespace
            WlrLayershell.layer: Theme.islandLayer
            WlrLayershell.keyboardFocus: root.mapped ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            // Clicks pass through until the grid is on screen.
            mask: root.shown ? null : emptyRegion

            Region { id: emptyRegion }

            onWidthChanged: if (width > 0) root.monitorWidth = width
            onHeightChanged: if (height > 0) root.monitorHeight = height

            Rectangle {
                anchors.fill: parent
                color: "#000000"
                visible: root.shown

                // The floor under the cards: a click on it cancels, and
                // it is where the pointer and the wheel are read for the
                // whole grid. The cards take neither, so nothing depends
                // on which card Qt thinks the pointer has entered.
                MouseArea {
                    id: floor
                    readonly property var grid: root
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: floor.grid.cancel()
                    onPositionChanged: function(mouse) { floor.grid.pointerAt(mouse.x, mouse.y) }
                    onContainsMouseChanged: if (!floor.containsMouse) floor.grid.pointerLeft()
                    onWheel: function(wheel) { floor.grid.wheelScrolled(wheel.pixelDelta, wheel.angleDelta) }
                }
            }

            Item {
                id: keyFilter
                anchors.fill: parent
                focus: true

                Component.onCompleted: forceActiveFocus()

                Connections {
                    target: root
                    function onPhaseChanged() {
                        if (root.shown) keyFilter.forceActiveFocus()
                    }
                }

                Keys.priority: Keys.BeforeItem
                Keys.onPressed: function(event) {
                    event.accepted = true
                    if (event.key === Qt.Key_Escape) {
                        root.abort()
                        return
                    }
                    if (root.phase !== "browsing") return
                    switch (event.key) {
                    case Qt.Key_Return:
                    case Qt.Key_Enter:
                    case Qt.Key_Space: root.applySelected(); break
                    case Qt.Key_Down: root.moveVertical(1); break
                    case Qt.Key_Up: root.moveVertical(-1); break
                    case Qt.Key_Right: root.moveHorizontal(1); break
                    case Qt.Key_Left: root.moveHorizontal(-1); break
                    default: event.accepted = false
                    }
                }
            }

            // The camera: scales and moves the ribbon so the focus card
            // fills the screen at zoomProgress 1.
            Item {
                id: camera
                anchors.fill: parent
                // Laid out and decoding while preparing, but not drawn.
                opacity: root.shown ? 1 : 0

                transform: [
                    Scale {
                        xScale: 1.0 + (root.cameraScale - 1.0) * root.zoomProgress
                        yScale: 1.0 + (root.cameraScale - 1.0) * root.zoomProgress
                    },
                    Translate {
                        x: root.targetTx * root.zoomProgress
                        y: root.targetTy * root.zoomProgress
                    }
                ]

                Item {
                    id: ribbon
                    x: -root.scrollX
                    width: parent.width
                    height: parent.height

                    Repeater {
                        model: root.items

                        delegate: Item {
                            id: card
                            required property int index
                            required property var modelData

                            readonly property bool isSelected: index === root.selectedIndex
                            readonly property bool isFocus: index === root.focusIndex
                            readonly property bool isAnimated: !!(modelData && modelData.isAnimated)
                            // While zoomed, only the focus card is drawn at
                            // screen size; the rest fade out of the way.
                            readonly property bool zoomed: isFocus && root.zoomProgress > 0
                            readonly property bool wanted: root.wants(index)

                            x: root.cardX(index)
                            y: root.cardY(index)
                            width: root.cardWidth
                            height: root.cardHeight
                            z: isFocus ? 20 : (isSelected ? 10 : 1)
                            opacity: (isFocus || root.zoomProgress === 0) ? 1.0 : Math.max(0.0, 1.0 - root.zoomProgress * 2.5)
                            visible: opacity > 0

                            readonly property real radius: root.cardRadius * (1.0 - (isFocus ? root.zoomProgress : 0))

                            Plate {
                                id: mask
                                anchors.fill: parent
                                radius: card.radius
                                // Stepped, the corner cuts in about as far as the
                                // round one does.
                                notch: Math.round(card.radius * 0.6)
                                steps: 2
                                color: "black"
                                visible: false
                                layer.enabled: true
                            }

                            Item {
                                id: imageLayer
                                anchors.fill: parent
                                layer.enabled: true
                                layer.smooth: true
                                // Rendered at its on-screen size while zoomed,
                                // or the still would be drawn at card size and
                                // blown up.
                                layer.textureSize: card.zoomed
                                    ? Qt.size(Math.ceil(card.width * root.cameraScale), Math.ceil(card.height * root.cameraScale))
                                    : Qt.size(0, 0)
                                layer.effect: MultiEffect {
                                    maskEnabled: true
                                    maskSource: mask
                                    maskThresholdMin: 0.5
                                    maskSpreadAtMin: 1.0
                                }

                                // Behind a thumbnail that has not decoded yet.
                                Rectangle {
                                    anchors.fill: parent
                                    color: Theme.surface
                                }

                                Image {
                                    anchors.fill: parent
                                    fillMode: Image.PreserveAspectCrop
                                    source: card.wanted && card.modelData ? root.fileUrl(card.modelData.thumbnail || card.modelData.path) : ""
                                    asynchronous: true
                                    sourceSize: Qt.size(880, 496)
                                    property bool counted: false
                                    onStatusChanged: {
                                        if (!counted && (status === Image.Ready || status === Image.Error)) {
                                            counted = true
                                            root.thumbSettled()
                                        }
                                    }
                                    visible: !(card.isAnimated && card.isSelected && root.phase === "browsing")
                                }

                                AnimatedImage {
                                    anchors.fill: parent
                                    fillMode: Image.PreserveAspectCrop
                                    source: card.isAnimated && card.isSelected ? root.fileUrl(card.modelData.path) : ""
                                    asynchronous: true
                                    playing: root.phase === "browsing"
                                    visible: card.isAnimated && card.isSelected && root.phase === "browsing"
                                }

                                // The still the zoom lands on, faded in as the
                                // card grows, so the zoom carries the card's
                                // thumbnail into the real background.
                                Image {
                                    id: still
                                    anchors.fill: parent
                                    fillMode: Image.PreserveAspectCrop
                                    source: card.isFocus ? root.fileUrl(root.focusStill) : ""
                                    asynchronous: true
                                    cache: false
                                    sourceSize: Qt.size(root.monitorWidth, root.monitorHeight)
                                    opacity: Math.min(1.0, root.zoomProgress * 1.6)
                                    visible: status === Image.Ready && opacity > 0

                                    onStatusChanged: {
                                        if (card.isFocus && status !== Image.Loading && status !== Image.Null)
                                            root.focusStillReady()
                                    }
                                }
                            }

                            Plate {
                                anchors.fill: parent
                                radius: card.radius
                                notch: mask.notch
                                steps: mask.steps
                                color: "transparent"
                                border.width: (card.isSelected ? (Skin.threaded ? 4 : 3) : 1) * root.ui * (card.isFocus ? 1.0 - root.zoomProgress : 1.0)
                                border.color: card.isSelected ? Theme.accent : Theme.cardEdge
                                visible: border.width > 0.01
                            }

                            // No hover here: the floor reads the pointer.
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.phase !== "browsing") return
                                    root.selectedIndex = card.index
                                    root.applySelected()
                                }
                            }
                        }
                    }
                }
            }

            Text {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 26 * root.ui
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.selectedName.toUpperCase()
                font.family: Theme.displayFont
                font.pixelSize: Math.max(1, Math.round(13 * root.ui))
                font.bold: true
                font.letterSpacing: 2 * root.ui
                color: Theme.fgc
                opacity: Math.max(0.0, (1.0 - root.zoomProgress) * 0.75)
                visible: opacity > 0.01 && root.selectedName.length > 0
            }
        }
    }
}
