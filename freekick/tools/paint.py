"""Paints the scene behind the game: sky.webp and field.webp.

The camera never moves, so the town, the trees and the grass are one painting
made for that camera. Everything is placed in the game's metres and projected
with the same numbers as camera.as: keep the two in step.

    pip install skia-python numpy scipy pillow
    python3 tools/paint.py            # writes art/sky.webp, art/field.webp
"""
import math, os, sys
import numpy as np
import skia
from PIL import Image
from scipy import ndimage

S = 2048                      # the painting is square; phones show its middle
HALF = 0.345                  # tan of half its field of view
SUN = np.array([-0.56, 0.72, 0.41]); SUN = SUN / np.linalg.norm(SUN)
R = np.random.default_rng(11)

# ---- Camera, as in camera.as ----
SPOT = np.array([-2.6, 0.0, math.sqrt(22**2 - 2.6**2)])
TO = -SPOT / np.linalg.norm(SPOT)
EYE = SPOT - TO * 12.0 + np.array([0, 3.4, 0])
PITCH = 0.129
FWD = np.array([TO[0], -PITCH, TO[2]]); FWD /= np.linalg.norm(FWD)
RIGHT = np.cross(FWD, [0, 1, 0]); RIGHT /= np.linalg.norm(RIGHT)
UP = np.cross(RIGHT, FWD)
F = S / 2 / HALF


def proj(p):
    d = np.asarray(p, float) - EYE
    z = d @ FWD
    return np.stack([S / 2 + d @ RIGHT * F / z, S / 2 - d @ UP * F / z, z], -1)


HORIZON = S / 2 - PITCH * F


def col(h, a=1.0):
    return skia.Color((h >> 16) & 255, (h >> 8) & 255, h & 255, int(a * 255))


def rgbf(h):
    return np.array([(h >> 16) & 255, (h >> 8) & 255, h & 255], float)


def fcol(c, a=1.0):
    c = np.clip(c, 0, 255)
    return skia.Color(int(c[0]), int(c[1]), int(c[2]), int(255 * a))


def paint(c, a=1.0, w=None, blur=0):
    p = skia.Paint(AntiAlias=True, Color=c if isinstance(c, int) and c > 0xFFFFFF else col(c, a))
    if w is not None:
        p.setStyle(skia.Paint.kStroke_Style); p.setStrokeWidth(w); p.setStrokeCap(skia.Paint.kRound_Cap)
        p.setStrokeJoin(skia.Paint.kRound_Join)
    if blur:
        p.setMaskFilter(skia.MaskFilter.MakeBlur(skia.kNormal_BlurStyle, blur))
    return p


def ramp(t, stops):
    """Colour ramp over an array: stops = [(t, 0xRRGGBB), ...]."""
    xs = [s[0] for s in stops]; cs = np.array([rgbf(s[1]) for s in stops])
    return np.stack([np.interp(t, xs, cs[:, k]) for k in range(3)], -1)


def noise(shape, cell, octaves=4, seed=0):
    """Smooth value noise, 0..1."""
    r = np.random.default_rng(seed); out = np.zeros(shape); amp = 1; tot = 0
    for o in range(octaves):
        c = max(cell / 2**o, 1.0)
        g = r.random((int(shape[0] / c) + 4, int(shape[1] / c) + 4))
        yy = np.arange(shape[0]) / c + 1; xx = np.arange(shape[1]) / c + 1
        out += amp * ndimage.map_coordinates(g, np.meshgrid(yy, xx, indexing='ij'), order=3, mode='nearest')
        tot += amp; amp *= 0.5
    return out / tot


# ---- Clouds: heaps of balls, lit, then flattened to a few paint tones ----
def cloud(w, h, cores, seed, light=(-0.50, 0.66, 0.42)):
    r = np.random.default_rng(seed)
    L = np.array(light); L = L / np.linalg.norm(L)
    zbuf = np.full((h, w), -1e9); shade = np.zeros((h, w)); alpha = np.zeros((h, w))

    def ball(cx, cy, cz, rad, n0, k):
        x0, x1 = max(int(cx - rad), 0), min(int(cx + rad) + 2, w)
        y0, y1 = max(int(cy - rad), 0), min(int(cy + rad) + 2, h)
        if x0 >= x1 or y0 >= y1: return
        yy, xx = np.mgrid[y0:y1, x0:x1]
        dx, dy = (xx - cx) / rad, (yy - cy) / rad
        d2 = dx * dx + dy * dy
        m = d2 < 1
        nz = np.sqrt(np.clip(1 - d2, 0, 1)); z = cz + nz * rad
        own = dx * L[0] - dy * L[1] + nz * L[2]
        s = n0 * (1 - k) + own * k
        a = np.clip((1 - np.sqrt(d2)) * rad / 1.6, 0, 1)
        zb = zbuf[y0:y1, x0:x1]; hit = m & (z > zb)
        zb[hit] = z[hit]
        sh = shade[y0:y1, x0:x1]; sh[hit] = sh[hit] * (1 - a[hit]) + s[hit] * a[hit]
        al = alpha[y0:y1, x0:x1]; al[m] = np.maximum(al[m], a[m])

    for (cx, cy, rad) in cores:
        ball(cx, cy, 0, rad, 0, 1)
        kids = 34
        for _ in range(kids):
            v = r.normal(size=3); v[2] = abs(v[2]); v[1] = v[1] - 0.15; v /= np.linalg.norm(v)
            if v[1] > 0.55: continue
            r1 = rad * r.uniform(0.24, 0.46)
            c1 = np.array([cx, cy, 0]) + v * rad * 0.88
            n1 = v[0] * L[0] - v[1] * L[1] + v[2] * L[2]
            ball(*c1, r1, n1, 0.55)
            for _ in range(22):
                u = r.normal(size=3); u[2] = abs(u[2]); u /= np.linalg.norm(u)
                r2 = r1 * r.uniform(0.16, 0.42)
                c2 = c1 + u * r1 * 0.9
                n2 = u[0] * L[0] - u[1] * L[1] + u[2] * L[2]
                ball(*c2, r2, n1 * 0.45 + n2 * 0.55, 0.42)
    return shade, alpha


CLOUD = [(-0.60, 0x5F7DB8), (-0.25, 0x7F9BCD), (0.02, 0xA9BADB), (0.20, 0xD9CFDD), (0.36, 0xF7DCC8),
         (0.55, 0xFFEBD0), (0.78, 0xFFF9EC), (1.0, 0xFFFFFF)]


