import qs.services
import QtQuick
import QtQuick.Shapes

// The Wi-Fi island's glyph: Phosphor's bold wifi (a dot and three waves, in
// its round-capped line) redrawn for the screen's top-right corner, which it is
// anchored in. The dot sits in the corner and the waves open onto it. They
// are square only where they face the screen's edges: each ends in a short
// straight run level with the dot, and between the two runs it is a quarter
// circle, all three around one centre, so they stay evenly apart. Each of
// the four parts takes its own colour, weakest signal first, so the island
// can light them as signal bars.
//
// alert turns the glyph into an exclamation mark standing on its head: the
// dot is the mark's, a stem hangs under it down the glyph's right side, and
// the waves stop short of the stem.
Item {
    id: root

    property color dotColor: Theme.brand
    property color nearColor: Theme.brand
    property color midColor: Theme.brand
    property color farColor: Theme.brand

    property bool alert: false
    property color alertColor: Theme.yellow

    // Phosphor's bold weight: waves about two line widths apart. span is
    // from the dot to the outer wave: with the line and the dot that makes
    // the glyph 17 px across, the size of the shell's other icons (the
    // agents' robot, the toggles), which it used to stand a third taller
    // than. The line and the span are both an even number of pixels, so
    // that in a top island's inside, which is even too, the line is
    // centred on whole pixels and the straight runs stay sharp.
    readonly property real stroke: 2
    readonly property real span: 14
    readonly property real step: span / 3
    // A pixel wider than the line, as a round dot the line's own width
    // looks smaller than it.
    readonly property real dotRadius: (stroke + 1) / 2
    // The straight run at each end of a wave.
    readonly property real run: step / 2

    // How far in from both screen edges the dot is: what centres the glyph
    // in a top island's height.
    readonly property real clear: (Theme.topIslandHeight - Theme.borderWidth - span) / 2
    readonly property real dotX: width - clear
    readonly property real dotY: clear

    // The glyph's middle, measured down from its top, for a label to sit on.
    readonly property real centerLine: clear + span / 2

    implicitWidth: clear + span + stroke / 2
    implicitHeight: implicitWidth

    // As the mark's dot it is a pixel wider again, like a mark's dot over
    // its stem, and centred over the stem.
    readonly property real markRadius: dotRadius + 0.5
    // The space between the stem and the dot above it, and the waves
    // beside it: a line's width.
    readonly property real stemGap: stroke

    Rectangle {
        // Its extra pixel goes toward the corner, which also puts it on
        // whole pixels.
        x: root.alert ? root.dotX - root.markRadius : root.dotX - root.dotRadius + 0.5
        y: root.alert ? root.dotY - root.markRadius : root.dotY - root.dotRadius - 0.5
        width: (root.alert ? root.markRadius : root.dotRadius) * 2
        height: width
        radius: width / 2
        color: root.alert ? root.alertColor : root.dotColor
        Behavior on color { ColorAnimation { duration: Theme.durationSm } }
    }

    // The mark's stem, from under the dot to level with the outer wave.
    Rectangle {
        visible: root.alert
        x: root.dotX - root.stroke / 2
        y: root.dotY + root.markRadius + root.stemGap
        width: root.stroke
        height: root.dotY + root.span + root.stroke / 2 - y
        radius: root.stroke / 2
        color: root.alertColor
    }

    component Wave: ShapePath {
        id: wave
        // 1 is the wave next to the dot, 3 the outer one.
        property int ring: 1
        readonly property real reach: ring * root.step
        readonly property real bend: reach - root.run

        strokeWidth: root.stroke
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        Behavior on strokeColor { ColorAnimation { duration: Theme.durationSm } }

        // Down from level with the dot, round the bend, across to under it.
        startX: root.dotX - reach
        startY: root.dotY
        PathLine { x: wave.startX; y: root.dotY + root.run }
        PathArc {
            x: root.dotX - root.run
            y: root.dotY + wave.reach
            radiusX: wave.bend
            radiusY: wave.bend
            direction: PathArc.Counterclockwise
        }
        PathLine { x: root.dotX; y: root.dotY + wave.reach }
    }

    // The waves, cut off short of the stem when there is one.
    Item {
        width: root.alert ? root.dotX - root.stroke / 2 - root.stemGap : root.width
        height: root.height
        clip: root.alert

        Shape {
            width: root.width
            height: root.height
            preferredRendererType: Shape.CurveRenderer

            Wave { ring: 1; strokeColor: root.nearColor }
            Wave { ring: 2; strokeColor: root.midColor }
            Wave { ring: 3; strokeColor: root.farColor }
        }
    }
}
