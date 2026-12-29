pragma ComponentBehavior: Bound
import qs.components
import qs.services
import QtQuick
import "Days.js" as Days

Column {
    id: root

    required property var plugin

    readonly property date today: root.plugin.now
    // How many months from this one the page is. The clock makes the page
    // anew each time it opens, on this month.
    property int ahead: 0
    readonly property var page: Days.shifted(root.today, root.ahead)
    readonly property int first: Days.firstDay(root.plugin.settings.week_starts, Qt.locale().firstDayOfWeek)
    readonly property bool ethiopian: root.plugin.settings.ethiopian
    readonly property int cell: 34

    width: 7 * root.cell
    spacing: Theme.spacing / 2

    WheelHandler {
        // One notch, one page.
        property real turned: 0
        onWheel: function (event) {
            turned += event.angleDelta.y
            if (Math.abs(turned) < 120) return
            root.ahead += turned > 0 ? -1 : 1
            turned = 0
        }
    }

    component Arrow: Item {
        id: arrow
        required property string glyph
        signal pressed()
        width: 26
        height: 26

        SelectionHalo {
            active: arrowMouse.containsMouse
            pad: 0
            radius: 6
        }
        Text {
            anchors.centerIn: parent
            text: arrow.glyph
            color: Theme.lightForeground
            font.family: Theme.fontFamily
            font.pixelSize: 16
        }
        MouseArea {
            id: arrowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: arrow.pressed()
        }
    }

    Item {
        width: root.width
        height: 26

        Arrow {
            anchors.left: parent.left
            // nf-md-chevron_left
            glyph: "\u{f0141}"
            onPressed: root.ahead -= 1
        }

        // A click on the month's name goes back to this one.
        Text {
            anchors.centerIn: parent
            text: Qt.locale().standaloneMonthName(root.page.month) + " " + root.page.year
            color: Theme.foreground
            font.family: Theme.displayFont
            font.pixelSize: Theme.readoutSize
            font.weight: Theme.titleWeight
            font.capitalization: Font.AllUppercase

            MouseArea {
                anchors.fill: parent
                enabled: root.ahead !== 0
                cursorShape: Qt.PointingHandCursor
                onClicked: root.ahead = 0
            }
        }

        Arrow {
            anchors.right: parent.right
            // nf-md-chevron_right
            glyph: "\u{f0142}"
            onPressed: root.ahead += 1
        }
    }

    // The Ethiopian months the page runs over, which start within ours.
    Text {
        width: root.width
        visible: root.ethiopian
        horizontalAlignment: Text.AlignHCenter
        text: {
            const from = root.plugin.ethiopianDate(new Date(root.page.year, root.page.month, 1))
            const to = root.plugin.ethiopianDate(new Date(root.page.year, root.page.month + 1, 0))
            return from.monthName + (from.year === to.year ? "" : " " + from.year) + " - " + to.monthName + " " + to.year
        }
        color: Theme.orange
        font.family: Theme.fontFamily
        font.pixelSize: 11
    }

    Row {
        Repeater {
            model: 7
            Text {
                required property int index
                width: root.cell
                horizontalAlignment: Text.AlignHCenter
                text: Qt.locale().standaloneDayName((root.first + index) % 7, Locale.ShortFormat)
                color: Theme.darkForeground
                font.family: Theme.fontFamily
                font.pixelSize: 10
            }
        }
    }

    Grid {
        columns: 7

        Repeater {
            model: Days.cells(root.page.year, root.page.month, root.first)

            Item {
                id: day
                required property int modelData
                readonly property bool now: root.ahead === 0 && day.modelData === root.today.getDate()
                width: root.cell
                height: root.ethiopian ? 34 : 26

                Plate {
                    anchors.fill: parent
                    anchors.margins: 1
                    visible: day.now
                    radius: 6
                    color: Theme.brand
                }
                Column {
                    anchors.centerIn: parent
                    visible: day.modelData > 0
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: day.modelData
                        color: day.now ? Theme.bgc : Theme.foreground
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: day.now ? Font.Bold : Font.Normal
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: root.ethiopian
                        text: day.modelData > 0
                            ? root.plugin.ethiopianDate(new Date(root.page.year, root.page.month, day.modelData)).day : ""
                        color: day.now ? Theme.bgc : Theme.darkForeground
                        font.family: Theme.fontFamily
                        font.pixelSize: 9
                    }
                }
            }
        }
    }
}
