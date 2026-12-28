import qs.services
import QtQuick
import QtQuick.Shapes

// The shell's box. It takes a Rectangle's own properties and stands in for
// one as it is: with round corners it is one. In a stepped skin (corners in
// services/Skin.qml) any radius above 0 means a check cut out of each corner.
Item {
    id: root

    property color color: "white"
    property real radius: 0
    // Round corners only: one corner's own, as a Rectangle has them.
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    // Stepped corners only: how deep each is cut, and in how many steps.
    property real notch: radius > 0 ? Math.min(Theme.check, Math.max(1, Math.floor(Math.min(width, height) / 5))) : 0
    property int steps: 1
    // The row that is chosen: outlined, or with a bar of thread down its
    // left end, in the column the notches leave (mark in the skin). Its fill
    // is still the row's to give, and it keeps Theme.markRoom clear.
    property bool mark: false

    component Edge: QtObject {
        property real width: 0
        property color color: "black"
    }
    readonly property Edge border: Edge {}

    readonly property bool outlined: mark && !Skin.barred
    readonly property real edgeWidth: outlined ? Theme.selectedBorderWidth : border.width
    readonly property color edgeColor: outlined ? Theme.selectedBorder : border.color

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

    Rectangle {
        anchors.fill: parent
        visible: !Skin.stepped
        color: root.color
        radius: root.radius
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        border.width: root.edgeWidth
        border.color: root.edgeColor
    }

    // Not there at all with round corners: there are a hundred plates.
    Loader {
        anchors.fill: parent
        active: Skin.stepped
        sourceComponent: Shape {
            id: cut
            readonly property bool edged: root.edgeWidth > 0 && root.edgeColor.a > 0
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: root.color
                PathSvg { path: root.color.a > 0 ? root.outline(cut.edged ? root.edgeWidth : 0) : "" }
            }
            // The edge is a fill too, the box less the box inside it: a
            // stroke would sit half on either side of the line.
            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: cut.edged ? root.edgeColor : "transparent"
                fillRule: ShapePath.OddEvenFill
                PathSvg { path: cut.edged ? root.outline(0) + root.outline(root.edgeWidth) : "" }
            }
        }
    }

    Rectangle {
        visible: root.mark && Skin.barred
        y: Skin.stepped ? root.notch : root.radius
        width: Theme.check
        height: root.height - 2 * y
        color: Theme.thread
    }
}
