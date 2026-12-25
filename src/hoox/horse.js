/*
 * Hoox: a pixel-art nerd horse, drawn entirely in code.
 *
 * The body parts: every one is painted into a small grid of palette keys, so
 * it can only land on whole cells, and a tilt, a blink or a stride stays
 * pixel-perfect at any size. This is the character from the nooxmascot
 * project, less its SVG export and its page; the shell's poses are in
 * poses.js and build.js bakes them into decorations/hoox/. Nothing here runs
 * in the shell.
 */
'use strict';

const W = 96, H = 92, TOP = 16, GROUND = 66; // rows run from -TOP so jumps have headroom
const TAU = Math.PI * 2;
const R = Math.round;

/* ------------------------------------------------------------------ palette */

// Colours shared by every coat. Coat/hair keys come from COATS, frame keys from FRAMES.
const BASE = {
  w: '#fbe9d6', W: '#dcc3ab',               // eye white, teeth, blaze
  g: '#7f5d60', G: '#694c51', q: '#93706f', // muzzle
  n: '#1c1218', p: '#21131b', k: '#17121a', // nostril, pupil, inside of the lens
  t: '#d9564f', T: '#b23b3d',               // tongue
  h: '#a8795c', J: '#6e4b40', j: '#2a1a20', // hoof, far hoof, dark hoof band
  a: '#443c47', A: '#322b35', b: '#8d8793', // laptop
  e: '#7c4438', E: '#5f322c',               // desk
  u: '#f3dfc0', U: '#cdb28c',               // mug, paper
  y: '#d9b987', Y: '#b8935f', x: '#c2563f', // map
  s: '#58b4d8', S: '#a5dff0',               // sweat
  o: '#f2a93b', O: '#ffdf8e',               // sparkle
  i: '#b9adb0', I: '#5c5057',               // speed lines, dust
  v: '#f08a2c', V: '#c9651a', l: '#5fae4c', // carrot
  Q: '#c4e3ec',                             // glare on the lenses
  5: '#4f86dc', 6: '#355fa8',               // the blue of the high fences
  7: '#c3a9d4', 8: '#82699a',               // bird
  z: '#fdf3e7'                              // symbols
};

const COATS = {
  chestnut: { name: 'Chestnut', c: '#d06844', C: '#e67f58', d: '#a04a39', D: '#73302f', m: '#271720', M: '#44262e', L: '#6d4046' },
  emerald: { name: 'Emerald', c: '#0aa870', C: '#24be80', d: '#04805c', D: '#0c4f42', m: '#25141a', M: '#43262b', L: '#673a3b' },
  midnight: { name: 'Midnight', c: '#4468c4', C: '#6388e0', d: '#334c98', D: '#253468', m: '#1b1a2e', M: '#303054', L: '#51528a' },
  grape: { name: 'Grape', c: '#8d58c0', C: '#a974da', d: '#6a3f98', D: '#472a69', m: '#211530', M: '#3c2752', L: '#654484' },
  palomino: { name: 'Palomino', c: '#d99f43', C: '#eebb62', d: '#ad7630', D: '#7a4f25', m: '#6d4a35', M: '#a67c56', L: '#e2c296' },
  dapple: { name: 'Dapple', c: '#a3a3b0', C: '#c0c0cc', d: '#7a7a8a', D: '#555565', m: '#24222c', M: '#3f3c4a', L: '#66627a' }
};

const GLASSES = { f: '#2b1a22', F: '#4b2f38', H: '#83575f' };

const PALETTE = Object.assign({}, BASE, COATS.chestnut, GLASSES);
delete PALETTE.name;

/* ------------------------------------------------------------------- canvas */

