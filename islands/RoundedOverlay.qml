import qs.components
import qs.services
import Quickshell
import QtQuick

// The screen's round corners, behind the windows. A stepped skin (corners in
// services/Skin.qml) has none: the screen is as square as its windows.
Scope {
    BarVariants {
        allScreens: true

        PanelWindow {
            id: surround
            required property var modelData

            screen: surround.modelData.screen
            visible: !Skin.stepped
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
                anchors.top: parent.top
                anchors.left: parent.left
                cornerPosition: scoopPosition.bottomRight
            }

            ScoopShape {
                anchors.top: parent.top
                anchors.right: parent.right
                cornerPosition: scoopPosition.bottomLeft
            }

            ScoopShape {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                cornerPosition: scoopPosition.topRight
            }

            ScoopShape {
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                cornerPosition: scoopPosition.topLeft
            }
        }
    }
}
