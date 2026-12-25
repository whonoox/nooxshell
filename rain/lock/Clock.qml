import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import qs.Commons
import qs.Commons as Commons

// Lock screen clock: big hours over big minutes in NooxFont, cut out of the mist
// so the wallpaper shows clear through their outlines, and the date below.
Column {
  id: clock

  // The wallpaper behind the mist, filling the same item as this clock's Loader.
  property Item backdrop: null

  // A share of the screen, so the digits take up the same room whatever the
  // display scale or aspect ratio.
  readonly property real digitHeight: Math.round(Math.min(Window.width, Window.height) * 0.16)
  readonly property real digitPixelSize: Math.max(1, Math.round(100 * digitHeight / Math.max(1, reference.tightBoundingRect.height)))

  // The mist is pale, so the darker of the theme's two text colours.
  readonly property color ink: Commons.Color.background.hslLightness < Commons.Color.foreground.hslLightness
    ? Commons.Color.background : Commons.Color.foreground

  spacing: Math.round(digitHeight * 0.14)

  SystemClock {
    id: time
    precision: SystemClock.Minutes
  }

  // The height of a digit at a known size, to turn digitHeight into a font size.
  TextMetrics {
    id: reference
    font.family: "NooxFont"
    font.pixelSize: 100
    text: "0"
  }

  // PathText starts at the top of the digits themselves, without line padding.
  component Digits: Shape {
    property alias text: path.text
    property alias fill: shape.fillColor
    property alias stroke: shape.strokeColor

    anchors.horizontalCenter: parent.horizontalCenter
    width: metrics.tightBoundingRect.width
    height: clock.digitHeight
    preferredRendererType: Shape.CurveRenderer

    // PathText does not say when its own width changes.
    TextMetrics {
      id: metrics
      font: path.font
      text: path.text
    }

    ShapePath {
      id: shape
      strokeWidth: 3 // as the password field
      strokeColor: "transparent"
      fillColor: "transparent"
      joinStyle: ShapePath.RoundJoin

      PathText {
        id: path
        x: -metrics.tightBoundingRect.x
        font.family: reference.font.family
        font.pixelSize: clock.digitPixelSize
      }
    }
  }

  component Time: Column {
    property color fill: "transparent"
    property color stroke: "transparent"

    spacing: clock.spacing

    Digits { text: String(time.hours % 12 || 12).padStart(2, "0"); fill: parent.fill; stroke: parent.stroke } // 12-hour
    Digits { text: Qt.formatDateTime(time.date, "mm"); fill: parent.fill; stroke: parent.stroke }
  }

  Item {
    id: glass

    anchors.horizontalCenter: parent.horizontalCenter
    width: digits.width
    height: digits.height

    Time {
      id: digits
      visible: false
      layer.enabled: true
      fill: "white"
    }

    ShaderEffectSource {
      id: view
      visible: false
      width: glass.width
      height: glass.height
      sourceItem: clock.backdrop
      sourceRect: Qt.rect(clock.parent.x + glass.x, clock.parent.y + glass.y, width, height)
    }

    // A touch deeper and richer than through the mist, as in rain/drop.frag.
    MultiEffect {
      anchors.fill: parent
      source: view
      autoPaddingEnabled: false
      brightness: -0.08
      saturation: 0.2
      contrast: 0.1
      maskEnabled: true
      maskSource: digits
      maskThresholdMin: 0.5
      maskSpreadAtMin: 1
    }

    Time { stroke: clock.ink }
  }

  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    textFormat: Text.PlainText
    text: Qt.formatDateTime(time.date, "dddd, d MMMM")
    color: clock.ink
    font.family: Style.font.family
    font.pixelSize: Math.round(Style.font.heading * 1.125) // as the password field
  }
}
