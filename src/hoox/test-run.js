#!/usr/bin/env node
/*
 * Checks Hoox's run (models/HorseRun.js) is fair: a simple bot that jumps
 * and ducks in time gets through all of it, at any width of screen and any
 * speed he may go, and one whose timing is off does not get through for ever.
 *
 *   node src/hoox/test-run.js
 */
'use strict';
const fs = require('fs'), path = require('path'), assert = require('assert');
const source = fs.readFileSync(path.join(__dirname, '..', '..', 'models', 'HorseRun.js'), 'utf8').replace('.pragma library', '');
const G = new Function(source + '; return { rules, boxes, bird, create, score, press, release, tempo, away, step }')();

const seeded = s => () => { s |= 0; s = s + 0x6D2B79F5 | 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };

/* Jumps so that the middle of the jump is over the middle of the thing;
 * ducks for a bird in the middle. slop: how far off it is, in seconds. go:
 * how he is ridden, 1 flat out, -1 held back, or "any", now this, now that. */
function play(seed, seconds, { slop = 0, ahead = 1870, dt = 1 / 60, go = 0 } = {}) {
  const rnd = seeded(seed + 999), run = G.create(200, ahead, ahead / 2, seeded(seed)), late = new Map();
  let way = go === 'any' ? 0 : go, until = 0;
  while (!run.over && run.time < seconds) {
    const air = 2 * G.rules.leap / G.rules.gravity / G.tempo(run.speed);
    let duck = false;
    if (go === 'any' && run.time > until) { way = Math.floor(rnd() * 3) - 1; until = run.time + 0.2 + rnd() * 3; }
    for (const o of run.obstacles) {
      const centre = (G.away(run, o) + o.w / 2 - 4) / run.speed;
      if (centre > 1) break;
      if (centre < -0.5) continue;
      if (o.at === 'high') continue;
      if (!late.has(o)) late.set(o, (rnd() - 0.5) * 2 * slop);
      const at = centre + late.get(o);
      if (o.at === 'mid') { if (at > -0.22 && at < 0.3) duck = true; } else if (at !== Infinity && at < air / 2) { G.press(run); late.set(o, Infinity); }
    }
    G.step(run, dt, duck, way);
    assert(run.place >= 0 && run.place <= run.room && run.speed >= 220 && run.speed <= 660);
  }
  return run;
}

const idle = G.create(200, 1870, 900, seeded(1));
for (let i = 0; i < 3600 && !idle.over; i++) G.step(idle, 1 / 60, false);
assert(idle.over && idle.time < 4, 'standing still loses, soon');

const RUNS = 300, middle = l => l.slice().sort((a, b) => a - b)[l.length >> 1];
for (const o of [{}, { go: 1 }, { go: 'any' }, { ahead: 700, go: 1 }, { ahead: 3400, go: 'any' }, { dt: 1 / 144, go: 1 }, { dt: 1 / 30 }]) {
  const ends = Array.from({ length: RUNS }, (_, i) => play(i, 150, o)), alive = ends.filter(r => !r.over).length;
  console.log(`in time, ${JSON.stringify(o)}: ${alive}/${RUNS} get through 150 s, ${middle(ends.map(G.score))} points, ${middle(ends.map(r => r.carrots))} carrots`);
  // Changing speed in the middle of a jump, without a look, is not always got away with.
  assert(o.go === 'any' ? alive > RUNS * 0.85 : alive === RUNS, 'everything can be cleared');
}
for (const go of [-1, 1]) for (const slop of [0.05, 0.08, 0.1, 0.13]) {
  const ends = Array.from({ length: RUNS }, (_, i) => play(i, 150, { slop, go }));
  console.log(`${go > 0 ? 'flat out' : 'held back'}, off by up to ${slop * 1000} ms: ${ends.filter(r => !r.over).length}/${RUNS} get through, ${middle(ends.map(r => Math.round(r.time)))} s and ${middle(ends.map(G.score))} points in the middle`);
}

/* The bird in the middle needs a duck, the high one punishes a jump, the low one is jumped. */
const meet = (at, duck, h) => { const r = G.create(200, 100, 1); r.nextAt = 1e9; r.obstacles.push({ kind: 'bird', at, x: 8, w: 16 }); r.h = h; r.vy = h ? 1 : 0; G.step(r, 0.001, duck); return r.over; };
assert.deepStrictEqual([meet('mid', false, 0), meet('mid', true, 0), meet('high', false, 0), meet('high', false, 34), meet('low', false, 0), meet('low', true, 0), meet('low', false, 34)], [true, false, false, true, true, true, false]);

/* Right takes him to the middle within a few seconds, he stays where he is let be, and left brings him back. */
const p = G.create(200, 1870, 912, seeded(3)), ride = (s, go) => { for (let i = 0; i < s * 60; i++) { p.over = false; G.step(p, 1 / 60, false, go); } return Math.round(p.place); };
const up = ride(3.6, 1); assert.strictEqual(up, 912); assert(p.speed > 455);
ride(1, -1); const stay = ride(0.6, 0); assert(stay > 300 && stay < 800); assert(Math.abs(ride(2, 0) - stay) < 3);
assert.strictEqual(ride(3, -1), 0); assert(p.speed < 260);

/* What came is taken away again, and in order. */
const seen = new Set(), r = G.create(200, 900, 450, seeded(5));
r.onSpawn = o => { assert(!seen.has(o)); seen.add(o); }; r.onGone = o => assert(seen.delete(o));
let most = 0;
for (let i = 0; i < 6000; i++) { r.over = false; G.step(r, 1 / 60, false); most = Math.max(most, seen.size); }
assert.strictEqual(seen.size, r.obstacles.length + r.snacks.length);
console.log(`at most ${most} things at once over 1100 pixels\nok`);
