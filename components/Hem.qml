import qs.services
import QtQuick
import QtQuick.Shapes

// The checked band a dunguza cloth is hemmed with: three rows of checks,
// yellow round red on the black. It runs to its own ends on whole checks,
// centred in what it is given, and steps in with the corner it lies in.
Item {
    id: root

    // Which side of it the cloth ends on.
    property bool atBottom: true
    // How far the row furthest from that side reaches out past the band's
    // ends, where the island's corner has stepped back.
    property real stepLeft: 0
    property real stepRight: 0

    readonly property int check: Theme.check
    height: 3 * check

    component Row: ShapePath {
        id: row
        property int line: 0
        property bool odd: false
        readonly property bool wide: line === 0
        readonly property real from: wide ? -root.stepLeft : 0
        readonly property real to: root.width + (wide ? root.stepRight : 0)
        // Whole pairs of checks, and one more to end as it began.
        readonly property int pairs: Math.max(0, Math.floor((to - from - root.check) / (2 * root.check)))
        readonly property real reach: (2 * pairs + 1) * root.check
        readonly property real begin: Math.round(from + (to - from - reach) / 2) + (odd ? root.check : 0)
        readonly property real level: (root.atBottom ? line + 0.5 : 2.5 - line) * root.check

        strokeWidth: root.check
        fillColor: "transparent"
        capStyle: ShapePath.FlatCap
        strokeStyle: ShapePath.DashLine
        dashPattern: [1, 1]
        startX: begin
        startY: level
        PathLine {
            x: Math.max(row.begin, row.begin + row.reach - (row.odd ? 2 * root.check : 0))
            y: row.level
        }
    }

    // line 0 is the row nearest the content.
    Shape {
        anchors.fill: parent
        visible: root.width > 4 * root.check
        Row { line: 0; odd: true; strokeColor: Theme.thread }
        Row { line: 1; strokeColor: Theme.thread }
        Row { line: 1; odd: true; strokeColor: Theme.weft }
        Row { line: 2; odd: true; strokeColor: Theme.thread }
    }
}