class Grid {
  constructor(w = W, h = H, top = 0) { this.w = w; this.h = h; this.top = top; this.d = new Array(w * h).fill(''); }
  px(x, y, k) { y += this.top; if (x >= 0 && y >= 0 && x < this.w && y < this.h) this.d[y * this.w + x] = k; }
  get(x, y) { y += this.top; return x >= 0 && y >= 0 && x < this.w && y < this.h ? this.d[y * this.w + x] : ''; }
  rect(x, y, w, h, k) { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) this.px(x + i, y + j, k); }
  /* inclusive horizontal span */
  span(y, x0, x1, k) { for (let x = x0; x <= x1; x++) this.px(x, y, k); }
  map(x, y, rows, swap) {
    rows.forEach((r, j) => { for (let i = 0; i < r.length; i++) { const k = r[i]; if (k !== '.' && k !== ' ') this.px(x + i, y + j, swap && swap[k] || k); } });
  }
  /* paint another grid of scene size on top, stopping at the ground */
  stamp(src, floor = GROUND) { for (let y = 0; y < floor; y++) for (let x = 0; x < src.w; x++) { const k = src.get(x, y); if (k) this.px(x, y, k); } }
  blit(src, ox, oy, tilt = 0, cx = 18, cy = 30, flip = false) {
    // Two integer shears approximate a small rotation without ever leaving holes.
    for (let y = 0; y < src.h; y++) for (let x = 0; x < src.w; x++) {
      const k = src.d[y * src.w + x]; if (!k) continue;
      const x1 = x - R(tilt * (y - cy)), y1 = y + R(tilt * (x1 - cx));
      this.px(ox + (flip ? src.w - 1 - x1 : x1), oy + y1, k);
    }
  }
  mirror(axis2) { const s = this.d.slice(); this.d.fill(''); for (let y = 0; y < this.h; y++) for (let x = 0; x < this.w; x++) { const k = s[y * this.w + x]; if (k) this.px(axis2 - x, y - this.top, k); } }
}

/* ------------------------------------------------------------------ helpers */

const osc = (f, n, amp = 1, off = 0) => R(Math.sin((f / n) * TAU + off) * amp);
/* hold-style keyframes: key(f, 0,a, 10,b) is a until frame 10, then b */
const key = (f, ...k) => { let v = k[1]; for (let i = 0; i < k.length; i += 2) if (f >= k[i]) v = k[i + 1]; return v; };
/* rows of eyelid for a blink that starts at frame `at` */
const blink = (f, at, rest = 0) => { const t = f - at; return t === 0 || t === 3 ? Math.max(5, rest) : t === 1 || t === 2 ? 10 : rest; };
const lerp = (a, b, t) => a + (b - a) * t;

/* ------------------------------------------------------------- head, 3/4 view */

const EAR_L = [
  [ // up
    '.CCC...',
    '.CCC...',
    'CCCCd..',
    'CCCCdd.',
    'CCCddd.',
    'CCCddd.',
    'CCCdddc',
    'CCCdddc',
    '.CCcddc',
    '..ccccc'],
  [ // folded back
    '.......',
    '.......',
    '.......',
    'CCC....',
    'CCCCC..',
    'CCCCddd',
    '.CCdddd',
    '..CCddc',
    '..ccccc',
    '...cccc']
];
const EAR_R = [
  [
    '..CCC',
    '..CCC',
    '..CCC',
    'ddCCC',
    'dddCC',
    'dddCC',
    'dddcc',
    '.ddcc',
    '..ccc'],
  [
    '......',
    '......',
    '......',
    '...CCC',
    '.dCCCC',
    'ddCCCC',
    'dddCC.',
    '.dccc.',
    '..ccc.']
];
const HAIR = [
  '.....LLLLL......',
  '...LLMMMMLLL....',
  '..LMMmmmmMMLL...',
  '.MMmmmmmmmmMML..',
  '.mmmmmmmmmmmMM..',
  'mmmmmmmmmMMmmMM.',
  'mmmmmmmmMMmmmmM.',
  '.mmmmmmmmmmmmmmM',
  '...mm.mmmmmmmmmm',
  '......mmmm..mmm.',
  '.......mm.......'
];

const EYE_L = [[12, 20], [11, 21], [11, 21], [11, 21], [11, 21], [11, 21], [11, 21], [11, 21], [11, 21], [12, 20]];
const EYE_R = [[31, 36], [30, 37], [30, 37], [30, 37], [30, 37], [31, 37], [32, 37], [32, 37], [34, 36]];
/* right edge of the nose bridge on each row; it slopes out in front of the far lens */
const nose = y => y < 17 ? 27 : 27 + R((y - 16) * 0.65);

function pupil(put, cx, cy, w, h) {
  for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) {
    const corner = (i === 0 || i === w - 1) && (j === 0 || j === h - 1);
    if (!corner) put(cx + i, cy + j);
  }
}

