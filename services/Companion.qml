pragma Singleton
import QtQuick

// What the rest of the shell tells the companion (islands/Hoox.qml):
// things that happen, and where the islands are. Nothing here runs, and
// with the companion off nobody is listening.
QtObject {
    id: root

    // Something happened. kind is one of the reactions in
    // models/HorseMind.js, data what goes into his words, or null.
    signal happened(string kind, var data)

    function tell(kind, data) {
        root.happened(kind, data === undefined ? null : data)
    }

    // The islands, by their Repel, which measures the outline as it moves
    // anyway. They are ground to him: he walks over the shallow ones and is
    // lifted when one comes out under him.
    property var ledges: []

    // The outline of one of them changed.
    signal ledgeMoved(var ledge)

    function addLedge(ledge) {
        root.ledges.push(ledge)
    }

    function removeLedge(ledge) {
        const at = root.ledges.indexOf(ledge)
        if (at >= 0) root.ledges.splice(at, 1)
    }
}