def sky(path):
    W, H = 2048, 1024     # the top half of the painting and a bit of spare width
    t = np.linspace(0, 1, H)[:, None] * np.ones((1, W))
    t = t + (noise((H, W), 260, 4, 3) - 0.5) * 0.10
    img = ramp(t, [(0, 0x1E66BC), (0.16, 0x2F87D4), (0.34, 0x69B7E8), (0.48, 0xAEDDF0), (0.6, 0xE4F0E6), (1, 0xF3EBD6)])
    # High thin streaks.
    streak = ndimage.gaussian_filter1d(noise((H, W), 60, 4, 9), 60, axis=1)
    streak = np.clip((streak - 0.53) * 9, 0, 1) * np.clip(1.2 - t * 1.6, 0, 1)
    img = img * (1 - streak[..., None] * 0.45) + 255 * streak[..., None] * 0.45

    def put(cores, seed, fade, haze):
        nonlocal img
        s, a = cloud(W, H, cores, seed)
        s = ndimage.gaussian_filter(s, 1.1)
        s = s + (noise((H, W), 26, 3, seed + 50) - 0.5) * 0.16
        # Tones gather in steps, like laid paint.
        q = np.round(s * 9) / 9
        s = s * 0.45 + q * 0.55
        c = ramp(s, CLOUD)
        yy = np.linspace(0, 1, H)[:, None]
        base = np.clip((yy - fade[0]) / (fade[1] - fade[0]), 0, 1)[..., None]
        c = c * (1 - base * haze) + rgbf(0xCFE3EE) * base * haze
        a = (a * (1 - np.clip((yy - fade[1]) / 0.12, 0, 1)))[..., None]
        img = img * (1 - a) + c * a

    # A far bank, then the tower of cloud over the town.
    put([(60, 430, 90), (190, 400, 110), (330, 440, 80), (1640, 430, 100), (1780, 380, 130), (1960, 410, 110)], 4, (0.38, 0.58), 0.6)
    put([(900, 420, 135), (770, 455, 105), (660, 480, 80), (1030, 450, 120), (930, 300, 112), (820, 335, 84), (1020, 325, 88),
         (965, 205, 80), (890, 225, 62), (1010, 150, 46), (1160, 480, 90), (560, 500, 60)], 7, (0.36, 0.60), 0.45)
    put([(1330, 250, 50), (1400, 262, 66), (1480, 268, 44), (430, 215, 46), (500, 228, 58), (575, 238, 36)], 12, (0.5, 0.9), 0.1)
    out = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
    out.save(path, quality=90)
    return np.clip(img, 0, 255)


# ---- The land: drawn far to near on one see-through sheet ----
surf = skia.Surface(S, S)
C = surf.getCanvas()
LINE = 0x3A2430


def quad3(a, b, d, w, h):
    """Canvas set so that (0..w, 0..h) metres, y down, lies on the rectangle
    with top left a, top right b, bottom left d."""
    a, b, d = map(lambda v: np.asarray(v, float), (a, b, d))
    src = [skia.Point(0, 0), skia.Point(w, 0), skia.Point(w, h), skia.Point(0, h)]
    dst = [skia.Point(*map(float, proj(p)[:2])) for p in (a, b, b + d - a, d)]
    m = skia.Matrix(); m.setPolyToPoly(src, dst)
    C.save(); C.concat(m)


def poly(pts, c, a=1.0, line=None, lw=1.6):
    path = skia.Path(); q = [proj(p) for p in pts]
    path.moveTo(float(q[0][0]), float(q[0][1]))
    for p in q[1:]: path.lineTo(float(p[0]), float(p[1]))
    path.close(); C.drawPath(path, paint(c, a))
    if line: C.drawPath(path, paint(line, 0.8, w=lw))


def mixc(a, b, t):
    c = rgbf(a) * (1 - t) + rgbf(b) * t
    return (int(c[0]) << 16) | (int(c[1]) << 8) | int(c[2])


def wash(w, h, c, n, seed, amount=0.10, size=(0.3, 1.4)):
    """Loose dry strokes over a wall, so that no surface is one flat colour."""
    r = np.random.default_rng(seed)
    for _ in range(n):
        x, y = r.uniform(0, w), r.uniform(0, h); s = r.uniform(*size)
        cc = mixc(c, 0xFFF0C8 if r.random() < 0.5 else 0x6A4660, r.uniform(0.1, 0.35))
        C.drawOval(skia.Rect.MakeXYWH(x - s, y - s * 0.22, s * 2, s * 0.44), paint(cc, amount * r.uniform(0.6, 1.6), blur=0.03))


def window(x, y, w, h, shut, frame, arch=False, open_=True, seed=0):
    r = np.random.default_rng(seed)
    path = skia.Path()
    if arch:
        path.addRRect(skia.RRect.MakeRectXY(skia.Rect.MakeXYWH(x, y - w * 0.35, w, h + w * 0.35), w * 0.5, w * 0.42))
        path.addRect(skia.Rect.MakeXYWH(x, y + h * 0.5, w, h * 0.5))
    else:
        path.addRect(skia.Rect.MakeXYWH(x, y, w, h))
    C.drawPath(path, paint(0x2B2A3A))
    C.drawRect(skia.Rect.MakeXYWH(x + w * .08, y + h * .10, w * .38, h * .42), paint(0x5C7F95, 0.75))
    C.drawRect(skia.Rect.MakeXYWH(x + w * .54, y + h * .10, w * .38, h * .42), paint(0x86A9B4, 0.65))
    C.drawRect(skia.Rect.MakeXYWH(x, y + h * .56, w, h * .44), paint(0x54301F, 0.55))
    C.drawPath(path, paint(frame, w=0.09))
    C.drawLine(x + w / 2, y, x + w / 2, y + h, paint(frame, w=0.05))
    C.drawLine(x, y + h * .52, x + w, y + h * .52, paint(frame, w=0.05))
    if open_:
        for s in (-1, 1):
            sx = x - w * .52 if s < 0 else x + w
            C.drawRect(skia.Rect.MakeXYWH(sx, y, w * .52, h), paint(shut))
            for k in range(int(h / 0.13)):
                C.drawLine(sx + .05, y + .08 + k * .13, sx + w * .52 - .05, y + .08 + k * .13, paint(mixc(shut, 0x10141C, .45), w=0.035))
            C.drawRect(skia.Rect.MakeXYWH(sx, y, w * .52, h), paint(LINE, 0.8, w=0.035))
    C.drawRect(skia.Rect.MakeXYWH(x - .12, y + h, w + .24, .12), paint(frame))
    C.drawRect(skia.Rect.MakeXYWH(x - .12, y + h + .12, w + .24, .14), paint(0x4A2C48, 0.35))


