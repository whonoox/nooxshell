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
Item {
    id: root

    property color dotColor: Theme.brand
    property color nearColor: Theme.brand
    property color midColor: Theme.brand
    property color farColor: Theme.brand

    // Phosphor's bold weight: waves two line widths apart. span is from
    // the dot to the outer wave. The line is an odd number of pixels wide
    // and centred on half pixels, so the straight runs stay sharp.
    readonly property real stroke: 3
    readonly property real span: Theme.unit - 2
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

    Rectangle {
        // Its extra pixel goes toward the corner, which also puts it on
        // whole pixels.
        x: root.dotX - root.dotRadius + 0.5
        y: root.dotY - root.dotRadius - 0.5
        width: root.dotRadius * 2
        height: width
        radius: root.dotRadius
        color: root.dotColor
        Behavior on color { ColorAnimation { duration: 150 } }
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
        Behavior on strokeColor { ColorAnimation { duration: 150 } }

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

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        Wave { ring: 1; strokeColor: root.nearColor }
        Wave { ring: 2; strokeColor: root.midColor }
        Wave { ring: 3; strokeColor: root.farColor }
    }
}
