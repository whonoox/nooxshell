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

    // 1. TOP LEFT
    Shape {
        id: shapeTopLeft
        visible: root.position === "topLeft"
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: root.borderWidth * 2
            strokeColor: root.borderWidth > 0 ? root.borderColor : "transparent"
            fillColor: root.fillColor
            startX: -root.c
            startY: -root.c

            PathLine {
                x: root.effectiveWidth - root.d + root.c
                y: -root.c
            }
            PathArc {
                x: root.effectiveWidth - root.d
                y: 0
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Clockwise
            }
            PathArc {
                x: root.effectiveWidth - root.d - root.rx
                y: root.ry
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.effectiveWidth - root.d - root.rx
                y: root.effectiveHeight - root.d - root.ry - root.cry
            }
            PathArc {
                x: root.effectiveWidth - root.d - root.rx - root.crx
                y: root.effectiveHeight - root.d - root.ry
                radiusX: root.crx
                radiusY: root.cry
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.rx
                y: root.effectiveHeight - root.d - root.ry
            }
            PathArc {
                x: 0
                y: root.effectiveHeight - root.d
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Counterclockwise
            }
            PathArc {
                x: -root.c
                y: root.effectiveHeight - root.d + root.c
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Clockwise
            }
            PathLine {
                x: -root.c
                y: -root.c
            }
        }
    }

    // 2. TOP CENTER
    Shape {
        id: shapeTopCenter
        visible: root.position === "topCenter"
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: root.borderWidth * 2
            strokeColor: root.borderWidth > 0 ? root.borderColor : "transparent"
            fillColor: root.fillColor
            startX: root.d - root.c
            startY: -root.c

            PathArc {
                x: root.d
                y: 0
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Counterclockwise
            }
            PathArc {
                x: root.rx + root.d
                y: root.ry
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.rx + root.d
                y: root.effectiveHeight - root.d - root.ry
            }
            PathArc {
                x: 2 * root.rx + root.d
                y: root.effectiveHeight - root.d
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.effectiveWidth - 2 * root.rx - root.d
                y: root.effectiveHeight - root.d
            }
            PathArc {
                x: root.effectiveWidth - root.rx - root.d
                y: root.effectiveHeight - root.d - root.ry
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.effectiveWidth - root.rx - root.d
                y: root.ry
            }
            PathArc {
                x: root.effectiveWidth - root.d
                y: 0
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Clockwise
            }
            PathArc {
                x: root.effectiveWidth - root.d + root.c
                y: -root.c
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.d - root.c
                y: -root.c
            }
        }
    }

    // 3. TOP RIGHT
    Shape {
        id: shapeTopRight
        visible: root.position === "topRight"
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: root.borderWidth * 2
            strokeColor: root.borderWidth > 0 ? root.borderColor : "transparent"
            fillColor: root.fillColor
            startX: root.d - root.c
            startY: -root.c

            PathArc {
                x: root.d
                y: 0
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Counterclockwise
            }
            PathArc {
                x: root.rx + root.d
                y: root.ry
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.rx + root.d
                y: root.effectiveHeight - root.d - root.ry - root.cry
            }
            PathArc {
                x: root.rx + root.d + root.crx
                y: root.effectiveHeight - root.d - root.ry
                radiusX: root.crx
                radiusY: root.cry
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.effectiveWidth - root.rx
                y: root.effectiveHeight - root.d - root.ry
            }
            PathArc {
                x: root.effectiveWidth
                y: root.effectiveHeight - root.d
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Clockwise
            }
            PathArc {
                x: root.effectiveWidth + root.c
                y: root.effectiveHeight - root.d + root.c
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.effectiveWidth + root.c
                y: -root.c
            }
            PathLine {
                x: root.d - root.c
                y: -root.c
            }
        }
    }

    // 4. CENTER RIGHT
    Shape {
        id: shapeCenterRight
        visible: root.position === "centerRight"
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: root.borderWidth * 2
            strokeColor: root.borderWidth > 0 ? root.borderColor : "transparent"
            fillColor: root.fillColor
            startX: root.effectiveWidth + root.c
            startY: root.d - root.c

            PathArc {
                x: root.effectiveWidth
                y: root.d
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Counterclockwise
            }
            PathArc {
                x: root.effectiveWidth - root.rx
                y: root.ry + root.d
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.rx + root.d
                y: root.ry + root.d
            }
            PathArc {
                x: root.d
                y: 2 * root.ry + root.d
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.d
                y: root.effectiveHeight - 2 * root.ry - root.d
            }
            PathArc {
                x: root.rx + root.d
                y: root.effectiveHeight - root.ry - root.d
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.effectiveWidth - root.rx
                y: root.effectiveHeight - root.ry - root.d
            }
            PathArc {
                x: root.effectiveWidth
                y: root.effectiveHeight - root.d
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Clockwise
            }
            PathArc {
                x: root.effectiveWidth + root.c
                y: root.effectiveHeight - root.d + root.c
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.effectiveWidth + root.c
                y: root.d - root.c
            }
        }
    }

    // 5. BOTTOM RIGHT
    Shape {
        id: shapeBottomRight
        visible: root.position === "bottomRight"
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: root.borderWidth * 2
            strokeColor: root.borderWidth > 0 ? root.borderColor : "transparent"
            fillColor: root.fillColor
            startX: root.effectiveWidth + root.c
            startY: root.effectiveHeight + root.c

            PathLine {
                x: root.d - root.c
                y: root.effectiveHeight + root.c
            }
            PathArc {
                x: root.d
                y: root.effectiveHeight
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Clockwise
            }
            PathArc {
                x: root.rx + root.d
                y: root.effectiveHeight - root.ry
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.rx + root.d
                y: root.d + root.ry + root.cry
            }
            PathArc {
                x: root.rx + root.d + root.crx
                y: root.d + root.ry
                radiusX: root.crx
                radiusY: root.cry
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.effectiveWidth - root.rx
                y: root.d + root.ry
            }
            PathArc {
                x: root.effectiveWidth
                y: root.d
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Counterclockwise
            }
            PathArc {
                x: root.effectiveWidth + root.c
                y: root.d - root.c
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.effectiveWidth + root.c
                y: root.effectiveHeight + root.c
            }
        }
    }

    // 6. BOTTOM CENTER
    Shape {
        id: shapeBottomCenter
        visible: root.position === "bottomCenter"
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: root.borderWidth * 2
            strokeColor: root.borderWidth > 0 ? root.borderColor : "transparent"
            fillColor: root.fillColor
            startX: root.d - root.c
            startY: root.effectiveHeight + root.c

            PathArc {
                x: root.d
                y: root.effectiveHeight
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Clockwise
            }
            PathArc {
                x: root.rx + root.d
                y: root.effectiveHeight - root.ry
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.rx + root.d
                y: root.d + root.ry
            }
            PathArc {
                x: 2 * root.rx + root.d
                y: root.d
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.effectiveWidth - 2 * root.rx - root.d
                y: root.d
            }
            PathArc {
                x: root.effectiveWidth - root.rx - root.d
                y: root.d + root.ry
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.effectiveWidth - root.rx - root.d
                y: root.effectiveHeight - root.ry
            }
            PathArc {
                x: root.effectiveWidth - root.d
                y: root.effectiveHeight
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Counterclockwise
            }
            PathArc {
                x: root.effectiveWidth - root.d + root.c
                y: root.effectiveHeight + root.c
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.d - root.c
                y: root.effectiveHeight + root.c
            }
        }
    }

    // 7. BOTTOM LEFT
    Shape {
        id: shapeBottomLeft
        visible: root.position === "bottomLeft"
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: root.borderWidth * 2
            strokeColor: root.borderWidth > 0 ? root.borderColor : "transparent"
            fillColor: root.fillColor
            startX: -root.c
            startY: root.d - root.c

            PathArc {
                x: 0
                y: root.d
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Clockwise
            }
            PathArc {
                x: root.rx
                y: root.d + root.ry
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.effectiveWidth - root.d - root.rx - root.crx
                y: root.d + root.ry
            }
            PathArc {
                x: root.effectiveWidth - root.d - root.rx
                y: root.d + root.ry + root.cry
                radiusX: root.crx
                radiusY: root.cry
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.effectiveWidth - root.d - root.rx
                y: root.effectiveHeight - root.ry
            }
            PathArc {
                x: root.effectiveWidth - root.d
                y: root.effectiveHeight
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Counterclockwise
            }
            PathArc {
                x: root.effectiveWidth - root.d + root.c
                y: root.effectiveHeight + root.c
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Clockwise
            }
            PathLine {
                x: -root.c
                y: root.effectiveHeight + root.c
            }
            PathLine {
                x: -root.c
                y: root.d - root.c
            }
        }
    }

    // 9. BOTTOM LEFT CORNER (an L: up the left edge, along the bottom)
    Shape {
        id: shapeBottomLeftCorner
        visible: root.position === "bottomLeftCorner"
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: root.borderWidth * 2
            strokeColor: root.borderWidth > 0 ? root.borderColor : "transparent"
            fillColor: root.fillColor
            startX: -root.c
            startY: root.d - root.c

            PathArc {
                x: 0
                y: root.d
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Clockwise
            }
            // Flare into the left screen edge, then the upright arm's top.
            PathArc {
                x: root.rx
                y: root.d + root.ry
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.armEdge - root.armCr
                y: root.d + root.ry
            }
            PathArc {
                x: root.armEdge
                y: root.d + root.ry + root.armCr
                radiusX: root.armCr
                radiusY: root.armCr
                direction: PathArc.Clockwise
            }
            // Down the upright arm and round the inside corner.
            PathLine {
                x: root.armEdge
                y: root.armLine - root.armR
            }
            PathArc {
                x: root.armEdge + root.armR
                y: root.armLine
                radiusX: root.armR
                radiusY: root.armR
                direction: PathArc.Counterclockwise
            }
            // Along the lower arm's top, then its end and the flare into
            // the bottom screen edge.
            PathLine {
                x: Math.max(root.effectiveWidth - root.d - root.rx - root.crx, root.armEdge + root.armR)
                y: root.armLine
            }
            PathArc {
                x: root.effectiveWidth - root.d - root.rx
                y: root.armLine + root.cry
                radiusX: root.crx
                radiusY: root.cry
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.effectiveWidth - root.d - root.rx
                y: root.effectiveHeight - root.ry
            }
            PathArc {
                x: root.effectiveWidth - root.d
                y: root.effectiveHeight
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Counterclockwise
            }
            PathArc {
                x: root.effectiveWidth - root.d + root.c
                y: root.effectiveHeight + root.c
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Clockwise
            }
            PathLine {
                x: -root.c
                y: root.effectiveHeight + root.c
            }
            PathLine {
                x: -root.c
                y: root.d - root.c
            }
        }
    }

    // 8. CENTER LEFT
    Shape {
        id: shapeCenterLeft
        visible: root.position === "centerLeft"
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: root.borderWidth * 2
            strokeColor: root.borderWidth > 0 ? root.borderColor : "transparent"
            fillColor: root.fillColor
            startX: -root.c
            startY: root.d - root.c

            PathArc {
                x: 0
                y: root.d
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Clockwise
            }
            PathArc {
                x: root.rx
                y: root.d + root.ry
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: root.effectiveWidth - root.d - root.rx
                y: root.d + root.ry
            }
            PathArc {
                x: root.effectiveWidth - root.d
                y: root.d + 2 * root.ry
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.effectiveWidth - root.d
                y: root.effectiveHeight - root.d - 2 * root.ry
            }
            PathArc {
                x: root.effectiveWidth - root.d - root.rx
                y: root.effectiveHeight - root.d - root.ry
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Clockwise
            }
            PathLine {
                x: root.rx
                y: root.effectiveHeight - root.d - root.ry
            }
            PathArc {
                x: 0
                y: root.effectiveHeight - root.d
                radiusX: root.rx
                radiusY: root.ry
                direction: PathArc.Counterclockwise
            }
            PathArc {
                x: -root.c
                y: root.effectiveHeight - root.d + root.c
                radiusX: root.c
                radiusY: root.c
                direction: PathArc.Clockwise
            }
            PathLine {
                x: -root.c
                y: root.d - root.c
            }
        }
    }
}