def tiles(w, h, c, seed):
    """Clay roof: rows of tiles with loose colour."""
    r = np.random.default_rng(seed)
    C.drawRect(skia.Rect.MakeWH(w, h), paint(c))
    rows = int(h / 0.30)
    for j in range(rows):
        y = j * h / rows
        for i in range(int(w / 0.34)):
            t = r.random()
            cc = mixc(c, 0xFFC27A if t > 0.62 else 0x7A2A2E, abs(t - 0.5) * 0.75)
            C.drawRRect(skia.RRect.MakeRectXY(skia.Rect.MakeXYWH(i * .34 + (j % 2) * .1, y, .31, h / rows + .06), .1, .1), paint(cc, 0.8))
        C.drawLine(0, y + h / rows, w, y + h / rows, paint(0x6B2430, 0.55, w=0.05))


def shop(x, z, w, h, wall, shut, seed, awning=None, deep=8.0, roof=0xD8552F, yaw=0.0, bays=3, side=0xB97A54, shade=0.0, floors=2, sign=None):
    """A shophouse: covered walk below, shuttered windows above, tiled roof."""
    r = np.random.default_rng(seed)
    c, s = math.cos(yaw), math.sin(yaw)
    def P(u, v, d): return np.array([x + u * c + d * s, v, z + u * s * -1 - d * c])
    # Side walls (whichever one shows).
    for u, order in ((0, (0, 1)), (w, (1, 0))):
        a, b = P(u, h, 0), P(u, h, deep)
        q = proj([a, b, P(w / 2, h, deep / 2)])
        show = (u == 0 and q[1][0] < q[0][0]) or (u == w and q[1][0] > q[0][0])
        if show:
            left, right = (P(u, h, deep), P(u, h, 0)) if u == 0 else (P(u, h, 0), P(u, h, deep))
            low = left.copy(); low[1] = 0
            quad3(left, right, low, deep, h)
            cc = mixc(wall, 0xFFF0CC, .12) if u == 0 else mixc(wall, 0x4B3B66, .42)
            C.drawRect(skia.Rect.MakeWH(deep, h), paint(cc)); wash(deep, h, cc, 40, seed + 5)
            for f in range(floors):
                for k in range(2): window(1.2 + k * 3.2, 1.0 + f * 3.3, .95, 1.6, shut, 0xF1E3C4, seed=seed + k)
            C.drawRect(skia.Rect.MakeWH(deep, h), paint(LINE, .8, w=.05))
            C.restore()
    # Front.
    quad3(P(0, h, 0), P(w, h, 0), P(0, 0, 0), w, h); C.clipRect(skia.Rect.MakeWH(w, h))
    C.drawRect(skia.Rect.MakeWH(w, h), paint(wall)); wash(w, h, wall, 90, seed)
    C.drawRect(skia.Rect.MakeWH(w, .55), paint(0x4B2E58, .40, blur=.12))         # under the eaves
    fh = 3.35; g = h - fh
    C.drawRect(skia.Rect.MakeXYWH(0, g - .45, w, .32), paint(mixc(wall, 0xFFF6DC, .65)))
    C.drawRect(skia.Rect.MakeXYWH(0, g - .13, w, .18), paint(0x4B2E58, .35))
    bw = w / bays
    for f in range(floors - 1):
        for k in range(bays):
            window(bw * (k + .5) - .5, .95 + f * 3.3, 1.0, 1.75, shut, 0xF6E9CE, arch=(f == 0), seed=seed * 9 + k + f * 7)
    for k in range(bays + 1):                                                    # pilasters
        xx = min(max(bw * k - .14, 0), w - .28)
        C.drawRect(skia.Rect.MakeXYWH(xx, .3, .28, h), paint(mixc(wall, 0xFFF6DC, .50)))
        C.drawRect(skia.Rect.MakeXYWH(xx + .28, .3, .07, h), paint(0x4B2E58, .30))
    for k in range(bays):                                                        # the covered walk
        x0 = bw * k + .3; ww = bw - .6
        path = skia.Path(); path.addRRect(skia.RRect.MakeRectXY(skia.Rect.MakeXYWH(x0, g + .15, ww, fh + 1), .9, .8))
        C.save(); C.clipPath(path, True)
        C.drawRect(skia.Rect.MakeXYWH(x0, g, ww, fh), paint(0x33222E))
        C.drawRect(skia.Rect.MakeXYWH(x0, g + .7, ww, fh), paint(0x8A4A28, .75, blur=.35))
        for q in range(4):                                                       # goods on lit shelves
            gy = g + 1.35 + q * .5
            C.drawLine(x0, gy, x0 + ww, gy, paint(0xC98A4C, .55, w=.05)); gx = x0 + .15
            while gx < x0 + ww - .1:
                gw, gh = r.uniform(.07, .16), r.uniform(.12, .32)
                C.drawRect(skia.Rect.MakeXYWH(gx, gy - gh, gw, gh), paint(mixc([0xE7A24C, 0xB5512F, 0x6E7F5A, 0xE9CE95, 0x7E3B2A][r.integers(0, 5)], 0x4A2C22, r.uniform(.1, .5)), .9)); gx += gw + r.uniform(.03, .16)
        C.drawRect(skia.Rect.MakeXYWH(x0, g + 2.5, ww * .42, .85), paint(0x6A3B26)); C.drawRect(skia.Rect.MakeXYWH(x0, g + 2.45, ww * .45, .12), paint(0xD39A5C))
        for q in range(2):
            C.drawCircle(x0 + ww * (.3 + .4 * q), g + .75, .34, paint(0xFFD98A, .55, blur=.18))
            C.drawCircle(x0 + ww * (.3 + .4 * q), g + .75, .10, paint(0xFFF6D6))
        C.restore(); C.drawPath(path, paint(LINE, .7, w=.05))
    if sign:
        C.drawRRect(skia.RRect.MakeRectXY(skia.Rect.MakeXYWH(w * .16, g - 1.02, w * .68, .66), .08, .08), paint(0x7A2028))
        C.drawRRect(skia.RRect.MakeRectXY(skia.Rect.MakeXYWH(w * .16, g - 1.02, w * .68, .66), .08, .08), paint(0xF2C968, w=.07))
        f_ = skia.Font(skia.Typeface('DejaVu Serif', skia.FontStyle.Bold()), 100); f_.setHinting(skia.FontHinting.kNone); f_.setSubpixel(True)
        path = skia.Path(); tw = 0; k = .0046
        C.save(); C.translate(w / 2 - f_.measureText(sign) * k / 2, g - .53); C.scale(k, k)
        C.drawTextBlob(skia.TextBlob(sign, f_), 0, 0, paint(0xFBE3A2)); C.restore()
    C.drawRect(skia.Rect.MakeWH(w, h), paint(LINE, .75, w=.055))
    if shade: C.drawRect(skia.Rect.MakeWH(w, h), paint(0x3D3568, shade))
    C.restore()
    # Roof: front slope, over the edges a little.
    o = .55; rise = 2.3
    a, b = P(-o, h - .12, -o), P(w + o, h - .12, -o)
    ta, tb = P(-o + .9, h + rise, deep * .45), P(w + o - .9, h + rise, deep * .45)
    src = [skia.Point(0, 0), skia.Point(w, 0), skia.Point(w, 4), skia.Point(0, 4)]
    dst = [skia.Point(*map(float, proj(p)[:2])) for p in (ta, tb, b, a)]
    m = skia.Matrix(); m.setPolyToPoly(src, dst); C.save(); C.concat(m); tiles(w, 4, mixc(roof, 0x4A3568, shade), seed + 3)
    C.restore(); poly([ta, tb, b, a], roof, 0, LINE, 2.2)
    poly([a, b, b - [0, .22, 0], a - [0, .22, 0]], 0x8C3B2C, 1, LINE, 1.4)
    # Ridge with raised ends.
    rl, rr = ta, tb
    poly([rl + [-.25, .42, 0], rl + [.5, .2, 0], rr + [-.5, .2, 0], rr + [.25, .42, 0], rr + [0, -.12, 0], rl + [0, -.12, 0]], 0xF0D9B4, 1, LINE, 1.6)
    if awning:
        n = int(w / .62)
        for k in range(n):
            u0, u1 = w * k / n, w * (k + 1) / n
            c0 = awning if k % 2 == 0 else 0xFFF3DC
            top = 3.55; low = 2.55; out = 2.1
            poly([P(u0, top, -.05), P(u1, top, -.05), P(u1, low, -out), P(u0, low, -out)], c0)
            poly([P(u0, low, -out), P(u1, low, -out), P(u1, low - .38, -out), P((u0 + u1) / 2, low - .52, -out), P(u0, low - .38, -out)], mixc(c0, 0x4A2C50, .22))
        poly([P(0, 3.55, -.05), P(w, 3.55, -.05), P(w, 2.55, -2.1), P(0, 2.55, -2.1)], 0, 0, LINE, 1.6)


