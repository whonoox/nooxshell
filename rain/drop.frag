#version 440

// One falling drop and the characters behind it. After a change, rebuild with:
//   /usr/lib/qt6/bin/qsb --qt6 -o drop.frag.qsb drop.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
  mat4 qt_Matrix;
  float qt_Opacity;
  float time;
  float seed;
  float pace;
  float rows;
  float symbolCount;
  vec2 grid;
  vec4 area;
  vec4 ink;
};

layout(binding = 1) uniform sampler2D glyphs;
layout(binding = 2) uniform sampler2D wallpaper;

// Seconds for a character to lose its colour, then to mist over.
const float DRAIN = 0.7;
const float MIST = 1.9;

float random(float n) {
  return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453);
}

// When the drop reaches a row. It catches on the glass up to three times, and
// picks up speed again over the next few characters; slow drops catch longer.
float arrival(float row) {
  float t = row * pace;
  for (int i = 1; i <= 3; i++) {
    float caught = random(-float(i)) * rows;
    float held = random(-float(i) - 10.0) * pace * rows * 0.15;
    t += held * (1.0 - exp(-0.7 * max(0.0, row - caught)));
  }
  return t;
}

void main() {
  float row = floor(qt_TexCoord0.y * rows);
  float here = time - arrival(row);
  float left = time - arrival(row + 1.0);
  if (here < 0.0 || left > DRAIN + MIST) {
    fragColor = vec4(0.0);
    return;
  }

  float symbol = floor(random(row) * symbolCount);
  vec2 cell = vec2(mod(symbol, grid.x), floor(symbol / grid.x));
  vec2 glyph = texture(glyphs, (cell + vec2(qt_TexCoord0.x, fract(qt_TexCoord0.y * rows))) / grid).rg;

  // As the colour drains out the glass clears, then the mist comes back.
  float drained = smoothstep(0.0, DRAIN, left);
  float clear = drained * (1.0 - smoothstep(DRAIN, DRAIN + MIST, left));
  float solid = (1.0 - drained) * smoothstep(0.0, 0.08, here);

  // The wallpaper, a touch deeper and richer than through the mist.
  vec3 view = texture(wallpaper, area.xy + qt_TexCoord0 * area.zw).rgb;
  view = mix(vec3(dot(view, vec3(0.299, 0.587, 0.114))), view, 1.2);
  view = clamp((view - 0.5) * 1.1 + 0.42, 0.0, 1.0);

  vec4 hole = vec4(view, 1.0) * glyph.r * clear;
  vec4 letter = vec4(ink.rgb, 1.0) * glyph.g * solid;
  fragColor = (letter + hole * (1.0 - letter.a)) * qt_Opacity;
}
