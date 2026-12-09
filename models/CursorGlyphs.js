.pragma library

// The X-Ray cursor's shapes: Phosphor icons (MIT), each one path in the
// 256-unit box the icons are drawn in.
//
// x, y   the hotspot in that box: the point that sits on the pointer
// size   how large it is drawn next to the arrow. The outlines are drawn
//        larger, or their lines would be too thin to see through
var glyphs = {
    // cursor (fill)
    arrow: { x: 36.72, y: 36.72, size: 1,
        path: "M220.49,207.8,207.8,220.49a12,12,0,0,1-17,0l-56.57-56.57L115,214.08l-.13.33A15.84,15.84,0,0,1,100.26,224l-.78,0a15.82,15.82,0,0,1-14.41-11L32.8,52.92A15.95,15.95,0,0,1,52.92,32.8L213,85.07a16,16,0,0,1,1.41,29.8l-.33.13-50.16,19.27,56.57,56.56A12,12,0,0,1,220.49,207.8Z" },
    // hand-pointing (fill): the tip of the finger
    point: { x: 112, y: 20, size: 1.1,
        path: "M224,104v50.93c0,46.2-36.85,84.55-83,85.06A83.71,83.71,0,0,1,80.6,215.4C58.79,192.33,34.15,136,34.15,136a16,16,0,0,1,6.53-22.23c7.66-4,17.1-.84,21.4,6.62l21,36.44a6.09,6.09,0,0,0,6,3.09l.12,0A8.19,8.19,0,0,0,96,151.74V32a16,16,0,0,1,16.77-16c8.61.4,15.23,7.82,15.23,16.43V104a8,8,0,0,0,8.53,8,8.17,8.17,0,0,0,7.47-8.25V88a16,16,0,0,1,16.77-16c8.61.4,15.23,7.82,15.23,16.43V112a8,8,0,0,0,8.53,8,8.17,8.17,0,0,0,7.47-8.25v-7.28c0-8.61,6.62-16,15.23-16.43A16,16,0,0,1,224,104Z" },
    // hand (fill)
    grab: { x: 128, y: 128, size: 1.1,
        path: "M216,64v90.93c0,46.2-36.85,84.55-83,85.06A83.71,83.71,0,0,1,72.6,215.4C50.79,192.33,26.15,136,26.15,136a16,16,0,0,1,6.53-22.23c7.66-4,17.1-.84,21.4,6.62l21,36.44a6.09,6.09,0,0,0,6,3.09l.12,0A8.19,8.19,0,0,0,88,151.74V48a16,16,0,0,1,16.77-16c8.61.4,15.23,7.82,15.23,16.43V112a8,8,0,0,0,8.53,8,8.17,8.17,0,0,0,7.47-8.25V32a16,16,0,0,1,16.77-16c8.61.4,15.23,7.82,15.23,16.43V120a8,8,0,0,0,8.53,8,8.17,8.17,0,0,0,7.47-8.25V64.45c0-8.61,6.62-16,15.23-16.43A16,16,0,0,1,216,64Z" },
    // hand-grabbing (fill): the same point as the open hand, so closing it
    // does not move it
    grabbing: { x: 128, y: 128, size: 1.1,
        path: "M216,104v48a88,88,0,0,1-176,0V136a16,16,0,0,1,32,0v8a8,8,0,0,0,16,0V88a16,16,0,0,1,32,0v16a8,8,0,0,0,16,0V88a16,16,0,0,1,32,0v16a8,8,0,0,0,16,0,16,16,0,0,1,32,0Z" },
    // cursor-text (bold)
    text: { x: 128, y: 128, size: 1.3,
        path: "M188,208a12,12,0,0,1-12,12H160a43.86,43.86,0,0,1-32-13.85A43.86,43.86,0,0,1,96,220H80a12,12,0,0,1,0-24H96a20,20,0,0,0,20-20V140H104a12,12,0,0,1,0-24h12V80A20,20,0,0,0,96,60H80a12,12,0,0,1,0-24H96a43.86,43.86,0,0,1,32,13.85A43.86,43.86,0,0,1,160,36h16a12,12,0,0,1,0,24H160a20,20,0,0,0-20,20v36h12a12,12,0,0,1,0,24H140v36a20,20,0,0,0,20,20h16A12,12,0,0,1,188,208Z" },
    // plus (bold)
    cross: { x: 128, y: 128, size: 1.3,
        path: "M228,128a12,12,0,0,1-12,12H140v76a12,12,0,0,1-24,0V140H40a12,12,0,0,1,0-24h76V40a12,12,0,0,1,24,0v76h76A12,12,0,0,1,228,128Z" },
    // arrows-horizontal (bold)
    resize: { x: 128, y: 128, size: 1.3,
        path: "M240.49,136.49l-32,32a12,12,0,0,1-17-17L203,140H53l11.52,11.51a12,12,0,0,1-17,17l-32-32a12,12,0,0,1,0-17l32-32a12,12,0,1,1,17,17L53,116H203l-11.52-11.51a12,12,0,0,1,17-17l32,32A12,12,0,0,1,240.49,136.49Z" },
    // arrows-out-line-horizontal (bold)
    split: { x: 128, y: 128, size: 1.3,
        path: "M140,40V216a12,12,0,0,1-24,0V40a12,12,0,0,1,24,0ZM88,116H45l11.52-11.51a12,12,0,0,0-17-17l-32,32a12,12,0,0,0,0,17l32,32a12,12,0,0,0,17-17L45,140H88a12,12,0,0,0,0-24Zm160.49,3.51-32-32a12,12,0,0,0-17,17L211,116H168a12,12,0,0,0,0,24h43l-11.52,11.51a12,12,0,0,0,17,17l32-32A12,12,0,0,0,248.49,119.51Z" },
    // arrows-out-cardinal (bold)
    move: { x: 128, y: 128, size: 1.3,
        path: "M87.51,64.49a12,12,0,0,1,0-17l32-32a12,12,0,0,1,17,0l32,32a12,12,0,0,1-17,17L140,53V96a12,12,0,0,1-24,0V53L104.49,64.49A12,12,0,0,1,87.51,64.49Zm64,127L140,203V160a12,12,0,0,0-24,0v43l-11.51-11.52a12,12,0,0,0-17,17l32,32a12,12,0,0,0,17,0l32-32a12,12,0,0,0-17-17Zm89-72-32-32a12,12,0,0,0-17,17L203,116H160a12,12,0,0,0,0,24h43l-11.52,11.51a12,12,0,0,0,17,17l32-32A12,12,0,0,0,240.49,119.51ZM53,140H96a12,12,0,0,0,0-24H53l11.52-11.51a12,12,0,1,0-17-17l-32,32a12,12,0,0,0,0,17l32,32a12,12,0,1,0,17-17Z" },
    // prohibit (bold)
    forbidden: { x: 128, y: 128, size: 1.2,
        path: "M128,20A108,108,0,1,0,236,128,108.12,108.12,0,0,0,128,20Zm84,108a83.6,83.6,0,0,1-16.75,50.28L77.72,60.75A84,84,0,0,1,212,128ZM44,128A83.6,83.6,0,0,1,60.75,77.72L178.28,195.25A84,84,0,0,1,44,128Z" },
    // hourglass (fill)
    wait: { x: 128, y: 128, size: 1,
        path: "M200,75.64V40a16,16,0,0,0-16-16H72A16,16,0,0,0,56,40V76a16.08,16.08,0,0,0,6.41,12.8L114.67,128,62.4,167.2A16.07,16.07,0,0,0,56,180v36a16,16,0,0,0,16,16H184a16,16,0,0,0,16-16V180.36a16,16,0,0,0-6.36-12.77L141.26,128l52.38-39.59A16.05,16.05,0,0,0,200,75.64Z" },
    // question (fill)
    help: { x: 128, y: 128, size: 1.1,
        path: "M128,24A104,104,0,1,0,232,128,104.11,104.11,0,0,0,128,24Zm0,168a12,12,0,1,1,12-12A12,12,0,0,1,128,192Zm8-48.72V144a8,8,0,0,1-16,0v-8a8,8,0,0,1,8-8c13.23,0,24-9,24-20s-10.77-20-24-20-24,9-24,20v4a8,8,0,0,1-16,0v-4c0-19.85,17.94-36,40-36s40,16.15,40,36C168,125.38,154.24,139.93,136,143.28Z" },
    // magnifying-glass-plus (fill): the middle of the lens
    zoomIn: { x: 112, y: 112, size: 1.2,
        path: "M229.66,218.34,179.6,168.28a88.21,88.21,0,1,0-11.32,11.31l50.06,50.07a8,8,0,0,0,11.32-11.32ZM144,120H120v24a8,8,0,0,1-16,0V120H80a8,8,0,0,1,0-16h24V80a8,8,0,0,1,16,0v24h24a8,8,0,0,1,0,16Z" },
    // magnifying-glass-minus (fill)
    zoomOut: { x: 112, y: 112, size: 1.2,
        path: "M229.66,218.34,179.6,168.28a88.21,88.21,0,1,0-11.32,11.31l50.06,50.07a8,8,0,0,0,11.32-11.32ZM144,120H80a8,8,0,0,1,0-16h64a8,8,0,0,1,0,16Z" }
}

