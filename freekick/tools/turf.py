"""Paints art/turf.webp: 12 m of mown grass seen from above, in brush strokes.
It repeats without a seam, so shaders/scene.wgsl can lay it over a whole pitch.

    python3 tools/turf.py
"""
import math, os
import numpy as np
import skia
from PIL import Image
from scipy import ndimage

S = 1024
R = np.random.default_rng(5)


def noise(cell):
    n = ndimage.gaussian_filter(R.random((S, S)), cell, mode='wrap')
    return (n - n.min()) / (n.max() - n.min())


PAL = np.array([[0x4E, 0x8E, 0x3F], [0x6C, 0xA8, 0x47], [0x8D, 0xBE, 0x4F], [0xB6, 0xD3, 0x62]], float)


def tone(t):
    t = np.clip(t, 0, 1) * (len(PAL) - 1)
    i = np.minimum(t.astype(int), len(PAL) - 2)
    return PAL[i] + (PAL[i + 1] - PAL[i]) * (t - i)[..., None]


broad, fine = noise(60), noise(9)
base = tone(.18 + .42 * broad + .22 * (fine - .5))
rgba = np.zeros((S, S, 4), np.uint8)
rgba[..., :3] = np.clip(base, 0, 255)
rgba[..., 3] = 255
canvas = skia.Surface(S, S).getCanvas()
canvas.drawImage(skia.Image.fromarray(rgba, colorType=skia.kRGBA_8888_ColorType), 0, 0)
wind = noise(80)
paint = skia.Paint(AntiAlias=True)
N = 30000
x, y = R.random(N) * S, R.random(N) * S
for i in range(N):
    a, b = int(y[i]), int(x[i])
    t = .16 + .55 * broad[a, b] + .35 * (fine[a, b] - .5) + R.normal(0, .15)
    c = tone(np.array(t))
    # Tufts lie the way the wind blows, most of them up the picture.
    turn = -math.pi / 2 + (wind[a, b] - .5) * 2.4 + R.normal(0, .35)
    h, w = R.uniform(5, 15), R.uniform(1.0, 2.2)
    dx, dy = math.cos(turn) * h, math.sin(turn) * h
    px, py = -dy / h * w, dx / h * w
    paint.setColor(skia.Color(*[int(v) for v in np.clip(c, 0, 255)], 215))
    for ox in (-S, 0, S):
        for oy in (-S, 0, S):
            u, v = x[i] + ox, y[i] + oy
            if -20 < u < S + 20 and -20 < v < S + 20:
                p = skia.Path()
                p.moveTo(u - px, v - py)
                p.quadTo(u + dx * .5 - px, v + dy * .5 - py, u + dx, v + dy)
                p.quadTo(u + dx * .5 + px, v + dy * .5 + py, u + px, v + py)
                p.close()
                canvas.drawPath(p, paint)
out = canvas.getSurface().makeImageSnapshot().toarray(colorType=skia.kRGBA_8888_ColorType)[..., :3]
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'art', 'turf.webp')
Image.fromarray(out).save(path, quality=84, method=5)
