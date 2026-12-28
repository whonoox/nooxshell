import qs.services
import Quickshell
import QtQuick

Item {
    id: root

    // Position preset:
    // "topLeft" | "topCenter" | "topRight" | "centerRight" |
    // "bottomRight" | "bottomCenter" | "bottomLeft" | "centerLeft" |
    // "bottomLeftCorner" (an L; see ScoopContour's armRight and armTop)
    property string position: "topLeft"
    property real armRight: 0
    property real armTop: 0

    // Visual attributes
    property color color: Theme.bgc
    property real radius: Theme.rounding
    property real cornerRadius: Theme.rounding
    property real capRadius: Theme.scoopCapRadius

    // The border: a near-invisible hairline that the compositor's X-Ray blur
    // shows through.
    property real borderWidth: Theme.borderWidth
    property color borderColor: Theme.hairline

    // The hem (hem in the skin): a checked band along the island's far side,
    // inside its border. An open panel has one, a bar is too shallow for it,
    // and which of the two this is follows from its depth alone: so it stays
    // on a panel that is leaving, whose size is held, and comes and goes as a
    // bar opens into a panel and back. An island that opens adds
    // Theme.hemDepth to its depth, and keeps its content off the band with
    // hemRoom; both are 0 in a skin without one.
    readonly property bool hemmed: Skin.hemmed && upright && !ell
        && fullDepth - d - (centred ? 0 : radius) > Theme.topIslandHeight + Theme.hemDepth
    readonly property real hemRoom: hemmed ? Theme.hemDepth : 0

    // ------------------------------------------------------------------
    // Coming out of the screen edge
    // ------------------------------------------------------------------
    // An island does not slide on screen as a finished piece: the screen
    // edge swells where it comes out. Its box still travels (the content,
    // the hover area and the input mask ride on it), but the outline stays
    // on the edge and reaches out to the box's far side, so what is seen is
    // the edge giving way along nearly the island's whole breadth, shallow
    // at first, then deepening into the scoop.
    //
    // offset is how far the island's far side is from its place, along
    // the normal of the edge it belongs to (the top for "top…", the bottom
    // for "bottom…", the side for "center…"): 0 in place, negative while
    // it is still partly off screen, positive when its spring has carried
    // it past. Bind it to the Reveal's `swing`. The box itself (this
    // item's parent) is taken to be at the same offset while that is
    // negative and in place once it is not: it follows the Reveal's
    // `offset`, which stops at 0, so on the bounce only the outline
    // reaches past it. Left at 0 the scoop fills the item and nothing
    // below changes a pixel.
    property real offset: 0
    // "bottomLeftCorner" only: the same for the left edge, which the L
    // also comes out of.
    property real sideOffset: 0

    readonly property string edge: position.indexOf("top") === 0 ? "top"
        : position.indexOf("bottom") === 0 ? "bottom"
        : position === "centerLeft" ? "left" : "right"
    // Depth is how far the island reaches in from its edge, breadth how
    // much of the edge it takes.
    readonly property bool upright: edge === "top" || edge === "bottom"
    readonly property bool centred: position === "topCenter" || position === "bottomCenter"
        || position === "centerLeft" || position === "centerRight"
    readonly property bool ell: position === "bottomLeftCorner"
    readonly property real fullDepth: upright ? height : width
    readonly property real fullBreadth: upright ? width : height

    // Where the box is; see offset.
    readonly property real boxOffset: Math.min(0, offset)
    readonly property real boxSideOffset: Math.min(0, sideOffset)
    readonly property real depth: Math.max(0, fullDepth + offset)
    // 0 flat on the edge, 1 in place, a little over 1 on the bounce.
    readonly property real progress: fullDepth > 0 ? depth / fullDepth : 1
    // The swell takes its form over the first part of the way: 0 flat on
    // the edge, 1 from formedAt on. From there the outline is the
    // island's own, with its whole breadth and its own radii, and only
    // its depth is still short.
    //
    // That is what keeps the content inside it. The content rides the
    // box, and shows only once the outline is formed (contentOpacity), so
    // wherever any of it shows, the outline around it is the one it sits
    // in at rest, or more: with little depth the far corners are tighter,
    // never rounder. Nothing may narrow the outline or round its corners
    // past that point; it does not thin on the bounce either.
    readonly property real formedAt: 0.7
    readonly property real forming: Math.min(1, progress / formedAt)
    // The swell is narrower than the island and spreads as it
    // deepens. Only so much: one that closed towards a point read as
    // another shape altogether and not as this island going away. What it
    // loses comes off the ends that are free: both of a centred island, the
    // far one of an island in a corner (see innerShape's x and y).
    readonly property real leastBreadth: 0.8
    readonly property real breadth: ell || forming >= 1 ? fullBreadth
        : fullBreadth * (leastBreadth + (1 - leastBreadth) * (1 - Math.pow(1 - forming, 3)))
    // The content is kept back until the outline is formed, and goes
    // first on the way out.
    readonly property real contentOpacity: {
        const t = Math.min(1, Math.max(0, (progress - formedAt) / (0.97 - formedAt)))
        return t * t * (3 - 2 * t)
    }

    // The room the curves have, and what they need to keep their radius:
    // each side of a centred island is a flare and a corner, each end of a
    // corner island a flare, with its one corner between. A need is never
    // counted above the room the island has at rest, so at rest the radii
    // are exactly the ones asked for.
    readonly property real depthRoom: Math.max(0, depth - d)
    readonly property real alongRoom: Math.max(0, breadth - (centred ? 2 * d : d))
    readonly property real depthNeed: Math.max(0.01, Math.min(centred ? 2 * radius : 2 * radius + cornerRadius,
        fullDepth - d))
    readonly property real alongNeed: Math.max(0.01, Math.min(centred ? 4 * radius : 2 * radius + cornerRadius,
        fullBreadth - (centred ? 2 * d : d)))
    // Short of room the radii shrink to fit, so the outline never crosses
    // itself however little of the island is out. They never grow into room
    // to spare: along the edge that would take the flat of the far side, and
    // the island its breadth with it.
    function curveScale(room, need) {
        return Math.min(1, room / need)
    }
    // The L keeps round corners, shrunk as its two arms thin.
    readonly property real ellScale: !ell ? 1 : Math.max(0, Math.min(1,
        armRight > 0 ? (armRight + sideOffset) / armRight : 1,
        height - armTop > 0 ? (depth - armTop) / (height - armTop) : 1))
    readonly property real depthScale: ell ? ellScale : curveScale(depthRoom, depthNeed)
    readonly property real alongScale: ell ? ellScale : curveScale(alongRoom, alongNeed)

    // Where the outline is, in this item's coordinates: the box around
    // everything drawn, which at rest is the item. The L is given as its
    // two arms instead, the one along the bottom here and the upright one
    // in outlineArm. Which sides lie on a screen edge follows. Repel reads
    // these to bend the screen around the island as it moves.
    readonly property rect outline: !innerShape.visible ? Qt.rect(0, 0, 0, 0)
        : ell ? Qt.rect(innerShape.x, innerShape.y + armTop, innerShape.width, Math.max(0, innerShape.height - armTop))
        : Qt.rect(innerShape.x, innerShape.y, innerShape.width, innerShape.height)
    readonly property rect outlineArm: !ell || !innerShape.visible ? Qt.rect(0, 0, 0, 0)
        : Qt.rect(innerShape.x, innerShape.y, innerShape.armRight, innerShape.height)
    readonly property bool onTop: edge === "top"
    readonly property bool onBottom: edge === "bottom"
    readonly property bool onLeft: position.indexOf("Left") > 0
    readonly property bool onRight: position.indexOf("Right") > 0

    // Base minimum geometric constraints for single shape curve integrity
    readonly property real baseMinWidth: {
        switch (position) {
            case "topCenter":
            case "bottomCenter":
                return 4 * radius;
            case "centerLeft":
            case "centerRight":
                return 2 * radius;
            default: // topLeft, topRight, bottomLeft, bottomRight
                return Math.max(3 * radius, radius + cornerRadius);
        }
    }

    readonly property real baseMinHeight: {
        switch (position) {
            case "centerLeft":
            case "centerRight":
                return 4 * radius;
            case "topCenter":
            case "bottomCenter":
                return 2 * radius;
            default: // topLeft, topRight, bottomLeft, bottomRight
                return Math.max(3 * radius, radius + cornerRadius);
        }
    }

    // Effective border width
    readonly property real d: Math.max(0, borderWidth)

    // Minimum geometric constraints expanded to ensure inner shape also never breaks
    readonly property real minWidth: {
        var extra = (position === "topCenter" || position === "bottomCenter") ? 2 * d : d;
        return baseMinWidth + extra;
    }

    readonly property real minHeight: {
        var extra = (position === "centerLeft" || position === "centerRight") ? 2 * d : d;
        return baseMinHeight + extra;
    }

    // Effective dimensions (guaranteed >= minWidth & minHeight to prevent curve crossover)
    readonly property real effectiveWidth: Math.max(width, minWidth)
    readonly property real effectiveHeight: Math.max(height, minHeight)

    implicitWidth: minWidth
    implicitHeight: minHeight

    // Single-vector contour with stroked X-Ray border:
    // Sized to the full panel dimensions so the MSAA layer FBO covers the complete [0, W] x [0, H] area.
    // The path within ScoopContour applies borderWidth insets on non-screen edges, and the centered stroke
    // (width: 2 * borderWidth) extends outward to land flush at the bounding box with zero clipping.
    //
    // It is laid from the screen edge to the far side of this item, which
    // at rest is the item itself.
    ScoopContour {
        id: innerShape
        visible: root.depth > root.d
        x: root.ell ? -root.boxSideOffset
            : !root.upright ? (root.edge === "left" ? -root.boxOffset : root.width + root.boxOffset - root.depth)
            : root.centred ? (root.width - root.breadth) / 2
            : root.position.indexOf("Left") > 0 ? 0 : root.width - root.breadth
        y: root.edge === "top" ? -root.boxOffset
            : root.edge === "bottom" ? root.height + root.boxOffset - root.depth
            : (root.height - root.breadth) / 2
        width: root.ell ? Math.max(0, root.width + root.sideOffset) : root.upright ? root.breadth : root.depth
        height: root.upright ? root.depth : root.breadth
        position: root.position
        radius: root.radius
        cornerRadius: root.cornerRadius
        radiusX: root.radius * (root.upright ? root.alongScale : root.depthScale)
        radiusY: root.radius * (root.upright ? root.depthScale : root.alongScale)
        cornerRadiusX: root.cornerRadius * (root.upright ? root.alongScale : root.depthScale)
        cornerRadiusY: root.cornerRadius * (root.upright ? root.depthScale : root.alongScale)
        capRadius: root.capRadius
        armRadius: root.radius
        armRight: Math.max(0, root.armRight + root.sideOffset)
        armTop: root.armTop
        fillColor: root.color
        borderColor: root.borderColor
        borderWidth: root.d
    }

    // Laid out in the contour's own coordinates and rounded as its stairs are
    // (ScoopContour.woven), so that the band meets the border at every step.
    Hem {
        id: hemBand
        // An island in a corner of the screen has the one corner, above the
        // flare it runs into the screen's side with.
        readonly property real cornerX: root.centred ? innerShape.radiusX : innerShape.cornerRadiusX
        readonly property real inset: root.d + innerShape.radiusX + hemBand.cornerX
        readonly property real beyond: root.d + (root.centred ? 0 : innerShape.radiusY)
        visible: root.hemmed && opacity > 0
        opacity: root.contentOpacity
        atBottom: root.onTop
        from: Math.round(root.onLeft ? innerShape.radiusX : hemBand.inset)
        to: Math.round(innerShape.width - (root.onRight ? innerShape.radiusX : hemBand.inset))
        leftCorner: root.onLeft ? 0 : hemBand.cornerX
        rightCorner: root.onRight ? 0 : hemBand.cornerX
        cornerRise: root.centred ? innerShape.radiusY : innerShape.cornerRadiusY
        leftFlare: root.onLeft ? innerShape.radiusX : 0
        rightFlare: root.onRight ? innerShape.radiusX : 0
        flareRise: innerShape.radiusY
        x: innerShape.x
        width: innerShape.width
        y: innerShape.y + (root.onTop ? Math.round(innerShape.height - hemBand.beyond) - height
            : Math.round(hemBand.beyond))
    }
}
