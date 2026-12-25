#!/usr/bin/env node
/*
 * Bakes Hoox into what the shell ships:
 *
 *   decorations/hoox/<pose>.png    the pose's distinct frames side by side
 *   models/HooxSprites.js          where each one sits and how long it is held
 *
 * and what he runs past in his game (PROPS) into prop-<id>.png beside them.
 *
 * Run it after changing horse.js or poses.js: node src/hoox/build.js
 * Needs only Node. The shell itself needs neither: a pose there is one
 * small picture and a list of holds, so drawing the horse costs next to
 * nothing.
 *
 * The pictures are indexed PNGs which all have the same palette, with the
 * seven colours of the coat first (COAT_KEYS). bin/hoox-coat dyes the horse
 * by writing over those seven entries.
 */
'use strict';
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const { PALETTE, Grid } = require('./horse.js');
const { POSES, SIGNS, PROPS, W, H, TOP, GROUND } = require('./poses.js');

const repo = path.join(__dirname, '..', '..');
const out = path.join(repo, 'decorations', 'hoox');
// The point he turns and flips about: the middle of the body, on the ground.
const PIVOT = 36;
const COAT_KEYS = ['c', 'C', 'd', 'D', 'm', 'M', 'L'];
const KEYS = COAT_KEYS.concat(Object.keys(PALETTE).filter(k => !COAT_KEYS.includes(k)).sort());

/* ---------------------------------------------------------------- PNG, by hand */

const CRC = Array.from({ length: 256 }, (_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1; return n >>> 0; });
function chunk(type, data) {
  const body = Buffer.concat([Buffer.from(type, 'latin1'), data]), all = Buffer.alloc(body.length + 8);
  all.writeUInt32BE(data.length, 0); body.copy(all, 4);
  let c = 0xffffffff; for (const x of body) c = CRC[(c ^ x) & 255] ^ (c >>> 8);
  all.writeUInt32BE((c ^ 0xffffffff) >>> 0, body.length + 4);
  return all;
}
function png(w, h, pixels) {
  const head = Buffer.alloc(13); head.writeUInt32BE(w, 0); head.writeUInt32BE(h, 4); head.set([8, 3, 0, 0, 0], 8);
  const plte = Buffer.concat([Buffer.from([0, 0, 0])].concat(KEYS.map(k => Buffer.from(PALETTE[k].slice(1), 'hex'))));
  const rows = Buffer.alloc((w + 1) * h);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) rows[y * (w + 1) + 1 + x] = pixels[y * w + x];
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('PLTE', plte), chunk('tRNS', Buffer.from([0])), chunk('IDAT', zlib.deflateSync(rows, { level: 9 })), chunk('IEND', Buffer.alloc(0))]);
}

/* ---------------------------------------------------------------------- baking */

/* A dark edge around the signs, so they read over a white window too. */
function outline(g) {
  const src = g.d.slice(), at = (x, y) => x >= 0 && y >= 0 && x < g.w && y < g.h ? src[y * g.w + x] : '';
  for (let y = 0; y < g.h; y++) for (let x = 0; x < g.w; x++) {
    if (at(x, y)) continue;
    if (at(x - 1, y) || at(x + 1, y) || at(x, y - 1) || at(x, y + 1)) g.d[y * g.w + x] = 'n';
  }
}

