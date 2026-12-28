"""Weaves the wallpapers.

Every picture is drawn on a 640x360 loom, one palette index per stitch, and
then each stitch is rendered as 6x6 px of weft yarn, which makes 3840x2160.

    uv run --with numpy --with pillow src/weave.py theme/wolayta/backgrounds <dir> [name ...]

The second directory gets 1920x1080 copies and a sprite; both must exist.

Nothing large along the edge of a picture may be dark. The shell's islands come
out there, and their border is nothing but the wallpaper, blurred, against
their near-black: over a dark sky or a dark ground it is not seen at all. So the
sky is red to the top and the sides, the ground is red earth, and what is dark
is small or stands further in. B5 is about the least that shows.
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw

W, H, S = 640, 360, 6
INK, B1, B2, B3, B4, B5, RED, VERM, ORG, AMB, YEL, PALE, T1, T2, T3, G1, G2, G3 = range(18)

DUSK = ["#0c0405", "#1e0608", "#38090b", "#5a0c0e", "#841011", "#ae1217", "#da121a", "#e6420f",
        "#ee780d", "#f6a90b", "#fcdd09", "#fff2a8", "#45200e", "#783b11", "#b4681f",
        "#2b280b", "#575113", "#93801a"]
NIGHT = ["#070305", "#15050f", "#260819", "#400b27", "#660f2a", "#8c1731", "#ac1e36", "#c6323c",
         "#cf5a3a", "#e09a2a", "#fcdd09", "#fff6d0", "#2e1416", "#5a2c22", "#935533",
         "#1a180b", "#38350f", "#665a17"]


# Skin and hair, for the people cut from photographs, and the whole range of
# yarns they are woven with: a cut's stitches are 1 + an index into YARNS.
SKIN = ["#2f130c", "#5c2614", "#8c4222", "#bb6a3a", "#e09a62", "#2b1a1c", "#5a413c"]
CLOTH = ["#fff9ea", "#ecdcb8", "#c9a97c", "#8f6f52"]                      # white cotton, and its folds
# The one place that is not at dusk: sky, leaves, tin, earth, blossom
FIELD = ["#eef3e4", "#d3e6dc", "#b0d5d0", "#8cc0c2", "#6a9fa3",
         "#17351f", "#28552b", "#3f7a33", "#64a03c", "#97c04c", "#cfdc74",
         "#59645f", "#7f8c85", "#a5b1a6", "#c9d0c0", "#a8623a",
         "#6b2917", "#8d3a20", "#ab4b29", "#c4623a", "#d98455",
         "#f6e3df", "#e6a8a0"]
YARNS = DUSK + NIGHT + SKIN + CLOTH + FIELD
SKY, LEAF, TIN, RUST, SOIL, BLOOM = (len(YARNS) - len(FIELD) + i for i in (0, 5, 11, 15, 16, 21))
MOON = len(DUSK)                               # added to an index: that yarn at night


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


def sky(g, sx, sy, sr=62, bottom=230, top=2.3):
    yy, xx = np.mgrid[0:H, 0:W]
    bx, by = (xx // 8) * 8 + 4, (yy // 4) * 4 + 2
    # Red all over, and lighter again towards the top: the afterglow.
    v = 5.1 + top * np.clip(1 - by / (bottom * .42), 0, 1) ** 1.3
    d = np.hypot((bx - sx) / 1.55, by - sy)
    v += 3.4 * np.exp(-(d / (92 * sr / 62)) ** 2) + 1.0 * np.exp(-(d / 190) ** 2)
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
    base = np.where(t < .28, RED, np.where(t < .62, B5, RED))
    chk = ((xx // 3 + yy // 2) % 2) == 0
    base = np.where((t >= .20) & (t < .28) & chk, B5, base)
    base = np.where((t >= .52) & (t < .62) & chk, RED, base)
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
            g[y:y + 1, x:x + int(r.integers(6, 20))] = VERM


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
            v = 1.0 + 1.9 * max(0, k) ** 1.5 - .4 * max(0, -k)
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


def enset(g, x, base, size, seed, **tone):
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
        leaf(im, x, base - size * .36, a, L * 1.04, size * .125, **tone)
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


def foreground(g, y, near, far, cell=2, deep=6):
    """The ground from y down to the edge, a shade darker by way of a dither."""
    yy, xx = np.mgrid[0:H, 0:W]
    g[y:] = near
    m = (yy >= y) & (yy < y + deep) & ((xx // cell + yy // cell) % 2 == 1)
    g[m] = far


def flowers(g, y0, y1, dens, seed, petal=YEL, heart=ORG):
    """The yellow daisies that are out for Gifaataa, at the new year: larger
    nearer by. dens(x) is how thick they stand, 0 to 1."""
    r = np.random.default_rng(seed)
    y = y0
    while y < y1:
        near = (y - y0) / max(1, y1 - y0)
        q = 1 if near < .45 else 2
        for x in range(int(r.integers(0, 5)), W, 5 * q):
            if r.random() > dens(x):
                continue
            cx, cy = x + int(r.integers(-1, 2)) * q, y + int(r.integers(-1, 2))
            def put(ax, ay, w, h, c):
                g[max(0, cy + ay):max(0, cy + ay + h), max(0, cx + ax):max(0, cx + ax + w)] = c
            put(0, 2 * q, q, 2 * q - 1, G2)    # the head sits close to the leaves:
            put(-q, 3 * q - 1, q, q, G3)       # on a stalk it is a cross
            put(q, 3 * q - 1, q, q, G3)
            put(-q, 0, 3 * q, q, petal)
            put(0, -q, q, 3 * q, petal)
            if q > 1:                          # near enough for eight petals
                put(-1, -1, 4, 4, petal)
                for ax in (-2, 3):
                    for ay in (-2, 3):
                        put(ax, ay, 1, 1, AMB)
            put(0, 0, q, q, heart)
        y += 3 + 2 * q


def fire(g, x, base, h):
    """The bonfire of the feast, its light on the ground and its sparks."""
    r = np.random.default_rng(x)
    yy, xx = np.mgrid[0:H, 0:W]
    qx, qy = xx // 4 * 4 + 2, yy // 2 * 2 + 1
    v = 9.4 - np.hypot((qx - x) / 2.6, (qy - base) / .8) / 9
    chk = ((xx // 2 + yy // 2) % 2) * .5 + .25
    lit = np.clip(np.floor(v + chk), 0, ORG)
    m = (yy >= base - 14) & (g <= RED) & (lit > g)
    g[m] = lit[m]
    for i, (dx, lean) in enumerate(((-13, 1), (-6, -1), (6, 1), (13, -1))):
        for k in range(16):                    # the logs
            g[base - k // 2 - 2:base - k // 2 + 1, x + dx + lean * k - 1:x + dx + lean * k + 2] = T3 if k % 5 else INK
    for c, tall, wide in ((VERM, 1, 15), (ORG, .84, 12), (AMB, .66, 9), (YEL, .46, 6), (PALE, .2, 3)):
        for bx in range(-wide, wide + 1, 2):   # tongues, a stitch or two wide
            t = 1 - (abs(bx) / (wide + 1)) ** 1.4
            top = int(h * tall * t * r.uniform(.72, 1.08))
            g[base - 3 - top:base - 1, x + bx:x + bx + 2] = c
    for _ in range(46):                        # sparks
        up = r.random() ** .8
        ex, ey = int(x + r.normal(0, 7 + 34 * up)), int(base - h - 8 - 120 * up)
        if 2 < ey and 2 < ex < W - 3:
            g[ey:ey + 2, ex:ex + 1 + int(r.random() < .4)] = AMB if up < .5 else ORG


def landscape():
    g = np.zeros((H, W), np.uint8)
    sx, sy, sr = 300, 88, 36
    sky(g, sx, sy, sr, top=1.3)
    r = np.random.default_rng(9)
    for _ in range(170):
        x, y = int(r.integers(4, W - 4)), int(r.integers(4, 130))
        if math.hypot(x - sx, y - sy) > 56:
            g[y:y + 1, x:x + 1] = YEL
            if r.random() < .22:           # the stepped diamond
                g[y, x - 1:x + 2] = YEL
                g[y - 1:y + 2, x] = YEL
    shield_sun(g, sx, sy, sr, face=PALE)
    cloud(g, 404, 68, [34, 28, 40, 28, 40, 28, 90], B2, AMB)
    cloud(g, -20, 58, [40, 28, 40, 28, 40, 28, 30], B1, ORG)
    cloud(g, 420, 142, [26, 24, 34, 24, 20], B3, YEL)
    lay_ridge(g, ridge(21, 206, 62, 8, 4), B5, YEL, 2, B5)
    lay_ridge(g, ridge(5, 214, 40, 10, 4), B4, ORG, 2, B4)
    lake(g, 214, 262, sx, sr)
    near = ridge(33, 266, 16, 12, 4)
    lay_ridge(g, near, B4, VERM, 2, B4)
    # the ground in front, higher on the left where the road comes in
    xs = np.arange(W)
    fl = 300 - 22 * np.exp(-((xs - 60) / 150.) ** 2) - 14 * np.exp(-((xs - 560) / 130.) ** 2)
    fl = (np.round(np.repeat(fl[::8], 8)[:W] / 2) * 2).astype(int)
    lay_ridge(g, fl, B3, RED, 1, B3)
    lit = (T2, T3, T3)       # bamboo with the last light on it
    fence(g, 0, 92, 292, 30, lit)
    fence(g, 418, 640, 300, 26, lit)
    g = enset(g, 24, 296, 120, 3)
    g = enset(g, 452, 300, 96, 6)
    house(g, 122, 300, 104, 138, 1, True, 2)
    house(g, 556, 304, 122, 172, -1, True, 7)
    g = enset(g, 206, 302, 74, 8)
    g = enset(g, 650, 318, 118, 12)
    lay_ridge(g, (np.round(np.repeat((306 + 4 * np.sin(xs / 60.))[::10], 10)[:W] / 2) * 2).astype(int), B5, ORG, 1, B5)
    xx = np.mgrid[0:H, 0:W][1]                 # wheel ruts in the red road
    for y in (322, 330):
        g[y, (xx[0] // 9 + y) % 3 != 0] = B4
    foreground(g, 332, RED, B5)
    g[342, (xx[0] // 11) % 4 != 0] = B5
    foreground(g, 348, VERM, RED)
    # thickest by the fences, and none where the walkers are, nor along the
    # very foot, which belongs to whatever walks on the screen's edge
    flowers(g, 300, 336, lambda x: min(.85, max(0, (abs(x - 330) - 150) / 150)), 5,
            AMB, VERM)
    fire(g, 494, 330, 46)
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
    per = 168
    p = (xx - 50) % per
    low = (p >= 0) & (p < 84)
    ya = np.where(low, 156, 130)
    yb = np.where(low, 254, 228)
    g[(yy >= ya) & (yy < yb + u)] = INK
    for base in (130, 228):
        t = np.where(low, base + 26, base)
        g[(yy >= t) & (yy < t + u)] = YEL
        for edge in (0, 84):
            m = (p >= edge) & (p < edge + u)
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
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))


def boat(g, x, y):
    """One reed boat, and the man in it with his pole."""
    for i in range(-30, 31):
        lift = int((abs(i) / 30) ** 3 * 11)
        g[y - 5 - lift:y + 1 - lift - (abs(i) > 24) * 2, x + i] = INK if i % 6 == 0 else T3 if i < 0 else T2
        g[y - 6 - lift, x + i] = AMB
        if i % 3:
            g[y + 3 + abs(i) % 4, x + i] = B3  # what the water makes of it
    for k in range(58):
        g[y - 52 + k, x + 12 + k // 7] = T3
    walker(g, x + 1, y - 4, spear=False)
    for k in range(0, 18, 3):
        g[y + 8 + k, x - 4 + k % 2 * 3:x + 8 - k // 3] = B4


def abaya():
    """Lake Abaya, which runs red-brown with silt, with nothing in front of it."""
    g = np.zeros((H, W), np.uint8)
    sx, sr = 196, 84
    sky(g, sx, 176, sr)
    shield_sun(g, sx, 176, sr)
    cloud(g, 330, 60, [44, 30, 52, 30, 44, 30, 90], B2, AMB)
    cloud(g, -20, 96, [40, 28, 40, 28, 14], B2, YEL)
    lay_ridge(g, ridge(12, 226, 66, 10, 4), B5, YEL, 2, B4)
    lay_ridge(g, ridge(17, 232, 26, 12, 4), B4, ORG, 2, B4)
    lake(g, 232, H, sx, sr)
    boat(g, 440, 292)
    return g, (sx, 176)


def cut(name):
    """A figure cut from a photograph, on a loom half as fine as the others':
    0 is nothing, and what the rest is the one who wants it knows."""
    return np.array(Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "cuts", name + ".png")))


def lay(g, c, x=0, y=0):
    """Lays a cut of YARNS on the cloth, and gives back where it lies."""
    h, w = c.shape
    ya, yb, xa, xb = max(0, y), min(H, y + h), max(0, x), min(W, x + w)
    c = c[ya - y:yb - y, xa - x:xb - x]
    g[ya:yb, xa:xb] = np.where(c > 0, c.astype(int) - 1, g[ya:yb, xa:xb])
    m = np.zeros((H, W), bool)
    m[ya:yb, xa:xb] = c > 0
    return m


def coarse(draw):
    """Draws on a loom of 320x180 and lets it out to the size of the rest."""
    def out():
        global H, W
        hh, ww, H, W = H, W, 180, 320
        try:
            g, sun = draw()
        finally:
            H, W = hh, ww
        return np.repeat(np.repeat(g, 2, 0), 2, 1), sun and (2 * sun[0], 2 * sun[1])
    return out


def star(g, x, y, c, big=False):
    """The stepped diamond of the cloth, as a star."""
    for k in range(-2 if big else -1, 3 if big else 2):
        n = (2 if big else 1) - abs(k)
        if 0 <= y + k < H:
            g[y + k, max(0, x - n):x + n + 1] = c


@coarse
def hat():
    """The hat on the weaver's post, and the country it is from: terraced hills,
    in soft folds and few colours, for the hat has pattern enough for both."""
    g = np.zeros((H, W), np.uint8)
    sx, sy, sr = 160, 76, 62
    sky(g, sx, sy, sr * .7, 150, top=1.4)
    shield_sun(g, sx, sy, sr)
    yy, xx = np.mgrid[0:H, 0:W]
    x = np.arange(W)
    chk = ((xx // 2 + yy // 2) % 2) == 0
    green = dict(mid=G3, body=LEAF + 1, dark=LEAF, rim=LEAF + 3)

    def hut(cx, base, w, h, side):
        """A house so far off that house() would have no stitches left for it."""
        for y in range(h):
            n = max(1, round(w * min(1, math.sin(min(1, (y + 1.5) / h) * math.pi / 2) ** .8)))
            for k in range(-n, n + 1):
                g[base - h + y, cx + k] = T1 if y % 3 == 2 else T3 if k * side > n * .1 else T2
            g[base - h + y, cx + n * side] = AMB
        g[base - h - 2:base - h, cx] = T1
        g[base - h // 3 - 1:base, cx - 1:cx + 2] = T1
        g[base - h // 3:base, cx - 1:cx + 1] = YEL

    def hill(line, body, low, crest, gap):
        """One fold: its crest in the light, and its terraces, which are steps
        and follow it, further apart the further down they are."""
        line = np.repeat((np.round(line / 2) * 2)[::4], 4)[:W].astype(int)
        deep = yy - line[None, :]
        on = deep >= 0
        g[on] = body
        g[on & (deep > gap * 2.4) & chk] = low
        g[on & (deep > gap * 3.4)] = low
        d = gap
        while d < 70:
            step = on & (deep == int(d)) & (((xx + int(d) * 7) // 6) % 9 > 0)
            g[step] = np.where(deep > gap * 3.4, body, low)[step]
            d, gap = d + gap, gap * 1.25
        g[(deep >= 0) & (deep < 2)] = crest
        return line
    hill(121 + 6 * np.sin(x / 41. + 2.2) + 2.5 * np.sin(x / 17.), G3, G2, AMB, 5)
    a = hill(131 + 7 * np.sin(x / 52. + .3) + 2 * np.sin(x / 21. + 1), LEAF + 2, LEAF + 1, AMB, 5)
    for cx, size in ((38, 24), (90, 20), (222, 22), (272, 26)):
        g = enset(g, cx, int(a[cx]) + 5, size, cx, **green)
    for cx, w, h, side in ((56, 8, 17, 1), (75, 6, 13, 1), (246, 9, 19, -1), (291, 6, 13, -1)):
        hut(cx, int(a[cx]) + 5, w, h, side)
    hill(149 + 8 * np.sin(x / 60. + 3.4) + 2 * np.sin(x / 19.), LEAF + 3, LEAF + 2, LEAF + 5, 6)
    hill(168 + 5 * np.sin(x / 48. + 1.1), LEAF + 3, LEAF + 3, LEAF + 5, 7)
    flowers(g, 166, 178, lambda q: .4 if abs(q - 160) > 60 else .1, 5)
    for x in range(148, 173):                  # the post, and the rag round it
        u = (x - 160) / 13
        g[118:, x] = T3 if -.55 < u < .05 else T2 if u < .55 else T1
        if x % 5 == 0:
            g[140:, x] = T1
        for y in range(112, 143):
            fold = (y + int(3 * math.sin(x / 6.))) % 7
            g[y, x] = T2 if fold == 0 else AMB if u > .5 or fold == 1 else PALE
    g[142, 147:174] = INK
    lay(g, cut("hat"), 84, 20)
    return g, (sx, sy)


@coarse
def women():
    """Two women in dunguza, and what each of them has behind her head: the
    moon for the one who looks away, the sun for the one who laughs."""
    g = np.zeros((H, W), np.int32)
    day, night = np.zeros((H, W), np.uint8), np.zeros((H, W), np.uint8)
    sky(day, 226, 52, 44, 170, top=1.6)
    shield_sun(day, 226, 50, 48)
    sky(night, 96, 58, 30, 170, top=1.2)
    r = np.random.default_rng(12)
    for _ in range(46):
        x, y = int(r.integers(3, 176)), int(r.integers(3, 150))
        if math.hypot(x - 100, y - 60) > 58:
            star(night, x, y, YEL if r.random() < .6 else AMB, r.random() < .25)
    shield_sun(night, 100, 60, 46, face=PALE)
    for q, c in ((day, B5), (night, B5)):
        lay_ridge(q, ridge(7, 160, 30, 8, 3), c, YEL if q is day else ORG, 1, c)
        q[172:] = RED
    # day and night meet in the meander of the cloth
    yy, xx = np.mgrid[0:H, 0:W]
    seam = 166 + np.where((yy // 18) % 2 == 0, 9, -9)
    g[:] = np.where(xx < seam, night.astype(int) + MOON, day)
    near = np.abs(xx - seam) < 2
    turn = (yy % 18 < 3) & (xx > 156) & (xx < 177)
    g[near | turn] = YEL
    lay(g, cut("women"))
    return g, (226, 50)


# The next darker yarn to each, for a shadow that falls on what is there
UNDER = np.arange(256, dtype=np.uint8)
UNDER[[B1, B2, B3, B4, B5, RED, VERM, ORG, AMB, YEL, PALE, T1, T2, T3]] = \
    [INK, B1, B2, B3, B4, B5, RED, T3, ORG, AMB, AMB, B1, T1, T2]


def dim(g, where, half=False):
    """A shadow. half is its soft edge, every other stitch."""
    yy, xx = np.mgrid[0:H, 0:W]
    m = where & ((xx + yy) % 2 == 0) if half else where
    g[m] = UNDER[g[m]]


def doorway(g, cx, base, w, h, x0, x1, top):
    """The front of a house from right outside it: most of it is
    beyond the picture, and in the door, x0 to x1 and up to top, is the light of
    the hearth."""
    r = np.random.default_rng(6)
    yy, xx = np.mgrid[0:H, 0:W]
    t = np.clip((yy - base + h) / h, 0, 1)
    half = w / 2 * np.minimum(1, 1.02 * np.sin(np.minimum(1, t * 1.02) * math.pi / 2) ** .78)
    u = (xx - cx) / half
    wall = (np.abs(u) <= 1) & (yy < base)
    # Thin strips, and little between one and the next: he is what there is to
    # see here, and the wall is only behind him.
    sag = np.round(3 * np.cos(u * 2.2)).astype(int)
    row, v = (yy + sag) // 3, (yy + sag) % 3
    tone = np.zeros((H // 3 + 3, W), int)      # every strip by itself, in lengths of its own
    for n in range(len(tone)):
        x = -int(r.integers(0, 16))
        while x < W:
            long = int(r.integers(8, 26))
            tone[n, max(0, x):max(0, x + long)] = T2 if r.random() < .72 else T1
            x += long
    c = tone[np.clip(row, 0, len(tone) - 1), xx]
    # a shade under what the fire lights: that is how the door is seen to be one
    c = np.where(v == 0, np.where(c == T2, T1, B1), c)
    c = np.where((np.abs(u) > .92) & (c == T2), T1, c)           # it turns away there
    g[wall] = c[wall]
    rim = wall & ~np.roll(wall, 1, 1)
    g[rim] = AMB
    # inside: dark under the roof, and the brighter the nearer to the fire
    door = (xx >= x0) & (xx < x1) & (yy >= top) & (yy < base)
    chk = ((xx // 2 + yy // 2) % 2) == 0
    q = np.hypot((xx // 4 * 4 - (x1 - 20)) / 1.1, yy // 4 * 4 - base) / (base - top)
    f = np.clip(5.2 - 4.2 * q, 0, 4)           # firelight on the bamboo of the back wall
    f = np.clip(np.floor(f).astype(int) + np.where(f % 1 > .66, 1, np.where(f % 1 > .33, chk, 0)), 0, 4)
    seam = (xx - x0) % 3 == 0                  # poles, side by side
    lit = np.array([T1, T1, T2, T3, ORG, AMB])[np.where(seam, f, f + 1)]
    for y in (top + 34, top + 78):             # and what they are tied to
        tie = (yy >= y) & (yy < y + 3)
        lit[tie] = np.where((xx - x0) % 3 < 1, T1, np.where(yy == y, ORG, T2))[tie]
        lit[yy == y + 3] = T1
    lit[yy >= base - 5] = B4                   # the floor
    g[door] = lit[door]
    dim(g, door & (yy < top + 9))              # the roof keeps the light off the top of it
    dim(g, door & (yy >= top + 9) & (yy < top + 14), True)
    dim(g, door & (xx < x0 + 3))
    dim(g, door & (xx >= x0 + 3) & (xx < x0 + 6), True)
    hung = (x0 + 25, 12), (x0 + 38, 19), (x0 + 53, 9)
    for x, n in hung:                          # the fire is low: their shadows are above them
        dim(g, door & (np.hypot(xx - x + 5, (yy - top - n - 3) / 1.1) < 5.5))
    for x, n in hung:                          # gourds, hung up
        g[top:top + n, x] = INK
        y = top + n
        for k, wide in enumerate((1, 1, 1, 2, 3, 4, 5, 5, 5, 4, 3)):
            g[y + k, x - wide:x + wide + 1] = INK
            g[y + k, x:x + wide] = B4
            g[y + k, x + wide - 1:x + wide + 1] = AMB if k > 3 else ORG
    # the pot on its stones, and the fire under it
    px = x1 - 20
    for a, tall, c in ((-9, 7, ORG), (-6, 11, AMB), (-3, 9, YEL), (0, 12, YEL), (3, 9, YEL), (6, 11, AMB), (9, 7, ORG)):
        g[base - 3 - tall:base - 2, px + a:px + a + 2] = c
    for k, wide in enumerate((6, 6, 4, 4, 6, 8, 9, 10, 10, 10, 9, 8, 6)):
        y = base - 25 + k
        g[y, px - wide:px + wide + 2] = INK
        if k > 3:
            g[y, px - wide + 2:px - wide + 4] = T1
    g[base - 14:base - 12, px - 6:px + 8] = VERM
    for a in (-12, 11):
        g[base - 7:base - 1, px + a:px + a + 4] = T1
        g[base - 7, px + a:px + a + 4] = ORG
    # posts and lintel, and the fringe of the roof over them
    for x, side in ((x0 - 6, 1), (x1, -1)):
        g[top:base, x:x + 6] = T2
        g[top:base, x + (4 if side > 0 else 0):x + (6 if side > 0 else 2)] = ORG
        g[top:base, x + (0 if side > 0 else 5)] = INK
        g[top:base, x + 2][r.random(base - top) < .2] = T1
    a, b = x0 - 12, min(W, x1 + 12)
    g[top - 7:top, a:b] = T3
    g[top - 7, a:b] = AMB
    g[top - 2:top, a:b] = T1
    for x in range(a, b, 2):
        n = int(r.integers(3, 8))
        g[top:top + n, x:x + 1] = T3 if x % 3 else AMB
    beam = wall & ~door & (yy >= top) & (yy < top + 12) & (xx >= x1 + 6)
    dim(g, beam & (yy < top + 8))
    dim(g, beam & (yy >= top + 8), True)
    return door, wall & ~door


@coarse
def gaya():
    """A man at the gaya, the pipe, just outside his house. The smoke goes up as
    the meander, which is the shape clouds have over this country."""
    g = np.zeros((H, W), np.uint8)
    sky(g, 150, 128, 36, 150, top=1.8)
    lay_ridge(g, ridge(21, 140, 34, 8, 3), B5, YEL, 1, B5)
    lay_ridge(g, ridge(9, 158, 16, 8, 3), B4, ORG, 1, B4)
    g[168:] = RED
    door, wall = doorway(g, 272, 172, 204, 300, 236, 308, 50)
    yy, xx = np.mgrid[0:H, 0:W]
    # the smoke: a thread off the bowl, and wider with every turn it takes
    def smoke(path, t0, t1):
        for n in range(len(path) - 1):
            (xa, ya), (xb, yb) = path[n], path[n + 1]
            t = round(t0 + (t1 - t0) * n / (len(path) - 2))
            box = slice(max(0, min(ya, yb)), max(0, max(ya, yb) + t)), slice(max(0, min(xa, xb)), max(0, max(xa, xb) + t))
            g[box] = PALE
            under = max(0, max(ya, yb) + t)
            if ya == yb and under > 2:
                g[under:under + 2, box[1]] = AMB
    smoke([(83, 34), (83, 20), (92, 20), (92, 9), (103, 9), (103, 19), (114, 19), (114, 3), (128, 3), (128, -9)], 2, 6)
    smoke([(83, 24), (70, 24), (70, 10), (56, 10), (56, 24), (39, 24), (39, 7), (20, 7), (20, 24), (-9, 24)], 3, 9)
    c = cut("gaya")
    c[150:, 100:114] = 0                       # a strip of tent behind his knee
    c[148:160, 126:140][c[148:160, 126:140] == 0] = 1 + INK
    him = c > 0

    def thrown(dx, dy):                        # his shape, moved
        m = np.zeros_like(him)
        m[max(0, dy):H + min(0, dy), dx:] = him[max(0, -dy):H - max(0, dy), :W - dx]
        return m
    # the last of the day is low on the left, so his shadow is up the wall
    near, soft = thrown(15, -11), thrown(18, -14)
    dim(g, near & ~door & (wall | (xx > 224)))
    dim(g, soft & ~near & ~door & wall, True)
    # and the fire comes out over the ground, as wide as the door lets it
    out = (yy >= 172) & (xx >= 236 - (yy - 172)) & (xx < 308 - (yy - 172) // 2)
    g[out] = np.where((xx // 2 + yy // 2) % 2 == 0, ORG, VERM)[out]
    dim(g, (yy >= 172) & ~out & (xx > 200))
    foot = np.hypot((xx - 62) / 58, (yy - 181) / 9)              # under the gourd
    dim(g, (yy >= 168) & (foot < 1))
    dim(g, (yy >= 168) & (foot >= 1) & (foot < 1.14), True)
    # the body of the pipe is a gourd, under his hand
    d = np.hypot((xx // 2 * 2 - 66) / 46, (yy // 2 * 2 - 184) / 46)
    k = (xx - 66) / 46 + ((xx // 2 + yy // 2) % 2) * .12
    gourd = d < 1
    g[gourd] = np.where(k > .62, AMB, np.where(k > .2, T3, np.where(k > -.45, T2, T1)))[gourd]
    g[gourd & (d > .94)] = INK
    for y in (158, 162):                       # tied round twice, as they are
        g[y:y + 2][gourd[y:y + 2]] = RED if y == 158 else YEL
    dim(g, gourd & (yy < 154))                 # and under his hand
    dim(g, gourd & (yy >= 154) & (yy < 158), True)
    lay(g, c)
    back = him & np.roll(door & ~him, -1, 1)   # the fire on the back of his jacket
    g[back] = np.where(yy > 104, ORG, VERM)[back]
    warm = np.roll(back, -1, 1) & him & (yy > 104)
    g[warm] = VERM
    g[48, 144:148] = ORG                       # the sky in his glasses
    g[49, 141:150] = RED
    return g, None


@coarse
def goobanaa():
    """The new year is found by watching the moon, which has four names on the
    way: poo'uwa, xumaa, xeeruwa and goobanaa. The night is in her hair."""
    q = np.zeros((H, W), np.uint8)
    cx, cy = 166, 62
    sky(q, cx, cy, 56, 160, top=1.0)
    yy, xx = np.mgrid[0:H, 0:W]
    # a halo of rays behind her, cut in steps
    a = np.arctan2(yy // 3 * 3 + 1 - cy, xx // 3 * 3 + 1 - cx) / (2 * math.pi) * 32
    d = np.hypot(xx // 3 * 3 + 1 - cx, yy // 3 * 3 + 1 - cy)
    q[d < 106] = RED
    q[(np.mod(a, 2) < 1) & (d < 106)] = VERM
    q[(np.mod(a, 2) < 1) & (d < 90)] = ORG
    disc(q, cx, cy, 72, AMB, 3)
    disc(q, cx, cy, 69, PALE, 3)
    g = q.astype(np.int32) + MOON
    r = np.random.default_rng(3)
    for _ in range(40):
        x, y = int(r.integers(3, W - 3)), int(r.integers(3, 120))
        if math.hypot(x - cx, y - cy) > 108:
            star(g, x, y, YEL, r.random() < .3)
    for (x, y), part in (((28, 74), .28), ((58, 28), .62), ((272, 28), 1), ((300, 74), -.55)):
        disc(g, x, y, 17, B2 + MOON, 2)
        m = np.hypot(xx // 2 * 2 + 1 - x, yy // 2 * 2 + 1 - y) <= 15
        g[m] = B4 + MOON
        # the lit part, its edge an ellipse as the moon's is
        u = np.sqrt(np.clip(1 - ((yy // 2 * 2 + 1 - y) / 15) ** 2, 0, 1)) * 15
        lit = (xx - x) * (1 if part > 0 else -1) > u * (1 - 2 * abs(part))
        g[m & lit] = PALE
        g[m & lit & ((xx // 2 + yy // 2 * 3) % 11 == 0)] = AMB
    c = cut("goobanaa")
    ox, oy = 23, H - c.shape[0]
    hair, sheen = 36 + 5, 36 + 6
    # her hair goes on over the top of the photograph
    top = np.hypot((xx - 171) / 52, (yy - 52) / 45)
    curl = np.repeat(np.repeat(r.normal(0, .05, (H // 3 + 1, W // 3 + 1)), 3, 0), 3, 1)[:H, :W]
    crown = (top + curl < 1) & (yy < oy + 14)
    for y in range(oy + 14):                   # what is there, turned over
        row = np.full(W, 1 + INK)
        k = abs(y - oy)
        row[ox:ox + c.shape[1]] = np.where(np.isin(c[k], (1 + INK, 1 + hair, 1 + sheen)), c[k], 1 + (INK if y % 2 else hair))
        g[y][crown[y]] = row[crown[y]] - 1
    body = lay(g, c, ox, oy)
    for x, y, w in ((157, 54, 5), (158, 53, 6), (161, 52, 4), (141, 62, 6), (142, 61, 5)):
        g[y, x:x + w] = YEL                    # the yellow on her lids
    dark = crown | (body & np.isin(g, (INK, hair, sheen)) & (yy < 96) & (np.hypot((xx - 171) / 56, (yy - 58) / 46) < 1))
    placed = []
    for _ in range(4000):                      # the stars in it, none too near another
        x, y = int(r.integers(112, 226)), int(r.integers(8, 92))
        if dark[y - 3:y + 4, x - 3:x + 4].all() and all(abs(x - u) + abs(y - v) > 13 for u, v in placed):
            placed.append((x, y))
            star(g, x, y, YEL if len(placed) % 3 else PALE, len(placed) % 4 == 0)
    return g, (cx, cy)


def dancers():
    """Two men dancing with their spears, facing each other across the sun.

    Not drawn but cut, as the figures in the next pictures are: dancers.png is
    their outline from a photograph, in which 1 is dark and 2 to 4 are folds
    that caught the light."""
    global H, W
    hh, ww, H, W = H, W, 180, 320
    men = cut("dancers")
    g = np.zeros((H, W), np.uint8)
    sx, sy, sr = 163, 92, 56
    sky(g, sx, sy, sr * .8, 150, top=1.0)
    shield_sun(g, sx, sy, sr)
    lay_ridge(g, ridge(29, 158, 24, 8, 3), B5, YEL, 1, B5)
    g[172:] = RED

    def line(x0, y0, x1, y1, c, wide=1):
        n = int(max(abs(x1 - x0), abs(y1 - y0)))
        for i in range(n + 1):
            x, y = round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n)
            if 0 <= y < H:
                g[y, x:x + wide] = c

    def spear(x0, y0, x1, y1):
        line(x0, y0, x1, y1, INK, 2)
        for t, w in ((0, 1), (.012, 2), (.03, 3), (.05, 3), (.07, 2)):   # the blade
            x, y = round(x0 + (x1 - x0) * t), round(y0 + (y1 - y0) * t)
            g[max(0, y - 1):y + 2, x - w // 2:x - w // 2 + w + 1] = INK
    spear(101, 13, 120, 151)
    spear(231, 18, 166, 171)
    for k in range(9):                         # the plume at his nape
        line(242 + k // 3, 89 - k // 4, 262 + k, 82 - k * 1.3, (INK, RED, YEL)[k % 3])
    for v, c in ((1, INK), (2, T1), (3, T2), (4, ORG)):
        g[men == v] = c
    # the sun on whatever is turned to it
    body = men > 0
    for side, half in ((1, slice(0, sx)), (-1, slice(sx, W))):
        lit = body & ~np.roll(body, -side, 1)
        lit[:, :1] = lit[:, -1:] = False
        m = np.zeros_like(body)
        m[:, half] = lit[:, half]
        g[m] = AMB
    H, W = hh, ww
    return np.repeat(np.repeat(g, 2, 0), 2, 1), (2 * sx, 2 * sy)


ROOM = 8, 20, 4, 4                             # more of dance()'s world, left, top, right and bottom


def tree(g, x, y, w, h, seed, bloom=0, haze=0):
    """A big tree by its crown: x, y is the middle of it, w and h half its size.
    It is clumps of leaves, each lit from above and the lower ones in front."""
    r = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:H, 0:W]
    fine = np.repeat(np.repeat(r.random((H // 2 + 1, W // 2 + 1)), 2, 0), 2, 1)[:H, :W]
    qx, qy = xx // 2 * 2 + 1, yy // 2 * 2 + 1
    trunk = (np.abs(qx - x - 2 * np.sin(qy / 13.)) < 3 + w / 28) & (yy > y)
    g[trunk] = T1
    g[trunk & (qx < x)] = T2
    clumps = []
    for _ in range(int(w * h / 62)):
        t, q = r.random() * 2 * math.pi, r.random() ** .5
        clumps.append((y + h * q * math.sin(t), x + w * q * math.cos(t), r.uniform(.17, .30) * min(w, h) + 4))
    for cy, cx, cr in sorted(clumps):
        d = np.hypot((qx - cx) / 1.25, qy - cy) / cr + (fine - .5) * .55
        up = (.85 * (cy - qy) + .4 * (cx - qx)) / cr + (fine - .5) * .7 + .35 * (y - cy) / h
        k = 0 + (up > -.62) + (up > -.05) + (up > .5) + (up > .95)
        m = d < 1
        g[m] = (LEAF + np.clip(k + haze, 0, 5))[m]
        if bloom:
            m &= (up > .1) & (np.repeat(np.repeat(r.random((H // 3 + 1, W // 3 + 1)), 3, 0), 3, 1)[:H, :W] < bloom)
            g[m] = np.where(fine < .7, BLOOM, BLOOM + 1)[m]


def wall(g, y0, h, seed=3):
    """What closes the field off: old sheets of corrugated tin, a few boards,
    and the poles that hold them up."""
    r = np.random.default_rng(seed)
    x = 0
    poles = []
    while x < W:
        w = int(r.integers(6, 11)) * 4
        top = y0 - h + int(r.integers(-3, 4)) * 2
        boards = r.random() < .2
        base = int(r.integers(0, 2))
        seam = top + int(r.integers(h // 3, 2 * h // 3))
        lean = int(r.integers(0, 40))
        for cx in range(x, min(W, x + w)):
            rib = (cx - x) % 4
            if boards:
                col = np.full(H, T3 if (cx - x) // 6 % 2 else T2)
                if (cx - x) % 6 == 0:
                    col[:] = T1
            else:
                col = np.full(H, TIN + base + (1, 2, 1, 0)[rib])
                col[seam:seam + 1] = TIN
                col[seam + 1:seam + 3] = np.minimum(col[seam + 1] + 1, TIN + 3)
                # rust from the foot up, and down from a nail or two
                up = int(4 + 5 * abs(math.sin((cx + lean) / 9.)) + 3 * r.random())
                col[y0 - up:] = RUST if rib != 3 else T1
                if (cx - x + lean) % 23 < 2:
                    col[seam + 3:seam + 3 + int(r.integers(4, 14))] = RUST
            g[top:y0, cx] = col[top:y0]
            g[top, cx] = T3 if boards else TIN + 3
        g[top:y0, x] = TIN if not boards else INK
        poles.append(x)
        x += w
    for y in (y0 - h + 12, y0 - 16):           # the rails
        g[y:y + 2] = T2
        g[y + 2] = T1
    for n, x in enumerate(poles):
        if n % 2 == 0:
            up = y0 - h - 6 - (n * 7) % 9
            g[up:y0, max(0, x - 2):x + 2] = T2
            g[up:y0, max(0, x - 2):max(0, x - 1)] = T3
            g[up:y0, x + 1:x + 2] = T1


def country():
    """Where the five of dance() are, as it was that day: a field of red earth,
    a wall of tin and wood, big trees behind it and a bright sky. It goes ROOM
    beyond the picture, for a camera that moves."""
    global H, W
    hh, ww = H, W
    ox, oy = ROOM[:2]
    H, W = hh + ROOM[1] + ROOM[3], ww + ROOM[0] + ROOM[2]
    try:
        far = 206 + oy
        yy, xx = np.mgrid[0:H, 0:W]
        chk = ((xx // 2 + yy // 2) % 2) == 0

        def shaded(v):
            fr = v - np.floor(v)
            return np.floor(v).astype(int) + np.where(fr > .7, 1, np.where(fr > .35, chk, 0))
        # brightest over the trees, and nothing in it
        by = yy // 4 * 4
        g = SKY + shaded(np.clip(2.7 - 2.7 * (by / (far - 50.)) ** .9 + .3 * np.sin(xx // 8 * 8 / 90. + by / 40.), 0, 3))
        line = ridge(21, far - 48, 34, 8, 3)[:W]
        g[yy >= line[None, :]] = SKY + 3
        line = ridge(8, far - 44, 20, 8, 3)[:W]
        g[yy >= line[None, :]] = SKY + 4
        # low and far, then the big ones to either side of the man in the middle
        for n, x in enumerate(range(-10, W + 30, 38)):
            tree(g, x + ox, far - 58 - n * 5 % 13, 30, 20, 40 + n, haze=1)
        tree(g, ox + 560, far - 124, 118, 78, 5)
        tree(g, ox + 78, far - 112, 104, 72, 2)
        tree(g, ox + 196, far - 78, 44, 36, 9, bloom=.16, haze=1)
        tree(g, ox + 424, far - 80, 46, 38, 11, bloom=.16, haze=1)
        green = dict(mid=LEAF + 5, body=LEAF + 3, dark=LEAF + 2, rim=LEAF + 4)
        for x, size, seed in ((262, 84, 5), (505, 104, 8), (386, 74, 6), (630, 120, 12), (6, 96, 3)):
            g = enset(g.astype(np.uint8), x + ox, far - 12, size, seed, **green)
        wall(g, far, 50)
        # the grass along its foot
        r = np.random.default_rng(4)
        g[far - 1:far + 9] = LEAF + 3
        for x in range(W):
            tall = int(r.integers(2, 8))
            g[far - tall:far + 4, x] = LEAF + int(r.integers(2, 5))
            g[far + 1:far + 5 + int(r.integers(0, 4)), x] = LEAF + (3 if (x // 3) % 3 else 4)
        flowers(g, far - 3, far + 5, lambda x: .28 if (x // 50) % 2 else .08, 5)
        # red earth: lighter towards us, in rows that lie further apart
        d = np.clip((yy - far) / (H - far), 0, 1)
        soil = yy >= far + 5 + np.repeat(r.integers(0, 3, W // 4 + 1), 4)[:W][None, :]
        wide = np.sin(xx // 8 * 8 / 70. + 2) * np.sin(yy // 4 * 4 / 23.)
        g = np.where(soil, SOIL + shaded(1.5 + 1.7 * d ** .8 + .35 * wide), g)
        for _ in range(420):                   # scuffed by all the feet
            t = r.random() ** .7
            x, y = int(r.integers(0, W)), int(far + 12 + t * (H - far - 14))
            n = int(3 + 16 * t * r.random())
            g[y:y + 1 + int(t > .6), x:x + n] += 1 if r.random() < .5 else -1
        g = np.where(soil, np.clip(g, SOIL, SOIL + 4), g)
        return g.astype(np.int32), None
    finally:
        H, W = hh, ww


def stand(world, c, dx=0, dy=0):
    """A cut of the five, in the country, the camera dx, dy from where it stops."""
    x, y = ROOM[0] - dx, ROOM[1] - dy
    g = world[y:y + H, x:x + W].copy()
    body = c > 0
    yy, xx = np.mgrid[0:H, 0:W]
    shade = np.zeros((H, W), bool)             # the light is from above: short shadows
    for x0 in range(0, W, 128):
        part = body.copy()
        part[:, :x0] = part[:, x0 + 128:] = False
        if part.sum() < 400:
            continue
        low = np.nonzero(part.any(1))[0].max()
        at = np.nonzero(part[max(0, low - 12):low + 1].any(0))[0]
        mid = (at.min() + at.max()) / 2
        shade |= (np.hypot((xx // 2 * 2 + 1 - mid) / 40, (yy // 2 * 2 + 1 - low) / 6) < 1) & (yy > 220 + dy)
    g[shade] = SOIL
    g[shade & ((xx // 2 + yy // 2) % 2 == 0)] = SOIL + 1
    lay(g, c)
    return g


def dance():
    """Five of them, dancing: where the wallpaper's intro comes to rest."""
    world, sun = country()
    return stand(world, cut("dance")), sun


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
    only = sys.argv[3:]                        # names to draw, or all of them
    warm, moon = ((255, 150, 20), .34), ((255, 170, 60), .16)
    for name, (g, sun), pal, (col, pw) in (
            # the first by name is the one the theme comes up with
            ("1.weavers-hat", hat(), YARNS, ((255, 150, 20), .1)),
            ("2.gifaataa-night", landscape(), NIGHT, moon),
            ("3.dunguza", cloth(), DUSK, warm),
            ("4.abaya", abaya(), DUSK, warm),
            # not "10.": that sorts before "1."
            ("9.spear-dancers", dancers(), DUSK, warm),
            ("9.sun-and-moon", women(), YARNS, ((255, 150, 20), .08)),
            ("9.gaya", gaya(), YARNS, ((255, 150, 20), .18)),
            ("9.goobanaa", goobanaa(), YARNS, ((255, 170, 60), .05)),
            ("9.dance", dance(), YARNS, warm)):
        if only and name not in only:
            continue
        im = weave(g, pal, sun, col, pw)
        im.save(f"{out}/{name}.webp", quality=84)
        im.resize((1920, 1080), Image.LANCZOS).save(f"{web}/{name}.webp", quality=86)
    sprite(f"{web}/house.png")
