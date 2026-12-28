pragma Singleton
import QtQuick

// The skin: how the shell is drawn, as Theme is what it is coloured with.
//
// A skin belongs to an Omarchy theme. The theme carries it as a file of its
// own, nooxshell.toml beside its colors.toml, and Omarchy copies that along
// with the rest when the theme is set; services/Theme.qml reads it and hands
// it to apply(). A theme without one, Omarchy's own and anybody's, wears
// nooxshell's look, which is what every property here starts as.
//
// The file only chooses among what is drawn here. It is never code: a theme
// may come from anywhere. A new skin is a new nooxshell.toml, and only a
// trait nobody has drawn yet needs QML: another value here, and the
// component that draws it.
//
// hypr/quickshell-islands.lua reads window_rounding and window_border from
// the same file, for a `hyprctl reload`.
QtObject {
    id: root

    // corners: "round", or "stepped": stairs on the islands
    // (components/ScoopContour.qml), a notch on the controls
    // (components/Plate.qml).
    readonly property bool stepped: root.corners === "stepped"
    // edge: "hairline", the near-invisible border the compositor's blur
    // shows through, or "thread": an opaque line in the accent, round every
    // screen and round each island as it comes out.
    readonly property bool threaded: root.edge === "thread"
    // hem: "none", or "checks": the band along an open panel's far side
    // (components/Hem.qml).
    readonly property bool hemmed: root.hem === "checks"
    // divider: "line", or "stitch" (components/Divider.qml).
    readonly property bool stitched: root.divider === "stitch"
    // mark: the chosen row has an "outline", or a "bar" down its left end
    // (Plate's `mark`).
    readonly property bool barred: root.mark === "bar"
    // meters: an empty one is a thin "accent", or "hide": the brown that
    // the theme's orange makes on its background.
    readonly property bool hidden: root.meters === "hide"
    // day_names: "system", or "wolaytta", on the opened clock.
    readonly property bool wolayttaDays: root.dayNames === "wolaytta"

    property string corners: "round"
    property string edge: "hairline"
    property string hem: "none"
    property string divider: "line"
    property string mark: "outline"
    property string meters: "accent"
    property string dayNames: "system"
    // ethiopian_date: that calendar's date under the other one.
    property bool ethiopianDate: false
    // The windows' corners; -1 follows the islands' (rounding in
    // config.toml). And the line Hyprland draws round each window.
    property int windowRounding: -1
    property int windowBorder: 0

    // d: the file's keys and values as text, or an empty object. Whatever is
    // missing or unknown is nooxshell's own.
    function apply(d) {
        const one = function (key, choices) {
            const value = String(d[key] || "").toLowerCase()
            return choices.indexOf(value) >= 0 ? value : choices[0]
        }
        const whole = function (key, most, fallback) {
            const value = parseInt(d[key], 10)
            return isFinite(value) && value >= 0 ? Math.min(most, value) : fallback
        }
        root.corners = one("corners", ["round", "stepped"])
        root.edge = one("edge", ["hairline", "thread"])
        root.hem = one("hem", ["none", "checks"])
        root.divider = one("divider", ["line", "stitch"])
        root.mark = one("mark", ["outline", "bar"])
        root.meters = one("meters", ["accent", "hide"])
        root.dayNames = one("day_names", ["system", "wolaytta"])
        root.ethiopianDate = one("ethiopian_date", ["false", "true"]) === "true"
        root.windowRounding = whole("window_rounding", 20, -1)
        root.windowBorder = whole("window_border", 6, 0)
    }
}
