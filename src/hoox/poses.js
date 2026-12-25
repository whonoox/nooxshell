/*
 * What Hoox does in the shell. Each pose is a loop drawn frame by frame at
 * its own fps; build.js throws the repeated frames away and keeps how long
 * each one is held, so a pose that holds still costs the shell nothing.
 * Hold things: a part that only wavers is a frame more to ship and a wakeup
 * more to draw it.
 *
 * All of them face right, stand on the same ground and are flipped to go
 * left. A sign that would read wrong flipped (a question mark, a note, the
 * Zs) is in SIGNS instead, which the shell lays over the pose the right way
 * round.
 */
'use strict';

const { W, H, TOP, GROUND, TAU, R, STAND, SYM, Grid, osc, key, blink, lerp, horse, rear, sit, bust, limb, mane, drawHead, dust } = require('./horse.js');

const eye = (x, y, lid = 0, extra) => Object.assign({ x, y, lid }, extra);
const HAPPY = { x: 0, y: 0, lid: 'happy' }, SHUT = { x: 0, y: 0, lid: 'sleep' };
// The tail swishes in three held positions rather than on every frame.
const swish = (f, n) => key(f % n, 0, 0, n >> 2, 1.6, n >> 1, 3.1, (n * 3) >> 2, 4.7);

function stride(f, n, off, len, lift) {
  const a = ((f / n + off) % 1) * TAU;
  return [R(Math.cos(a) * len), R(Math.max(0, -Math.sin(a)) * lift)];
}

/* Lying down, head on the ground. */
function lying(b, up, head) {
  const y = 27 + up;
  [[17, 32], [15, 36], [14, 38], [13, 40], [12, 41], [11, 41], [11, 41], [10, 42], [10, 42], [10, 42], [10, 42], [9, 42], [9, 42]].forEach(([a, z], j) => {
    const yy = 49 + j + (j < 6 ? up : 0);
    b.span(yy, a, z, 'c'); b.span(yy, 27 + (j >> 1), z, 'd'); if (j < 2) b.span(yy, a, a + 8, 'C');
  });
  b.rect(9, 61, 8, 5, 'c'); b.rect(22, 61, 9, 5, 'c'); b.rect(17, 62, 5, 4, 'D'); b.rect(31, 62, 8, 4, 'D');
  b.rect(9, 64, 8, 2, 'h'); b.rect(9, 63, 8, 1, 'j'); b.rect(22, 64, 9, 2, 'h'); b.rect(22, 63, 9, 1, 'j');
  mane(b, y + 11, [6, 3, 4, 1, 2, -1].map(v => 21 + v), [35, 35, 34, 32, 30, 27], { dy: 0 });
  const g = new Grid(); drawHead(g, 21, y, head);
  b.stamp(g);
}

/* Held up by the scruff: the body hangs, the legs dangle. */
function hanging(b, sway, head) {
  const s = sway;
  horse(b, { y: STAND - 4, air: true, pitch: 0.16, feet: [[-1 - s, -3], [1 - s, -2], [-1 + s, -4], [1 + s, -3]], tail: 2 + s, tailLift: -0.4, head });
}

const byId = id => POSES.find(p => p.id === id);

