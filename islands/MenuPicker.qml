import qs.components
import Quickshell
import QtQuick

// The bottom edge (hover to open). The menu comes up from its middle, and
// opening the whole of it for a pointer that only came to rest there is a
// lot: it takes the keyboard and a third of the screen. So resting there
// offers what the Space keys open instead, one button each
// (components/HoverPicker.qml): the Omarchy menu (Super+Space), the menu
// at Apps (Super+Alt+Space), the wallpaper picker (Super+Ctrl+Space) and
// the theme picker (Super+Shift+Ctrl+Space). A click does exactly what
// that shortcut does; the shortcuts still open each directly. It stays
// away while any of them is up.
Scope {
    id: picker

    required property OmarchyMenu menu
    required property WallpaperPicker wallpaper
    required property ThemePicker theme

    HoverPicker {
        position: "bottomCenter"
        namespace: "menu-picker-main"
        blocked: picker.menu.opened || picker.menu.isDismissing || picker.wallpaper.mapped || picker.theme.mapped
        choices: [
            // Omarchy's own mark, from the font Omarchy installs and its
            // bar's menu button uses; then nf-md-apps, nf-md-image,
            // nf-md-palette.
            { key: "menu", glyph: "\ue900", font: "omarchy", on: true },
            { key: "apps", glyph: "\u{f003b}", on: true },
            { key: "wallpaper", glyph: "\u{f02e9}", on: true },
            { key: "theme", glyph: "\u{f03d8}", on: true }
        ]
        onPicked: function (key) {
            if (key === "menu") picker.menu.toggle("root")
            else if (key === "apps") picker.menu.toggle("apps")
            else if (key === "wallpaper") picker.wallpaper.toggle()
            else picker.theme.toggle()
        }
    }
}
