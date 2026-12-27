"""Weaves the wallpapers.

Every picture is drawn on a 640x360 loom, one palette index per stitch, and
then each stitch is rendered as 6x6 px of weft yarn, which makes 3840x2160.

    uv run --with numpy --with pillow src/weave.py theme/wolayta/backgrounds <dir>

The second directory gets 1920x1080 copies and a sprite; both must exist.
"""
import math, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H, S = 640, 360, 6
INK, B1, B2, B3, B4, B5, RED, VERM, ORG, AMB, YEL, PALE, T1, T2, T3, G1, G2, G3 = range(18)

DUSK = ["#0c0405", "#1e0608", "#38090b", "#5a0c0e", "#841011", "#ae1217", "#da121a", "#e6420f",
        "#ee780d", "#f6a90b", "#fcdd09", "#fff2a8", "#2e140c", "#55290f", "#8f4d17",
        "#1c1a08", "#3d3a0d", "#7d6d14"]
NIGHT = ["#070305", "#0f0508", "#17070b", "#220910", "#330b14", "#4a0d16", "#6d0f18", "#8a1a16",
         "#a8431a", "#cf8a1c", "#fcdd09", "#fff6d0", "#160a09", "#2a140d", "#4d2813",
         "#0f0e07", "#211f0b", "#4a4110"]


def rgb(h):
    return [int(h[i:i + 2], 16) for i in (1, 3, 5)]


def ridge(seed, base, amp, step=8, rise=3, rough=0.55):
    """A mountain line that only moves in whole blocks, as a weft pattern does."""
    r = np.random.default_rng(seed)
    n = W // step + 2
    x = np.arange(n) / n
    y = np.zeros(n)
    a, f = 1.0, 1.6
    for _ in range(5):
        y += a * np.sin(2 * math.pi * (f * x + r.random()))
        a *= rough
        f *= 1.9
    y = base - amp * (y - y.min()) / (y.max() - y.min())
    y = np.round(y / rise) * rise
    return np.repeat(y, step)[:W].astype(int)


