import QtQuick

// One frame of a strip of Hoox's pictures (models/HooxSprites.js): the
// picture, moved along behind a hole of a frame's size. `cut` is its entry
// there, `at` the frame, `unit` one art pixel. Used for himself and his
// sign (HorseSprite) and for what he runs past (HorseCourse).
Item {
    id: hole
    property var cut: null
    property int at: 0
    property url picture
    property real unit: 2
    signal failed()

    width: hole.cut ? hole.cut.w * hole.unit : 0
    height: hole.cut ? hole.cut.h * hole.unit : 0
    // One frame needs no hole, and nothing to clip is cheaper.
    clip: !!hole.cut && hole.cut.n > 1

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
