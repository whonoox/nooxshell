#version 300 es

// What an island does to the screen around it as it moves, done by the
// compositor: this is Hyprland's decoration:screen_shader, set by
// QsRepel in hypr/quickshell-islands.lua for as long as an island is
// moving and no longer. It runs over each finished frame, so what it
// bends is the screen as it is that frame, live: a video goes on
// playing, a workspace slides, and the windows next to the island are
// shoved ahead of an edge coming out and drawn after one going back in.
//
// Hyprland gives a screen shader nothing to go by but the frame (its
// clock and its pointer are zeroed while damage tracking is on), so
// components/Repel.qml writes what it needs into the frame: a column of
// small cells down the left edge, drawn in the island's own window and
// so in step with it to the frame. Each cell is a 12-bit number, four
// bits to a colour channel. A slot is CELLS of them:
//
//    0, 1   two fixed numbers, so that nothing else is taken for a slot
//    2      the screen's width in the shell's own pixels; the frame's
//           width over this is the scale, and everything below is in the
//           shell's pixels
//    3..6   the island's box: left, top, right, bottom
//    7      which of its sides lie on a screen edge (bits 8..11: left,
//           top, right, bottom) and its corner radius (bits 0..7)
//    8..11  how far each side shoves, left, top, right, bottom:
//           (pixels * 16) + 2048, less than 2048 drawing in
//    12     spread * 4: how far out the shove has dropped to a third
//    13     the sum of 0..12, in 12 bits
//
// The cells are laid out in parts of the screen's height, not in pixels,
// so they are found at any scale. A slot that does not add up is no slot,
// and with no slot the frame goes through untouched.
//
// Nothing is read from inside an island's box and nothing in it is moved:
// the shove is nothing at the box's edge, rises over `seal` and falls away
// with distance, and is never more than the distance itself. The frame
// has the island in it, not what is under it.
//
// The rig that tests this (and Qt's ShaderEffect) wants another header:
// everything above the line marked "body" is replaced there, nothing below.

precision highp float;

in vec2 v_texcoord;
layout(location = 0) out vec4 fragColor;
uniform sampler2D tex;

// ---- body ----

const int   SLOTS  = 4;
const int   CELLS  = 14;
// The first cell's top and each cell's height, as parts of the height.
const float FIRST  = 0.14;
const float STEP   = 1.0 / 270.0;
// The cells' width in the shell's pixels.
const float COLUMN = 2.0;
const float MAGIC_A = 2652.0; // 0xA5C
const float MAGIC_B = 969.0;  // 0x3C9
// How far apart the red and the blue are read, as a part of the shove:
// the fringe glass leaves on what it bends.
const float FRINGE = 0.08;

vec2  size;
float hidden;

// The number in a cell, or -1 where the colours are not ones a cell has.
float cell(int slot, int index) {
    float row = (FIRST + (float(slot * CELLS + index) + 0.5) * STEP) * size.y;
    vec3  c = texelFetch(tex, ivec2(0, int(row)), 0).rgb * 15.0;
    vec3  n = floor(c + 0.5);
    vec3  off = abs(c - n);
    if (max(off.r, max(off.g, off.b)) > 0.3)
        return -1.0;
    return n.r * 256.0 + n.g * 16.0 + n.b;
}

