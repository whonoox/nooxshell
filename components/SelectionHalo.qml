import qs.services
import QtQuick

// The shared selection plate (Theme.selectedFill edged in
// Theme.selectedBorder), drawn as a halo for a control whose own fill means
// something and must not change: a switch that is on, a Connect button. Put
// it inside the control; it sits behind it and reaches selectedHaloPad past
// its edges, with its corners kept concentric with the control's.
Plate {
    id: halo

    property bool active: false
    property real pad: Theme.selectedHaloPad
    // Untyped on purpose: not every parent is a Rectangle, so its radius is
    // looked up at run time (0 when it has none).
    readonly property var host: parent

    z: -1
    anchors.fill: parent
    anchors.margins: -pad
    radius: (host && host.radius !== undefined ? host.radius : 0) + pad
    // As round as the control is: a shield's halo is a shield.
    steps: host && host.steps !== undefined ? host.steps : 1
    notch: host && host.notch > 0 ? host.notch : Theme.check
    color: Theme.selectedFill
    border.width: Theme.selectedBorderWidth
    border.color: Theme.selectedBorder
    opacity: active ? 1 : 0
    visible: opacity > 0

    Behavior on opacity { NumberAnimation { duration: Theme.durationXs } }
}
