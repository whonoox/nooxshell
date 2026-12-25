import QtQuick
import QtQuick.Effects

// Calm matrix rain on a fogged window, shared by the lock screen and the
// screensaver. The characters are the trails: a drop is solid, and each one it
// leaves behind loses its colour to become a clear window of its own shape, which
// then mists over. The fog is drawn once; only the narrow drops change per frame.
Item {
  id: rain

  // The wallpaper to fog over.
  property Item backdrop: null
  property color color: "#92be92"
  property bool running: true

  readonly property string symbols: "2598Z*):.\"=+-¦|_ｦｱｳｴｵｶｷｹｺｻｼｽｾｿﾀﾂﾃﾅﾆﾇﾈﾊﾋﾎﾏﾐﾑﾒﾓﾔﾕﾗﾘﾜሀለሐመሠረሰሸቀበተቸኀነኘአከኸወዐዘዠየደጀገጠጨጰጸፀፈፐ፩፪፫፬፭"
  readonly property int cellWidth: 28
  readonly property int cellHeight: 32
  readonly property int rows: Math.ceil(height / cellHeight)
  readonly property int columns: Math.floor(width / 100)

  // Seconds of rain so far.
  property real now: 0

  // 30 steps a second already fade smoothly, at half the cost of every frame.
  Timer {
    interval: 33
    repeat: true
    running: rain.running && rain.visible
    onTriggered: rain.now += interval / 1000
  }

  // A layer, so the blur is worked out once and not on every frame.
  Item {
    anchors.fill: parent
    layer.enabled: true

    MultiEffect {
      anchors.fill: parent
      source: rain.backdrop
      autoPaddingEnabled: false
      blurEnabled: true
      blur: 1
      blurMax: 64
      blurMultiplier: 1.6
      brightness: 0.03
      contrast: -0.05
    }

    // White that leans towards the theme.
    Rectangle {
      anchors.fill: parent
      color: Qt.tint("#ffffff", Qt.alpha(rain.color, 0.22))
      opacity: 0.3
    }

    // The speckle of condensation, which also hides banding in the blur.
    Image {
      anchors.fill: parent
      source: "grain.png"
      fillMode: Image.Tile
      opacity: 0.05
    }
  }

  ShaderEffectSource {
    id: clearGlass
    sourceItem: rain.backdrop
    visible: false
    width: rain.width
    height: rain.height
  }

  // Every symbol once, for the drops to pick from: the letter in green, and in
  // red a slightly bolder one, so the clear shape reads through the fog.
  Grid {
    id: atlas
    visible: false
    layer.enabled: true
    columns: 16

    Repeater {
      model: rain.symbols.length

      Text {
        required property int index

        width: rain.cellWidth
        height: rain.cellHeight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        text: rain.symbols[index]
        color: "#ffff00"
        style: Text.Outline
        styleColor: "#ff0000"
        font.family: text >= "ሀ" && text <= "᎟" ? "Hibur Mono" : "monospace"
        font.pixelSize: 26
        font.bold: true
      }
    }
  }

  Repeater {
    model: rain.columns

    ShaderEffect {
      id: drop

      required property int index
      property real start: 0

      // Read by drop.frag.
      readonly property real time: rain.now - start
      property real seed: 0
      property real pace: 1 // seconds per character
      readonly property real rows: rain.rows
      readonly property real symbolCount: rain.symbols.length
      readonly property size grid: Qt.size(atlas.columns, Math.ceil(symbolCount / atlas.columns))
      readonly property rect area: Qt.rect(x / rain.width, 0, width / rain.width, height / rain.height)
      readonly property color ink: rain.color
      readonly property var glyphs: atlas
      readonly property var wallpaper: clearGlass

      // Longer than the slowest fall, with the time its last character takes to mist.
      readonly property bool done: time > rows * pace * 1.45 + 2.6
      onDoneChanged: if (done) Qt.callLater(fall)

      // Starts after a pause, so the glass opens fully misted.
      function fall() {
        const spacing = rain.width / rain.columns
        x = Math.round(index * spacing + Math.random() * (spacing - 2 * width))
        seed = Math.random() * 100
        pace = rain.cellHeight / (80 + Math.random() * 200)
        start = rain.now + Math.random() * (rows * pace * 0.4 + 1.5)
      }

      width: rain.cellWidth
      height: rows * rain.cellHeight
      visible: time > 0
      fragmentShader: "drop.frag.qsb"

      // The first drops come in one by one, not all together.
      Component.onCompleted: {
        fall()
        start += Math.random() * 10
      }
    }
  }
}