const POSES = [
  /* ---------------------------------------------------- on his feet, waiting */
  { id: 'stand', fps: 12, frames: 96, draw(b, f) {
    const up = f % 24 < 12 ? 0 : 1;
    horse(b, { headAt: [0, up], tail: swish(f, 48), tailAmp: 1.6, head: { mouth: 'closed', eye: eye(key(f, 0, 3, 40, 0, 70, 3), 0, blink(f, 20) || blink(f, 72)), ears: [f > 58 && f < 61 ? 1 : 0, f > 8 && f < 11 ? 1 : 0] } });
  } },
  { id: 'peer', fps: 12, frames: 48, draw(b, f) {
    horse(b, { tail: 0, head: { mouth: 'closed', tilt: f > 26 && f < 42 ? -0.05 : 0, eye: eye(key(f, 0, 3, 8, -4, 24, 4, 42, 2), key(f, 0, 0, 26, -2, 42, 0), blink(f, 22)), ears: [f > 10 && f < 22 ? 1 : 0, f > 28 && f < 38 ? 1 : 0] } });
  } },
  { id: 'camera', fps: 12, frames: 48, draw(b, f) {
    const up = f % 24 < 12 ? 0 : 1;
    horse(b, { headAt: [-2, up], tail: swish(f, 48), head: { front: true, eye: eye(key(f, 0, 0, 30, 2, 38, 0), 0, blink(f, 14) || blink(f, 26)), ears: [f >= 34 && f < 37 ? 1 : 0, 0] } });
  } },
  // Towards the screen: what the pointer or an island is doing up there.
  { id: 'gaze', fps: 12, frames: 36, draw(b, f) {
    horse(b, { tail: swish(f, 36), headAt: [0, -1], head: { mouth: 'closed', tilt: -0.07, eye: eye(3, -2, blink(f, 24)) } });
  } },
  { id: 'gazeback', fps: 12, frames: 36, draw(b, f) {
    horse(b, { tail: swish(f, 36), headAt: [0, -1], head: { mouth: 'closed', eye: eye(-4, -2, blink(f, 24)), ears: [1, 0] } });
  } },

  /* -------------------------------------------------------------- on the move */
  { id: 'walk', fps: 12, frames: 8, draw(b, f) {
    const n = 8, bob = f % 4 < 2 ? 0 : 1;
    horse(b, { y: STAND - 1 + bob, feet: [stride(f, n, 0.5, 3, 3), stride(f, n, 0.25, 3, 3), stride(f, n, 0, 3, 3), stride(f, n, 0.75, 3, 3)], tail: f / n * TAU, tailAmp: 2, mane: f / n * TAU, maneAmp: 0.6, head: { mouth: 'closed', eye: eye(3, 0), beard: osc(f, 4, 1) } });
  } },
  { id: 'gallop', fps: 16, frames: 8, draw(b, f) {
    const n = 8, a = f / n * TAU, lift = R(Math.max(0, Math.sin(a)) * 5);
    const leg = off => { const q = a + off; return [R(Math.cos(q) * 5), R(Math.max(0, -Math.sin(q)) * 3)]; };
    for (let i = 0; i < 3; i++) { const x = ((i * 9 - f * 3) % 24 + 24) % 24; b.rect(1 + (x >> 1), 36 + i * 7, [9, 6, 4][i], 1, 'i'); }
    dust(b, f, n, 14);
    horse(b, { y: STAND - lift, air: lift > 1, pitch: Math.cos(a) * 0.12, headAt: [R(Math.cos(a) * 1.5) + 2, R(Math.cos(a) * 1.5) + 2], feet: [leg(2.6), leg(0.5), leg(3.1), leg(0)], tail: a, tailAmp: 1, tailLift: 2.4, mane: a, maneAmp: 1.4, head: { tilt: Math.cos(a) * 0.05, eye: eye(3, 0), mouth: 'teeth', ears: [1, 1], hairX: -1, hair: lift > 1 ? -1 : 0, beard: -1 } });
  } },
  // The run (models/HorseRun.js): under a bird, and into something.
  { id: 'duck', fps: 16, frames: 8, draw(b, f) {
    const st = o => stride(f, 8, o, 4, 2), a = f / 8 * TAU;
    horse(b, { y: STAND + 3, headAt: [4, 10 + (f >> 2)], feet: [st(0.5), st(0.1), st(0.6), st(0)], tail: a, tailLift: 2, mane: a, maneAmp: 1, head: { eye: eye(3, -1), mouth: 'teeth', ears: [1, 1], hair: 1, hairX: -1 } });
  } },
  { id: 'crash', fps: 12, frames: 10, once: true, draw(b, f) {
    const back = key(f, 0, -2, 1, -3, 3, -2, 5, -1);
    horse(b, { y: STAND + key(f, 0, 0, 2, 2, 6, 3), pitch: -0.1, headAt: [back, key(f, 0, 0, 2, 2, 6, 3)], feet: [[4, 0], [5, 0], [4, 0], [5, 0]], tail: 1, tailLift: f < 5 ? 1.6 : 0.4, head: { tilt: key(f, 0, 0.1, 4, 0.05), slip: 3, hair: key(f, 0, -3, 3, -1), ears: [1, 1], mouth: 'open', open: key(f, 0, 6, 5, 4), eye: eye(0, 0, 0, { pupil: 'small' }) } });
    const s = key(f, 0, 1, 1, 2, 4, 1, 6, 0, 7, -1);
    if (s >= 0) { b.map(64, 28, SYM.spark[s]); b.map(60, 14, SYM.spark[Math.max(0, s - 1)]); }
  } },
  // Heels dug in at the end of a gallop.
  { id: 'skid', fps: 12, frames: 4, once: true, draw(b, f) {
    dust(b, f, 6, 52, 1);
    horse(b, { y: STAND + 1, pitch: -0.1, headAt: [-2, 0], feet: [[4, 0], [5, 0], [4, 0], [5, 0]], tail: 1, tailLift: 1.6, head: { tilt: -0.06, eye: eye(3, 0, 0, { pupil: 'small' }), mouth: 'teeth', ears: [1, 1], hairX: 1 } });
  } },
  { id: 'crouch', fps: 16, frames: 3, once: true, draw(b, f) {
    horse(b, { y: STAND + [2, 4, 5][f], headAt: [0, [0, 0, 1][f]], tail: 0, head: { mouth: 'closed', eye: eye(3, 0, [0, 3, 5][f]), ears: [f > 1 ? 1 : 0, 0] } });
  } },
  { id: 'getup', fps: 16, frames: 3, once: true, draw(b, f) { byId('crouch').draw(b, 2 - f); } },
  { id: 'rise', fps: 12, frames: 2, draw(b, f) {
    horse(b, { y: STAND, pitch: -0.12, air: true, feet: [[-3, 0], [3, 1], [-3, 0], [3, 1]], tail: f * 2, tailLift: 0.4, mane: f * 2, maneAmp: 1, head: { tilt: -0.07, eye: eye(2, -1, 0, { pupil: 'small' }), mouth: 'teeth', ears: [1, 1] } });
  } },
  { id: 'fall', fps: 12, frames: 2, draw(b, f) {
    horse(b, { y: STAND, pitch: 0.1, air: true, feet: [[-2, 0], [2, 0], [-2, 0], [2, 0]], tail: f * 2, tailLift: 2, mane: f * 2, maneAmp: 1.2, head: { tilt: 0.06, eye: eye(2, 2, 0, { pupil: 'small' }), mouth: 'teeth', hair: -2 } });
  } },
  { id: 'land', fps: 16, frames: 5, once: true, draw(b, f) {
    dust(b, f, 6, 12); dust(b, f, 6, 46, 1);
    horse(b, { y: STAND + [3, 4, 3, 1, 0][f], headAt: [0, [1, 2, 1, 0, 0][f]], tail: 1, head: { mouth: 'teeth', eye: eye(2, 0, [5, 5, 3, 0, 0][f]), hair: [-2, -1, 1, 0, 0][f] } });
  } },
  { id: 'dangle', fps: 8, frames: 8, draw(b, f) {
    hanging(b, key(f, 0, 0, 2, 1, 4, 0, 6, -1), { tilt: -0.04, mouth: f < 4 ? 'teeth' : 'grin', eye: eye(key(f, 0, 2, 4, -2), 0, 0, { pupil: 'small' }), ears: [1, 1], beard: key(f, 0, 0, 2, -1, 4, 0, 6, 1) });
    if (f % 8 < 5) b.map(22, 18 + f * 2, SYM.drop);
  } },

  /* -------------------------------------------------------------- how he takes it */
  { id: 'alert', fps: 12, frames: 36, sign: 'bang', draw(b, f) {
    const hop = key(f, 0, 1, 2, -3, 4, -2, 6, 0);
    horse(b, { y: STAND + Math.max(0, hop), headAt: [0, Math.min(0, hop)], tail: f < 6 ? 2 : 0, tailLift: f < 6 ? 1.4 : 0, head: { tilt: f < 2 ? 0 : -0.07, eye: eye(1, 0, blink(f, 28), { pupil: f > 1 && f < 24 ? 'small' : '' }), mouth: 'teeth', hair: f === 2 || f === 3 ? -2 : f < 6 ? -1 : 0 } });
  } },
  { id: 'puzzled', fps: 12, frames: 40, sign: 'what', draw(b, f) {
    const one = f < 22;
    horse(b, { tail: one ? 0 : 1.6, head: { tilt: key(f, 0, 0, 2, 0.1, 21, 0, 24, -0.08, 38, 0), eye: eye(one ? 1 : -1, one ? -1 : 0, blink(f, 14)), ears: one ? [0, 1] : [1, 0], beard: one ? -1 : 1 } });
  } },
  { id: 'shout', fps: 12, frames: 24, draw(b, f) {
    const open = key(f, 0, 1, 2, 5, 4, 8, 18, 5, 20, 3, 22, 1), full = open > 6, k = f % 4 < 2 ? 0 : 1;
    horse(b, { headAt: [full ? -k : 0, full ? -9 : key(f, 0, -1, 2, -6, 18, -5, 20, -3, 22, -1)], tail: full ? 2 + k : 0, tailLift: full ? 1.4 : 0, head: { tilt: full ? -0.05 : 0, eye: eye(1, 0, 0, { pupil: full ? 'small' : '' }), mouth: 'open', open, flare: full, hair: full ? -k : 0, ears: full ? [1, 1] : [0, 0] } });
    if (full) { b.map(65 + k, 9 - k, ['...zz', '..zz.', '.zz..', '.z...']); b.map(69 + k, 15, ['...zz', '.zzzz', 'zzz..']); b.map(70 + k, 22 + k, ['zzzz.', '.zzzz']); }
  } },
  // Up on his hind legs, pawing the air and neighing at the top of his voice.
  { id: 'rear', fps: 12, frames: 27, once: true, draw(b, f) {
    if (f < 2 || f > 21) { // gathers himself; comes down again
      if (f > 21 && f < 26) { dust(b, f - 21, 6, 12); dust(b, f - 21, 6, 48, 1); }
      const y = f < 2 ? 2 : [3, 3, 1, 0, 0][f - 22];
      horse(b, { y: STAND + y, headAt: [0, f < 2 ? 2 : y >> 1], tail: 1, head: { tilt: f < 2 ? 0.05 : 0, eye: f < 2 ? eye(2, 0, 3) : HAPPY, mouth: f < 2 ? 'closed' : 'grin', ears: f < 2 ? [1, 1] : [0, 0], hair: f === 22 ? -2 : 0 } });
      return;
    }
    const up = key(f, 2, 0.45, 3, 0.85, 4, 1.06, 6, 1, 20, 0.7, 21, 0.3), full = f > 3 && f < 20, paw = (f - 4) % 6 < 3;
    const open = key(f, 2, 1, 3, 3, 4, 5, 17, 3, 19, 1), nod = full && f % 4 < 2 ? -1 : 0;
    const high = [12, -3, 17, 2], low = [9, 2, 13, 8];
    rear(b, { up, nod, fore: full ? (paw ? [high, low] : [low, high]) : [[6, 0, 8, 6], [6, 1, 8, 7]], tail: full ? (paw ? 0 : 2) : 1, mane: full ? (paw ? 0 : 2) : 0, maneAmp: 1.2, head: { tilt: -0.16 * up, eye: open > 4 ? SHUT : eye(2, -1), mouth: 'open', open, flare: true, ears: [1, 1], hair: full ? nod : -1, beard: paw ? 0 : 1 } });
  } },
  { id: 'judge', fps: 12, frames: 48, draw(b, f) {
    const shake = key(f, 0, 0, 26, -1, 29, 1, 32, -1, 35, 0);
    horse(b, { headAt: [shake, 0], tail: 0, head: { eye: eye(key(f, 0, -1, 14, 2, 24, -1), 1, blink(f, 40, 4)), mouth: 'closed', glint: f >= 6 && f < 18 ? 6 + ((f - 6) >> 1) * 8 : null, beard: -shake } });
  } },
  { id: 'grin', fps: 12, frames: 24, draw(b, f) {
    const up = f % 12 < 6 ? 0 : -1;
    horse(b, { headAt: [0, up], tail: f % 12 < 6 ? 0 : 2, tailLift: 0.6, head: { tilt: -0.07, eye: f > 11 ? HAPPY : eye(3, 0), mouth: 'grin', ears: [0, f % 12 === 6 ? 1 : 0] } });
    const s = key(f, 0, 0, 2, 1, 4, 2, 9, 1, 11, 0, 13, -1), s2 = key(f, 0, -1, 12, 0, 14, 1, 16, 2, 20, 1, 22, 0);
    if (s >= 0) b.map(66, 50, SYM.spark[s]);
    if (s2 >= 0) b.map(68, 20, SYM.spark[s2]);
  } },
  { id: 'bored', fps: 12, frames: 48, sign: 'dots', draw(b, f) {
    horse(b, { headAt: [0, key(f, 0, 0, 14, 1, 30, 2, 42, 1)], tail: 0, head: { eye: eye(key(f, 0, 0, 20, 3, 34, 0), 1, blink(f, 38, 4)), mouth: 'closed', ears: [f > 26 && f < 42 ? 1 : 0, 0] } });
  } },
  { id: 'yawn', fps: 12, frames: 30, once: true, draw(b, f) {
    const open = key(f, 0, 0, 5, 3, 7, 6, 19, 4, 21, 2, 23, 0);
    horse(b, { headAt: [0, open ? -Math.min(6, open + 1) : 0], tail: 0, head: { tilt: open ? -0.06 : 0, eye: open > 2 ? SHUT : eye(1, 1, 5), mouth: open ? 'open' : 'closed', open, ears: open > 2 ? [1, 1] : [0, 0] } });
  } },
  { id: 'nervous', fps: 12, frames: 24, draw(b, f) {
    const sh = f % 4 < 2 ? 0 : 1;
    horse(b, { headAt: [sh, 0], feet: [[1, 0], [-1, 0], [sh, 0], [sh - 1, 0]], tail: sh, tailAmp: 1, head: { eye: eye(key(f, 0, 3, 8, -2, 12, 3, 16, 0), 0, blink(f, 20), { pupil: 'small' }), mouth: sh ? 'grin' : 'teeth', ears: [1, f % 8 < 4 ? 1 : 0] } });
    const t = f % 12; if (t < 10) b.map(24, 23 + (t < 3 ? 0 : R((t - 2) * 1.6)), SYM.drop);
    const u = (f + 6) % 12; if (u < 8) b.map(60, 22 + R(u * 1.4), SYM.drop);
  } },
  { id: 'dance', fps: 12, frames: 16, sign: 'note', draw(b, f) {
    const t = f % 8, down = t < 3, side = f < 8;
    horse(b, { y: STAND + (down ? 1 : 0), headAt: [down ? 1 : 0, down ? 3 : t === 3 || t === 7 ? 0 : -2], feet: side ? [[0, 0], [0, 0], [0, 0], [1, down ? 0 : 4]] : [[0, 0], [0, 0], [-1, down ? 0 : 3], [0, 0]], tail: t < 4 ? 0 : 2.5, tailAmp: 3, mane: t < 4 ? 0 : 2, maneAmp: 1.2, head: { tilt: down ? 0.08 : -0.08, eye: HAPPY, mouth: 'grin', hair: down ? 1 : -2, beard: side ? 1 : -1, ears: down ? [1, 1] : [0, 0] } });
  } },
  { id: 'glasses', fps: 12, frames: 40, once: true, draw(b, f) {
    const slip = key(f, 0, 0, 3, 1, 6, 2, 9, 3, 18, 1, 19, 0);
    horse(b, { headAt: [0, f >= 18 && f < 21 ? -2 : 0], tail: 0, head: { tilt: f >= 18 && f < 36 ? -0.06 : 0, slip, eye: eye(1, slip > 1 ? 2 : 0, f >= 20 && f < 36 ? 3 : 0), mouth: f > 24 && f < 36 ? 'grin' : 'teeth', glint: f >= 22 && f < 34 ? 6 + ((f - 22) >> 1) * 8 : null } });
    const s = key(f, 0, -1, 26, 0, 28, 1, 30, 2, 33, 1, 35, 0, 36, -1); if (s >= 0) b.map(66, 26, SYM.spark[s]);
  } },
  { id: 'munch', fps: 12, frames: 48, draw(b, f) {
    const bites = key(f, 0, 0, 12, 1, 24, 2, 36, 3), t = f % 12, chew = t > 1 && t % 4 < 2 ? 1 : 0, n = 11 - bites * 3;
    horse(b, { headAt: [0, t < 2 ? 1 : 0], tail: f < 24 ? 0 : 2, tailAmp: 2, head: { eye: f > 36 ? HAPPY : eye(t < 2 ? 3 : 0, t < 2 ? 2 : 0), mouth: 'chew', chew, ears: [f > 28 && f < 31 ? 1 : 0, 0], beard: chew } });
    if (n > 2) {
      const x = 60, y = 54 - (t < 2 ? 1 : 0);
      for (let i = 0; i < n; i++) { const h = Math.min(5, 2 + ((i + bites * 3) >> 2)); b.rect(x + i, y - (h >> 1) + R(i * 0.3), 1, h, 'v'); b.px(x + i, y - (h >> 1) + h - 1 + R(i * 0.3), 'V'); }
      b.map(x + n, y + R(n * 0.3) - 4, ['..l..', '.l.l.', 'll...', 'llll.', 'll..l', '.l...']);
    }
    if (t > 1 && t < 7) { b.px(65, 57 + t, 'v'); b.px(61, 60 + (t >> 1), 'V'); }
  } },

  /* ------------------------------------------------------------- off his feet */
  { id: 'coffee', fps: 12, frames: 72, seat: true, draw(b, f) {
    const sip = f >= 38 && f < 54, up = key(f, 0, 0, 34, 2, 36, 5, 38, 7, 54, 5, 56, 2, 58, 0);
    sit(b, 16, 16, { dy: sip ? -1 : 0, head: { tilt: sip ? -0.06 : 0, eye: sip ? SHUT : eye(1, f > 30 && f < 38 ? 2 : 0, blink(f, 14)), mouth: 'closed', ears: [f > 60 && f < 63 ? 1 : 0, 0] } });
    const mx = 53 - (up > 3 ? 1 : 0), my = 54 - up;
    limb(b, 38, 52, mx - 6, my + 3, { k: 'd', w: 5, th: 5, hoof: false }); b.rect(mx - 5, my + 2, 5, 6, 'j');
    b.rect(mx, my, 10, 9, 'u'); b.rect(mx, my + 7, 10, 2, 'U'); b.rect(mx, my, 1, 9, 'U'); b.rect(mx + 1, my, 8, 1, 'e');
    b.map(mx + 10, my + 2, ['uu.', '.uu', '..u', '.uU', 'uU.']);
    if (!sip) for (let i = 0; i < 10; i++) b.rect(mx + 8 + R(Math.sin(i * 0.75 + (f >> 2) % 6 / 6 * TAU) * 1.5), my - 3 - i, i < 7 ? 2 : 1, 1, i < 7 ? 'i' : 'I');
  } },
  { id: 'lost', fps: 12, frames: 48, seat: true, sign: 'what', at: [27, 44], draw(b, f) {
    const up = f > 28 && f < 42;
    sit(b, 16, 16, { head: { tilt: up ? 0.05 : 0, eye: eye(R(lerp(-2, 4, (f % 12 >> 2) / 2)), up ? -1 : 3, blink(f, 25)), mouth: 'closed', ears: [up ? 1 : 0, 0] } });
    const x = 40, y = 49 + (f % 24 < 12 ? 0 : 1);
    limb(b, 33, 53, 37, y + 7, { k: 'd', w: 5, th: 4, hoof: false });
    for (let j = 0; j < 16; j++) for (let i = 0; i < 28; i++) {
      const fold = i < 9 ? 0 : i < 18 ? 1 : 2, lift = fold === 0 ? -R(i / 6) : fold === 1 ? -2 + R((i - 9) / 6) : -1 - R((i - 18) / 3);
      if (y + j + lift < GROUND) b.px(x + i, y + j + lift, fold === 1 ? 'y' : j === 15 ? 'U' : 'u');
    }
    [[4, 4, 5], [4, 7, 3], [12, 4, 4], [11, 8, 5], [20, 3, 4], [21, 7, 4]].forEach(([i, j, w]) => b.rect(x + i, y + j - (i > 18 ? 2 : 1), w, 1, i > 9 && i < 18 ? 'Y' : 'y'));
    b.map(x + 13, y + 9, ['x.x', '.x.', 'x.x']);
    b.rect(x - 3, y + 6, 5, 6, 'j');
  } },
  // At his desk. The bust is cut off flat, so the desk stands in front of it.
  { id: 'code', fps: 8, frames: 48, seat: true, draw(b, f) {
    const tap = f % 16 < 11, l = tap && f % 2 === 0, up = -1;
    bust(b, 15, 20 + up, { dy: f % 16 < 8 ? 0 : 1, head: { eye: eye(key(f, 0, 2, 16, 3, 28, 1), 2, blink(f, 34, 2)), mouth: 'closed', ears: [f > 18 && f < 21 ? 1 : 0, 0] } });
    limb(b, 27, 50 + up, 32, 55 + up - (l ? 2 : 0), { k: 'd', w: 5, far: true }); limb(b, 23, 51 + up, 27, 56 + up - (l || !tap ? 0 : 2), { k: 'c', w: 5 });
    b.rect(31, 60 + up, 9, 2, 'b');
    for (let j = 0; j < 17; j++) { const s = R((16 - j) * 0.18), y = 45 + up + j; b.span(y, 38 + s, 60 + s, j === 0 ? 'b' : 'a'); b.span(y, 38 + s, 39 + s, 'b'); if (j > 13) b.span(y, 40 + s, 60 + s, 'A'); }
    b.rect(49, 52 + up, 4, 4, 'w');
    b.rect(10, 62 + up, 56, 5, 'e'); b.rect(10, 62 + up, 56, 1, 'h'); b.rect(10, 65, 56, 1, 'E');
  } },
  { id: 'flop', fps: 12, frames: 48, seat: true, sign: 'dots', at: [24, 39], draw(b, f) {
    const up = f % 24 < 12 ? 0 : 1, y = 31;
    b.map(4, 53, ['..LL....', 'LLMMmm..', 'LMmmmmmm', '.Mmmmmmm', '..mmmmm.']);
    [[14, 30], [12, 32], [11, 34], [10, 36], [10, 38], [9, 38], [9, 38], [9, 38], [9, 38], [9, 38]].forEach(([a, z], j) => { const yy = 52 + j - (j < 6 ? up : 0); b.rect(a, yy, z - a + 1, 2, 'c'); b.rect(28, yy, z - 27, 2, 'd'); if (j < 1) b.span(yy, a, a + 9, 'C'); });
    b.rect(9, 61, 30, 1, 'c');
    b.rect(8, 62, 14, 4, 'c'); b.rect(8, 65, 14, 1, 'd'); b.rect(7, 62, 1, 4, 'j'); b.rect(5, 62, 2, 4, 'h');
    b.rect(26, 61, 14, 5, 'd');
    mane(b, y + 13, [6, 3, 1, 3, 1].map(v => 22 + v), 36, { dy: up });
    const g = new Grid(); drawHead(g, 21, y + up, { tilt: 0.02, eye: eye(key(f, 0, 2, 16, 4, 28, 0), key(f, 0, 0, 28, -2), blink(f, 34, f < 28 ? 2 : 0)), mouth: 'none', ears: [f > 40 && f < 43 ? 1 : 0, 1] });
    b.stamp(g);
  } },
  // Out of breath after a run: flat on his belly, tongue out, sides heaving.
  { id: 'spent', fps: 12, frames: 12, seat: true, draw(b, f) {
    const in_ = f < 6, up = in_ ? 1 : 0, y = 22;
    b.map(4, 53, ['..LL....', 'LLMMmm..', 'LMmmmmmm', '.Mmmmmmm', '..mmmmm.']);
    [[14, 30], [12, 32], [11, 34], [10, 36], [10, 38], [9, 38], [9, 38], [9, 38], [9, 38], [9, 38]].forEach(([a, z], j) => { const yy = 52 + j - (j < 6 ? up * 2 : 0); b.rect(a, yy, z - a + 1, 3, 'c'); b.rect(28, yy, z - 27, 3, 'd'); if (j < 1) b.span(yy, a, a + 9, 'C'); });
    b.rect(9, 61, 30, 1, 'c');
    b.rect(8, 62, 14, 4, 'c'); b.rect(8, 65, 14, 1, 'd'); b.rect(7, 62, 1, 4, 'j'); b.rect(5, 62, 2, 4, 'h');
    b.rect(26, 61, 14, 5, 'd');
    mane(b, y + 13, [6, 3, 4, 1, 3, 1, 2].map(v => 20 + v), 36, { dy: up });
    const g = new Grid(); drawHead(g, 21, y + up, { tilt: 0.04, slip: 1, eye: eye(1, 1, 7), mouth: 'open', open: in_ ? 5 : 4, ears: [1, 1], hair: 1 });
    b.stamp(g);
    const t = f % 12; if (t < 9) b.map(17, 26 + R(t * 1.4), SYM.drop);
    const u = (f + 6) % 12; if (u < 7) b.map(65, 30 + R(u * 1.6), SYM.drop);
  } },
  { id: 'sleep', fps: 4, frames: 24, seat: true, sign: 'zzz', at: [26, 36], draw(b, f) {
    lying(b, f % 12 < 6 ? 0 : 1, { tilt: 0.03, eye: SHUT, mouth: 'closed', ears: [f === 16 ? 1 : 0, 0] });
  } },
  // One eye open: something moved.
  { id: 'doze', fps: 12, frames: 30, seat: true, once: true, draw(b, f) {
    lying(b, 0, { tilt: 0.03, eye: f < 4 || f > 26 ? SHUT : eye(key(f, 0, 0, 8, 4, 18, -2), 0, 5), mouth: 'closed', ears: [f > 5 && f < 9 ? 1 : 0, 0] });
  } }
];