/* Draw one eye: whites, pupil and eyelid, all clipped to the eye's row spans. */
function eye(g, rows, top, o, pw, base, scale) {
  const inside = (x, y) => { const r = rows[y - top]; return r && x >= r[0] && x <= r[1]; };
  rows.forEach(([a, b], j) => g.span(top + j, a, b, 'w'));
  if (o.lid === 'sleep' || o.lid === 'happy') {
    rows.forEach(([a, b], j) => g.span(top + j, a, b, j < 1 ? 'd' : 'c'));
    const far = rows === EYE_R, l = far ? 32 : rows[4][0] + 2, r = far ? 36 : rows[4][1] - 2;
    const up = o.lid === 'happy', m = top + (far ? 3 : 5);
    g.span(up ? m - 1 : m + 1, l + 1, r - 1, 'n');
    [l, r].forEach(x => { g.px(x, m, 'n'); if (up) g.px(x, m + 1, 'n'); });
    return;
  }
  const size = o.pupil === 'small' ? [pw - 1, 4] : o.pupil === 'big' ? [pw + 1, 7] : [pw, 6];
  const cx = R(base + o.x * scale - size[0] / 2), cy = R(top + 5 + (o.lid > 2 ? Math.max(1, o.y) : o.y) - size[1] / 2); // half-shut eyes never lose their pupils
  pupil((x, y) => { if (inside(x, y)) g.px(x, y, 'p'); }, cx, cy, size[0], size[1]);
  if (o.lid > 0) {
    const n = Math.min(o.lid, 9);
    rows.forEach(([a, b], j) => { if (j < n) g.span(top + j, a, b, j === 0 ? 'd' : 'c'); else if (j === n) g.span(top + j, a, b, 'n'); });
    if (o.lid >= 10) { const z = rows.length - 1; g.span(top + z, rows[z][0], rows[z][1], 'n'); }
  }
  if (o.scan != null) { // code scrolling by, reflected in the glasses
    for (let j = 0; j < 3; j++) { const y = top + ((o.scan + j * 4) % 12); if (inside(rows[4][0] + 1, y)) g.span(y, rows[4][0] + 1, rows[4][0] + 1 + [4, 2, 3][(j + (o.scan >> 2)) % 3], 'S'); }
  }
}