# ---- Leaves ----
LEAF = [(-0.7, 0x17332F), (-0.35, 0x204838), (-0.05, 0x30653A), (0.25, 0x55873C), (0.5, 0x86AC44), (0.75, 0xB5C95A), (1.0, 0xE6E48C)]


def leaves(blobs, seed, count, size, tone=0.0, haze=0.0, pal=LEAF, fringe=1.0, stretch=2.1):
    """Foliage in screen pixels: blobs = (x, y, z, r). Dark masses first, then
    dabs of leaf lit by the ball they sit on."""
    r = np.random.default_rng(seed)
    hz = rgbf(0xBFDDE2)
    tot = sum(b[3]**2 for b in blobs)
    for (x, y, z, q) in sorted(blobs, key=lambda b: b[2]):
        c = ramp(np.array(-0.55 + tone), pal) * (1 - haze) + hz * haze
        C.drawCircle(x, y, q * .86, skia.Paint(AntiAlias=True, Color=fcol(c)))
    pts = []
    for (x, y, z, q) in blobs:
        n = int(count * q * q / tot)
        v = r.normal(size=(n, 3)); v[:, 2] = np.abs(v[:, 2]); v /= np.linalg.norm(v, axis=1)[:, None]
        rad = q * r.uniform(.80, 1.0 + .13 * fringe, n)
        lit = v[:, 0] * SUN[0] - v[:, 1] * SUN[1] + v[:, 2] * SUN[2]
        pts.append(np.stack([x + v[:, 0] * rad, y + v[:, 1] * rad, z + v[:, 2] * rad, lit, np.arctan2(v[:, 1], v[:, 0])], 1))
    pts = np.concatenate(pts)
    zmin, zmax = pts[:, 2].min(), pts[:, 2].max()
    # Clumps: neighbouring leaves share their light.
    cl = noise((400, 400), 14, 3, seed + 1)
    ix = ((pts[:, 0] * .5) % 400).astype(int); iy = ((pts[:, 1] * .5) % 400).astype(int)
    clump = (cl[iy, ix] - .5) * 1.5
    depth = (pts[:, 2] - zmin) / max(zmax - zmin, 1)
    lit = pts[:, 3] * .85 - .12 + clump + (depth - .6) * .35 + r.normal(0, .10, len(pts)) + tone
    order = np.argsort(pts[:, 2] + lit * size * 5 + r.normal(0, size * 2, len(pts)))
    cs = ramp(lit, pal) * (1 - haze) + hz * haze
    p = skia.Paint(AntiAlias=True)
    for i in order:
        x, y, _, _, a = pts[i]
        s = size * r.uniform(.55, 1.35)
        p.setColor(fcol(cs[i], 1))
        C.save(); C.translate(float(x), float(y)); C.rotate(float(math.degrees(a) + r.normal(0, 50)))
        C.drawOval(skia.Rect.MakeXYWH(-s * stretch / 2, -s / 2, s * stretch, s), p)
        C.restore()


def crown(x, y, w, h, n, seed):
    r = np.random.default_rng(seed); out = [(x, y, 0, min(w, h) * .62)]
    for _ in range(n):
        a = r.uniform(0, 2 * math.pi); d = math.sqrt(r.uniform(.12, 1))
        q = min(w, h) * r.uniform(.22, .42)
        out.append((x + math.cos(a) * d * (w - q * .8), y + math.sin(a) * d * (h - q * .8), r.uniform(-.2, .6) * h, q))
    return out


