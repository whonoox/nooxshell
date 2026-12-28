import qs.services
import QtQuick
import QtQuick.Shapes

// The checked band a dunguza cloth is hemmed with: three rows of checks,
// yellow round red on the black. It is woven into the island's border at
// both ends: along the flat of the island's far side the far row lies on the
// border from corner to corner, the rows further in follow a corner outwards
// as it steps back, and where the island runs into the screen's side with a
// flare, the whole band climbs the stairs with it.
//
// The width of an island is whatever its content asks for, hardly ever a
// whole number of checks. So the checks are laid out between the two ends and
// not from one of them: what is over is shared out along the band, a pixel to
// a check here and there, and every hem starts and stops the same way.
Item {
    id: root

    // Which side of it the cloth ends on.
    property bool atBottom: true
    // Where the flat of the far side starts and stops, in whole pixels.
    property real from: 0
    property real to: 0
    // How far the corner at either end reaches past that, and the flare that
    // is there instead at the screen's side: one of the two is 0. And how far
    // each goes up or down on the way.
    property real leftCorner: 0
    property real rightCorner: 0
    property real cornerRise: 0
    property real leftFlare: 0
    property real rightFlare: 0
    property real flareRise: 0

    readonly property int check: Theme.check
    height: 3 * check

    // An odd number of checks, so that it ends as it began.
    readonly property int count: 2 * Math.round((root.to - root.from) / (2 * root.check) - 0.5) + 1
    readonly property bool drawn: root.visible && root.count >= 3

    // A check of row `line`, 0 being the row along the border; `out` is how
    // far the border has stepped out there.
    function cell(x0, x1, line, out) {
        const up = line * root.check - out
        const y = root.atBottom ? root.height - up - root.check : up
        return "M" + x0 + " " + y + "H" + x1 + "V" + (y + root.check) + "H" + x0 + "Z"
    }
    // Where check k of the flat starts, mirrored about the middle.
    function at(k) {
        const n = root.count
        const wide = root.to - root.from
        return k <= n / 2 ? root.from + Math.round(k * wide / n) : root.to - Math.round((n - k) * wide / n)
    }
    // How many whole checks fit in the corner beside a row.
    function room(reach, line) {
        if (!(reach > 0) || !(root.cornerRise > 0)) return 0
        const t = Math.min(1, line * root.check / root.cornerRise)
        const clear = Skin.stepped ? (t >= 1 ? reach : t >= 0.5 ? reach / 2 : 0)
            : reach * Math.sqrt(1 - (1 - t) * (1 - t))
        return Math.floor(clear / root.check + 0.01)
    }
    // The checks past one end of the flat; side is -1 at the left, 1 at the
    // right. The first one out, i = 1, is the other kind from the flat's last.
    function past(side, corner, flare, line, odd) {
        const edge = side < 0 ? root.from : root.to
        const put = function (a, b, out) {
            return root.cell(Math.min(edge + side * a, edge + side * b), Math.max(edge + side * a, edge + side * b), line, out)
        }
        let path = ""
        if (flare > 0) {
            // On each tread as many checks as fit it best, over its whole width.
            const treads = Skin.stepped ? 2 : 1
            const each = Math.max(1, Math.round(flare / treads / root.check))
            for (let i = 1; i <= treads * each; i++) {
                if ((i % 2 === 1) !== odd) continue
                const out = Skin.stepped ? Math.round(root.flareRise * Math.ceil(i / each) / treads) : 0
                path += put(Math.round((i - 1) * flare / treads / each), Math.round(i * flare / treads / each), out)
            }
            return path
        }
        for (let i = odd ? 1 : 2; i <= root.room(corner, line); i += 2)
            path += put((i - 1) * root.check, i * root.check, 0)
        return path
    }
    // Every second check of a row: those whose number is odd, or even.
    function row(line, odd) {
        let path = root.past(-1, root.leftCorner, root.leftFlare, line, odd)
            + root.past(1, root.rightCorner, root.rightFlare, line, odd)
        for (let k = odd ? 1 : 0; k < root.count; k += 2)
            path += root.cell(root.at(k), root.at(k + 1), line, 0)
        return path
    }

    Shape {
        anchors.fill: parent
        visible: root.drawn
        ShapePath {
            strokeWidth: -1
            fillColor: Theme.thread
            PathSvg { path: root.drawn ? root.row(0, true) + root.row(1, false) + root.row(2, true) : "" }
        }
        ShapePath {
            strokeWidth: -1
            fillColor: Theme.weft
            PathSvg { path: root.drawn ? root.row(1, true) : "" }
        }
    }
}
