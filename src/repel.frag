#version 440

// What an island does to the screen around it as it moves: the strip of
// windows next to its outline is shoved ahead of an edge that is coming
// out, and drawn after one that is going back in. components/Repel.qml
// decides when and how hard; this draws one frame of it.
//
// `source` is a still picture of the whole screen, taken as the island
// set off. Each pixel of the strip is that picture read a little nearer
// the island (or, drawn in, a little farther), by an amount that is
// greatest at the outline, has dropped to a third `spread` away from it
// and is nothing by `margin`, where the strip meets the live screen
// without a seam.
//
// Three places are left clear, to show the live screen instead:
//   - the island itself (`mask` is its outline, drawn as it is this
//     frame, border and all). The islands' windows are blurred by the
//     compositor wherever they are even slightly see-through, with the
//     wallpaper and not with whatever is behind, and the border is such
//     a place: a picture under it would show through it sharp;
//   - `held`, where the island was when the picture was taken. The
//     picture has the island there, not what was under it, so nothing is
//     ever read from inside it either: the shove falls to nothing
//     towards it, over `seal`;
//   - everything beyond `margin`.
// The rest is opaque: a soft edge would show blurred wallpaper for the
// same reason the border does.
//
// Built by src/build-repel-shader.sh into components/repel.frag.qsb.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // The strip: its size, and where it is on the screen, in pixels.
    vec2 stripSize;
    vec2 stripOrigin;
    vec2 screenSize;
    // The island's body within the strip: x, y, width, height. A side
    // that lies on a screen edge is carried far past it, so only the
    // free sides count. No width: the island is not there. bodyB is the
    // second arm of the island that is an L; no width, no arm.
    vec4 bodyA;
    vec4 bodyB;
    // Where the island was in the picture. No width: nowhere.
    vec4 held;
    // The part of the strip `mask` covers.
    vec4 maskRect;
    // How far, in pixels, each side shoves: left, top, right, bottom.
    // Negative draws in.
    vec4 amount;
    float radius;
    float heldRadius;
    float spread;
    float margin;
    float seal;
    // How far apart the red and the blue are read, as a part of the
    // shove: the fringe glass leaves on what it bends.
    float fringe;
};

layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D mask;

// Signed distance to a rounded box: negative inside.
float box(vec2 p, vec4 rect, float r) {
    vec2 halfSize = rect.zw * 0.5;
    float round = min(r, min(halfSize.x, halfSize.y));
    vec2 q = abs(p - (rect.xy + halfSize)) - halfSize + vec2(round);
    return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - round;
}

// The distance the shove is measured from: to the island, or to where it
// was in the picture, whichever is nearer. An island on its way in leaves
// the second behind, and it is the windows around that which it draws
// after it; one coming out soon covers it.
//
// An island that has gone altogether has no box, and is then nowhere. A
// box of no size is not nothing to box(): it is a point, at the strip's
// corner, and the picture would be drawn in towards that.
float body(vec2 p) {
    float d = 1.0e6;
    if (bodyA.z > 0.0)
        d = box(p, bodyA, radius);
    if (bodyB.z > 0.0)
        d = min(d, box(p, bodyB, radius));
    if (held.z > 0.0)
        d = min(d, box(p, held, radius));
    return d;
}

vec3 picture(vec2 at) {
    return texture(source, at / screenSize).rgb;
}

void main() {
    vec2 p = qt_TexCoord0 * stripSize;

    vec2 m = (p - maskRect.xy) / maskRect.zw;
    if (m.x >= 0.0 && m.y >= 0.0 && m.x <= 1.0 && m.y <= 1.0 && texture(mask, m).a > 0.002) {
        fragColor = vec4(0.0);
        return;
    }

    float sealed = 1.0;
    if (held.z > 0.0) {
        float within = box(p, held, heldRadius);
        if (within <= 0.0) {
            fragColor = vec4(0.0);
            return;
        }
        sealed = smoothstep(0.0, seal, within);
    }

    float d = max(body(p), 0.0);
    if (d >= margin) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 away = vec2(body(p + vec2(1.0, 0.0)) - body(p - vec2(1.0, 0.0)),
                     body(p + vec2(0.0, 1.0)) - body(p - vec2(0.0, 1.0)));
    float steep = length(away);
    away = steep > 0.0001 ? away / steep : vec2(0.0);

    float reach = exp(-d / spread) * (1.0 - smoothstep(0.5 * margin, margin, d)) * sealed;
    vec2 shove = away * reach * vec2(away.x < 0.0 ? amount.x : amount.z,
                                     away.y < 0.0 ? amount.y : amount.w);

    vec2 at = stripOrigin + p - shove;
    vec3 colour = picture(at);
    if (fringe > 0.0) {
        colour.r = picture(at - shove * fringe).r;
        colour.b = picture(at + shove * fringe).b;
    }
    fragColor = vec4(colour, 1.0) * qt_Opacity;
}
