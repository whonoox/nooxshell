.pragma library

// What components/Repel.qml shares between its instances: every island
// has one of its own, and components/repel.frag reads four slots at the
// most, so two islands moving at once must not write to the same one. It
// is also how the last of them to come to rest knows that it is the last,
// and that Hyprland can have its screen shader taken off again.
//
// A library, so that there is one of these and not one for each Repel.

var taken = [false, false, false, false]
var held = 0

// A free slot's number, or -1 when all four are busy.
function claim() {
    for (let i = 0; i < taken.length; i++) {
        if (!taken[i]) {
            taken[i] = true
            return i
        }
    }
    return -1
}

function release(slot) {
    if (slot >= 0 && slot < taken.length) taken[slot] = false
}

// An island has started to move: true when it is the first, and the
// shader has to be put on.
function hold() {
    held += 1
    return held === 1
}

// It has come to rest: true when it was the last.
function drop() {
    held = Math.max(0, held - 1)
    return held === 0
}
