import qs.services
import QtQuick
import QtQuick.Shapes

// The shell's box: a Rectangle with a check cut out of each corner instead
// of a round one. It takes a Rectangle's own properties, so it stands in for
// one as it is: any radius above 0 means notched corners.
Item {
    id: root

    property color color: Theme.bgc
    property real radius: 0
    // How deep the corner is cut, and in how many steps.
    property real notch: radius > 0 ? Math.min(Theme.check, Math.max(1, Math.floor(Math.min(width, height) / 5))) : 0
    property int steps: 1
    // The row that is chosen: a bar of thread down its left end, in the
    // column the notches leave.
    property bool mark: false

    component Edge: QtObject {
        property real width: 0
        property color color: "transparent"
    }
    readonly property Edge border: Edge {}

    // The box, its corners cut, `by` px in from the item's own edge.
    function outline(by) {
        const l = by
        const t = by
        const r = root.width - by
        const b = root.height - by
        if (r <= l || b <= t) return ""
        const n = root.notch
        const k = root.steps
        // From the corner's far side to its near one, a step at a time:
        // sx, sy point into the box from the corner cx, cy.
        function corner(cx, cy, sx, sy, upright) {
            let out = ""
            for (let i = 0; i < k; i++) {
                const a = n * (upright ? k - i : i)
                const c = n * (upright ? i : k - i)
                const a1 = n * (upright ? k - i - 1 : i + 1)
                const c1 = n * (upright ? i + 1 : k - i - 1)
                if (upright) {
                    out += "L" + (cx + sx * a) + " " + (cy + sy * c1)
                    out += "L" + (cx + sx * a1) + " " + (cy + sy * c1)
                } else {
                    out += "L" + (cx + sx * a1) + " " + (cy + sy * c)
                    out += "L" + (cx + sx * a1) + " " + (cy + sy * c1)
                }
            }
            return out
        }
        if (n <= 0) return "M" + l + " " + t + "L" + r + " " + t + "L" + r + " " + b + "L" + l + " " + b + "Z"
        return "M" + (l + n * k) + " " + t
            + "L" + (r - n * k) + " " + t
            + corner(r, t, -1, 1, true)
            + "L" + r + " " + (b - n * k)
            + corner(r, b, -1, -1, false)
            + "L" + (l + n * k) + " " + b
            + corner(l, b, 1, -1, true)
            + "L" + l + " " + (t + n * k)
            + corner(l, t, 1, 1, false)
            + "Z"
    }

    readonly property bool edged: border.width > 0 && border.color.a > 0

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: root.color
            PathSvg { path: root.color.a > 0 ? root.outline(root.edged ? root.border.width : 0) : "" }
        }
        // The edge is a fill too, the box less the box inside it: a stroke
        // would sit half on either side of the line.
        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: root.edged ? root.border.color : "transparent"
            fillRule: ShapePath.OddEvenFill
            PathSvg { path: root.edged ? root.outline(0) + root.outline(root.border.width) : "" }
        }
    }

    Rectangle {
        visible: root.mark
        y: root.notch
        width: Theme.check
        height: root.height - 2 * root.notch
        color: Theme.thread
    }
}
