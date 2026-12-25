pragma ComponentBehavior: Bound
import QtQuick
import "../models/HorseRun.js" as Rules
import "../models/HooxSprites.js" as Sprites

// Hoox's run, along the edge under him: the course, the keys and the
// pointer. The score is an island of its own, islands/HooxScore.qml. The rules are models/HorseRun.js; Hoox himself is drawn where
// he always is, by islands/Hoox.qml, which takes `along`, `lift` and `gait`
// from here and loads this only for as long as there is a run.
//
// A frame of it moves one item, the course, with all that stands on it. What
// comes takes one of a fixed number of places and gives it back once it is
// behind him, so nothing is made or destroyed on the way.
Item {
    id: root

    // One art pixel, and the screen's own to one of the window's.
    property real pixel: 1
    property real dpr: 1
    // How wide the screen is: known from the start, as the window is not.
    required property real wide
    // The point he starts from, in the window, and how far up the screen from
    // there he may come.
    property real room: 0
    property real footX: 0
    property real footY: 0
    // Where the pictures are, as a URL that ends in a slash.
    property url pictures
    property bool running: false
    // Off, it sinks into the edge and fades.
    property bool shown: true

    // How far up the screen he is and how far off the ground, in art pixels,
    // and what he does there: a pose of models/HooxSprites.js.
    property real along: 0
    property real lift: 0
    property string gait: "gallop"
    property int points: 0

    signal crashed()
    // A carrot, or another hundred.
    signal cheered()
    // The keys went to somebody else.
    signal lost()
    // Before it and once it is over, for as long as the keys come here:
    // Space, for getting on with it, and any key that is not one of the run's.
    signal again()
    signal enough()

    property var run: null
    property bool duck: false
    // The arrows that are down: the later one counts.
    property bool reined: false
    property bool spurred: false
    property int go: 0
    property int wing: 0

    Component.onCompleted: {
        const run = Rules.create(root.footX / root.pixel, (root.wide - root.footX) / root.pixel, root.room / root.pixel, null)
        run.onSpawn = root.place
        run.onGone = root.unplace
        run.onEvent = root.happened
        root.run = run
        root.held = root.active
        root.forceActiveFocus()
        up.start()
    }

    // ------------------------------------------------------------------
    // The course
    // ------------------------------------------------------------------
    property var free: []
    property var birds: []

    function place(thing) {
        if (root.free.length === 0) return
        thing.slot = root.free.pop()
        thing.slot.show(thing)
        if (thing.kind === "bird") root.birds.push(thing)
    }

    function unplace(thing) {
        if (!thing.slot) return
        thing.slot.name = ""
        root.free.push(thing.slot)
        thing.slot = null
        const at = root.birds.indexOf(thing)
        if (at >= 0) root.birds.splice(at, 1)
    }

    // To a whole pixel of the screen, or the art would shimmer.
    function snap(length) {
        return Math.round(length * root.pixel * root.dpr) / root.dpr
    }

    property real rise: 0
    NumberAnimation {
        id: up
        target: root
        property: "rise"
        to: 1
        duration: 350
        easing.type: Easing.OutCubic
    }
    onShownChanged: if (!root.shown) {
        up.to = 0
        up.restart()
    }

    Item {
        id: course
        y: root.footY + (1 - root.rise) * 22 * root.pixel
        opacity: root.rise

        // The ground, one picture over and over, which goes back by its own
        // length each time it has gone that far.
        Item {
            id: track
            scale: root.pixel
            transformOrigin: Item.TopLeft
            y: -Sprites.props.track.h * root.pixel
            Image {
                width: Math.ceil(root.wide / root.pixel) + Sprites.props.track.w
                height: Sprites.props.track.h
                source: root.pictures + "prop-track.png"
                fillMode: Image.TileHorizontally
                horizontalAlignment: Image.AlignLeft
                asynchronous: false
                smooth: false
            }
        }

        Item {
            id: way
            x: root.footX

            Repeater {
                // More than there can be on a course this long at once: see
                // `gap` in the rules, and a carrot to every other thing.
                model: Math.ceil(root.wide / root.pixel / 90) + 6

                HorseStrip {
                    id: slot
                    property string name: ""

                    function show(thing) {
                        slot.name = thing.kind === "fence" ? thing.size + thing.n : thing.kind
                        // Its picture has a dark edge, a pixel wide, around it.
                        const high = thing.kind === "bird" ? Rules.bird.at[thing.at] + Rules.bird.h
                            : thing.kind === "carrot" ? thing.y + Rules.carrot.h : Rules.fences[thing.size].h
                        slot.x = root.snap(thing.x - 1)
                        slot.y = -(high + 1) * root.pixel
                    }

                    visible: slot.name !== ""
                    cut: Sprites.props[slot.name] || null
                    unit: root.pixel
                    at: slot.name === "bird" ? root.wing : 0
                    picture: slot.name !== "" ? root.pictures + "prop-" + slot.name + ".png" : ""
                    Component.onCompleted: root.free.push(slot)
                }
            }
        }
    }

    // ------------------------------------------------------------------
    // A frame
    // ------------------------------------------------------------------
    FrameAnimation {
        running: root.running && root.run !== null
        onTriggered: root.advance(Math.min(frameTime, 0.05))
    }

    function advance(dt) {
        const run = root.run
        // In steps short enough not to go through anything, as long as the
        // frame: steps of a fixed length would stutter against the screen's.
        const steps = Math.max(1, Math.ceil(dt * 100))
        for (let i = 0; i < steps && !run.over; i++) Rules.step(run, dt / steps, root.duck, root.go)

        // What the screen has gone by, which is less than he has as he moves
        // up it.
        const gone = run.dist - run.place
        way.x = root.footX - root.snap(gone)
        track.x = -root.snap(gone % Sprites.props.track.w)
        for (let i = 0; i < root.birds.length; i++) {
            const b = root.birds[i]
            b.slot.x = root.snap(run.dist + Rules.away(run, b) - 1)
        }
        root.wing = Math.floor(run.time * 6) % 2
        root.points = Rules.score(run)
        root.along = run.place
        root.lift = run.h
        if (!run.over) root.gait = run.h > 0 ? (run.vy > 0 ? "rise" : "fall") : root.duck ? "duck" : "gallop"
        if (run.over) root.crashed()
    }

    function happened(what) {
        if (what === "hundred" || what === "munch") root.cheered()
    }

    // ------------------------------------------------------------------
    // The keys and the pointer
    // ------------------------------------------------------------------
    focus: true

    onRunningChanged: if (root.running) {
        root.keyed = root.active
        // They went while he was still in the air.
        if (root.held && !root.active) root.lost()
    } else {
        root.duck = false
        root.go = 0
        root.keyed = false
        if (root.run) Rules.release(root.run)
    }

    // Once he has had the keys and they are gone, something else has come up
    // that wants them: the menu, the lock screen.
    readonly property bool active: Window.active
    property bool keyed: false
    property bool held: false
    onActiveChanged: {
        if (root.active) root.held = true
        if (root.active) root.keyed = root.running
        else if (root.keyed) root.lost()
        else if (!root.running) root.enough()
    }

    Keys.onPressed: function (event) {
        event.accepted = true
        if (event.isAutoRepeat) return
        // An arrow held before he is down on the ground counts once he is.
        switch (event.key) {
            case Qt.Key_Right: case Qt.Key_D: root.spurred = true; root.go = 1; break
            case Qt.Key_Left: case Qt.Key_A: root.reined = true; root.go = -1; break
        }
        if (!root.running) {
            if (event.key === Qt.Key_Space || event.key === Qt.Key_Up) root.again()
            else if (event.key !== Qt.Key_Down && event.key !== Qt.Key_Left && event.key !== Qt.Key_Right) root.enough()
            return
        }
        switch (event.key) {
            case Qt.Key_Space: case Qt.Key_Up: case Qt.Key_W: Rules.press(root.run); break
            case Qt.Key_Down: case Qt.Key_S: root.duck = true; break
        }
    }
    Keys.onReleased: function (event) {
        event.accepted = true
        if (event.isAutoRepeat) return
        switch (event.key) {
            case Qt.Key_Space: case Qt.Key_Up: case Qt.Key_W: Rules.release(root.run); break
            case Qt.Key_Down: case Qt.Key_S: root.duck = false; break
            case Qt.Key_Right: case Qt.Key_D: root.spurred = false; root.go = root.reined ? -1 : 0; break
            case Qt.Key_Left: case Qt.Key_A: root.reined = false; root.go = root.spurred ? 1 : 0; break
        }
    }

    // The left button jumps and the right one ducks. As he runs the band is
    // his (see its mask), so a click meant for him goes to no window.
    MouseArea {
        anchors.fill: parent
        enabled: root.running
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: function (mouse) {
            if (mouse.button === Qt.RightButton) root.duck = true
            else Rules.press(root.run)
        }
        onReleased: function (mouse) {
            if (mouse.button === Qt.RightButton) root.duck = false
            else Rules.release(root.run)
        }
    }
}
