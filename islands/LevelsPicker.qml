import qs.components
import Quickshell
import QtQuick

// The left edge (hover to open). Volume and brightness come out at the same
// place on it, so resting the pointer there offers both: the volume glyph
// (muted while the output is) and the brightness glyph (muted where the
// display's brightness cannot be read). A click opens that island exactly
// as its shortcut does: Super+Ctrl+A, the volume island with every output
// device; Super+Ctrl+D, the brightness HUD.
Scope {
    id: levels

    required property AudioBar audio
    required property BrightnessBar brightness

    HoverPicker {
        position: "centerLeft"
        namespace: "levels-picker-main"
        blocked: !(levels.audio.hideBar && levels.brightness.hideBar)
        choices: [
            { key: "volume", glyph: levels.audio.muted ? "\u{eee8}" : "\u{f028}", on: !levels.audio.muted },
            { key: "brightness", glyph: "\u{f522}", on: levels.brightness.available }
        ]
        onPicked: function (key) {
            if (key === "volume") levels.audio.cycle()
            else levels.brightness.open()
        }
    }
}