// Signed distance to a rounded box given by its corners: negative inside.
float box(vec2 p, vec4 corners, float radius) {
    vec2  halfSize = (corners.zw - corners.xy) * 0.5;
    float r = min(radius, min(halfSize.x, halfSize.y));
    vec2  q = abs(p - (corners.xy + halfSize)) - halfSize + vec2(r);
    return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

// The frame at a place. The column of cells is not part of it: the pixel
// next to the column is drawn out over it. That one is still thread, which
// is as wide as the gap; read as far again inside, it would be window.
vec4 look(vec2 at) {
    at = clamp(at, vec2(0.5), size - vec2(0.5));
    if (at.x < hidden && at.y > FIRST * size.y - 1.0 && at.y < (FIRST + float(SLOTS * CELLS) * STEP) * size.y + 1.0)
        at.x = hidden + 0.5;
    return texture(tex, at / size);
}

void main() {
    size = vec2(textureSize(tex, 0));
    hidden = 0.0;

    vec2  p = v_texcoord * size;
    vec2  shove = vec2(0.0);
    float outside = 1.0;
    bool  found = false;
    // How far the nearest box is, two that meet counted as one shape with
    // the corner between them filled in, as far as `fillet`.
    float nearest = 1.0e6;
    float fillet = 0.0;

    for (int slot = 0; slot < SLOTS; ++slot) {
        if (cell(slot, 0) != MAGIC_A || cell(slot, 1) != MAGIC_B)
            continue;

        float v[CELLS];
        float sum = MAGIC_A + MAGIC_B;
        bool  whole = true;
        for (int i = 2; i < CELLS; ++i) {
            v[i] = cell(slot, i);
            if (v[i] < 0.0)
                whole = false;
            if (i < CELLS - 1)
                sum += v[i];
        }
        if (!whole || v[2] < 1.0 || mod(sum, 4096.0) != v[CELLS - 1])
            continue;

        float scale = size.x / v[2];
        found = true;
        hidden = max(hidden, ceil(COLUMN * scale) + 1.0);

        // A side that lies on a screen edge is carried far past it: the
        // island comes out of that edge and has no side there.
        float flags = floor(v[7] / 256.0);
        vec4  corners = vec4(v[3], v[4], v[5], v[6]) * scale;
        if (mod(flags, 2.0) >= 1.0) corners.x -= 8192.0;
        if (mod(floor(flags / 2.0), 2.0) >= 1.0) corners.y -= 8192.0;
        if (mod(floor(flags / 4.0), 2.0) >= 1.0) corners.z += 8192.0;
        if (mod(floor(flags / 8.0), 2.0) >= 1.0) corners.w += 8192.0;
        float radius = mod(v[7], 256.0) * scale;

        float d = box(p, corners, radius);
        if (d <= 0.0) {
            outside = 0.0;
            continue;
        }
        float k = 1.5 * radius;
        if (nearest > 1.0e5) {
            nearest = d;
        } else if (k > 0.0) {
            float h = max(k - abs(nearest - d), 0.0) / k;
            nearest = min(nearest, d) - h * h * k * 0.25;
        } else {
            nearest = min(nearest, d);
        }
        fillet = max(fillet, k);

        vec4  amount = (vec4(v[8], v[9], v[10], v[11]) - 2048.0) / 16.0 * scale;

        // The shove is nothing at the box's edge, whole `seal` away from
        // it, and falls off from there. What is shoved is read from
        // nearer the island, so over the seal the screen is drawn out:
        // to less than twice its size at this length, and into streaks
        // if the seal were as short as the shove. What is drawn in is
        // read from further off, and only bunches up.
        float out_ = max(max(amount.x, amount.y), max(amount.z, amount.w));
        float in_ = max(max(-amount.x, -amount.y), max(-amount.z, -amount.w));
        float seal = max(4.0 * scale, max(3.2 * out_, 1.2 * in_));
        float spread = max(v[12] * 0.25 * scale, 1.0);
        float margin = 3.2 * spread;
        float past = max(d - seal, 0.0);
        if (past >= margin)
            continue;
        vec2  away = vec2(box(p + vec2(1.0, 0.0), corners, radius) - box(p - vec2(1.0, 0.0), corners, radius),
                          box(p + vec2(0.0, 1.0), corners, radius) - box(p - vec2(0.0, 1.0), corners, radius));
        float steep = length(away);
        if (steep < 0.0001)
            continue;
        away /= steep;

        float reach = smoothstep(0.0, seal, d) * exp(-past / spread) * (1.0 - smoothstep(0.5 * margin, margin, past));
        shove += away * reach * vec2(away.x < 0.0 ? amount.x : amount.z,
                                     away.y < 0.0 ? amount.y : amount.w);
    }

    if (!found) {
        fragColor = texture(tex, v_texcoord);
        return;
    }

    // The island that is an L has two boxes, and its outline rounds the
    // corner where they meet: that fillet is in neither, and is the
    // island's all the same.
    if (fillet > 0.0)
        outside *= smoothstep(0.0, fillet, nearest);
    shove *= outside;
    vec4 colour = look(p - shove);
    if (dot(shove, shove) > 0.01) {
        colour.r = look(p - shove * (1.0 + FRINGE)).r;
        colour.b = look(p - shove * (1.0 - FRINGE)).b;
    }
    fragColor = colour;
}