def trunk(p0, limbs, w0, c=0x5A3A30, light=0xA9714A):
    for (dx, dy, w1) in limbs:
        x, y = p0
        path = skia.Path(); path.moveTo(x - w0 * .8, y); path.cubicTo(x - w0 * .35, y + dy * .4, x + dx * .3 - w0 * .4, y + dy * .6, x + dx - w1, y + dy)
        path.lineTo(x + dx + w1, y + dy); path.cubicTo(x + dx * .3 + w0 * .45, y + dy * .6, x + w0 * .4, y + dy * .4, x + w0 * .8, y); path.close()
        C.drawPath(path, paint(c)); C.save(); C.clipPath(path, True)
        for k in range(8):
            C.drawLine(x - w0 * (.8 - k * .06), y, x + dx - w1 + k * w1 * .08, y + dy, paint(light, .30, w=w0 * .10))
        for k in range(10):
            u = R.uniform(-.7, .7) * w0
            C.drawLine(x + u, y, x + u * .6 + dx * .5, y + dy * .55, paint(0x2B1A22, .45, w=1.6))
        C.restore(); C.drawPath(path, paint(0x24151E, .85, w=2.0))


def tree(px, pz, th, cw, ch, seed, count, size, tone=0, haze=0, tw=.45, limbs=None, n=22):
    b = proj([px, 0, pz]); k = F / b[2]
    x, y = b[0], b[1]
    limbs = limbs or [(-.9, .95, .12), (.2, 1.1, .16), (1.1, .9, .12)]
    trunk((x, y), [(l[0] * cw * .35 * k, -l[1] * th * k, l[2] * k) for l in limbs], tw * k)
    leaves(crown(x, y - (th + ch * .55) * k, cw * k, ch * k, n, seed), seed, count, size, tone, haze)


def palm(px, pz, h, seed, haze=0.0, lean=.8, size=2.6):
    r = np.random.default_rng(seed); b = proj([px, 0, pz]); k = F / b[2]
    x0, y0 = b[0], b[1]; x1, y1 = x0 + lean * k, y0 - h * k
    path = skia.Path(); path.moveTo(x0, y0); path.quadTo(x0 + lean * .15 * k, y0 - h * .55 * k, x1, y1)
    hz = 0xBFDDE2
    C.drawPath(path, paint(mixc(0x4A3230, hz, haze), w=.30 * k)); C.drawPath(path, paint(mixc(0xC29668, hz, haze), w=.10 * k))
    fr = [(a, r.uniform(.85, 1.1)) for a in np.linspace(-215, 35, 17)]
    r.shuffle(fr)
    for a, s in fr:
        a = math.radians(a + r.normal(0, 6)); L = size * k * s
        ex, ey = x1 + math.cos(a) * L, y1 + math.sin(a) * L * .62 + L * (.22 + .34 * abs(math.cos(a)))
        cx, cy = x1 + math.cos(a) * L * .55, y1 + math.sin(a) * L * .75 - L * .12
        lit = .15 + .45 * (-math.cos(a)) * .6 - .25 * math.sin(a) + r.normal(0, .1)
        for i in range(34):
            t = i / 33
            mx = (1 - t)**2 * x1 + 2 * t * (1 - t) * cx + t * t * ex; my = (1 - t)**2 * y1 + 2 * t * (1 - t) * cy + t * t * ey
            dx = 2 * (1 - t) * (cx - x1) + 2 * t * (ex - cx); dy = 2 * (1 - t) * (cy - y1) + 2 * t * (ey - cy)
            d = math.hypot(dx, dy) + 1e-6; dx /= d; dy /= d
            ln = L * .19 * math.sin(math.pi * min(t * .9 + .12, 1))
            for sd in (-1, 1):
                c = ramp(np.array(lit + (.18 if sd * dx < 0 else -.15) + r.normal(0, .08)), LEAF) * (1 - haze) + rgbf(hz) * haze
                p = skia.Paint(AntiAlias=True, Color=fcol(c)); p.setStyle(skia.Paint.kStroke_Style); p.setStrokeWidth(max(L * .022, 1.2)); p.setStrokeCap(skia.Paint.kRound_Cap)
                C.drawLine(mx, my, mx + dx * ln * .75 - dy * sd * ln * .55, my + dy * ln * .75 + dx * sd * ln * .55 + ln * .45, p)


# ---- Light on the grass: shade of trees the picture does not show ----
def ground_light(x, z):
    """1 in the sun, 0 in the shade."""
    x = np.asarray(x, float); z = np.asarray(z, float)
    n1 = ndimage.map_coordinates(_n1, [np.atleast_1d((z + 45) * 8), np.atleast_1d((x + 48) * 8)], order=1, mode='nearest').reshape(x.shape)
    # Long patches, slanted with the sun.
    band = np.zeros_like(x)
    for (cx, cz, rx, rz, w) in SHADE:
        u = (x - cx) + (z - cz) * .35
        band = np.maximum(band, w * np.clip(1.25 - np.sqrt((u / rx)**2 + ((z - cz) / rz)**2), 0, 1) / .5)
    v = band + (n1 - .5) * 1.9
    return 1 - np.clip((v - .42) * 5.0, 0, 1)


_n1 = noise((768, 768), 26, 4, 77)
SHADE = [(-9, 27.0, 5.5, 1.9, 1.0), (2.2, 26.6, 4.2, 1.5, 1.0), (-3.6, 28.9, 9, 1.5, 1.15), (-7.6, 20.5, 3.2, 1.0, .8), (3.4, 21.4, 2.6, .8, .7), (5.5, 13.2, 4.6, 1.1, .8), (-6.6, 9.0, 3.6, 1.0, .75), (1.5, -7.4, 24, 1.7, 1.25), (6.5, 17.5, 5.0, 2.2, .95), (-10.5, 14.5, 5.5, 2.4, 1.0),
         (9.5, 5.5, 4.5, 3.0, 1.0), (-9, 3.2, 4.0, 1.7, .9), (1.8, 9.2, 2.6, .8, .62), (13, -3.5, 7, 2, 1.0), (-14, -4.5, 6, 1.6, 1.0)]
SUNNY = [(0, 0x5B9140), (.35, 0x7FB048), (.65, 0xA9C957), (1, 0xDEE583)]
SHADY = [(0, 0x1A443F), (.4, 0x275C46), (.75, 0x38754B), (1, 0x5B9356)]


def grass_colour(x, z, t):
    """t: 0 root .. 1 tip, plus noise."""
    li = ground_light(x, z)[..., None]
    # Mown in stripes, a little.
    t = np.clip(t + .10 * np.tanh(4 * np.sin(np.asarray(z) * math.pi / 3.3)), 0, 1)
    return ramp(t, SHADY) * (1 - li) + ramp(t, SUNNY) * li