function headSide(o) {
  const g = new Grid(56, 58), eo = 6; // eo: headroom above the ears
  const Y = y => y + eo;
  const put = (y, a, b, k) => g.span(Y(y), a, b, k);
  const jaw = o.open || 0;
  const sway = o.beard || 0;

  // beard, behind the muzzle
  const beard = [[21, 27], [21, 29], [22, 39], [22, 39], [23, 40], [24, 40], [24, 40], [25, 39], [27, 38], [28, 37], [30, 36], [31, 34]];
  beard.forEach(([a, b], j) => {
    const s = j > 6 ? sway : 0, y = 30 + j + (j > 1 ? jaw : 0);
    put(y, a + s, b + s, 'm');
    if (j > 3) { put(y, b + s - 1, b + s, j % 4 < 2 ? 'M' : 'L'); }
    if (j > 5 && j % 3 === 0) put(y, a + s, a + s + 1, 'M');
  });
  if (jaw) for (let j = 0; j < jaw; j++) put(32 + j, 21, 28, 'm');
  put(38 + jaw, 29 + sway, 30 + sway, 'M'); put(39 + jaw, 33 + sway, 33 + sway, 'M');

  // ears
  const ears = o.ears || [0, 0];
  g.map(9, Y(-1), EAR_L[ears[0] === 1 ? 1 : 0].concat(), null);
  g.map(27, Y(-1 + (o.earDy || 0)), EAR_R[ears[1] === 1 ? 1 : 0], null);

  // skull
  [[15, 28], [14, 29], [13, 30], [13, 31], [12, 31]].forEach(([a, b], j) => put(7 + j, a, b, 'c'));
  for (let y = 12; y < 27; y++) put(y, 12, 30, 'c');
  put(7, 15, 20, 'C'); put(8, 16, 20, 'C');
  // bridge of the nose, slanting out over the far lens
  for (let y = 14; y < 26; y++) put(y, 25, nose(y), 'C');
  // cheek
  [[13, 29], [13, 29], [14, 29], [14, 29], [16, 28], [18, 28], [21, 27]].forEach(([a, b], j) => put(26 + j, a, b, 'c'));
  put(26, 13, 26, 'd'); put(27, 13, 23, 'd'); put(28, 14, 18, 'd'); put(29, 14, 16, 'd'); put(30, 16, 18, 'd'); put(31, 18, 20, 'd'); put(32, 21, 23, 'd');

  // blaze, then fringe
  [[24, 26], [24, 27], [25, 28], [25, 28], [26, 28]].forEach(([a, b], j) => put(8 + j, a, b, 'w'));
  put(12, 27, 28, 'W');
  g.map(14 + (o.hairX || 0), Y(-1 + (o.hair || 0)), HAIR);

  /* glasses */
  const gy = o.slip || 0; // glasses sliding down the nose
  const F = (y, a, b, k) => put(y + gy, a, b, k);
  // near lens
  F(12, 8, 24, 'H'); F(13, 7, 25, 'f');
  for (let y = 14; y < 26; y++) { F(y, 7, 25, 'f'); F(y, 9, 23, 'k'); }
  F(26, 8, 24, 'f'); F(27, 10, 22, 'f');
  F(25, 9, 23, 'f'); F(24, 9, 9, 'f'); F(24, 23, 23, 'f');
  for (let y = 13; y < 25; y++) F(y, 7, 7, 'F');
  F(12, 7, 7, 'H'); F(13, 7, 7, 'H'); F(26, 8, 9, 'F');
  // bridge
  F(15, 25, 29, 'F'); F(16, 25, 29, 'f');
  put(17 + gy, 26, 28, 'd');
  // far lens: its lower-left corner is hidden by the nose
  for (let y = 12; y < 26; y++) {
    const a = nose(y) + 1;
    F(y, a, 41, 'f'); if (y > 13 && y < 23) F(y, a + 1, 39, 'k');
    F(y, 41, 41, 'F');
  }
  F(12, 28, 41, 'H'); F(24, 40, 41, 'F'); F(25, 36, 40, 'f'); F(25, 41, 41, 'f'); g.px(41, Y(25 + gy), '');

  const e = Object.assign({ x: 2, y: 0, lid: 0 }, o.eye);
  eye(g, EYE_L, Y(14 + gy + 1), e, 5, 16.6, 1);
  eye(g, EYE_R, Y(14 + gy), e, 4, 33.8, 0.7);
  if (o.glint != null) { // a diagonal glare sweeping across both lenses
    for (let y = 14; y < 26; y++) for (const off of [0, 1, 2, 4]) { const x = o.glint - (y - 14) + off; if ((x > 9 && x < 23 && y < 25) || (x > nose(y) + 1 && x < 40 && y < 23)) g.px(x, Y(y + gy), 'Q'); }
  }

  /* muzzle */
  const mz = [[29, 40], [28, 41], [28, 41], [27, 41], [27, 41], [27, 42], [26, 42], [25, 42], [25, 41], [27, 40]];
  const my = 24 + (o.sniff || 0);
  mz.forEach(([a, b], j) => put(my + j, a, b, j === 0 ? 'q' : 'g'));
  put(my + 8, 25, 27, 'G'); put(my + 9, 27, 40, 'G'); put(my + 7, 25, 25, 'G');
  const nh = o.flare ? 5 : 4;
  g.rect(30, Y(my + 2), 3, nh, 'n'); g.rect(37, Y(my + 2), 2, nh, 'n');

  /* mouth */
  const m = o.mouth || 'teeth', t = 34 + (o.sniff || 0);
  if (m === 'teeth') { g.rect(32, Y(t), 5, 3, 'w'); put(t, 32, 36, 'W'); g.px(34, Y(t + 1), 'W'); g.px(34, Y(t + 2), 'W'); }
  if (m === 'grin') { g.rect(30, Y(t), 9, 3, 'w'); put(t, 30, 38, 'W'); [32, 34, 36].forEach(x => { g.px(x, Y(t + 1), 'W'); g.px(x, Y(t + 2), 'W'); }); put(t + 3, 31, 37, 'n'); }
  if (m === 'closed') { put(t, 29, 38, 'g'); put(t + 1, 29, 38, 'g'); put(t + 2, 30, 37, 'G'); }
  if (m === 'chew') { put(t, 28, 38, 'G'); put(t + 1, 28 + (o.chew || 0), 37 + (o.chew || 0), 'g'); put(t + 2, 29 + (o.chew || 0), 36 + (o.chew || 0), 'G'); }
  if (m === 'open') {
    // The lower jaw drops by `open` rows below the muzzle.
    const b = t + jaw;
    for (let y = t - 1; y <= b + 1; y++) { put(y, 26, 40, 'g'); put(y, 28, 38, 'n'); put(y, 26, 26, 'G'); }
    put(b + 2, 26, 40, 'g'); put(b + 3, 28, 39, 'G');
    if (jaw > 2) { put(b - 1, 30, 35, 't'); put(b, 29, 37, 't'); put(b + 1, 29, 37, 'T'); }
    put(t - 1, 31, 35, 'w'); put(t, 31, 35, 'w'); g.px(33, Y(t - 1), 'W'); g.px(33, Y(t), 'W');
    if (jaw > 4) { put(b + 1, 31, 36, 'w'); g.px(33, Y(b + 1), 'W'); }
  }
  return { g, eo };
}

