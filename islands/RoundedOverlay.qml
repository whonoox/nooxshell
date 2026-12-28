import qs.components
import qs.services
import Quickshell
import QtQuick

// What runs round every screen behind the windows: the screen's round
// corners, or in a threaded skin (edge in services/Skin.qml) the selvedge, a
// line in the gap the windows leave. The islands pick that up where they come
// out and lead it round themselves (components/ScoopContour.qml), so what is
// seen is one thread that steps aside for each of them.
Scope {
    BarVariants {
        allScreens: true

        PanelWindow {
            id: surround
            required property var modelData

            screen: surround.modelData.screen
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            color: 'transparent'
            aboveWindows: false
            exclusionMode: ExclusionMode.Normal
            // Nothing here to click: the wallpaper below keeps the pointer.
            mask: Region {}

            ScoopShape {
                visible: !Skin.threaded
                anchors.top: parent.top
                anchors.left: parent.left
                cornerPosition: scoopPosition.bottomRight
            }

            ScoopShape {
                visible: !Skin.threaded
                anchors.top: parent.top
                anchors.right: parent.right
                cornerPosition: scoopPosition.bottomLeft
            }

            ScoopShape {
                visible: !Skin.threaded
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                cornerPosition: scoopPosition.topRight
            }

            ScoopShape {
                visible: !Skin.threaded
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                cornerPosition: scoopPosition.topLeft
            }

            component Thread: Rectangle {
                visible: Skin.threaded
                color: Theme.thread
                implicitWidth: Theme.borderWidth
                implicitHeight: Theme.borderWidth
            }

            Thread { anchors { left: parent.left; right: parent.right; top: parent.top } }
            Thread { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } }
            Thread { anchors { left: parent.left; top: parent.top; bottom: parent.bottom } }
            Thread { anchors { right: parent.right; top: parent.top; bottom: parent.bottom } }
        }
    }
}