def lawn():
    # Base coat, per pixel.
    ys, xs = np.mgrid[0:S, 0:S]
    a = (xs - S / 2 + .5) / F; b = -(ys - S / 2 + .5) / F
    ray = FWD[None, None] + a[..., None] * RIGHT + b[..., None] * UP
    t = np.where(ray[..., 1] < -1e-4, -EYE[1] / np.minimum(ray[..., 1], -1e-4), 1e3)
    X = EYE[0] + ray[..., 0] * t; Z = EYE[2] + ray[..., 2] * t
    field = (ray[..., 1] < 0) & (Z > ZBACK)
    tone = noise((S, S), 90, 5, 21)
    base = grass_colour(np.where(field, X, 0), np.where(field, Z, 0), np.clip(.18 + (tone - .5) * .9, 0, 1))
    rgba = np.zeros((S, S, 4), np.uint8)
    rgba[..., :3] = np.clip(base, 0, 255); rgba[..., 3] = np.where(field, 255, 0)
    C.drawImage(skia.Image.fromarray(rgba, colorType=skia.kRGBA_8888_ColorType), 0, 0)


ZBACK = -10.5


def ground_line(a, b, w):
    """Worn chalk."""
    n = int(np.linalg.norm(np.subtract(b, a)) / .05)
    r = np.random.default_rng(int(abs(a[0] * 10 + a[1]) * 7) + 1)
    for i in range(n):
        t = i / n; x = a[0] + (b[0] - a[0]) * t; z = a[1] + (b[1] - a[1]) * t
        if z > 32: continue
        q = proj([x, 0, z]); k = F / q[2]
        if not (-20 < q[0] < S + 20): continue
        li = float(ground_light(np.array(x), np.array(z)))
        c = mixc(0x9FC4B4, 0xFDFBE6, li)
        d = np.subtract(b, a) / (np.linalg.norm(np.subtract(b, a)) + 1e-9)
        q2 = proj([x + d[0] * .11, 0, z + d[1] * .11])
        lat = np.array([-d[1], d[0]]) * w * r.uniform(.35, .55)
        p1, p2 = proj([x + lat[0], 0, z + lat[1]]), proj([x - lat[0], 0, z - lat[1]])
        p3, p4 = q2 + (p2 - q), q2 + (p1 - q)
        path = skia.Path(); path.moveTo(*map(float, p1[:2]))
        for p in (p2, p3, p4): path.lineTo(*map(float, p[:2]))
        path.close(); C.drawPath(path, paint(c, r.uniform(.55, .95)))


def blades(n, zr, hmul, seed, tone=0.0):
    """Tufts of grass, far to near."""
    r = np.random.default_rng(seed)
    # Even over the picture rather than over the ground.
    d0, d1 = EYE[2] - zr[1], EYE[2] - zr[0]
    d = 1 / r.uniform(1 / d1, 1 / d0, n)
    z = EYE[2] - d
    mid = EYE[0] + TO[0] * d
    x = mid + r.uniform(-1.06, 1.06, n) * d * HALF
    o = np.argsort(z); x, z, d = x[o], z[o], d[o]
    li = ground_light(x, z)
    cl = noise((600, 600), 9, 4, seed + 3)
    clump = cl[((z + 20) * 9).astype(int) % 600, ((x + 40) * 9).astype(int) % 600]
    keep = clump > .36; x, z, d, li, clump = x[keep], z[keep], d[keep], li[keep], clump[keep]
    q = proj(np.stack([x, np.zeros_like(x), z], -1)); k = F / q[:, 2]
    wind = noise((600, 600), 60, 2, 5)[((z + 20) * 9).astype(int) % 600, ((x + 40) * 9).astype(int) % 600] - .35
    p = skia.Paint(AntiAlias=True); 
    t0 = np.clip(clump * 1.5 - .45 + r.normal(0, .16, len(x)) + tone, 0, 1.0)
    cs = grass_colour(x, z, t0)
    warm = (r.random(len(x)) < .10) & (li > .6)
    cs[warm] = cs[warm] * .4 + rgbf(0xF6EE92) * .6
    for i in range(len(x)):
        h = hmul * (.05 + .13 * clump[i]) * k[i] * r.uniform(.6, 1.4)
        lean = (wind[i] * 1.3 + r.normal(0, .32)) * h
        w = max(h * .10, 1.1)
        x0, y0 = float(q[i, 0]), float(q[i, 1])
        path = skia.Path(); path.moveTo(x0 - w, y0); path.quadTo(x0 - w * .4 + lean * .3, y0 - h * .6, x0 + lean, y0 - h)
        path.quadTo(x0 + w * .6 + lean * .3, y0 - h * .55, x0 + w, y0); path.close()
        p.setColor(fcol(cs[i], .92)); C.drawPath(path, p)


def flowers(n, zr, seed, avoid=True):
    r = np.random.default_rng(seed)
    for _ in range(n):
        d = 1 / r.uniform(1 / (EYE[2] - zr[0]), 1 / (EYE[2] - zr[1])); z = EYE[2] - d
        x = EYE[0] + TO[0] * d + r.uniform(-1, 1) * d * HALF
        q = proj([x, .07, z]); k = F / q[2]; s = r.uniform(.022, .042) * k
        c = [0xFFF9E8, 0xFFF9E8, 0xFFD84F, 0xF6E7FF][r.integers(0, 4)]
        if ground_light(np.array(x), np.array(z)) < .5: c = mixc(c, 0x3B6A78, .38)
        for j in range(5):
            a = j * 1.2566 + r.uniform(0, 1)
            C.drawOval(skia.Rect.MakeXYWH(q[0] + math.cos(a) * s - s * .62, q[1] + math.sin(a) * s * .7 - s * .45, s * 1.24, s * .9), paint(c))
        C.drawCircle(q[0], q[1], s * .42, paint(0xF2A02E))


