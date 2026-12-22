import qs.services
import Quickshell
import QtQuick
import QtQuick.Shapes

Item {
    id: root

    // Position preset:
    // "topLeft" | "topCenter" | "topRight" | "centerRight" |
    // "bottomRight" | "bottomCenter" | "bottomLeft" | "centerLeft" |
    // "bottomLeftCorner"
    property string position: "topLeft"

    // "bottomLeftCorner" only: an L in the corner, one arm up the left
    // screen edge and one along the bottom. armRight is the x of the
    // upright arm's right side, armTop the y of the lower arm's top. The
    // inside corner between the two is rounded with radius.
    property real armRight: 0
    property real armTop: 0
    // How far the upright arm stands above the lower one. As that nears
    // nothing the arm's own corner and the inside corner shrink with it,
    // so the L flattens into the plain "bottomLeft" island without the
    // outline crossing itself, and an island can grow from one to the
    // other. The arm's corner also never takes more than the arm's top
    // has to give past the flare.
    readonly property real armRise: Math.max(0.01, armTop - d - ry)
    readonly property real armLine: d + ry + armRise
    readonly property real armR: Math.min(armRadius, armRise / 2)
    // The upright arm's right side as it is drawn: armRight, or less on
    // an island too narrow for the arm and, beside it, the corner the
    // lower arm ends in. That is the small island an L grows out of,
    // where the arm does not stand above the lower one yet and its side
    // is nowhere to be seen. The lower arm's top used to be drawn out to
    // armRight all the same, and its corner squeezed into what was left
    // of the island: an arc of the full radius across a few pixels, which
    // is a kink.
    readonly property real armEdge: Math.max(rx, Math.min(armRight, effectiveWidth - d - rx - crx - armR))
    readonly property real armCr: Math.min(crx, cry, armRise / 2, Math.max(0.005, armEdge - rx))

    // Visual attributes
    property color fillColor: Theme.bgc
    property color borderColor: Theme.hairline
    property real borderWidth: Theme.borderWidth
    property real radius: Theme.rounding
    property real cornerRadius: Theme.rounding
    // The same two radii, split by axis. Every arc of the outline is drawn
    // with its own reach along x and along y, so a caller can flatten the
    // curves one way and widen them the other: an island coming out of its
    // screen edge starts as a shallow swell and tightens into the scoop
    // (see ScoopV2). Left alone they are radius and cornerRadius, and the
    // arcs are the quarter circles they always were.
    property real radiusX: radius
    property real radiusY: radius
    property real cornerRadiusX: cornerRadius
    property real cornerRadiusY: cornerRadius
    // "bottomLeftCorner" only: the radius of the inside corner, where the
    // two arms meet. It is its own so that it can keep its size while the
    // arms thin: it lies outside both arms, and a smaller one would uncover
    // whatever sits in the corner.
    property real armRadius: Math.min(radiusX, radiusY)
    // Each flare meets the screen edge tangentially, so on its own its
    // border would taper to a hairline there. Instead the outline carries
    // on past the tangent point and turns off-screen through a convex arc
    // of this radius. Everything beyond the screen edge is clipped away;
    // what remains on screen is the border continuing a little way along
    // the edge as a gap-sized strip with a rounded end. Over tiled windows
    // that strip lies in the real window gap, so the old look is unchanged,
    // and over a fullscreen window the border ends softly instead of
    // sharply. The strip reaches Theme.scoopCapOverhang past the item
    // bounds along the screen edge; panels with tight windows reserve it.
    property real capRadius: Theme.scoopCapRadius

    // Effective dimensions and radii
    readonly property real effectiveWidth: width
    readonly property real effectiveHeight: height
    readonly property real rx: radiusX
    readonly property real ry: radiusY
    readonly property real crx: cornerRadiusX
    readonly property real cry: cornerRadiusY
    readonly property real d: borderWidth
    // Kept at least d so the off-screen closing edges keep their whole
    // stroke off-screen too.
    readonly property real c: Math.max(capRadius, borderWidth)

    // The outline, as one SVG path. There is one Shape with one path in it,
    // whatever the position: a Shape per position, all but one of them
    // hidden, still had all nine paths worked out again at every frame of an
    // island's flight, and one path made of PathLine and PathArc elements is
    // rebuilt whole for each coordinate that changes, some twenty times a
    // frame. A string is one change. Its arcs go through the same Qt code as
    // PathArc's, so what is drawn is the same to the pixel.
    //
    // Only the position's own case is read, so the binding follows only what
    // that outline is made of (the arm… properties: the L's alone).
    function line(x, y) { return "L" + x + " " + y }
    // A quarter turn to x, y; cw is clockwise on screen.
    function arc(radX, radY, cw, x, y) {
        return "A" + radX + " " + radY + " 0 0 " + (cw ? 1 : 0) + " " + x + " " + y
    }
    function outlinePath() {
        const w = root.effectiveWidth
        const h = root.effectiveHeight
        const rx = root.rx
        const ry = root.ry
        const d = root.d
        const c = root.c
        // Not laid out yet (a size read before its item has one).
        if (!isFinite(w + h + rx + ry + d + c)) return ""

        switch (root.position) {
        case "topCenter":
            return "M" + (d - c) + " " + -c
                + root.arc(c, c, false, d, 0)
                + root.arc(rx, ry, true, rx + d, ry)
                + root.line(rx + d, h - d - ry)
                + root.arc(rx, ry, false, 2 * rx + d, h - d)
                + root.line(w - 2 * rx - d, h - d)
                + root.arc(rx, ry, false, w - rx - d, h - d - ry)
                + root.line(w - rx - d, ry)
                + root.arc(rx, ry, true, w - d, 0)
                + root.arc(c, c, false, w - d + c, -c)
                + root.line(d - c, -c)
        case "bottomCenter":
            return "M" + (d - c) + " " + (h + c)
                + root.arc(c, c, true, d, h)
                + root.arc(rx, ry, false, rx + d, h - ry)
                + root.line(rx + d, d + ry)
                + root.arc(rx, ry, true, 2 * rx + d, d)
                + root.line(w - 2 * rx - d, d)
                + root.arc(rx, ry, true, w - rx - d, d + ry)
                + root.line(w - rx - d, h - ry)
                + root.arc(rx, ry, false, w - d, h)
                + root.arc(c, c, true, w - d + c, h + c)
                + root.line(d - c, h + c)
        case "centerLeft":
            return "M" + -c + " " + (d - c)
                + root.arc(c, c, true, 0, d)
                + root.arc(rx, ry, false, rx, d + ry)
                + root.line(w - d - rx, d + ry)
                + root.arc(rx, ry, true, w - d, d + 2 * ry)
                + root.line(w - d, h - d - 2 * ry)
                + root.arc(rx, ry, true, w - d - rx, h - d - ry)
                + root.line(rx, h - d - ry)
                + root.arc(rx, ry, false, 0, h - d)
                + root.arc(c, c, true, -c, h - d + c)
                + root.line(-c, d - c)
        case "centerRight":
            return "M" + (w + c) + " " + (d - c)
                + root.arc(c, c, false, w, d)
                + root.arc(rx, ry, true, w - rx, ry + d)
                + root.line(rx + d, ry + d)
                + root.arc(rx, ry, false, d, 2 * ry + d)
                + root.line(d, h - 2 * ry - d)
                + root.arc(rx, ry, false, rx + d, h - ry - d)
                + root.line(w - rx, h - ry - d)
                + root.arc(rx, ry, true, w, h - d)
                + root.arc(c, c, false, w + c, h - d + c)
                + root.line(w + c, d - c)
        }

        // The corner islands have a corner of their own.
        const crx = root.crx
        const cry = root.cry
        if (!isFinite(crx + cry)) return ""
        switch (root.position) {
        case "topLeft":
            return "M" + -c + " " + -c
                + root.line(w - d + c, -c)
                + root.arc(c, c, true, w - d, 0)
                + root.arc(rx, ry, false, w - d - rx, ry)
                + root.line(w - d - rx, h - d - ry - cry)
                + root.arc(crx, cry, true, w - d - rx - crx, h - d - ry)
                + root.line(rx, h - d - ry)
                + root.arc(rx, ry, false, 0, h - d)
                + root.arc(c, c, true, -c, h - d + c)
                + root.line(-c, -c)
        case "topRight":
            return "M" + (d - c) + " " + -c
                + root.arc(c, c, false, d, 0)
                + root.arc(rx, ry, true, rx + d, ry)
                + root.line(rx + d, h - d - ry - cry)
                + root.arc(crx, cry, false, rx + d + crx, h - d - ry)
                + root.line(w - rx, h - d - ry)
                + root.arc(rx, ry, true, w, h - d)
                + root.arc(c, c, false, w + c, h - d + c)
                + root.line(w + c, -c)
                + root.line(d - c, -c)
        case "bottomRight":
            return "M" + (w + c) + " " + (h + c)
                + root.line(d - c, h + c)
                + root.arc(c, c, true, d, h)
                + root.arc(rx, ry, false, rx + d, h - ry)
                + root.line(rx + d, d + ry + cry)
                + root.arc(crx, cry, true, rx + d + crx, d + ry)
                + root.line(w - rx, d + ry)
                + root.arc(rx, ry, false, w, d)
                + root.arc(c, c, true, w + c, d - c)
                + root.line(w + c, h + c)
        case "bottomLeft":
            return "M" + -c + " " + (d - c)
                + root.arc(c, c, true, 0, d)
                + root.arc(rx, ry, false, rx, d + ry)
                + root.line(w - d - rx - crx, d + ry)
                + root.arc(crx, cry, true, w - d - rx, d + ry + cry)
                + root.line(w - d - rx, h - ry)
                + root.arc(rx, ry, false, w - d, h)
                + root.arc(c, c, true, w - d + c, h + c)
                + root.line(-c, h + c)
                + root.line(-c, d - c)
        case "bottomLeftCorner": {
            const edge = root.armEdge
            const line = root.armLine
            const r = root.armR
            const cr = root.armCr
            if (!isFinite(edge + line + r + cr)) return ""
            return "M" + -c + " " + (d - c)
                + root.arc(c, c, true, 0, d)
                // Flare into the left screen edge, then the upright arm's top.
                + root.arc(rx, ry, false, rx, d + ry)
                + root.line(edge - cr, d + ry)
                + root.arc(cr, cr, true, edge, d + ry + cr)
                // Down the upright arm and round the inside corner.
                + root.line(edge, line - r)
                + root.arc(r, r, false, edge + r, line)
                // Along the lower arm's top, then its end and the flare into
                // the bottom screen edge.
                + root.line(Math.max(w - d - rx - crx, edge + r), line)
                + root.arc(crx, cry, true, w - d - rx, line + cry)
                + root.line(w - d - rx, h - ry)
                + root.arc(rx, ry, false, w - d, h)
                + root.arc(c, c, true, w - d + c, h + c)
                + root.line(-c, h + c)
                + root.line(-c, d - c)
        }
        }
        return ""
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: root.borderWidth * 2
            strokeColor: root.borderWidth > 0 ? root.borderColor : "transparent"
            fillColor: root.fillColor

            // Not while hidden: an island that is away has no outline to
            // keep up with.
            PathSvg { path: root.visible ? root.outlinePath() : "" }
        }
    }
}
