import QtQuick

// A plugin in the top-right corner, beside Wi-Fi and Bluetooth: a button in
// the picker that comes out there, and a panel. It says what they show;
// nooxshell has the window, its motion, the keyboard, Esc, the click outside
// and the other monitors (components/CornerPanel.qml).
Plugin {
    // The button: a glyph, in the shell's font unless glyphFont names
    // another, in the accent while lit and muted while not. Not available, it
    // is left out of the picker.
    property string glyph: ""
    property string glyphFont: ""
    property bool lit: false
    property bool available: true

    // The panel's title, the plugin's name unless this says otherwise, a few
    // words at its right, and a control after them, such as a switch.
    property string title: ""
    property string status: ""
    property Component action: null
    // The rest of the panel. Its width is given, its height is its own. It
    // is made as the panel opens and destroyed once it has gone, so what
    // runs in it stops with it.
    property Component content: null
    // Held between 280 and 440.
    property int panelWidth: 360

    // True while another window needs the keyboard and the pointer, as a
    // password dialog does: the panel stays and lets go of both.
    property bool yielding: false

    // The picker is coming out, with this plugin's button in it: the moment
    // to read whether it is lit, once.
    signal peek()

    // Asked when Esc is pressed. True if there was something to undo first
    // (a field to clear); false closes the panel.
    function back(): bool { return false }
}
