pragma ComponentBehavior: Bound
import qs.services
import QtQuick
import "../models/HooxSprites.js" as Sprites

// Hoox as he is just now: one frame of one pose, the sign over his head and
// what he says. It only draws. What he does, and when the next frame is
// due, is islands/Hoox.qml's, so that his two windows show the same.
//
// A pose is one small picture with its frames side by side, and a frame is
// that picture moved along behind a hole its size: a frame costs the shell
// one property and the GPU one quad. Only the pose on show is loaded.
//
// footX and footY are the point he stands on, angle the way his feet are
// turned (0 down, 90 to the left, 180 up, 270 to the right).
Item {
    id: root

    property string pose: "stand"
    property int frame: 0
    property string sign: ""
    property int signFrame: 0
    property string words: ""

    property real footX: 0
    property real footY: 0
    property int angle: 0
    property int facing: 1
    // One art pixel, in the window's. A whole number of the screen's own,
    // or the art would shimmer as he moves.
    property real pixel: 2
    // Where the pictures are, as a URL that ends in a slash.
    property url pictures

    // A picture did not load (the dyed copies have been cleared away).
    signal lost()

    anchors.fill: parent

    readonly property var strip: Sprites.poses[root.pose] || Sprites.poses.stand
    readonly property var mark: root.sign !== "" && root.words === "" ? Sprites.signs[root.sign] : null
    readonly property var markAt: root.strip.at || [31, 42]

    // A point of his, ahead of his feet and up from them in art pixels, in
    // the window.
    function spot(ahead, up) {
        const x = ahead * root.facing * root.pixel
        const y = -up * root.pixel
        switch (root.angle) {
            case 90: return Qt.point(root.footX - y, root.footY + x)
            case 180: return Qt.point(root.footX - x, root.footY - y)
            case 270: return Qt.point(root.footX + y, root.footY - x)
        }
        return Qt.point(root.footX + x, root.footY + y)
    }

    component Strip: Item {
        id: hole
        property var cut: null
        property int at: 0
        property url picture
        property real unit: 2
        signal failed()

        width: hole.cut ? hole.cut.w * hole.unit : 0
        height: hole.cut ? hole.cut.h * hole.unit : 0
        clip: true

        Image {
            x: hole.cut ? -hole.at * hole.cut.w * hole.unit : 0
            width: hole.cut ? hole.cut.w * hole.cut.n * hole.unit : 0
            height: hole.height
            source: hole.picture
            // Read as it is asked for: the pictures are a kilobyte or two,
            // and a frame without him would show.
            asynchronous: false
            smooth: false
            mipmap: false
            onStatusChanged: if (status === Image.Error) hole.failed()
        }
    }

    Item {
        x: root.footX
        y: root.footY
        rotation: root.angle
        transformOrigin: Item.TopLeft

        Strip {
            x: root.strip.x * root.pixel
            y: root.strip.y * root.pixel
            cut: root.strip
            at: root.frame
            unit: root.pixel
            picture: root.pictures + root.pose + ".png"
            onFailed: root.lost()
            transform: Scale {
                origin.x: -root.strip.x * root.pixel
                xScale: root.facing
            }
        }
    }

    Strip {
        readonly property point middle: root.mark
            ? root.spot(root.markAt[0], root.markAt[1] + root.mark.h / 2) : Qt.point(0, 0)
        visible: root.mark !== null
        cut: root.mark
        at: root.signFrame
        unit: root.pixel
        picture: root.mark ? root.pictures + "sign-" + root.sign + ".png" : ""
        x: middle.x - width / 2
        y: middle.y - height / 2
        onFailed: root.lost()
    }

    // His bubble: over his head on the bottom edge, under it on the top
    // one, and on the sides past his nose, where there is room for a line.
    Rectangle {
        id: bubble
        readonly property bool upright: root.angle === 0 || root.angle === 180
        readonly property point head: root.spot(17, root.strip.h + 5)
        readonly property point nose: root.spot(34, 6)
        // Kept while it fades.
        property string line: ""
        readonly property bool shown: root.words !== ""
        onShownChanged: if (shown) line = root.words
        Connections {
            target: root
            function onWordsChanged() { if (root.words !== "") bubble.line = root.words }
        }

        width: Math.ceil(said.width) + 20
        height: Math.ceil(said.height) + 12
        x: Math.round(Math.max(6, Math.min(root.width - width - 6, upright ? head.x - width / 2
            : root.angle === 90 ? nose.x : nose.x - width)))
        y: Math.round(Math.max(6, Math.min(root.height - height - 6,
            root.angle === 0 ? head.y - height - 6 : root.angle === 180 ? head.y + 6
            : nose.y > root.footY ? nose.y : nose.y - height)))
        color: Theme.bgc
        border.width: 1
        border.color: Theme.muted
        radius: Theme.plateRadius
        opacity: shown ? 1 : 0
        visible: opacity > 0
        scale: shown ? 1 : 0.92
        transformOrigin: root.angle === 180 ? Item.Top : Item.Bottom
        Behavior on opacity { NumberAnimation { duration: Theme.durationXs; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Theme.durationMd; easing.type: Easing.OutBack } }

        // Its tail, in his own pixels.
        Repeater {
            model: bubble.upright ? 3 : 0
            Rectangle {
                required property int index
                readonly property real step: root.pixel
                width: (5 - 2 * index) * step
                height: step
                x: Math.round(Math.max(bubble.radius, Math.min(bubble.width - bubble.radius - 5 * step,
                    bubble.head.x - bubble.x - 2.5 * step))) + index * step
                y: root.angle === 0 ? bubble.height - 1 + index * step : 1 - (index + 1) * step
                color: Theme.bgc
            }
        }

        Text {
            id: said
            x: 10
            y: 6
            width: Math.min(implicitWidth, 220)
            text: bubble.line
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            font.family: Theme.fontFamily
            font.pixelSize: 12
            color: Theme.foreground
        }
    }
}
