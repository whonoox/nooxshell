import qs.services
import QtQuick
import QtQuick.Shapes

// The line between two parts of a panel: ruled, or sewn (divider in the
// skin). Lay it out by its length; how thick it is is its own.
Item {
    id: root

    property color color: Theme.dividerColor
    property bool vertical: false
    readonly property int thickness: Skin.stitched ? 2 : 1
    implicitWidth: vertical ? thickness : 0
    implicitHeight: vertical ? 0 : thickness

    Rectangle {
        anchors.fill: parent
        visible: !Skin.stitched
        color: root.color
    }

    Loader {
        anchors.fill: parent
        active: Skin.stitched
        sourceComponent: Shape {
            id: seam
            readonly property real run: root.vertical ? root.height : root.width
            // 8 px on, 4 off, begun so that both ends are a whole stitch.
            readonly property real ends: Math.floor(((seam.run - 8) % 12) / 2)
            ShapePath {
                strokeWidth: 2
                strokeColor: root.color
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                strokeStyle: ShapePath.DashLine
                dashPattern: [4, 2]
                startX: root.vertical ? 1 : Math.max(0, seam.ends)
                startY: root.vertical ? Math.max(0, seam.ends) : 1
                PathLine {
                    x: root.vertical ? 1 : root.width - seam.ends
                    y: root.vertical ? root.height - seam.ends : 1
                }
            }
        }
    }
}