def land(path):
    # Hills of jungle and the far town.
    for (cx, w, h, c, z, sd) in ((-30, 75, 17, 0x86B7B4, -190, 1), (52, 95, 24, 0x7BADB0, -190, 2), (20, 60, 9.5, 0x6AA08E, -120, 3), (-35, 50, 9, 0x5E9A80, -110, 4)):
        path_ = skia.Path(); n = 60
        nn = noise((4, 200), 14, 4, sd)[1]
        for i in range(n + 1):
            u = i / n; y = h * math.sin(math.pi * u)**.8 * (.8 + .5 * nn[i * 2]) ; q = proj([cx - w / 2 + w * u, y, z])
            (path_.moveTo if i == 0 else path_.lineTo)(float(q[0]), float(q[1]))
        q = proj([cx + w / 2, -4, z]); path_.lineTo(float(q[0]), float(q[1])); q = proj([cx - w / 2, -4, z]); path_.lineTo(float(q[0]), float(q[1])); path_.close()
        C.drawPath(path_, paint(c)); C.save(); C.clipPath(path_, True)
        r = np.random.default_rng(sd + 40); k = F / (EYE[2] - z)
        for _ in range(2600):
            x = r.uniform(cx - w / 2, cx + w / 2); y = r.uniform(-1, h * 1.2); q = proj([x, y, z]); s = r.uniform(.5, 1.7) * k
            cc = mixc(c, 0xDDEBB0 if r.random() < .5 else 0x33706E, r.uniform(.1, .45))
            C.drawOval(skia.Rect.MakeXYWH(q[0] - s, q[1] - s * .6, s * 2, s * 1.2), paint(cc, .55))
        C.restore()
    # Paved street in front of the shops.
    poly([(-60, 0, -10), (60, 0, -10), (60, 0, -44), (-60, 0, -44)], 0xD9B48C)
    r = np.random.default_rng(5)
    for _ in range(700):
        x, z = r.uniform(-25, 30), r.uniform(-43, -10); q = proj([x, 0, z]); k = F / q[2]; s = r.uniform(.4, 2.2) * k
        cc = [0xF3D7A8, 0xB98D74, 0x8A6F86][r.integers(0, 3)]
        C.drawOval(skia.Rect.MakeXYWH(q[0] - s, q[1] - s * .07, s * 2, s * .14), paint(cc, .35))
    # Trees behind the shops.
    for (x, z, th, cw, ch, sd, tn) in ((-14, -62, 6, 6, 5, 60, -.05), (15, -64, 7, 7, 5.5, 61, 0), (28, -60, 6, 7, 6, 62, -.05), (4.2, -58, 8.4, 4, 3.6, 63, .05), (-28, -58, 6, 7, 6, 64, 0)):
        tree(x, z, th, cw, ch, sd, 5200, 4.6, tone=tn, haze=.16, tw=.35)
    palm(-4.4, -60, 14.5, 8, haze=.24, lean=-1.2, size=4.0); palm(-7.4, -62, 12.6, 18, haze=.26, lean=-1.8, size=3.8); palm(13.5, -60, 16, 9, haze=.22, lean=1.4, size=4.2)
    # The row of shops, right to left behind the big tree.
    shop(-23.5, -45, 9.5, 7.6, 0xF1D18A, 0x2F6F73, 1, awning=0x2F8F88, bays=3, shade=.05)
    shop(-14, -45, 8.0, 8.0, 0x8FC4B4, 0xF1E3C4, 2, bays=3)
    shop(-6, -45, 9.6, 8.6, 0xE98A55, 0x24473F, 3, awning=0xD8352F, bays=3, sign='KEDAI KOPI PADANG')
    shop(3.6, -45, 7.6, 7.4, 0xF3DDA6, 0x8E3B2E, 4, bays=2)
    shop(11.2, -45, 9.0, 8.2, 0xE9B7A0, 0x2F5E78, 5, awning=0xE6A02E, bays=3, sign='GUNTING RAMBUT')
    shop(20.2, -45, 9.0, 7.8, 0xF5E3BC, 0x3E7A4E, 6, bays=3)
    # Street life: tables, plants, a parked van, a bicycle.
    for i in range(46):
        x, z = r.uniform(-22, 28), r.uniform(-42.2, -40.4); q = proj([x, 0, z]); k = F / q[2]; s = r.uniform(.25, .5) * k
        if r.random() < .5:
            C.drawRect(skia.Rect.MakeXYWH(q[0] - s * .5, q[1] - s, s, s), paint([0xB4572F, 0x3B7F86, 0xF1E3C4][r.integers(0, 3)]))
            leaves([(q[0], q[1] - s * 1.7, 0, s)], 300 + i, 80, 5)
        else:
            C.drawLine(q[0], q[1], q[0], q[1] - .75 * k, paint(0x3A2430, w=.08 * k)); C.drawOval(skia.Rect.MakeXYWH(q[0] - .5 * k, q[1] - .85 * k, k, .22 * k), paint(0xF6E9CE))
            C.drawRect(skia.Rect.MakeXYWH(q[0] + .6 * k, q[1] - .9 * k, .4 * k, .5 * k), paint(0xCE4A33))
    van(-5.2, -31, 0x3E9AA0); van(14.6, -30, 0xE4603A)
    # Lamp posts and wires.
    pts = []
    for x in (-24, -10.8, 1.4, 14.5, 28):
        b, t = proj([x, 0, -27]), proj([x, 8.6, -27]); k = F / b[2]
        C.drawLine(*map(float, b[:2]), *map(float, t[:2]), paint(0x4A3230, w=.20 * k)); C.drawLine(*map(float, b[:2]), *map(float, t[:2]), paint(0xA97C58, w=.06 * k))
        C.drawLine(t[0] - .9 * k, t[1] + .5 * k, t[0] + .9 * k, t[1] + .5 * k, paint(0x4A3230, w=.14 * k)); pts.append((t, k))
        l = proj([x, 5.2, -27]); C.drawLine(l[0], l[1], l[0] + .9 * k, l[1] - .1 * k, paint(0x2F3E40, w=.08 * k))
        C.drawOval(skia.Rect.MakeXYWH(l[0] + .6 * k, l[1] - .15 * k, .6 * k, .4 * k), paint(0xFFF1C2)); 
    for (a, k), (b, _) in zip(pts, pts[1:]):
        for off in (-.9, -.3, .6):
            pa = skia.Path(); pa.moveTo(a[0] + off * k, a[1] + .5 * k); pa.quadTo((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 + 1.7 * k, b[0] + off * k, b[1] + .5 * k)
            C.drawPath(pa, paint(0x33283A, .75, w=1.7))
    # Middle trees on the street side of the field.
    tree(-14.5, -14.5, 3.0, 4.6, 3.2, 70, 9000, 7.0, tone=.03, tw=.36)
    palm(-7.6, -19, 8.6, 21, lean=-1.0, size=3.4)
    # The rain tree.
    tree(10.4, -14.0, 4.3, 6.6, 3.8, 71, 26000, 7.6, tone=.02, tw=.72, limbs=[(-1.5, 1.05, .16), (-.45, 1.25, .2), (.6, 1.2, .2), (1.6, 1.0, .16)], n=34)
    tree(24, -14.5, 3.4, 5.4, 3.8, 72, 9000, 7.0, tw=.4)
    # Where the crowd stands the grass is trodden and dark.
    # Hedge and low wall along the street edge.
    poly([(-60, .85, -10.9), (60, .85, -10.9), (60, 0, -10.9), (-60, 0, -10.9)], 0xE7D3A8)
    poly([(-60, .95, -11.2), (60, .95, -11.2), (60, .85, -10.9), (-60, .85, -10.9)], 0xFBEBC6, 1, LINE, 1.2)
    for _ in range(500):
        x = r.uniform(-25, 30); y = r.uniform(.05, .8); q = proj([x, y, -10.9]); k = F / q[2]; s = r.uniform(.1, .5) * k
        C.drawOval(skia.Rect.MakeXYWH(q[0] - s, q[1] - s * .25, s * 2, s * .5), paint([0xF8E8C4, 0xB99A8C, 0xCDB48C][r.integers(0, 3)], .5))
    b = []
    for x in np.arange(-22, 28, .75):
        if r.random() < .35: continue
        q = proj([x + r.uniform(-.3, .3), .45, -10.5]); k = F / q[2]; b.append((q[0], q[1], r.uniform(-8, 8), r.uniform(.28, .62) * k))
    leaves(b, 90, 15000, 5.0, tone=.0)
    lawn()
    # Worn earth in the goal mouth and behind the ball.
    for (x, z, rx, rz, a) in ((0, .5, 2.7, .9, .55), (.9, 1.6, 1.5, .5, .35), (-2.75, 22.2, .75, .5, .34)):
        q = proj([x, 0, z]); k = F / q[2]; e = proj([x, 0, z - rz]); g = proj([x, 0, z + rz])
        C.drawOval(skia.Rect.MakeLTRB(q[0] - rx * k, e[1], q[0] + rx * k, g[1]), paint(0xC79A62, a, blur=max((g[1] - e[1]) * .22, 2)))
    blades(52000, (ZBACK + .2, 14), 1.0, 31)
    w = .12
    for a_, b_ in (((-34, 0), (34, 0)), ((-20.16, 16.5), (20.16, 16.5)), ((-9.16, 5.5), (9.16, 5.5)), ((-9.16, 0), (-9.16, 5.5)), ((9.16, 0), (9.16, 5.5)), ((-20.16, 0), (-20.16, 16.5)), ((20.16, 0), (20.16, 16.5))):
        ground_line(a_, b_, w)
    arc = [(9.15 * math.sin(t), 11 + 9.15 * math.cos(t)) for t in np.linspace(-.925, .925, 40)]
    for a_, b_ in zip(arc, arc[1:]): ground_line(a_, b_, w)
    q = proj([0, 0, 11]); k = F / q[2]; C.drawOval(skia.Rect.MakeXYWH(q[0] - .13 * k, q[1] - .014 * k, .26 * k, .03 * k), paint(0xFDFBE6))
    blades(9000, (ZBACK + .2, 17), .75, 33)
    blades(26000, (12, 30.5), 1.0, 34)
    flowers(170, (ZBACK + .5, 12), 1); flowers(70, (12, 30), 2)
    out = surf.toarray(colorType=skia.kRGBA_8888_ColorType).copy()
    return out


def van(x, z, c):
    q = proj([x, 0, z]); k = F / q[2]; X, Y = q[0], q[1]
    C.drawOval(skia.Rect.MakeXYWH(X - .1 * k, Y - .12 * k, 4.4 * k, .4 * k), paint(0x4A3558, .55, blur=4))
    body = skia.RRect.MakeRectXY(skia.Rect.MakeXYWH(X, Y - 1.55 * k, 4 * k, 1.3 * k), .3 * k, .3 * k)
    C.drawRRect(body, paint(c)); C.save(); C.clipRRect(body, True); C.drawRect(skia.Rect.MakeXYWH(X, Y - .85 * k, 4 * k, .7 * k), paint(mixc(c, 0xFFF3DC, .75)))
    for j in range(3): C.drawRRect(skia.RRect.MakeRectXY(skia.Rect.MakeXYWH(X + (.25 + j * 1.2) * k, Y - 1.42 * k, 1.0 * k, .5 * k), .1 * k, .1 * k), paint(0x33506A))
    for j in range(3): C.drawLine(X + (.35 + j * 1.2) * k, Y - .98 * k, X + (.8 + j * 1.2) * k, Y - 1.40 * k, paint(0xBFE3EA, .7, w=.08 * k))
    C.restore(); C.drawRRect(body, paint(LINE, .8, w=1.6))
    for j in (.8, 3.2): C.drawCircle(X + j * k, Y - .28 * k, .33 * k, paint(0x241A26)); C.drawCircle(X + j * k, Y - .28 * k, .14 * k, paint(0xD9D4CC))


def finish(rgba):
    """Light over the finished sheet: warmth in the sun, haze far away, and
    the tooth of the paper."""
    im = rgba[..., :3].astype(float); a = rgba[..., 3:4].astype(float) / 255
    with np.errstate(divide='ignore', invalid='ignore'): im = np.where(a > 0, im / np.maximum(a, 1e-3), im)
    im = np.clip(im, 0, 255)
    glow = ndimage.gaussian_filter(np.clip(im - 150, 0, 255) * a, (16, 16, 0))
    im = 255 - (255 - im) * (255 - glow * .34 * np.array([1.0, .9, .62])) / 255
    im *= 1 + (noise((S, S), 7, 3, 8)[..., None] - .5) * .13
    im = np.clip((im - 128) * 1.05 + 128, 0, 255)
    return np.concatenate([im, a * 255], -1).astype(np.uint8)


if __name__ == '__main__':
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'art'); os.makedirs(here, exist_ok=True)
    what = sys.argv[1] if len(sys.argv) > 1 else 'all'
    if what in ('all', 'sky'): sky(os.path.join(here, 'sky.webp'))
    if what in ('all', 'land'): Image.fromarray(finish(land(None))).save(os.path.join(here, 'field.webp'), quality=88, method=5)
    # What the game shows, for a look.
    if what in ('all', 'look') and len(sys.argv) > 2:
        s = Image.open(os.path.join(here, 'sky.webp')).convert('RGBA'); f = Image.open(os.path.join(here, 'field.webp')).convert('RGBA')
        full = Image.new('RGBA', (S, S)); full.paste(s, (0, 0)); full.alpha_composite(f); full.convert('RGB').save(sys.argv[2])