def lay_ridge(g, line, body, thread, tw=2, shade=None):
    ys = np.arange(H)[:, None]
    g[ys >= line[None, :]] = body
    if shade is not None:                      # a second colour woven in lower down
        yy, xx = np.mgrid[0:H, 0:W]
        deep = yy - line[None, :]
        g[(deep > 14) & (deep < 26) & ((xx // 2 + yy // 2) % 2 == 0)] = shade
        g[deep >= 26] = shade
    for x in range(W):                         # the outline, one unbroken thread
        y0 = line[x]
        lo = max(line[max(0, x - tw):min(W, x + tw + 1)].max(), y0 + tw)
        hi = y0
        g[hi:hi + tw, x] = thread
        nb = line[max(0, x - 1)], line[min(W - 1, x + 1)]
        for n in nb:
            if n > y0:
                g[y0:n + tw, x] = thread


def sky(g, sx, sy, sr=62, bottom=230):
    yy, xx = np.mgrid[0:H, 0:W]
    bx, by = (xx // 8) * 8 + 4, (yy // 4) * 4 + 2
    v = 0.3 + 5.6 * (by / bottom) ** 1.25
    d = np.hypot((bx - sx) / 1.55, by - sy)
    v += 5.0 * np.exp(-(d / (92 * sr / 62)) ** 2) + 1.2 * np.exp(-(d / 190) ** 2)
    v = np.clip(v, 0, 9.0)
    lo = np.floor(v)
    fr = v - lo
    chk = ((xx // 2 + yy // 2) % 2) == 0
    thin = ((xx // 2) % 4 == (yy // 2) % 2 * 2) & ((yy // 2) % 2 == 0)
    idx = lo + np.where(fr > .72, 1, np.where(fr > .42, chk, np.where(fr > .22, thin, 0)))
    g[:] = idx.astype(np.uint8)


def disc(g, cx, cy, r, col, cell=2):
    yy, xx = np.mgrid[0:H, 0:W]
    qx, qy = (xx // cell) * cell + cell / 2, (yy // cell) * cell + cell / 2
    g[np.hypot(qx - cx, qy - cy) <= r] = col


def shield_sun(g, cx, cy, r, dark=AMB, ring=ORG, face=YEL):
    """The sun as a hide shield: a rim, raised rings, and a boss."""
    disc(g, cx, cy, r + 5, ring)
    disc(g, cx, cy, r + 2, PALE)
    disc(g, cx, cy, r, face)
    for q, w in ((.80, 2), (.56, 2), (.32, 2)):
        disc(g, cx, cy, r * q, dark)
        disc(g, cx, cy, r * q - w, face)
    disc(g, cx, cy, r * .12, dark)
    for q, n in ((.90, 40), (.68, 30), (.44, 20)):
        for k in range(n):
            a = 2 * math.pi * k / n
            x, y = int(cx + r * q * math.cos(a)), int(cy + r * q * math.sin(a))
            g[y - 1:y + 1, x - 1:x + 1] = dark


def cloud(g, x, y, segs, body, under):
    """A long flat cloud whose underside is the dunguza meander."""
    up = True
    for w in segs:
        h = 9 if up else 17
        g[y:y + h, max(0, x):max(0, x + w)] = body
        g[y + h:y + h + 3, max(0, x - 1):max(0, x + w + 2)] = under
        if x > 0:
            g[y + 9:y + 20, x - 1:x + 2] = under
        x += w
        up = not up


def lake(g, y0, y1, sx, sr=62):
    r = np.random.default_rng(4)
    yy, xx = np.mgrid[0:H, 0:W]
    m = (yy >= y0) & (yy < y1)
    t = (yy - y0) / (y1 - y0)
    base = np.where(t < .28, RED, np.where(t < .62, B5, B4))
    chk = ((xx // 3 + yy // 2) % 2) == 0
    base = np.where((t >= .20) & (t < .28) & chk, B5, base)
    base = np.where((t >= .52) & (t < .62) & chk, B4, base)
    g[m] = base[m]
    for y in range(y0, y1, 2):                 # the sun, broken up on the water
        tt = (y - y0) / (y1 - y0)
        half = (46 - 18 * tt) * sr / 62
        for x in range(int(sx - half - 30), int(sx + half + 30), 4):
            off = abs(x - sx) / half
            if r.random() < (1.05 - off) * (1 - .35 * tt):
                c = YEL if off < .45 and r.random() < .75 else AMB if off < .8 else ORG
                g[y:y + 2, x:x + 4 + 4 * int(r.random() < .5)] = c
        for _ in range(5):                     # stray ripples
            x = int(r.integers(0, W - 20))
            g[y:y + 1, x:x + int(r.integers(6, 20))] = VERM if tt < .5 else RED


def house(g, cx, base, w, h, light=1, lit=True, seed=0):
    """A Dorze house: a woven bamboo beehive, tall, with a snout over the door
    and two smoke vents that read as eyes. light is the side the sun is on."""
    r = np.random.default_rng(seed)
    top = base - h
    for y in range(top, base):
        t = (y - top) / h
        half = w / 2 * min(1, (1.02 * math.sin(min(1, t * 1.02) * math.pi / 2) ** .78)) * (1 - .05 * max(0, t - .8) / .2)
        band = int((y - top) // 5)
        for x in range(int(cx - half), int(cx + half) + 1):
            u = (x - cx) / max(half, 1)
            k = u * light
            sag = int(1.6 * math.cos(u * 3) + 1.5 * math.sin(band * 2.1 + u * 4))
            row = (y - top + sag) % 5
            v = .8 + 1.9 * max(0, k) ** 1.5 - .5 * max(0, -k)
            if row == 0:
                c = INK
            elif row == 1:
                c = T3 if v > 1.5 else T2 if v > .75 else T1
            else:
                c = T3 if v > 2.2 else T2 if v > 1.35 else T1
                if (x + band) % 4 == 0 and r.random() < .7:
                    c = INK if c == T1 else T1 if c == T2 else T2
            g[y, x] = c
        e = int(cx + light * half)             # the sunlit edge
        rim = 2 if t > .06 else 1
        for q in range(rim):
            g[y, e - light * q] = AMB if q == 0 else ORG
    # the tuft
    for i in range(int(h * .11)):
        hw = 1 if i > h * .05 else 2
        g[top - i, cx - hw:cx + hw] = T2 if i % 3 else INK
        g[top - i, cx + (hw - 1 if light > 0 else -hw)] = ORG
    # vents
    for s in (-1, 1):
        ex, ey = int(cx + s * w * .235), int(top + h * .36)
        ew = max(3, int(w * .05))
        g[ey - 3:ey, ex - ew - 1:ex + ew + 1] = T3 if s == light else T2
        g[ey:ey + max(3, ew), ex - ew:ex + ew] = INK
    # the snout and door
    dw, dh = int(w * .15), int(h * .30)
    sw = int(w * .24)
    st = int(base - dh - h * .15)
    for y in range(st, base - dh + 5):
        t = (y - st) / (base - dh + 5 - st)
        hw = int(sw * min(1, .35 + .75 * math.sqrt(t)))
        for x in range(cx - hw, cx + hw + 1):
            k = (x - cx) / max(1, hw) * light
            c = INK if (y - st) % 5 == 0 else T3 if k > .35 else T2 if k > -.4 else T1
            g[y, x] = c
        g[y, cx + light * hw] = AMB
    g[base - dh + 4:base - dh + 6, cx - sw:cx + sw + 1] = INK
    g[base - dh + 5:base, cx - dw - 2:cx + dw + 3] = T1
    for y in range(base - dh + 6, base):
        for x in range(cx - dw, cx + dw + 1):
            t = (y - (base - dh)) / dh
            if lit:
                c = YEL if t > .55 and abs(x - cx) < dw * .6 else AMB if t > .3 else ORG
                if (y // 2 + x // 2) % 2 and t < .5:
                    c = VERM
            else:
                c = INK
            g[y, x] = c


def leaf(im, x0, y0, ang, L, wd, mid=RED, body=G2, dark=G1, rim=G3, light=1):
    """One enset leaf: a broad blade that bends over under its weight."""
    d = ImageDraw.Draw(im)
    pts = []
    a = ang
    x, y = x0, y0
    n = 26
    for i in range(n + 1):
        pts.append((x, y, a))
        a += (.052 if math.cos(ang) >= 0 else -.052) * (i / n) * 2.3
        x += L / n * math.cos(a)
        y += L / n * math.sin(a)
    up, dn = [], []
    for i, (x, y, a) in enumerate(pts):
        t = i / n
        w = 0 if t < .14 else wd * math.sin(math.pi * min(1, ((t - .14) / .86)) ** .72)
        up.append((x + w * math.sin(a), y - w * math.cos(a)))
        dn.append((x - w * math.sin(a), y + w * math.cos(a)))
    d.polygon(up + [(p[0], p[1]) for p in reversed(pts)], fill=body)
    d.polygon(dn + [(p[0], p[1]) for p in reversed(pts)], fill=dark)
    for i in range(5, n - 1, 3):               # veins
        d.line([up[i], (pts[i - 2][0], pts[i - 2][1])], fill=dark)
        d.line([dn[i], (pts[i - 2][0], pts[i - 2][1])], fill=INK)
    d.line(up[3:], fill=rim, width=1)
    d.line([(p[0], p[1]) for p in pts], fill=mid, width=2)


def enset(g, x, base, size, seed):
    im = Image.fromarray(g)
    r = np.random.default_rng(seed)
    d = ImageDraw.Draw(im)
    d.polygon([(x - size * .09, base), (x - size * .045, base - size * .42), (x + size * .045, base - size * .42),
               (x + size * .10, base)], fill=T1)
    for i in range(3):
        d.line([(x - 3 + i * 3, base), (x - 2 + i * 2, base - size * .4)], fill=[INK, T2, T3][i])
    n = 7
    order = sorted(range(n), key=lambda k: -abs(k - (n - 1) / 2))
    for k in order:
        t = k / (n - 1)
        a = -math.pi * (.15 + .70 * t) + r.uniform(-.06, .06)
        L = size * (.62 + .36 * math.sin(math.pi * t)) * r.uniform(.92, 1.08)
        leaf(im, x, base - size * .36, a, L * 1.04, size * .125)
    return np.array(im)


def fence(g, x0, x1, y0, h, tone=(T1, T2, T3)):
    """Split-bamboo wattle: uprights with a weft of slats between them."""
    r = np.random.default_rng(int(x0))
    for x in range(x0, x1):
        top = y0 - h + int(2 * math.sin(x / 17)) + (0 if x % 5 else -4)
        for y in range(top, y0):
            over = ((x // 5) + (y // 4)) % 2
            c = tone[1] if over else tone[0]
            if y % 4 == 0:
                c = INK
            if x % 5 == 0:
                c = tone[2] if r.random() < .8 and y < y0 - h * .5 else tone[1]
            g[y, x] = c


def walker(g, x, y, s=1, spear=True, shield=0, cape=False, flip=1, step=0):
    """Someone in dunguza, walking to the gathering. About 26 stitches tall."""
    def put(ax, ay, w, h, c):
        xa = x + ax if flip > 0 else x - ax - w
        g[y + ay:y + ay + h, xa:xa + w] = c
    skin, dark = T2, INK
    if spear:
        put(7, -40, 1, 40, T3)
        put(6, -44, 3, 3, YEL)
        put(7, -47, 1, 3, YEL)
    put(0, -30, 7, 4, dark)                    # hair, face
    put(1, -27, 5, 5, skin)
    put(5, -27, 1, 5, T3)
    put(0, -27, 2, 3, dark)
    put(2, -22, 3, 1, skin)
    pat = [RED, YEL, INK, INK, YEL, RED, RED, YEL, INK, RED]
    for i in range(11):                        # tunic
        put(-1 if i > 1 else 0, -21 + i, 9 if i > 1 else 7, 1, pat[i % 10])
    for i in range(0, 9, 4):
        put(-1 + i, -18, 2, 1, YEL)
        put(1 + i if i < 8 else i - 1, -13, 2, 1, YEL)
    put(7, -19, 2, 6, skin)
    if cape:
        for i in range(12):
            put(-3, -21 + i, 3, 1, AMB if i % 3 else INK)
            if i % 2:
                put(0, -21 + i, 1, 1, INK)
    for i in range(9):                         # trousers
        c = [YEL, RED, INK, RED, YEL, INK, RED, YEL, RED][i]
        o = i // 4 * step
        put(-1 - o, -10 + i, 4, 1, c)
        put(4 + o, -10 + i, 4, 1, c)
    put(-1 - 2 * step, -1, 4, 1, dark)
    put(4 + 2 * step, -1, 4, 1, dark)
    if shield:
        cx = x + (-1 if flip > 0 else 1) + (0)
        disc(g, cx, y - 13, shield, INK, 1)
        disc(g, cx, y - 13, shield - 1, T2, 1)
        disc(g, cx, y - 13, shield - 3, T1, 1)
        disc(g, cx, y - 13, 1.4, AMB, 1)


def hem(g, y, cell):
    """The three-row checker from the foot of the cloth. Only hems() has it: at
    the foot of a picture it stood in the way of what is on the screen's edge."""
    yy, xx = np.mgrid[0:H, 0:W]
    odd = (xx // cell) % 2
    for row in range(3):
        m = (yy >= y + row * cell) & (yy < y + (row + 1) * cell)
        a, b = (INK, YEL) if row != 1 else (YEL, RED)
        g[m & (odd == 0)] = a
        g[m & (odd == 1)] = b


def foreground(g, y, near, far, cell=2, deep=6):
    """The ground from y down to the edge, a shade darker by way of a dither."""
    yy, xx = np.mgrid[0:H, 0:W]
    g[y:] = near
    m = (yy >= y) & (yy < y + deep) & ((xx // cell + yy // cell) % 2 == 1)
    g[m] = far


def landscape(night=False):
    g = np.zeros((H, W), np.uint8)
    sx, sy, sr = (300, 88, 36) if night else (366, 138, 62)
    sky(g, sx, sy, sr)
    if night:
        r = np.random.default_rng(9)
        for _ in range(170):
            x, y = int(r.integers(4, W - 4)), int(r.integers(4, 130))
            if math.hypot(x - sx, y - sy) > 56:
                g[y:y + 1, x:x + 1] = YEL
                if r.random() < .22:           # the stepped diamond
                    g[y, x - 1:x + 2] = YEL
                    g[y - 1:y + 2, x] = YEL
    shield_sun(g, sx, sy, sr, face=PALE if night else YEL)
    cloud(g, 404, 68, [34, 28, 40, 28, 40, 28, 90], B2, AMB)
    cloud(g, -20, 58, [40, 28, 40, 28, 40, 28, 30], B1, ORG)
    if not night:                              # clear of the sun's face
        cloud(g, 172, 108, [32, 26, 38, 26, 24], B3, YEL)
    cloud(g, 420, 142, [26, 24, 34, 24, 20], B3, YEL)
    lay_ridge(g, ridge(21, 206, 62, 8, 4), B5, YEL, 2, B4)
    lay_ridge(g, ridge(5, 214, 40, 10, 4), B3, ORG, 2, B3)
    lake(g, 214, 262, sx, sr)
    near = ridge(33, 266, 16, 12, 4)
    lay_ridge(g, near, B2, RED, 2, B1)
    # the ground in front, higher on the left where the road comes in
    xs = np.arange(W)
    fl = 300 - 22 * np.exp(-((xs - 60) / 150.) ** 2) - 14 * np.exp(-((xs - 560) / 130.) ** 2)
    fl = (np.round(np.repeat(fl[::8], 8)[:W] / 2) * 2).astype(int)
    lay_ridge(g, fl, B1, B4, 1, INK)
    fence(g, 0, 92, 292, 30)
    fence(g, 418, 640, 300, 26)
    g = enset(g, 24, 296, 120, 3)
    g = enset(g, 452, 300, 96, 6)
    house(g, 122, 300, 104, 138, 1, True, 2)
    house(g, 556, 304, 122, 172, -1, True, 7)
    g = enset(g, 206, 302, 74, 8)
    g = enset(g, 650, 318, 118, 12)
    lay_ridge(g, (np.round(np.repeat((306 + 4 * np.sin(xs / 60.))[::10], 10)[:W] / 2) * 2).astype(int), B4, VERM, 1, B3)
    xx = np.mgrid[0:H, 0:W][1]                 # wheel ruts in the red road
    for y in (322, 330):
        g[y, (xx[0] // 9 + y) % 3 != 0] = B2
    foreground(g, 332, B2, B3)
    g[342, (xx[0] // 11) % 4 != 0] = B1
    foreground(g, 348, B1, B2)
    # the walk to the gathering
    for i, (x, sh, cp, st) in enumerate([(262, 7, 0, 1), (292, 0, 0, 0), (322, 7, 0, 1), (356, 0, 1, 1),
                                         (388, 7, 0, 0), (418, 0, 0, 1), (446, 7, 0, 1)]):
        walker(g, x, 328 + (i % 2) * 3, shield=sh, cape=bool(cp), step=st)
    return g, (sx, sy)


def cloth():
    """The dunguza itself, to the proportions of the pattern this theme starts from."""
    g = np.full((H, W), RED, np.uint8)
    u = 12
    g[12:24] = YEL
    g[24:36] = INK
    yy, xx = np.mgrid[0:H, 0:W]
    per, run = 168, 72
    p = (xx - 50) % per
    low = (p >= 0) & (p < 84)
    ya = np.where(low, 156, 130)
    yb = np.where(low, 254, 228)
    g[(yy >= ya) & (yy < yb + u)] = INK
    for base in (130, 228):
        t = np.where(low, base + 26, base)
        g[(yy >= t) & (yy < t + u)] = YEL
        for edge in (0, 84):
            m = (p >= edge) & (p < edge + u) if edge == 0 else (p >= edge - 0) & (p < edge + u)
            g[m & (yy >= base) & (yy < base + 26 + u)] = YEL
    return g, None


def weave(g, pal, glow=None, glow_col=(255, 150, 20), power=.34, seed=1):
    r = np.random.default_rng(seed)
    p = np.array([rgb(h) for h in pal], np.float32)
    img = np.repeat(np.repeat(p[g], S, 0), S, 1)
    hh, ww = img.shape[:2]
    y, x = np.arange(hh), np.arange(ww)
    # two picks of weft to a stitch, each a round yarn
    pick = np.array([.84, 1.07, 1.0, .84, 1.06, .98])[y % S]
    row = (y // 3)
    warp = np.where(((x[None, :] + (row[:, None] % 2) * 3) % 6) == 0, .85, 1.0)
    warp *= np.where(((x[None, :] + (row[:, None] % 2) * 3) % 6) == 3, 1.05, 1.0)
    yarn = np.repeat(r.normal(1, .035, hh // 3 + 1), 3)[:hh]
    slub = np.repeat(np.repeat(r.normal(1, .05, (hh // 3 + 1, ww // 24 + 1)), 3, 0), 24, 1)[:hh, :ww]
    f = pick[:, None] * warp * yarn[:, None] * slub
    # shaded yarn goes warmer, not greener
    img = np.stack([img[..., 0] * f ** .75, img[..., 1] * f ** 1.12, img[..., 2] * f], -1) + 3
    yy, xx = np.mgrid[0:hh, 0:ww].astype(np.float32)
    if glow:
        cx, cy = glow[0] * S, glow[1] * S
        d = np.hypot((xx - cx) / 1.35, yy - cy) / (100 * S)
        a = (power * np.exp(-d ** 2 * 1.1))[..., None]
        img = 255 - (255 - img) * (1 - a * np.array(glow_col, np.float32) / 255)
    v = 1 - .34 * np.clip((np.hypot((xx - ww / 2) / (ww / 2), (yy - hh / 2) / (hh / 2)) - .55), 0, 1)
    return Image.fromarray(np.clip(img * v[..., None], 0, 255).astype(np.uint8))


def diamonds():
    """Stepped diamonds between stripes, as on the trousers and tunics."""
    yy, xx = np.mgrid[0:H, 0:W]
    g = np.full((H, W), INK, np.uint8)
    q = 6
    for n, y0 in enumerate((-30, 78, 186, 294)):
        cy = y0 + 48
        bx, by = (xx + (n % 2) * 48) // q, (yy - cy) // q
        k = np.abs((bx % 16) - 8) + np.abs(by + .5)
        band = (yy >= y0) & (yy < y0 + 96)
        for lim, c in ((99, RED), (9, YEL), (7.6, INK), (5, RED), (3, YEL), (1.2, INK)):
            g[band & (k < lim)] = c
        for o, w, c in ((96, 3, YEL), (99, 6, INK), (105, 3, YEL)):
            g[(yy >= y0 + o) & (yy < y0 + o + w)] = c
    return g, None


def hems():
    """Nothing but borders: checkers, stripes and saw-teeth in rows."""
    yy, xx = np.mgrid[0:H, 0:W]
    g = np.full((H, W), B1, np.uint8)
    y = -4
    k = 0
    while y < H:
        kind = k % 4
        if kind == 0:
            if 0 <= y < H - 30:
                hem(g, y, 10)
            y += 30
        elif kind == 1:
            for c, h in ((RED, 14), (YEL, 4), (INK, 8), (YEL, 4), (RED, 14)):
                g[max(0, y):max(0, y + h)] = c
                y += h
        elif kind == 2:
            q = 6
            saw = np.abs(((xx // q) % 12) - 6)
            m = (yy >= y) & (yy < y + 42)
            g[m] = INK
            g[m & ((yy - y) // q >= saw)] = YEL
            g[m & ((yy - y) // q >= saw + 1)] = RED
            y += 42
        else:
            for c, h in ((INK, 10), (B4, 6), (INK, 10)):
                g[max(0, y):max(0, y + h)] = c
                y += h
        k += 1
    return g, None


def shield():
    """A hide shield, close enough to count the studs."""
    g = np.full((H, W), B2, np.uint8)
    yy, xx = np.mgrid[0:H, 0:W]
    g[(yy // 12) % 6 == 0] = B3
    cx, cy = 320, 180
    disc(g, cx, cy, 168, INK)
    for r, c in ((163, T2), (150, INK), (147, T1), (120, INK), (117, T2), (88, INK), (85, T1),
                 (56, INK), (53, T2), (26, INK), (23, RED), (17, YEL), (9, INK)):
        disc(g, cx, cy, r, c)
    for r, n, c in ((156, 72, YEL), (133, 56, T3), (102, 44, AMB), (70, 30, T3), (39, 18, AMB)):
        for k in range(n):
            a = 2 * math.pi * k / n
            x, y = int(cx + r * math.cos(a)), int(cy + r * math.sin(a))
            g[y - 2:y + 2, x - 2:x + 2] = c
            g[y + 2, x - 2:x + 2] = INK
    return g, (250, 110)


def abaya():
    """Lake Abaya, which runs red-brown with silt, with nothing in front of it."""
    g = np.zeros((H, W), np.uint8)
    sx, sr = 196, 84
    sky(g, sx, 176, sr)
    shield_sun(g, sx, 176, sr)
    cloud(g, 330, 60, [44, 30, 52, 30, 44, 30, 90], B2, AMB)
    cloud(g, -20, 96, [40, 28, 40, 28, 14], B2, YEL)
    lay_ridge(g, ridge(12, 226, 66, 10, 4), B4, YEL, 2, B3)
    lay_ridge(g, ridge(17, 232, 26, 12, 4), B2, ORG, 2, B2)
    lake(g, 232, H, sx, sr)
    return g, (sx, 176)


def homestead():
    g = np.zeros((H, W), np.uint8)
    sky(g, 128, 120, 44)
    shield_sun(g, 128, 120, 44)
    lay_ridge(g, ridge(41, 250, 74, 8, 4), B4, YEL, 2, B3)
    lay_ridge(g, ridge(3, 300, 40, 10, 4), B2, ORG, 2, B1)
    fence(g, 0, 640, 336, 40)
    lay_ridge(g, (np.round(np.repeat((335 + 2 * np.sin(np.arange(W) / 50.))[::10], 10)[:W] / 2) * 2).astype(int), B3, VERM, 1, B2)
    foreground(g, 348, B2, B3)
    g = enset(g, 210, 340, 170, 5)
    house(g, 408, 340, 236, 296, -1, True, 11)
    g = enset(g, 590, 352, 190, 14)
    return g, (128, 120)


def procession():
    """The walkers up close: drawn on a loom a third the size, then let out."""
    global H, W
    hh, ww, H, W = H, W, 120, 214
    g = np.zeros((H, W), np.uint8)
    sky(g, 122, 52, 34, 100)
    shield_sun(g, 122, 52, 34)
    lay_ridge(g, ridge(21, 84, 26, 6, 2), B4, YEL, 1, B3)
    g[96:] = B4
    g[96] = VERM
    foreground(g, 108, B3, B4, 1, 4)
    for i, (x, sh, cp, st) in enumerate([(18, 7, 0, 1), (48, 0, 0, 0), (78, 7, 0, 1), (112, 0, 1, 1), (146, 7, 0, 0), (178, 0, 0, 1)]):
        walker(g, x, 105 + i % 2, shield=sh, cape=bool(cp), step=st)
    H, W = hh, ww
    return np.repeat(np.repeat(g, 3, 0), 3, 1)[:H, :W], (366, 156)


def sprite(path):
    """One house on a clear ground, a pixel to a stitch, for the terminal."""
    global H, W
    hh, ww, H, W = H, W, 150, 104
    g = np.full((H, W), 99, np.uint8)
    house(g, 51, 149, 96, 132, 1, True, 2)
    H, W = hh, ww
    p = np.array([rgb(h) + [255] for h in DUSK] + [[0, 0, 0, 0]] * 100, np.uint8)
    Image.fromarray(p[g], "RGBA").save(path)


if __name__ == "__main__":
    out, web = sys.argv[1], sys.argv[2]
    warm, moon = ((255, 150, 20), .34), ((255, 170, 60), .16)
    for name, (g, sun), pal, (col, pw) in (
            ("1.gifaataa-dusk", landscape(), DUSK, warm),
            ("2.gifaataa-night", landscape(True), NIGHT, moon),
            ("3.dunguza", cloth(), DUSK, warm),
            ("4.abaya", abaya(), DUSK, warm),
            ("5.homestead", homestead(), DUSK, warm),
            ("6.diamonds", diamonds(), DUSK, warm),
            ("7.shield", shield(), DUSK, ((255, 170, 60), .22)),
            ("8.hems", hems(), DUSK, warm),
            ("9.procession", procession(), DUSK, warm)):
        im = weave(g, pal, sun, col, pw)
        im.save(f"{out}/{name}.webp", quality=84)
        im.resize((1920, 1080), Image.LANCZOS).save(f"{web}/{name}.webp", quality=86)
    sprite(f"{web}/house.png")
