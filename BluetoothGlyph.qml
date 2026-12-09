import qs.services
import QtQuick
import QtQuick.Shapes

// The Bluetooth island's glyph: Phosphor's bold bluetooth rune, in its
// round-capped line, turned an eighth of a turn and taken apart for the
// screen's top-right corner, which it is anchored in. The rune's two points,
// which would face into the corner, are one dot in it, as the Wi-Fi glyph's
// is. Its two triangles are down to the line across each: two parallel
// slanted lines, each ending level with the dot and under it, where the
// Wi-Fi glyph's waves end. Beyond them are the two tails, one level and one
// upright, meeting at a right angle that points back at the corner. Each of
// the four parts takes its own colour, nearest the corner first, so the
// island can light them as a battery meter.
Item {
    id: root

    property color dotColor: Theme.brand
    property color nearColor: Theme.brand
    property color farColor: Theme.brand
    property color tailColor: Theme.brand

    // The same line, size and place in the corner as the Wi-Fi island's
    // glyph. span is from the dot to the tails' ends. The line is an odd
    // number of pixels wide and centred on half pixels, so the tails stay
    // sharp.
    readonly property real stroke: 3
    readonly property real span: Theme.unit - 2
    // A pixel wider than the line, as a round dot the line's own width
    // looks smaller than it.
    readonly property real dotRadius: (stroke + 1) / 2
    // How far along from the dot each slanted line ends, and how far along
    // both ways the tails meet. In these proportions the dot, the two lines
    // and the tails' corner are evenly apart.
    readonly property real nearReach: span * 4 / 9
    readonly property real farReach: span * 8 / 9
    readonly property real meet: span * 2 / 3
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
        radius: width / 2
        color: root.dotColor
        Behavior on color { ColorAnimation { duration: Theme.durationSm } }
    }

    component Line: ShapePath {
        strokeWidth: root.stroke
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        Behavior on strokeColor { ColorAnimation { duration: Theme.durationSm } }
    }

    // From level with the dot, slanting down to under it.
    component Slant: Line {
        id: slant
        property real reach: 0
        startX: root.dotX - reach
        startY: root.dotY
        PathLine { x: root.dotX; y: root.dotY + slant.reach }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        Slant { reach: root.nearReach; strokeColor: root.nearColor }
        Slant { reach: root.farReach; strokeColor: root.farColor }

        // The tails: in from the left, and down.
        Line {
            strokeColor: root.tailColor
            startX: root.dotX - root.span
            startY: root.dotY + root.meet
            PathLine { x: root.dotX - root.meet; y: root.dotY + root.meet }
            PathLine { x: root.dotX - root.meet; y: root.dotY + root.span }
        }
    }
}
