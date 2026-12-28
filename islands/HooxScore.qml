import qs.components
import qs.services
import Quickshell
import Quickshell.Wayland
import QtQuick

// The score of Hoox's run (islands/Hoox.qml, which owns this): an island like
// the others, out of the bottom left corner under his feet, for him to leap
// off, and back into it once the run is over. It is only
// looked at: a click on it is a click on the course.
PanelWindow {
    id: panel

    required property int points
    // The one to beat, 0 for none yet. It stays what it was as the run
    // began, so that a new best still shows as one when it is over.
    required property int best
    required property bool shown
    // How much of the bottom edge it takes, out or not.
    // A stepped corner cuts deeper into its end than a round one.
    readonly property real breadth: Math.ceil(line.width + Theme.rounding + Theme.spacing * 2.5
        + (Skin.stepped ? Theme.plateEndPad : Theme.spacing * 1.5) + Theme.borderWidth)
    // How high its flat top is now, which he stands on before he sets off:
    // inside its border, or on it where that is opaque and drawn over him.
    readonly property real top: Math.max(0, scoop.depth - (Skin.threaded ? 0 : Theme.borderWidth) - Theme.rounding * scoop.depthScale)

    function cheer() { bump.restart() }

    visible: panel.shown || islandReveal.value > 0 || repel.busy
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "companion-score-main"
    WlrLayershell.layer: Theme.islandLayer
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {}

    // The windows around the island give way as it moves.
    Repel { id: repel; around: scoop; ground: false }

    Item {
        id: card
        x: 0
        y: panel.height - card.height - islandReveal.offset
        // The workspace island's measures, in the corner below it.
        width: widthSpring.value
        height: Theme.topIslandHeight + Theme.rounding

        // Out of the bottom edge and back; see Reveal and ScoopV2.
        Reveal {
            id: islandReveal
            shown: panel.shown
            travel: card.height
        }
        Spring {
            id: widthSpring
            animated: islandReveal.value > 0
            held: !islandReveal.shown
            target: panel.breadth
        }

        ScoopV2 {
            id: scoop
            anchors.fill: parent
            position: "bottomLeft"
            color: Theme.bgc
            radius: Theme.rounding
            cornerRadius: Theme.rounding
            offset: islandReveal.swing
        }

        Item {
            id: line
            x: Theme.spacing * 2.5
            // The island's inside: under the flare and the border.
            y: Theme.rounding + Theme.borderWidth
            width: figures.advanceWidth + (panel.best > 0 ? Theme.spacing * 2 + toBeat.implicitWidth : 0)
            height: Theme.topIslandHeight - Theme.borderWidth
            opacity: scoop.contentOpacity

            // As wide whatever the figures are.
            TextMetrics {
                id: figures
                font: tally.font
                text: "00000"
            }

            Text {
                id: tally
                // Between the border and the screen's edge; see TimeBar.
                anchors.baseline: parent.verticalCenter
                anchors.baselineOffset: Theme.titleCapHeight / 2 + Theme.borderWidth / 2
                text: String(panel.points).padStart(5, "0")
                textFormat: Text.PlainText
                color: panel.best > 0 && panel.points > panel.best ? Theme.brand : Theme.foreground
                font.family: Theme.displayFont
                font.pixelSize: Theme.titleSize
                font.weight: Theme.titleWeight

                SequentialAnimation {
                    id: bump
                    NumberAnimation { target: tally; property: "scale"; to: 1.12; duration: 70 }
                    NumberAnimation { target: tally; property: "scale"; to: 1; duration: Theme.durationMd; easing.type: Easing.OutCubic }
                }
            }

            // Not a Row, whose width is a frame late: he asks how wide this is
            // and sets off in one go.
            Item {
                id: toBeat
                implicitWidth: trophy.implicitWidth + Theme.spacing + bestFigures.implicitWidth
                x: figures.advanceWidth + Theme.spacing * 2
                height: parent.height
                visible: panel.best > 0
                opacity: 0.65

                // nf-md-trophy
                Text {
                    id: trophy
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: Theme.borderWidth / 2
                    text: "\u{f0538}"
                    textFormat: Text.PlainText
                    color: Theme.foreground
                    font.family: Theme.fontFamily
                    font.pixelSize: 16
                }
                Text {
                    id: bestFigures
                    x: trophy.implicitWidth + Theme.spacing
                    y: tally.y + tally.baselineOffset - bestFigures.baselineOffset
                    text: String(panel.best)
                    textFormat: Text.PlainText
                    color: Theme.foreground
                    font.family: Theme.displayFont
                    font.pixelSize: Theme.readoutSize
                    font.weight: Theme.titleWeight
                }
            }
        }
    }
}