// Every shape a cursor can take (the CSS cursor names, which the cursor
// shape protocol and bin/cursor-tracker both use), as a glyph and the
// angle it is turned by, clockwise about the middle of its box. A shape
// left out is the arrow, as is one with no icon of its own: the arrow with
// a menu, a link, a copy mark or a spinner beside it.
var shapes = {
    "default": ["arrow", 0],
    "help": ["help", 0],
    "pointer": ["point", 0],
    "wait": ["wait", 0],
    "cell": ["cross", 0],
    "crosshair": ["cross", 0],
    "text": ["text", 0],
    "vertical-text": ["text", 90],
    "move": ["move", 0],
    "all-scroll": ["move", 0],
    "all-resize": ["move", 0],
    "no-drop": ["forbidden", 0],
    "not-allowed": ["forbidden", 0],
    "grab": ["grab", 0],
    "grabbing": ["grabbing", 0],
    "e-resize": ["resize", 0],
    "w-resize": ["resize", 0],
    "ew-resize": ["resize", 0],
    "n-resize": ["resize", 90],
    "s-resize": ["resize", 90],
    "ns-resize": ["resize", 90],
    "nw-resize": ["resize", 45],
    "se-resize": ["resize", 45],
    "nwse-resize": ["resize", 45],
    "ne-resize": ["resize", -45],
    "sw-resize": ["resize", -45],
    "nesw-resize": ["resize", -45],
    "col-resize": ["split", 0],
    "row-resize": ["split", 90],
    "zoom-in": ["zoomIn", 0],
    "zoom-out": ["zoomOut", 0]
}

// What to draw for a shape: { path, x, y, size, turn }.
function glyph(shape) {
    var entry = shapes[shape] || shapes["default"]
    var drawn = glyphs[entry[0]]
    return { path: drawn.path, x: drawn.x, y: drawn.y, size: drawn.size, turn: entry[1] }
}

function known(shape) {
    return shapes[shape] !== undefined
}
