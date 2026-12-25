import QtQuick
import Quickshell
import Quickshell.Wayland

// Rain screensaver: the lock screen's rain, on every display, misting over the
// desktop. Any key, click, scroll or real mouse movement closes it.
// A Quickshell instance of its own, started by shims/omarchy-launch-screensaver.
ShellRoot {
  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: window

      required property var modelData

      screen: modelData
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      // Solid once misted over, so nothing behind it has to be drawn.
      color: rain.opacity < 1 ? "transparent" : "black"
      WlrLayershell.namespace: "org.omarchy.screensaver"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      Image {
        id: wallpaper
        anchors.fill: parent
        visible: false
        source: "file://" + Quickshell.env("RAIN_WALLPAPER")
        sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
      }

      Rain {
        id: rain
        anchors.fill: parent
        backdrop: wallpaper
        color: Quickshell.env("RAIN_COLOR")
        opacity: wallpaper.status === Image.Loading ? 0 : 1
        focus: true
        Keys.onPressed: Qt.quit()

        Behavior on opacity { NumberAnimation { duration: 1200; easing.type: Easing.InOutQuad } }
      }

      MouseArea {
        property point start: Qt.point(-1, -1)

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        cursorShape: Qt.BlankCursor
        onPressed: Qt.quit()
        onWheel: Qt.quit()
        onPositionChanged: mouse => {
          if (start.x < 0) start = Qt.point(mouse.x, mouse.y)
          else if (Math.hypot(mouse.x - start.x, mouse.y - start.y) > 12) Qt.quit()
        }
      }
    }
  }
}
