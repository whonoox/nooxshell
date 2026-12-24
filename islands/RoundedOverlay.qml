import qs.components
import qs.services
import Quickshell
import QtQuick

// The selvedge: the yellow thread that runs round every screen, in the gap
// the windows leave at its edges. The islands pick it up where they come out
// and lead it round themselves (components/ScoopContour.qml), so what is seen
// is one thread that steps aside for each of them.
Scope {
    BarVariants {
        allScreens: true

        PanelWindow {
            id: selvedge
            required property var modelData

            screen: selvedge.modelData.screen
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

            component Thread: Rectangle {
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