/* Laid over a pose the right way up and the right way round, whichever edge
 * he is on and whichever way he faces. */
const DOT = ['zz', 'zz'];
const SIGNS = [
  { id: 'bang', fps: 12, frames: 36, draw(b, f) { if (f >= 2) b.map(8, 6 + key(f, 0, 3, 3, -1, 5, 0, 16, 1, 18, 0), SYM.bang); } },
  { id: 'what', fps: 12, frames: 20, draw(b, f) { b.map(8, f < 10 ? 6 : 5, SYM.what); } },
  { id: 'dots', fps: 12, frames: 48, draw(b, f) { const n = key(f, 0, 0, 6, 1, 14, 2, 22, 3, 44, 0); for (let i = 0; i < n; i++) b.map(4 + i * 4, 12, DOT); } },
  { id: 'note', fps: 12, frames: 16, draw(b, f) { b.map(f % 8 < 4 ? 6 : 8, f % 8 < 4 ? 8 : 6, SYM.note); } },
  { id: 'zzz', fps: 4, frames: 24, draw(b, f) {
    [0, 8, 16].forEach(o => { const t = (f + o) % 24; if (t < 20) b.map(3 + (t >> 2) + (t % 8 < 4 ? 0 : 1), 23 - t, t < 7 ? SYM.z : SYM.Z); });
  } }
];

