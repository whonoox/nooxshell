import qs.services
import QtQuick
import QtQuick.Shapes

// A seam: the line between two parts of a panel, sewn rather than ruled.
// Lay it out like the 1 px Rectangle it stands in for.
Item {
    id: root

    property color color: Theme.stitch
    property bool vertical: false
    implicitWidth: vertical ? 2 : 0
    implicitHeight: vertical ? 0 : 2

    readonly property real run: vertical ? height : width

    Shape {
        anchors.fill: parent
        ShapePath {
            strokeWidth: 2
            strokeColor: root.color
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            strokeStyle: ShapePath.DashLine
            // 8 px on, 4 off, begun so that both ends are a whole stitch.
            dashPattern: [4, 2]
            startX: root.vertical ? 1 : Math.max(0, Math.floor(((root.run - 8) % 12) / 2))
            startY: root.vertical ? Math.max(0, Math.floor(((root.run - 8) % 12) / 2)) : 1
            PathLine {
                x: root.vertical ? 1 : root.width - Math.floor(((root.run - 8) % 12) / 2)
                y: root.vertical ? root.height - Math.floor(((root.run - 8) % 12) / 2) : 1
            }
        }
    }
}