function bake(loop, sign) {
  const frames = [], order = [];
  for (let f = 0; f < loop.frames; f++) {
    const g = sign ? new Grid(28, 32) : new Grid(W, H, TOP);
    loop.draw(g, f);
    if (sign) outline(g);
    const sig = g.d.join();
    let at = frames.findIndex(k => k.sig === sig);
    if (at < 0) at = frames.push({ sig, g }) - 1;
    const last = order[order.length - 1];
    if (last && last[0] === at) last[1]++; else order.push([at, 1]);
  }
  // A loop that ends as it begins is one hold, not two.
  if (!loop.once && order.length > 1 && order[0][0] === order[order.length - 1][0]) order[0][1] += order.pop()[1];

  let x0 = 1e9, y0 = 1e9, x1 = -1, y1 = -1;
  const { w, h } = frames[0].g, top = sign ? 0 : TOP;
  for (const { g } of frames) g.d.forEach((k, i) => { if (k) { const x = i % w, y = (i / w) | 0; x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); } });
  // Nothing goes through the ground.
  if (!sign) y1 = Math.min(y1, top + GROUND - 1);
  const cw = x1 - x0 + 1, ch = y1 - y0 + 1, sw = cw * frames.length, px = new Uint8Array(sw * ch);
  frames.forEach(({ g }, i) => { for (let y = 0; y < ch; y++) for (let x = 0; x < cw; x++) { const k = g.d[(y + y0) * w + x + x0]; if (k) px[y * sw + i * cw + x] = KEYS.indexOf(k) + 1; } });
  fs.writeFileSync(path.join(out, (sign ? 'sign-' : '') + loop.id + '.png'), png(sw, ch, px));
  const entry = { w: cw, h: ch, x: sign ? 0 : x0 - PIVOT, y: sign ? 0 : y0 - top - GROUND, n: frames.length, holds: order.map(([i, n]) => [i, Math.round(n * 1000 / loop.fps)]) };
  if (loop.once) entry.once = true;
  if (loop.seat) entry.seat = true;
  if (loop.sign) { entry.sign = loop.sign; entry.at = loop.at || [31, 42]; }
  return entry;
}

/* A prop keeps its whole box, so that it lies where the rules have it: the
 * picture is that box with room for the dark edge around it. */
function prop(p) {
  const n = p.frames || 1, m = p.bare ? 0 : 1, w = p.w + 2 * m, h = p.h + m + (p.on ? 0 : m), px = new Uint8Array(w * n * h);
  for (let f = 0; f < n; f++) {
    const art = new Grid(p.w, p.h), g = new Grid(w, h);
    p.draw(art, f);
    g.map(m, m, Array.from({ length: p.h }, (_, y) => Array.from({ length: p.w }, (_, x) => art.get(x, y) || '.').join('')));
    if (m) outline(g);
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const k = g.get(x, y); if (k) px[y * w * n + f * w + x] = KEYS.indexOf(k) + 1; }
  }
  fs.writeFileSync(path.join(out, 'prop-' + p.id + '.png'), png(w * n, h, px));
  return { w, h, n };
}

fs.rmSync(out, { recursive: true, force: true });
fs.mkdirSync(out, { recursive: true });
const table = list => list.map(([id, e]) => '    ' + JSON.stringify(id) + ': ' + JSON.stringify(e)).join(',\n');
const poses = POSES.map(p => [p.id, bake(p, false)]), signs = SIGNS.map(p => [p.id, bake(p, true)]), props = PROPS.map(p => [p.id, prop(p)]);
fs.writeFileSync(path.join(repo, 'models', 'HooxSprites.js'), `.pragma library

// Written by src/hoox/build.js; change src/hoox/poses.js and run that.
//
// A pose is a strip of n frames, each w by h art pixels, in
// decorations/hoox/<pose>.png. x and y are where a frame's top left corner
// goes from the point he stands on (y is up to there, so negative). holds
// says which frame shows and for how many milliseconds, in turn. once: it
// is played through and not looped. seat: he is off his feet, and gets up
// before he goes anywhere. sign: what floats over his head meanwhile, from
// signs; at is where its foot goes, so far ahead of that point and so far
// up. A sign is centred there, so its own x and y do not matter. A prop is
// something in his run (components/HorseCourse.qml), prop-<id>.png.

var poses = {
${table(poses)}
}

var signs = {
${table(signs)}
}

var props = {
${table(props)}
}
`);
let bytes = 0, ram = 0;
for (const [id, e] of poses.concat(signs)) ram = Math.max(ram, e.w * e.h * e.n * 4);
for (const f of fs.readdirSync(out)) bytes += fs.statSync(path.join(out, f)).size;
console.log(`${poses.length} poses, ${signs.length} signs, ${props.length} props, ${(bytes / 1024).toFixed(0)} KiB; the biggest strip is ${(ram / 1024).toFixed(0)} KiB decoded`);
for (const [id, e] of poses) { const ms = e.holds.reduce((s, h) => s + h[1], 0); console.log(id.padEnd(9), `${e.w}x${e.h}`.padEnd(7), String(e.n).padStart(3) + ' frames', (e.holds.length / ms * 1000).toFixed(1).padStart(5) + ' changes/s'); }