/* ------------------------------------------------------------- head, front view */

const HAIR_F = [
  '.......LLLLLL.......',
  '....LLLMMMMMLLL.....',
  '...LMMmmmmmmmMLLL...',
  '..MMmmmmmmmmmmMMML..',
  '..mmmmmmmmmmmmmmMM..',
  '.Mmmmmmmmmmmmmmmmmm.',
  'MMmmmmmmmmmmmmmmmmMM',
  'mmmmmmmmmmmmmmmmmmmm',
  'mm..mmmmmmmmm...mmm.',
  '......mmmmmm.....m..',
  '.......mmm..........'
];
const FEYE_L = [[5, 13], [4, 14], [4, 14], [4, 14], [4, 14], [4, 14], [4, 14], [4, 14], [4, 14], [5, 13]];

function headFront(o) {
  const g = new Grid(56, 58), eo = 6, Y = y => y + eo;
  const put = (y, a, b, k) => g.span(Y(y), a, b, k);
  const both = (y, a, b, k) => { put(y, a, b, k); put(y, 41 - b, 41 - a, k); };
  const ears = o.ears || [0, 0];
  // beard
  [[11, 29], [11, 30], [11, 30], [12, 29], [12, 29], [13, 28], [14, 27], [16, 26], [17, 25], [19, 23]].forEach(([a, b], j) => {
    const s = j > 6 ? (o.beard || 0) : 0; put(33 + j, a + s, b + s, 'm');
    if (j > 2) { put(33 + j, b + s - 1, b + s, j % 3 ? 'M' : 'L'); put(33 + j, a + s, a + s, 'M'); }
  });
  put(39, 18, 19, 'M'); put(40, 22, 22, 'M');
  // ears
  g.map(5, Y(-1), EAR_L[ears[0] === 1 ? 1 : 0]);
  EAR_L[ears[1] === 1 ? 1 : 0].forEach((r, j) => { for (let i = 0; i < r.length; i++) if (r[i] !== '.') g.px(36 - i, Y(-1 + j), r[i]); });
  // skull and cheeks
  for (let y = 7; y < 13; y++) put(y, y < 8 ? 11 : 9, y < 8 ? 30 : 32, 'c');
  for (let y = 12; y < 26; y++) put(y, 12, 29, 'c');
  for (let y = 16; y < 26; y++) put(y, 17, 24, 'C');
  for (let y = 26; y < 34; y++) both(y, 11, 14, 'c');
  both(26, 11, 14, 'd'); both(27, 11, 13, 'd'); both(33, 11, 13, 'd');
  // blaze and fringe
  put(9, 20, 23, 'w'); put(10, 19, 23, 'w'); put(11, 19, 22, 'w'); put(12, 18, 22, 'w'); put(13, 18, 22, 'w'); put(12, 18, 18, 'W');
  g.map(11 + (o.hairX || 0), Y(-1 + (o.hair || 0)), HAIR_F);
  // glasses
  const gy = o.slip || 0, F = (y, a, b, k) => both(y + gy, a, b, k);
  F(11, 1, 16, 'H');
  for (let y = 12; y < 26; y++) { F(y, 0, 17, 'f'); if (y > 12 && y < 25) F(y, 2, 15, 'k'); F(y, 0, 0, 'F'); }
  F(26, 1, 16, 'f'); F(25, 0, 1, 'F'); F(12, 0, 0, 'H'); F(27, 3, 14, 'f');
  put(14 + gy, 17, 24, 'F'); put(15 + gy, 17, 24, 'f'); put(16 + gy, 18, 23, 'd');
  const e = Object.assign({ x: 0, y: 0, lid: 0 }, o.eye);
  eye(g, FEYE_L, Y(14 + gy), e, 5, 10.8, 1);
  eye(g, FEYE_L.map(([a, b]) => [41 - b, 41 - a]), Y(14 + gy), e, 5, 30.2, 1);
  if (o.glint != null) for (let y = 13; y < 25; y++) for (const off of [0, 1, 2, 4]) { const x = o.glint - (y - 14) + off; if (['w', 'k', 'p'].includes(g.get(x, Y(y + gy)))) g.px(x, Y(y + gy), 'Q'); }
  // muzzle
  [[14, 27], [13, 28], [13, 28], [13, 28], [12, 29], [12, 29], [12, 29], [12, 29], [13, 28]].forEach(([a, b], j) => put(25 + j, a, b, j === 0 ? 'q' : 'g'));
  put(33, 13, 28, 'G'); put(32, 12, 12, 'G'); put(32, 29, 29, 'G');
  both(27, 15, 17, 'n'); both(28, 15, 17, 'n'); both(29, 15, 17, 'n'); both(30, 15, 17, 'n');
  // teeth
  if (o.mouth === 'closed') { put(34, 16, 25, 'g'); put(35, 17, 24, 'G'); }
  else { put(34, 18, 23, 'W'); put(35, 18, 23, 'w'); put(36, 18, 23, 'w'); put(35, 20, 20, 'W'); put(36, 20, 20, 'W'); }
  return { g, eo };
}

