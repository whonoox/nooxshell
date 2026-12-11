import qs.services
import QtQuick

// An island's way in and out of its screen edge: 0 gone, 1 in place, on a
// spring that bounces on the way in and not on the way out.
//
// It is kept as a fraction, not as pixels, so the place the island hides
// at can depend on its size. An island that grows or shrinks while it is
// away stays exactly out of sight, and one that changes size on its way
// out leaves in one motion, without its target running ahead of it.
//
// Give the island's box `offset` (as its y, its x or a margin) and its
// ScoopV2 `swing`: the box travels, and the scoop draws the edge swelling
// out to meet it. A window that should stay mapped until the island is
// gone can test `value > 0`.
Spring {
    id: reveal

    property bool shown: false
    // How far the box travels, in pixels: its depth, measured from the
    // edge it comes out of.
    property real travel: 0

    // 0 in place, -travel gone, a little above 0 on the bounce: where the
    // island's far side is, for its ScoopV2.
    readonly property real swing: (reveal.value - 1) * reveal.travel
    // The same, stopped at 0: where the box is. The box never leaves the
    // screen edge. Only the outline swings past, so the hover area and the
    // input mask, which are the box, stay under a pointer resting on the
    // edge while the island bounces.
    readonly property real offset: Math.min(0, reveal.swing)

    target: reveal.shown ? 1 : 0
    calm: !reveal.shown
    reach: Theme.bounceReach / Math.max(1, reveal.travel)
    // On its way out it has arrived half a pixel from the edge: nothing
    // of it shows by then, and its window is unmapped that much sooner.
    precision: (reveal.shown ? 0.05 : 0.5) / Math.max(1, reveal.travel)
}
