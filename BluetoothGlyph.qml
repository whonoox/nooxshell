import QtQuick
import QtQuick.Shapes

// The Bluetooth island's glyph: Phosphor's bold bluetooth rune, in its
// round-capped line, turned an eighth of a turn and redrawn for the screen's
// top-right corner, which it is anchored in. The spine runs across the
// corner; the rune's two points, which would face into it, are drawn as one,
// so its two triangles share a right angle in the corner with a line from
// the spine's middle out to it. That corner is the only sharp one: the
// spine's two ends are rounded. The two tails run level and upright from
// the middle, stopping short of the spine's ends.
Item {
    id: root

    property color color: Theme.brand

    // The same line, size and place in the corner as the Wi-Fi island's
    // glyph. span is the triangle's side. The line is an odd number of
    // pixels wide and centred on half pixels, so the straight lines stay
    // sharp.
    readonly property real stroke: 3
    readonly property real span: Theme.unit - 2
    readonly property real half: span / 2
    readonly property real tail: half * 0.75
    // The rounding at the spine's ends, and how far along each side from
    // the end it starts: the two sides meet there at half a right angle.
    readonly property real endRadius: 2.5
    readonly property real endRun: endRadius * (1 + Math.SQRT2)
    // How far in from both screen edges the corner is: what centres the
    // triangles in a top island's height.
    readonly property real clear: (Theme.topIslandHeight - Theme.borderWidth - span) / 2

    readonly property real cornerX: width - clear
    readonly property real cornerY: clear
    readonly property real middleX: cornerX - half
    readonly property real middleY: cornerY + half

    // The glyph's middle, measured down from its top, for a label to sit on.
    readonly property real centerLine: middleY

    implicitWidth: clear + span + stroke / 2
    implicitHeight: implicitWidth

    // Drawn solid and faded as a whole, so a dim colour does not show
    // darker where the lines cross.
    opacity: color.a
    layer.enabled: true
    layer.smooth: true

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        // The two triangles' outline: top, right, and the spine back.
        ShapePath {
            strokeWidth: root.stroke
            strokeColor: Qt.rgba(root.color.r, root.color.g, root.color.b, 1)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            startX: root.cornerX - root.span + root.endRun
            startY: root.cornerY
            PathLine { x: root.cornerX; y: root.cornerY }
            PathLine { x: root.cornerX; y: root.cornerY + root.span - root.endRun }
            PathArc {
                x: root.cornerX - root.endRun * Math.SQRT1_2
                y: root.cornerY + root.span - root.endRun * Math.SQRT1_2
                radiusX: root.endRadius
                radiusY: root.endRadius
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.cornerX - root.span + root.endRun * Math.SQRT1_2
                y: root.cornerY + root.endRun * Math.SQRT1_2
            }
            PathArc {
                x: root.cornerX - root.span + root.endRun
                y: root.cornerY
                radiusX: root.endRadius
                radiusY: root.endRadius
                direction: PathArc.Clockwise
            }
        }

        // From the middle: out to the corner, and the two tails.
        ShapePath {
            strokeWidth: root.stroke
            strokeColor: Qt.rgba(root.color.r, root.color.g, root.color.b, 1)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            startX: root.cornerX
            startY: root.cornerY
            PathLine { x: root.middleX; y: root.middleY }
            PathMove { x: root.middleX - root.tail; y: root.middleY }
            PathLine { x: root.middleX; y: root.middleY }
            PathLine { x: root.middleX; y: root.middleY + root.tail }
        }
    }
}