function drawHead(b, hx, hy, o = {}) {
  const { g, eo } = o.front ? headFront(o) : headSide(o);
  b.blit(g, hx, hy - eo, o.tilt || 0, o.front ? 20 : 20, 30 + eo);
}

/* ---------------------------------------------------------- mane, tail, bodies */

/* A stack of tufts. `edge` lists the outer x of each tuft, `inner` where it meets the neck. */
function mane(b, y0, edge, inner, o = {}) {
  const h = o.h || 4;
  edge.forEach((x, i) => {
    const t = i / (edge.length - 1 || 1);
    const dx = R(lerp(o.dx || 0, 0, t)) + R(Math.sin((o.phase || 0) - i * 0.8) * (o.amp || 0));
    const dy = R(lerp(o.dy || 0, 0, t));
    const X = x + dx, Yy = y0 + i * h + dy, inn = (Array.isArray(inner) ? inner[i] : inner) + dx;
    b.rect(X + 2, Yy, inn - X - 1, h + 1, 'm');
    b.rect(X, Yy, 4, 2, 'L'); b.rect(X, Yy + 2, 2, 1, 'L');
    b.rect(X + 2, Yy + 2, 3, 2, 'M'); b.rect(X + 4, Yy + 1, 2, 1, 'M');
  });
}

function tail(b, x, y, phase, amp = 1, lift = 0) {
  const n = 5;
  for (let i = n - 1; i >= 0; i--) {
    const X = x - R(i * 1.5 + lift * i * 0.6) + R(Math.sin(phase - i * 0.7) * amp * (i / 3));
    const Yy = y + R(i * 2.6 - lift * i * 0.6);
    b.rect(X - 2, Yy, 6, 5, 'm'); b.rect(X - 2, Yy, 3, 2, i < 2 ? 'L' : 'M'); b.rect(X - 2, Yy + 2, 1, 2, 'M');
  }
}

/* Bust: neck cut off flat at the bottom, mane running down behind it. */
function bust(b, x, y, o = {}) {
  const dx = o.dx || 0, dy = o.dy || 0;
  mane(b, y + 11, [6, 4, 6, 3, 4, 1, 2, -1].map(v => x + v), x + 13, { dx, dy, phase: o.phase, amp: o.amp || 0 });
  const L = [12, 12, 12, 12, 11, 11, 10, 10, 10, 10, 9, 9, 8, 8, 6, 6], Rr = [22, 22, 22, 22, 22, 23, 23, 23, 23, 24, 24, 24, 25, 25, 27, 27];
  L.forEach((l, j) => {
    const sh = R(lerp(dx, 0, j / 15)), yy = y + 27 + j, a = x + l + sh, z = x + Rr[j] + sh;
    b.span(yy, a, z, 'c');
    b.span(yy, x + 13 + R(j * 0.55) + sh, z, 'd');
    if (j < 11) b.span(yy, x + 13 + R(j * 0.9) + sh, Math.min(z, x + 17 + j + sh), 'D');
  });
  b.rect(0, y + 43, W, H, '');
  drawHead(b, x + dx, y + dy, o.head);
}