/* ------------------------------------------------------------------- the run */

/* What he runs past. Their sizes are models/HorseRun.js's, less the dark edge
 * build.js puts around them. `on` is what stands on the ground: it gets none
 * underneath. */
/* A fence as at a show: striped poles between white stands with a flag-red or
 * blue cap. One, two or three lengths of it side by side, a stand shared. */
const FENCES = { low: { bay: 10, h: 13, poles: [3, 8], k: 'tT' }, high: { bay: 12, h: 20, poles: [3, 9, 15], k: '56' } };
function fence(g, { bay, h, poles, k }, n) {
  poles.forEach((y, row) => { for (let x = 0; x < bay * n + 2; x++) {
    const red = ((x + row * 3) % 6) < 3;
    g.px(x, y, red ? k[0] : 'w'); g.px(x, y + 1, red ? k[0] : 'w'); g.px(x, y + 2, red ? k[1] : 'W');
  } });
  for (let i = 0; i <= n; i++) {
    const x = i * bay;
    g.rect(x, 1, 1, h - 1, 'w'); g.rect(x + 1, 1, 1, h - 1, 'U');
    g.rect(x, 0, 2, 2, k[0]); g.px(x + 1, 1, k[1]);
    g.rect(x, h - 1, 2, 1, 'U');
  }
}
const BIRD = [
  ['.......78.......', '.......778......', '...7...7778.....', '..77...77778....', '.7n7...777778...', '77777777777777..', '..7777777777777.', '....77777777.777', '......88888.....'],
  ['................', '................', '...7............', '..77............', '.7n7............', '77777777777777..', '..7777777777777.', '....77788877.777', '......88887.....', '......8888......', '......888.......', '......88........']
];
const PROPS = [];
for (const [size, f] of Object.entries(FENCES)) for (let n = 1; n <= 3; n++)
  PROPS.push({ id: size + n, w: f.bay * n + 2, h: f.h, on: true, draw(g) { fence(g, f, n); } });
PROPS.push({ id: 'bird', w: 16, h: 12, frames: 2, draw(g, f) { g.map(0, 0, BIRD[f]); } });
PROPS.push({ id: 'carrot', w: 7, h: 12, draw(g) { g.map(0, 0, ['..l.l..', 'l.lll.l', '.lllll.', '.vvvvV.', 'vvvvvvV', 'vvVvvvV', 'vvvvvvV', '.vvvVV.', '.vvvvV.', '..vvV..', '..vvV..', '...V...']); } });
// Laid end to end along the edge: a dotted line and the odd pebble, which is
// all it takes to see how fast he is going.
PROPS.push({ id: 'track', w: 160, h: 3, bare: true, draw(g) {
  for (let x = 0; x < 160; x++) if ((x * 7 + (x >> 4) * 5) % 23 > 3) g.px(x, 2, 'I');
  [[9, 3], [38, 2], [61, 5], [92, 2], [117, 3], [140, 2]].forEach(([x, w]) => { g.rect(x, 1, w, 1, 'i'); if (w > 2) g.px(x + 1, 0, 'i'); });
} });

module.exports = { POSES, SIGNS, PROPS, W, H, TOP, GROUND };