/* A limb: square stamps along a line, finished with a hoof. */
function limb(b, x0, y0, x1, y1, o = {}) {
  const w = o.w || 5, k = o.k || 'c', n = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0), 1);
  for (let i = 0; i <= n; i++) { const t = i / n; b.rect(R(lerp(x0, x1, t)), R(lerp(y0, y1, t)), w, o.th || 3, k); }
  if (o.hoof !== false) { b.rect(x1, y1 + 1, w, 1, 'j'); b.rect(x1, y1 + 2, w, 2, o.far ? 'J' : 'h'); }
}

/* Compact and stubby on purpose: the head is the character, the body just carries it. */
const STAND = 48; // torso top when standing on the ground
const TORSO = [[4, 17], [2, 20], [1, 21], [0, 22], [0, 22], [0, 22], [0, 22], [0, 22], [0, 22], [0, 22], [0, 21], [1, 20]];
function torso(b, x, y, pitch = 0) {
  TORSO.forEach(([a, z], j) => { for (let i = a; i <= z; i++) b.px(x + i, y + j + R(pitch * (i - 11)), j === 11 || i > 18 ? 'd' : j < 2 && i < 12 ? 'C' : 'c'); });
}

/* Whole horse on four legs. feet: 4 x [dx, lift] in order far-hind, far-fore, near-hind, near-fore. */
function horse(b, o = {}) {
  const x = o.x == null ? 18 : o.x, y = o.y == null ? STAND : o.y, hd = o.headAt || [0, 0];
  const feet = o.feet || [[0, 0], [0, 0], [0, 0], [0, 0]], p = o.pitch || 0;
  const hips = [6, 13, 1, 18], ground = GROUND - 4;
  const hipY = i => y + 10 + R(p * (hips[i] - 10));
  const leg = (i, far) => limb(b, x + hips[i], hipY(i), x + hips[i] + feet[i][0], (o.air ? hipY(i) + 4 : ground) - feet[i][1], { w: 4, k: far ? 'd' : 'c', far });
  tail(b, x - 1, y + 2 + R(-p * 12), o.tail || 0, o.tailAmp == null ? 1 : o.tailAmp, o.tailLift || 0);
  leg(0, true); leg(1, true);
  torso(b, x, y, p);
  leg(2); leg(3);
  // short neck, tucked in behind the jaw
  const hx = x + 6 + hd[0], hh = y - 28 + hd[1];
  const neck = 9 + Math.max(0, -hd[1]); // a raised head keeps its neck
  for (let j = 0; j < neck; j++) { const q = R(lerp(hd[0], 0, Math.min(1, j / 8))), Y = hh + 26 + j; b.span(Y, x + 16 + q - (j >> 2), x + 25 + q - (j >> 2), 'c'); b.span(Y, x + 20 + q - (j >> 2), x + 25 + q - (j >> 2), 'd'); }
  mane(b, hh + 11, [6, 4, 6, 3, 5].map(v => hx + v), [13, 13, 13, 12, 11].map(v => hx + v), { phase: o.mane || 0, amp: o.maneAmp || 0 });
  drawHead(b, hx, hh, o.head);
}

/* Up on his hind legs. `up` is how far, 0 level to 1 reared; fore is where
 * each foreleg reaches from the shoulder: [knee x, y, hoof x, y], far first. */
function rear(b, o = {}) {
  const t = o.up == null ? 1 : o.up, a = t * 1.12;
  const hip = [21, lerp(54, 51, t)], chest = [hip[0] + Math.cos(a) * 16, hip[1] - Math.sin(a) * 17];
  const hx = R(chest[0] - 13 + t * 5), hh = R(chest[1] - 34 - t * 3) + (o.nod || 0);
  // A thick line, lit along its back and shaded along its belly.
  const thick = (p, q, r0, r1) => {
    const dx = q[0] - p[0], dy = q[1] - p[1], n = dx * dx + dy * dy, len = Math.sqrt(n);
    for (let y = -TOP; y < GROUND; y++) for (let x = 0; x < W; x++) {
      const at = Math.max(0, Math.min(1, ((x - p[0]) * dx + (y - p[1]) * dy) / n)), r = lerp(r0, r1, at);
      if (Math.hypot(x - p[0] - dx * at, y - p[1] - dy * at) > r) continue;
      const side = ((y - p[1]) * dx - (x - p[0]) * dy) / len / r; // -1 the back, 1 the belly
      b.px(x, y, side > 0.5 ? 'd' : side < -0.62 ? 'C' : 'c');
    }
  };
  const foreleg = (f, far) => {
    const k = far ? 'd' : 'c', sx = R(chest[0]) + (far ? 3 : 0), sy = R(chest[1]) + (far ? 2 : 5);
    limb(b, sx, sy, sx + f[0], sy + f[1], { w: 5, th: 4, k, hoof: false });
    limb(b, sx + f[0], sy + f[1], sx + f[2], sy + f[3], { w: 4, k, far });
  };
  tail(b, 14, R(hip[1]) - 1, o.tail || 0, o.tailAmp == null ? 1.4 : o.tailAmp, o.tailLift || 0);
  limb(b, 22, R(hip[1]) + 2, 25, GROUND - 4, { w: 4, k: 'd', far: true });
  foreleg(o.fore[0], true);
  thick(hip, chest, 8.4, 6.8);
  thick(chest, [hx + 19, hh + 25], 6.4, 5);
  limb(b, 16, R(hip[1]) + 3, 16, GROUND - 4, { w: 5 });
  mane(b, hh + 11, [6, 4, 6, 3, 4, 2, 3].map(v => hx + v), [13, 13, 13, 12, 12, 11, 11].map(v => hx + v), { phase: o.mane || 0, amp: o.maneAmp || 0 });
  drawHead(b, hx, hh, o.head);
  foreleg(o.fore[1]);
}

/* Sitting upright with the forelegs in front, hands free. */
function sit(b, x, y, o = {}) {
  const dx = o.dx || 0, dy = o.dy || 0;
  mane(b, y + 11, [6, 4, 6, 3, 4, 2, 3, 0, 1, -2].map(v => x + v), x + 13, { dx, dy, phase: o.phase, amp: o.amp || 0 });
  for (let j = 0; j < 23; j++) {
    const l = j < 4 ? 12 : j < 8 ? 11 : j < 12 ? 10 : j < 16 ? 9 : 8, r = j < 6 ? 22 : j < 12 ? 24 : 26, sh = R(lerp(dx, 0, j / 22));
    b.span(y + 27 + j, x + l + sh, x + r + sh, 'c');
    b.span(y + 27 + j, x + Math.min(22, 13 + R(j * 0.7)) + sh, x + r + sh, 'd');
    if (j < 11) b.span(y + 27 + j, x + 13 + R(j * 0.9) + sh, x + Math.min(r, 17 + j) + sh, 'D');
  }
  b.rect(x + 14, y + 45, 6, 5, ''); // gap between the legs
  b.rect(x + 8, y + 47, 6, 1, 'j'); b.rect(x + 8, y + 48, 6, 2, 'h'); b.rect(x + 20, y + 47, 7, 1, 'j'); b.rect(x + 20, y + 48, 7, 2, 'h');
  b.rect(x + 14, y + 45, 6, 1, 'D');
  b.rect(0, y + 50, W, H, '');
  drawHead(b, x + dx, y + dy, o.head);
}

/* ------------------------------------------------------------------ effects */

const SYM = {
  bang: ['..zz', '..zz', '.zzz', '.zz.', '.zz.', 'zzz.', 'zz..', '....', 'zz..', 'zz..'],
  what: ['.zzzz.', 'zz..zz', 'zz..zz', '....zz', '...zz.', '..zz..', '..zz..', '......', '..zz..', '..zz..'],
  Z: ['zzzz', '..zz', '.zz.', 'zz..', 'zzzz'],
  z: ['zzzz', '..z.', '.z..', 'zzzz'],
  spark: [
    ['.....', '.....', '..o..', '.....', '.....'],
    ['.....', '..o..', '.oOo.', '..o..', '.....'],
    ['..o..', '..o..', 'ooOoo', '..o..', '..o..']
  ],
  drop: ['..s..', '..s..', '.sSs.', 'sSsss', 'sssss', '.sss.'],
  note: ['..zzzz', '..z..z', '..z..z', '.zz.zz', '.zz.zz']
};
const dots = (b, x, y, n) => { for (let i = 0; i < n; i++) b.rect(x + i * 4, y, 2, 2, 'z'); };

function dust(b, f, n, x, dir = -1) {
  for (let i = 0; i < 3; i++) { const t = ((f + i * n / 3) % n) / n; const s = t < 0.35 ? 3 : t < 0.7 ? 2 : 1; b.rect(R(x + dir * t * 12 + i), GROUND - 2 - R(t * 5), s, s, 'I'); }
}

module.exports = { W, H, TOP, GROUND, TAU, R, STAND, COATS, PALETTE, SYM, Grid, osc, key, blink, lerp, horse, rear, sit, bust, limb, mane, tail, torso, drawHead, dust };
