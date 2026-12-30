"""What stands in the mountains: the bridge of the sun, terraces, camps, towers, and the pieces of the halls below.
Run: python3 sources/lands/inca.py [names]    (see rome.py and celt.py: the same way of building, the same sizes of pieces)"""
import sys
import numpy as np
from vox import Vox, ids
from celt import DEEP, fern, ferns, ground, limb

G = DEEP


def fit(v, x0, y0, z0, x1, y1, z1, m="inca_stone", seed=1, stone=0.62):
    """Fitted stones: no two alike, a thin dark joint between them, swollen a little less where they meet."""
    v.box(m, x0, y0, z0, x1, y1, z1)
    r = np.random.default_rng(seed)
    y, row = y0, 0
    while y < y1 - 0.1:
        h = r.uniform(0.75, 1.25) * stone
        v.box("inca_dark", x0, y - 0.03, z0, x1, y + 0.033, z0 + 0.0625), v.box("inca_dark", x0, y - 0.03, z1 - 0.0625, x1, y + 0.033, z1)
        v.box("inca_dark", x0, y - 0.03, z0, x0 + 0.0625, y + 0.033, z1), v.box("inca_dark", x1 - 0.0625, y - 0.03, z0, x1, y + 0.033, z1)
        top = min(y1, y + h)
        x = x0 + r.uniform(0.2, 1)
        while x < x1 - 0.2:
            v.box("inca_dark", x, y, z0, x + 0.0625, top, z0 + 0.0625), v.box("inca_dark", x, y, z1 - 0.0625, x + 0.0625, top, z1)
            x += r.uniform(0.7, 1.7) * stone * 1.5
        z = z0 + r.uniform(0.2, 1)
        while z < z1 - 0.2:
            v.box("inca_dark", x0, y, z, x0 + 0.0625, top, z + 0.0625), v.box("inca_dark", x1 - 0.0625, y, z, x1, top, z + 0.0625)
            z += r.uniform(0.7, 1.7) * stone * 1.5
        y, row = y + h, row + 1


def terrace(v, x0, z0, x1, z1, h, y0=G, seed=1, green=True):
    """A step of the mountain held by a wall, earth and grass on it."""
    fit(v, x0, y0, z0, x1, y0 + h, z1, seed=seed)
    if green:
        v.box("dirt", x0 + 0.4, y0 + h - 0.5, z0 + 0.4, x1 - 0.4, y0 + h, z1 - 0.4).box("moss_ground", x0 + 0.4, y0 + h - 0.125, z0 + 0.4, x1 - 0.4, y0 + h, z1 - 0.4)


def doorway(v, x, y, z, deep, w=1.5, h=2.7, along="x"):
    """The Inca's door: narrower at the top."""
    if along == "x":
        v.where(None, lambda X, Y, Z: (Y >= y) & (Y < y + h) & (abs(X - x) < w / 2 * (1 - 0.28 * (Y - y) / h)) & (Z >= z) & (Z < z + deep))
    else:
        v.where(None, lambda X, Y, Z: (Y >= y) & (Y < y + h) & (abs(Z - z) < w / 2 * (1 - 0.28 * (Y - y) / h)) & (X >= x) & (X < x + deep))


def steps(v, x0, x1, z, y, up, way=1, m="inca_stone"):
    """Steps of half a metre, `up` metres high, going along z (way 1 or -1)."""
    for k in range(int(up * 2)):
        a = z + way * k * 0.5
        lo, hi = (a, z + way * up) if way > 0 else (z + way * up, a)
        v.box(m, x0, y + k * 0.5, lo, x1, y + k * 0.5 + 0.5, hi)
        v.box("inca_dark", x0, y + k * 0.5 + 0.44, a if way > 0 else a - 0.0625, x1, y + k * 0.5 + 0.5, a + 0.0625 if way > 0 else a)


def pattern(v, x0, y0, x1, y1, z, face=1, seed=0):
    """Tocapu: a cloth of small squares, no two rows alike, in red, gold, white and black."""
    r = np.random.default_rng(seed)
    mats = ("qompi_red", "qompi_gold", "cloth_white", "su_leather", "woad")
    v.box("qompi_red", x0, y0, z, x1, y1, z + 0.0625)
    q = 0.25
    for i in range(int((x1 - x0) / q)):
        for j in range(int((y1 - y0) / q)):
            if (i + j) % 2 == 0:
                a, b = x0 + i * q, y0 + j * q
                v.box(mats[r.integers(1, 5)], a, b, z - 0.03, a + q, b + q, z + 0.0925)
                v.box(mats[r.integers(0, 3)], a + 0.0625, b + 0.0625, z - 0.03, a + q - 0.0625, b + q - 0.0625, z + 0.0925)


def mummy(v, x, y, z, turn=0, seed=0):
    """Somebody of old, sitting, knees to the chin, wrapped in faded cloth, a band round the head. Looks along +x."""
    m = Vox(1, 2, 1)
    r = np.random.default_rng(seed)
    cloth = ("qompi_red", "qompi_gold", "bone_wood_dark")[seed % 3]
    m.ball(cloth, 0.5, 0.42, 0.5, 0.42, 0.45, 0.4).cyl(cloth, 0.46, 0.5, 0.36, 0.35, 0.95, 0.24)
    for k in range(4):
        m.where(("bone_wood", "qompi_gold", "bone_wood_dark")[k % 3], lambda X, Y, Z, k=k: (abs(Y - 0.2 - k * 0.2 - 0.05 * np.sin(X * 6)) < 0.03) & (m.a > 0))
    m.ball("bone_wood", 0.5, 1.12, 0.5, 0.2, 0.22, 0.19)
    m.box("barrow_earth", 0.66, 1.12, 0.38, 0.72, 1.2, 0.46).box("barrow_earth", 0.66, 1.12, 0.54, 0.72, 1.2, 0.62).box("barrow_earth", 0.66, 0.96, 0.44, 0.72, 1.0, 0.56)
    m.where("qompi_red", lambda X, Y, Z: (abs(Y - 1.26) < 0.05) & (np.hypot(X - 0.5, Z - 0.5) < 0.23))
    m.box("sun_gold", 0.68, 1.22, 0.44, 0.74, 1.36, 0.56)
    v.put(m, x, y, z, turn)


def disc(v, cx, cy, cz, r, lean=0.0, cracked=True, thick=0.3):
    """The sun: a face of gold in a wreath of rays. Looks along -z; `lean`: how far its top hangs over, per metre."""
    front = lambda X, Y, Z: Z - cz + lean * (Y - cy)
    v.where("sun_gold", lambda X, Y, Z: (np.hypot(X - cx, Y - cy) < r * (0.86 + 0.14 * (np.cos(np.arctan2(Y - cy, X - cx) * 20) > 0))) & (front(X, Y, Z) > 0) & (front(X, Y, Z) < thick))
    v.where("bronze", lambda X, Y, Z: (abs(np.hypot(X - cx, Y - cy) - r * 0.68) < 0.07) & (front(X, Y, Z) > -0.1) & (front(X, Y, Z) < 0.1))
    s = r / 3
    f = lambda m, a, b, c, d, out=0.12: v.where(m, lambda X, Y, Z: (X > cx + a * s) & (X < cx + c * s) & (Y > cy + b * s) & (Y < cy + d * s) & (front(X, Y, Z) > -out) & (front(X, Y, Z) < 0.1))
    for q in (-1, 1):
        f("bronze", min(q * 0.35, q * 1.15), 0.2, max(q * 0.35, q * 1.15), 0.75), f("inca_dark", min(q * 0.55, q * 0.95), 0.32, max(q * 0.55, q * 0.95), 0.6, 0.16)
        f("sun_gold", min(q * 0.3, q * 1.3), 0.85, max(q * 0.3, q * 1.3), 1.05, 0.2)
    f("sun_gold", -0.18, -0.4, 0.18, 0.9, 0.25), f("bronze", -0.8, -1.15, 0.8, -0.7, 0.12), f("inca_dark", -0.65, -1, 0.65, -0.85, 0.16)
    if cracked:
        for x, y, dx, dy in ((0.3, 3, -0.25, -1), (-0.4, 1.2, 0.35, -1), (0.4, 0.3, 0.9, -0.55), (-0.2, 0.6, -1, -0.2)):
            for t in np.arange(0, 2.4, 0.05):
                a, b = cx + (x + dx * t + 0.12 * np.sin(t * 7)) * s, cy + (y + dy * t + 0.1 * np.sin(t * 9)) * s
                v.box("inca_dark", a - 0.05, b - 0.05, cz - lean * (b - cy) - 0.08, a + 0.05, b + 0.05, cz - lean * (b - cy) + thick * 0.6)


def bridge(v, x, z0, z1, y, sag=0.9, wide=2.0, holes=()):
    """Ropes and planks over nothing: it hangs, and some planks are gone."""
    n = int((z1 - z0) / 0.5)
    low = lambda t: y - sag * (1 - (2 * t - 1) ** 2)
    for k in range(n):
        t = (k + 0.5) / n
        if k not in holes:
            v.box("lib_wood_dark" if k % 3 else "bark", x + 0.06, low(t) - 0.19, z0 + k * 0.5 + 0.04, x + wide - 0.06, low(t) - 0.0, z0 + k * 0.5 + 0.46)
    for s in (x, x + wide):
        for h, r in ((-0.12, 0.09), (1.05, 0.08)):
            p = [(s, low(t) + h + (0.25 * abs(2 * t - 1) if h > 0 else 0), z0 + (z1 - z0) * t) for t in np.linspace(0, 1, 13)]
            for a, b in zip(p, p[1:]):
                limb(v, "hemp_rope", a, b, r)
        for t in np.linspace(0.04, 0.96, 15):
            limb(v, "hemp_rope", (s, low(t) - 0.1, z0 + (z1 - z0) * t), (s, low(t) + 1.1, z0 + (z1 - z0) * t), 0.04)
        for z in (z0 - 0.3, z1 + 0.3):
            v.box("inca_stone", s - 0.3, y, z - 0.3, s + 0.3, y + 1.6, z + 0.3).box("inca_dark", s - 0.36, y + 1.6, z - 0.36, s + 0.36, y + 1.75, z + 0.36)


def boulders(v, n, seed, keep):
    r = np.random.default_rng(seed)
    sx, _, sz = [k / 16 for k in v.a.shape]
    for _ in range(n):
        x, z, s = r.uniform(1, sx - 1), r.uniform(1, sz - 1), r.uniform(0.25, 0.7)
        if not keep(x, z):
            v.ball("inca_dark", x, G + s * 0.3, z, s, s * 0.8, s * r.uniform(0.7, 1.2), over=False)


# ---------------------------------------------------------------- the ways in
def gate():
    """The bridge of the sun. 34 x 34 m: steps up to a tower, a rope bridge to the terraces, the old kings in a
    row with their faces to the sunrise, and in the court between them the sun, cracked, half over a hole."""
    v = Vox(34, 13, 34)
    ground(v, 0, 0, 34, 34, 2)
    H = 4
    # the tower one climbs
    terrace(v, 11, 4, 23, 10, H, seed=3, green=False), terrace(v, 8, 6, 11, 10, 2, seed=4), terrace(v, 23, 6, 26, 10, 2, seed=5)
    steps(v, 15, 19, 0, G, H)
    for x in (14, 19.2):
        fit(v, x, G, 0.6, x + 0.8, G + H + 0.7, 4.2, seed=int(x))
    # the terraces round the court
    terrace(v, 1, 19, 33, 34, 2, seed=6), terrace(v, 4, 18, 30, 34, H, seed=7), terrace(v, 6, 22, 9, 34, H + 2, seed=8)
    v.box(None, 9, G, 22, 25, G + H + 6, 33)
    fit(v, 9, G, 33, 25, G + H + 3, 34, seed=9)
    for x in (9, 24.6):
        fit(v, x, G, 22, x + 0.4, G + H, 33, seed=10)
    fit(v, 9, G, 21.6, 25, G + H, 22, seed=11)
    v.box("inca_stone", 9, G - 0.1875, 22, 25, G, 33)
    v.box(None, 15, G, 21.6, 19, G + H + 3, 26)
    steps(v, 15, 19, 26, G, H, -1)
    # the bridge
    bridge(v, 16, 10, 18, G + H + 0.05, 0.8, 2, holes=(5, 11))
    # the kings of old look east, where the sun comes up
    for k in range(6):
        z = 20 + k * 2.2
        v.box("inca_stone", 26.6, G + H, z, 28, G + H + 0.5, z + 1.4)
        mummy(v, 26.8, G + H + 0.5, z + 0.2, 0, k)
    for z in (19.2, 33):
        v.box("inca_stone", 26.8, G + H, z, 27.6, G + H + 2.2, z + 0.7).box("sun_gold", 26.7, G + H + 2.2, z - 0.1, 27.7, G + H + 2.4, z + 0.8)
    # niches in the wall of the court, the sun before it
    for x in (10.2, 12.2, 21.4, 23.4):
        v.where("inca_dark", lambda X, Y, Z, x=x: (abs(X - x) < 0.45 * (1 - 0.1 * (Y - G))) & (Y > G + 1.2) & (Y < G + 2.8) & (Z < 33.3) & (Z >= 33))
    disc(v, 17, G + 3.6, 32.2, 3.3, 0.28)
    v.box("inca_stone", 14.6, G, 32.3, 19.4, G + 0.8, 33)
    for a, b, s in ((14.4, 26.6, 0.35), (20.2, 28, 0.45), (20.8, 30.4, 0.3)):
        v.ball("sun_gold", a, G + s * 0.4, b, s, s * 0.6, s)
    v.grow(("inca_stone",), "oak_moss", 0.16, 4, 2.2)
    r = np.random.default_rng(5)
    for _ in range(46):  # wild again
        x, z = r.uniform(1.6, 32.4), r.uniform(19.4, 33.4)
        y = G + (2 if x < 4 or x > 30 else H + 2 if 6.4 < x < 8.6 and z > 22.4 else H)
        if (x < 8.6 or x > 28.6) and abs(x - 4) > 0.5 and abs(x - 30) > 0.5 and abs(x - 6) > 0.6:
            fern(v, x, y, z, r)
    boulders(v, 22, 6, lambda x, z: 10 < x < 24 and (z < 11 or z > 17) or z > 17 or 7 < x < 27 and 5 < z < 11)
    ferns(v, 20, 8, lambda x, z: 7 < x < 27 and z < 11 or z > 17.5)
    return v


def rocks(v, cx, cz, rx, rz, h, seed):
    r = np.random.default_rng(seed)
    for _ in range(26):
        a, q = r.uniform(0, 6.28), r.uniform(0, 0.75)
        s = r.uniform(0.9, 1.8)
        y = (1 - q) * h * r.uniform(0.5, 1)
        v.ball("rock" if r.random() < 0.7 else "inca_dark", cx + np.cos(a) * rx * q, G + y - s * 0.3, cz + np.sin(a) * rz * q, s, s * 0.9, s)


def waterfall(open=False):
    """Water over a cliff into a pool. If one looks closely the cliff behind it was cut by hand. 13 x 12 m, the hole 3 x 3."""
    v = Vox(13, 13, 12)
    ground(v, 0, 0, 13, 12, 3)
    v.where("rock", lambda X, Y, Z: (Y >= G) & (Z > 7.6 + 0.35 * np.sin(X * 1.9 + Y) + 0.2 * np.sin(Y * 3)) & (Y < G + 7.6 - 0.45 * abs(X - 6.5) + 0.4 * np.sin(X * 2.3)) & (abs(X - 6.5) < 6))
    rocks(v, 1.6, 7, 1.4, 1.6, 2.6, 4), rocks(v, 11.4, 7, 1.4, 1.6, 3, 5)
    v.where("rock", lambda X, Y, Z: (Y >= G) & (Y < G + 7.4) & (abs(X - 6.5) < 2.9) & (Z > 2.6 + 0.3 * np.sin(Y * 2)) & (Y > G + 4.6 + 0.35 * np.sin(X * 2)) & (Z < 8.4))
    for q in (3.2, 9.0):
        v.where("rock", lambda X, Y, Z, q=q: (Y >= G) & (Y < G + 5.5) & (abs(X - q - 0.4) < 0.65 + 0.15 * np.sin(Y * 2.6)) & (Z > 3.4 + 0.3 * np.sin(Y)) & (Z < 9))
    # the pool, and the water: thin, one walks through it
    v.where("water", lambda X, Y, Z: (np.hypot((X - 6.5) / 2.9, (Z - 1.9) / 1.6) < 1) & (Y > G - 0.6) & (Y < G - 0.1))
    v.where(None, lambda X, Y, Z: (np.hypot((X - 6.5) / 2.9, (Z - 1.9) / 1.6) < 1) & (Y >= G - 0.1) & (Y < G + 0.2))
    v.box("water", 4.6, G - 0.1, 2.35, 8.4, G + 7.1, 2.6).box("water", 4.6, G + 7.1, 2.35, 8.4, G + 7.5, 8.5)
    r = np.random.default_rng(3)
    for _ in range(26):  # streaks of foam on it
        x, y, h = r.uniform(4.6, 8.3), r.uniform(0, 6), r.uniform(0.6, 2.4)
        v.box("cloth_white", x, G + y, 2.35, x + 0.0625, G + min(7.3, y + h), 2.42)
    for _ in range(16):
        x = r.uniform(4.4, 8.6)
        v.ball("cloth_white", x, G - 0.05, 2.3 + r.uniform(-0.3, 0.3), 0.14, 0.09, 0.12)
    v.box("rock", 4, G + 6.9, 8.4, 9, G + 7.9, 11)
    if open:
        for x in (4.5, 8.1):
            fit(v, x, G, 4.4, x + 0.4, G + 3, 8, seed=int(x))
        fit(v, 4.5, G + 3, 4.4, 8.5, G + 3.5, 5, seed=4)
        v.box(None, 4.9, G, 4.4, 8.1, G + 3, 8)
        v.box("sun_gold", 6.3, G + 3.1, 4.3, 6.7, G + 3.4, 4.42)
    else:
        v.box("rock", 4, G, 5, 9, G + 5, 8)
    v.grow(("rock",), "oak_moss", 0.3, 7, 1.4)
    ferns(v, 16, 4, lambda x, z: 2.5 < x < 10.5 or z > 6.5)
    return v


def mine(open=False):
    """An old shaft: beams, a cart, a heap of what was dug. Boards bar the way in; in the open one they are broken. 11 x 11 m, the hole 3 x 3."""
    v = Vox(11, 9, 11)
    ground(v, 0, 0, 11, 11, 4)
    rocks(v, 5.5, 7.4, 4, 2.6, 4.4, 8)
    v.where("rock", lambda X, Y, Z: (Y >= G) & (np.hypot((X - 5.5) / 4.4, (Z - 7.4) / 3.2) + (Y - G) / 5.6 < 1.05))
    v.box(None, 3.9, G, 0, 7.1, G + 3, 8.4)
    for z in (3.2, 5.4, 7.6):
        for x in (3.8, 7.2):
            v.box("bark", x - 0.17, G, z, x + 0.17, G + 3.1, z + 0.34)
        v.box("bark", 3.4, G + 2.9, z - 0.03, 7.6, G + 3.25, z + 0.37)
    for x in (4.9, 6.1):
        v.box("inca_dark", x - 0.05, G, 0.4, x + 0.05, G + 0.12, 4.4)
    for z in (0.8, 1.6, 2.4, 3.2, 4):
        v.box("lib_wood_dark", 4.6, G, z, 6.4, G + 0.06, z + 0.2)
    # the cart, with silver in it
    v.box("lib_wood_dark", 4.75, G + 0.35, 1, 6.25, G + 1.1, 2.6).box(None, 4.9, G + 0.5, 1.15, 6.1, G + 1.1, 2.45)
    for x, z in ((5.1, 1.4), (5.7, 1.6), (5.4, 2.1), (5.9, 2.2)):
        v.ball("silver", x, G + 0.95, z, 0.24), v.ball("rock", x + 0.15, G + 0.75, z, 0.3)
    for x in (4.8, 6.2):
        for z in (1.3, 2.3):
            v.where("inca_dark", lambda X, Y, Z, x=x, z=z: (np.hypot(Y - G - 0.3, Z - z) < 0.27) & (abs(X - x) < 0.08))
    rocks(v, 1.6, 2.4, 1.1, 1.1, 0.9, 3)
    boards = ((G + 0.5, 0.1), (G + 1.2, -0.12), (G + 1.9, 0.08))
    for y, t in boards:
        if not open:
            limb(v, "lib_wood_dark", (3.6, y - t, 3.1), (7.4, y + t, 3.1), 0.13)
        else:
            limb(v, "lib_wood_dark", (3.6, y - t, 3.1), (4.6, y, 3.1), 0.13)
    if open:
        limb(v, "lib_wood_dark", (7.9, G + 0.1, 1.2), (9.3, G + 0.2, 2.6), 0.13)
        v.box("lib_flame", 7.05, G + 1.9, 3.0, 7.2, G + 2.2, 3.15)
    else:
        v.box("rock", 3.9, G, 4.6, 7.1, G + 2.9, 8.4)
    ferns(v, 10, 9, lambda x, z: 3 < x < 8 or z > 4)
    return v


def huaca(open=False):
    """A holy boulder cut in steps, a lid of stone on its shaft; in the open one the lid was pushed off, and somebody left nuts. 8 x 8 m, the hole 1 x 1."""
    v = Vox(8, 6, 8)
    ground(v, 0, 0, 8, 8, 6)
    v.where("inca_dark", lambda X, Y, Z: (Y >= G) & (np.hypot((X - 4) / 3.1, (Z - 4.6) / 2.7) + 0.12 * np.sin(X * 3 + Z * 2) < 1) & (Y < G + 1.5))
    for k in range(4):
        v.box(None, 4.6, G + 0.35 * (k + 1), 1.6 + k * 0.4, 6.8, G + 3, 2.0 + k * 0.4)
    v.box(None, 3.4, G, 3.4, 4.6, G + 2, 4.6) if open else v.box("inca_stone", 3.2, G + 1.4, 3.2, 4.8, G + 1.65, 4.8)
    if open:
        v.box(None, 3.4, G, 1.2, 4.6, G + 2, 3.6)
        for k in range(13):
            v.box("inca_stone", 0.9 + k * 0.09, G + k * 0.1, 5.2 - 0.0, 1.1 + k * 0.09, G + k * 0.1 + 0.25, 6.8)
        v.where("sun_gold", lambda X, Y, Z: (abs(np.hypot(X - 4, Z - 5.6) - 0.5) < 0.07) & (Y >= G + 1.44) & (Y < G + 1.56))
    for x, z in ((5.4, 5.2), (5.8, 5.6), (5.3, 5.8)):
        v.ball("barrow_earth", x, G + 1.55, z, 0.13)
    v.cyl("qompi_red", 6, 4.6, 0.2, G + 1.5, G + 1.7, 0.26)
    v.grow(("inca_dark",), "oak_moss", 0.25, 3, 1.1)
    ferns(v, 9, 3, lambda x, z: np.hypot(x - 4, z - 4.4) < 3.2 or 3 < x < 5)
    return v


# ---------------------------------------------------------------- lost places
def terraces():
    """Fields on steps, held by walls; the plants went wild. 24 x 17 m."""
    v = Vox(24, 11, 17)
    ground(v, 0, 0, 24, 17, 5)
    for k in range(4):
        terrace(v, 0.5 + k * 0.9, 3 + k * 3.2, 23.5 - k * 0.9, 17, 1.4, G + k * 1.4, seed=20 + k)
        for s in range(3):  # stones that stick out of the wall, to climb by
            v.box("inca_dark", 5 + s * 0.7, G + k * 1.4 + 0.25 + s * 0.42, 2.7 + k * 3.2, 5.6 + s * 0.7, G + k * 1.4 + 0.42 + s * 0.42, 3.1 + k * 3.2)
        r = np.random.default_rng(k)
        for _ in range(16):
            fern(v, r.uniform(2 + k, 22 - k), G + (k + 1) * 1.4, 3.8 + k * 3.2 + r.uniform(0, 1.9), r)
    v.grow(("inca_stone",), "oak_moss", 0.2, 5, 1.6)
    return v


def hut(v, x, z, w, d, seed, roof=True, h=2.6):
    """A house of fitted stone under steep thatch, its door to -z."""
    fit(v, x, G, z, x + w, G + h, z + d, seed=seed)
    v.box(None, x + 0.6, G, z + 0.6, x + w - 0.6, G + h + 4, z + d - 0.6)
    for s in (x, x + w - 0.6):
        for k in range(int(d * 8)):
            y = min(k, d * 8 - 1 - k) / 8 * 1.25
            v.box("inca_stone", s, G + h, z + k / 8, s + 0.6, G + h + y, z + (k + 1) / 8)
    doorway(v, x + w / 2, G, z - 0.1, 0.8)
    v.box("inca_dark", x + w / 2 - 0.95, G + 2.7, z - 0.06, x + w / 2 + 0.95, G + 2.95, z + 0.5)
    for q in (0.22, 0.78):
        v.where("inca_dark", lambda X, Y, Z: (abs(X - x - w * q) < 0.32) & (Y > G + 1.1) & (Y < G + 1.9) & (Z >= z) & (Z < z + 0.2))
    if roof:
        n = int((d / 2 + 0.6) / 0.25)
        for k in range(n):
            y = G + h - 0.6 + k * 0.3125
            for a, b in ((z - 0.6 + k * 0.25, z - 0.2 + k * 0.25), (z + d + 0.2 - k * 0.25, z + d + 0.6 - k * 0.25)):
                v.box("thatch", x - 0.4, y, a, x + w + 0.4, y + 0.45, b)
        v.box("bark", x - 0.6, G + h - 0.6 + n * 0.3125, z + d / 2 - 0.15, x + w + 0.6, G + h - 0.3 + n * 0.3125, z + d / 2 + 0.15)


def tambo():
    """A house by the road for whoever carries messages: two huts, a yard, jars. 22 x 16 m."""
    v = Vox(22, 11, 16)
    ground(v, 0, 0, 22, 16, 9)
    v.where("dirt", lambda X, Y, Z: (Y >= G - 0.125) & (Y < G) & (np.hypot((X - 11) / 8, (Z - 5) / 4) < 1))
    hut(v, 2, 8, 8, 6, 31), hut(v, 13, 9, 7, 5, 32, roof=False)
    fit(v, 1, G, 3, 1.6, G + 1.1, 8, seed=33), fit(v, 20.4, G, 3, 21, G + 0.9, 9, seed=34)
    for x, z, s in ((11, 11, 1), (11.9, 11.8, 0.8), (11.2, 12.8, 1.1)):
        v.cyl("terracotta", x, z, 0.2 * s, G, G + 0.5 * s, 0.42 * s).cyl("terracotta", x, z, 0.42 * s, G + 0.5 * s, G + 1.1 * s, 0.16 * s).cyl("bone_wood_dark", x, z, 0.44 * s, G + 0.45 * s, G + 0.55 * s)
    pattern(v, 5, G + 0.7, 7, G + 2.4, 14.05)
    bale(v, 14, G, 12), bale(v, 15, G, 12)
    v.grow(("inca_stone",), "oak_moss", 0.12, 5, 1.6)
    ferns(v, 26, 15, lambda x, z: 1 < x < 21 and 1 < z < 15)
    return v


def bale(v, x, y, z):
    """Folded qompi, a whole block of it."""
    for k in range(4):
        v.box(("qompi_red", "qompi_gold", "qompi_red", "qompi_red")[k], x + 0.04, y + k * 0.25, z + 0.04, x + 0.96, y + k * 0.25 + 0.25, z + 0.96)
        v.box("cloth_white" if k % 2 else "woad", x + 0.02, y + k * 0.25 + 0.08, z + 0.02, x + 0.98, y + k * 0.25 + 0.15, z + 0.98)
        v.box("qompi_red" if k != 1 else "qompi_gold", x + 0.1, y + k * 0.25, z + 0.1, x + 0.9, y + k * 0.25 + 0.25, z + 0.9)


def tent(v, x, z, seed):
    """A tent of the finest cloth there is, for somebody who mattered. 5 x 5 m."""
    for k in range(14):
        q = k * 0.17
        m = ("qompi_red", "qompi_red", "qompi_gold", "qompi_red", "cloth_white", "qompi_red", "woad")[k % 7]
        v.box(m, x + q, G + k * 0.2, z + q, x + 5 - q, G + k * 0.2 + 0.2, z + 5 - q)
    v.where(None, lambda X, Y, Z: (Y >= G) & (Y < G + 2.7) & (abs(X - x - 2.5) < 2.3 - (Y - G) * 0.85) & (abs(Z - z - 2.5) < 2.3 - (Y - G) * 0.85))
    v.where(None, lambda X, Y, Z: (Y >= G) & (Y < G + 2.1) & (abs(X - x - 2.5) < 0.9 - (Y - G) * 0.2) & (Z < z + 1.9))
    limb(v, "bark", (x + 2.5, G, z + 2.5), (x + 2.5, G + 3.5, z + 2.5), 0.09)
    v.ball("sun_gold", x + 2.5, G + 3.5, z + 2.5, 0.2)
    for a in (-0.3, 5.3):
        for b in (-0.3, 5.3):
            limb(v, "hemp_rope", (x + 2.5 + (a - 2.5) * 0.65, G + 1, z + 2.5 + (b - 2.5) * 0.65), (x + a * 1.1 - 0.25, G + 0.05, z + b * 1.1 - 0.25), 0.05)


def camp():
    """Where an army of the sun slept: three tents, spears in a rack, bales of cloth, a small tower to throw from. 24 x 24 m."""
    v = Vox(24, 13, 24)
    ground(v, 0, 0, 24, 24, 12)
    v.where("dirt", lambda X, Y, Z: (Y >= G - 0.125) & (Y < G) & (np.hypot(X - 12, Z - 11) < 7.5))
    tent(v, 3, 15, 1), tent(v, 10, 17, 2), tent(v, 17, 14, 3)
    tower(v, 17, 3, 4)
    for x in (4, 7):
        limb(v, "bark", (x, G, 7), (x, G + 1.6, 7), 0.09)
    limb(v, "bark", (3.8, G + 1.4, 7), (7.2, G + 1.4, 7), 0.07)
    for k in range(5):
        limb(v, "lib_wood_dark", (4.4 + k * 0.55, G, 6.4), (4.4 + k * 0.55, G + 2.6, 7.2), 0.045), v.box("sun_gold", 4.34 + k * 0.55, G + 2.5, 7.1, 4.46 + k * 0.55, G + 2.9, 7.25)
    for x, y, z in ((9, 0, 14), (9, 1, 14), (10, 0, 14), (15, 0, 16)):
        bale(v, x, G + y, z)
    for a in np.arange(0, 6.28, 0.7):
        v.ball("inca_dark", 12 + np.cos(a) * 0.9, G + 0.1, 10 + np.sin(a) * 0.9, 0.24)
    v.box("lib_ember", 11.6, G + 0.05, 9.6, 12.4, G + 0.25, 10.4)
    ferns(v, 26, 16, lambda x, z: 1.5 < x < 22.5 and 1.5 < z < 22.5)
    return v


def tower(v, x, z, h):
    """Four metres square, h high, steps up its back: who stands on it throws down."""
    fit(v, x, G, z, x + 4, G + h, z + 4, seed=int(x + z))
    for q in (0, 3.5):
        v.box("inca_stone", x + q, G + h, z, x + q + 0.5, G + h + 0.7, z + 4)
    v.box("inca_stone", x, G + h, z, x + 4, G + h + 0.7, z + 0.5)
    for a in (1, 2.5):
        v.box(None, x + a, G + h + 0.35, z, x + a + 0.6, G + h + 1, z + 0.5)
    steps(v, x + 1, x + 3, z + 4 + h, G, h, -1)


def watch():
    """Two towers with a bridge between them over the road. 26 x 12 m."""
    v = Vox(26, 15, 13)
    ground(v, 0, 0, 26, 13, 14)
    tower(v, 1, 1, 5), tower(v, 21, 1, 5)
    v.box(None, 4.5, G + 5, 1.5, 5, G + 6, 4.4), v.box(None, 21, G + 5, 1.5, 21.5, G + 6, 4.4)
    b = Vox(3, 9, 18)
    bridge(b, 0.5, 1, 17, 5.05, 1.0, 2, holes=(9, 20))
    v.put(b, 4, G, 1.5, 1)
    boulders(v, 14, 6, lambda x, z: x < 6 or x > 20)
    v.grow(("inca_stone",), "oak_moss", 0.12, 5, 1.6)
    ferns(v, 12, 5, lambda x, z: x < 6 or x > 20)
    return v


def hitching():
    """The post one ties the sun to: a platform in steps, a stone finger on it. 11 x 11 m."""
    v = Vox(11, 11, 11)
    ground(v, 0, 0, 11, 11, 16)
    for k in range(3):
        fit(v, 1 + k, G + k * 0.8, 1 + k, 10 - k, G + k * 0.8 + 0.8, 10 - k, seed=40 + k)
    for k in range(6):
        v.box(None, 4.5, G + 0.4 * (k + 1), 0.9 + k * 0.45, 6.5, G + 2.4, 1.36 + k * 0.45)
    v.box("inca_dark", 4.3, G + 2.4, 5, 6.7, G + 2.8, 7.4).box("inca_dark", 5.1, G + 2.8, 5.8, 5.9, G + 4.4, 6.6).box("sun_gold", 5.0, G + 4.0, 5.7, 6.0, G + 4.12, 6.7)
    v.grow(("inca_stone",), "oak_moss", 0.18, 5, 1.6)
    ferns(v, 14, 5, lambda x, z: 1 < x < 10 and 1 < z < 10)
    return v


def kings():
    """Three of the old kings on their seats, looking east. 6 x 11 m."""
    v = Vox(6, 8, 11)
    ground(v, 0, 0, 6, 11, 17)
    fit(v, 1, G, 1, 4.4, G + 1, 10, seed=50), fit(v, 1, G + 1, 1, 1.8, G + 3.6, 10, seed=51)
    for k in range(3):
        v.box("inca_dark", 1.9, G + 1, 1.8 + k * 2.8, 3.3, G + 1.5, 3.4 + k * 2.8)
        mummy(v, 2.1, G + 1.5, 2.1 + k * 2.8, 0, k + 3)
        v.where("sun_gold", lambda X, Y, Z, k=k: (np.hypot(Y - G - 2.75, Z - 2.6 - k * 2.8) < 0.42) & (X > 1.76) & (X < 1.88))
    v.grow(("inca_stone",), "oak_moss", 0.2, 5, 1.6)
    ferns(v, 8, 5, lambda x, z: 0.8 < x < 5 and 0.8 < z < 10)
    return v


def cairn():
    """Every traveller lays a stone on it, and a thread of wool. 4 x 4 m."""
    v = Vox(4, 7, 4)
    ground(v, 0, 0, 4, 4, 18)
    r = np.random.default_rng(3)
    for _ in range(50):
        q = r.uniform(0, 1)
        a, s = r.uniform(0, 6.28), r.uniform(0.2, 0.4)
        v.ball("rock" if r.random() < 0.6 else "inca_dark", 2 + np.cos(a) * 1.2 * (1 - q), G + q * 1.8, 2 + np.sin(a) * 1.2 * (1 - q), s, s * 0.7, s)
    limb(v, "bark", (2, G + 1.5, 2), (2.1, G + 3.4, 2), 0.06)
    for k in range(3):
        v.box(("qompi_red", "qompi_gold", "cloth_white")[k], 2.1, G + 2.4 + k * 0.32, 1.97, 3.1 - k * 0.15, G + 2.62 + k * 0.32, 2.03)
    return v


SITES = {
    "i_gate": gate, "i_fall": waterfall, "i_fall_open": lambda: waterfall(True), "i_mine": mine, "i_mine_open": lambda: mine(True), "i_huaca": huaca, "i_huaca_open": lambda: huaca(True),
    "i_terraces": terraces, "i_tambo": tambo, "i_camp": camp, "i_watch": watch, "i_hitching": hitching, "i_kings": kings, "i_cairn": cairn,
}


# ---------------------------------------------------------------- the halls below
def niche():
    """A wall of niches like doors, one of the old sitting in the great one."""
    v = Vox(3, 3, 1)
    fit(v, 0, 0, 0, 3, 3, 1, seed=61)
    v.where(None, lambda X, Y, Z: (abs(X - 1.5) < 0.62 * (1 - 0.1 * Y)) & (Y > 0.4) & (Y < 2.4) & (Z > 0.12))
    for x in (0.42, 2.58):
        v.where(None, lambda X, Y, Z, x=x: (abs(X - x) < 0.25 * (1 - 0.1 * (Y - 1))) & (Y > 1.1) & (Y < 1.9) & (Z > 0.5))
        v.cyl("terracotta", x, 0.8, 0.1, 1.12, 1.35, 0.16).cyl("terracotta", x, 0.8, 0.16, 1.35, 1.55, 0.06)
    mummy(v, 1.0, 0.42, 0.05, 1, 2)
    return v


def arch():
    v = Vox(5, 5, 1)
    fit(v, 1, 0, 0, 4, 4.6, 1, seed=62)
    v.where(None, lambda X, Y, Z: (abs(X - 2.5) < 1.42) & (Y < 3.55))
    v.box("inca_dark", 1, 3.5, 0, 4, 3.95, 1)
    disc(v, 2.5, 4.1, 0.9, 0.42, 0, False, 0.1)
    return v


def tomb():
    """A bundle of cloth as big as a man, on a step, gold on its face."""
    v = Vox(2, 2, 3)
    fit(v, 0.2, 0, 0.3, 1.8, 0.45, 2.7, seed=63)
    v.ball("qompi_red", 1, 0.8, 1.5, 0.55, 0.45, 1.05)
    for z in (0.8, 1.2, 1.8, 2.2):
        v.where("qompi_gold" if z in (0.8, 2.2) else "bone_wood", lambda X, Y, Z, z=z: (abs(Z - z) < 0.05) & (v.a == ids()["qompi_red"]))
    v.box("sun_gold", 0.7, 0.95, 0.42, 1.3, 1.35, 0.6).box("inca_dark", 0.82, 1.15, 0.38, 0.92, 1.22, 0.44).box("inca_dark", 1.08, 1.15, 0.38, 1.18, 1.22, 0.44)
    return v


def brazier(on):
    v = Vox(1, 2, 1)
    for k in range(4):
        v.box("inca_stone" if k % 2 == 0 else "inca_dark", 0.08 + k * 0.07, k * 0.2, 0.08 + k * 0.07, 0.92 - k * 0.07, k * 0.2 + 0.2, 0.92 - k * 0.07)
    v.cyl("sun_gold", 0.5, 0.5, 0.2, 0.8, 1.12, 0.46).cyl("inca_dark", 0.5, 0.5, 0.38, 1.06, 1.12)
    if on:
        v.cyl("lib_ember", 0.5, 0.5, 0.36, 1.08, 1.2).cyl("lib_flame", 0.5, 0.5, 0.28, 1.2, 1.55, 0.16).cyl("lib_flame", 0.53, 0.5, 0.14, 1.55, 1.9, 0.03)
    return v


def lamp():
    """A small sun of gold, a flame before it."""
    v = Vox(1, 1, 1)
    v.where("sun_gold", lambda X, Y, Z: (np.hypot(X - 0.5, Y - 0.5) < 0.36 + 0.08 * (np.cos(np.arctan2(Y - 0.5, X - 0.5) * 12) > 0)) & (Z < 0.07))
    v.cyl("bronze", 0.5, 0.3, 0.08, 0.12, 0.22, 0.26).cyl("lib_flame", 0.5, 0.3, 0.23, 0.22, 0.85, 0.06)
    return v


def ring():
    v = Vox(3, 2, 3)
    v.where("sun_gold", lambda X, Y, Z: (abs(np.hypot(X - 1.5, Z - 1.5) - 1.05) < 0.14) & (Y > 0.42) & (Y < 0.55))
    for k in range(8):
        a = k * np.pi / 4
        x, z = 1.5 + np.cos(a) * 1.05, 1.5 + np.sin(a) * 1.05
        v.cyl("bronze", x, z, 0.12, 0.5, 0.64, 0.2).cyl("lib_flame", x, z, 0.18, 0.64, 1.15, 0.05)
    for a in (0.4, 1.97, 3.54, 5.11):
        limb(v, "hemp_rope", (1.5 + np.cos(a), 0.52, 1.5 + np.sin(a)), (1.5, 2, 1.5), 0.04)
    return v


def idol():
    """A guardian of one stone, a sceptre in each hand, tears down its cheeks."""
    v = Vox(1, 4, 1)
    v.box("inca_dark", 0.05, 0, 0.05, 0.95, 0.4, 0.95).box("inca_stone", 0.2, 0.4, 0.25, 0.8, 2.2, 0.75).box("inca_stone", 0.12, 2.2, 0.18, 0.88, 3.1, 0.82).box("inca_dark", 0.08, 3.1, 0.14, 0.92, 3.35, 0.86)
    for q in (0.3, 0.6):
        v.box("sun_gold", q, 2.65, 0.8, q + 0.12, 2.78, 0.86).box("inca_dark", q + 0.03, 2.35, 0.8, q + 0.08, 2.65, 0.85)
    v.box("inca_dark", 0.35, 2.3, 0.8, 0.65, 2.36, 0.85)
    for x in (0.12, 0.8):
        v.box("bronze", x, 0.9, 0.72, x + 0.09, 2.1, 0.82)
    for k in range(4):
        v.box("inca_dark", 0.2, 0.6 + k * 0.4, 0.74, 0.8, 0.66 + k * 0.4, 0.78)
    return v


def urns():
    v = Vox(2, 1, 1)
    for x, z, s in ((0.4, 0.45, 1), (1.05, 0.55, 0.75), (1.55, 0.4, 0.95)):
        v.cyl("terracotta", x, z, 0.08 * s, 0, 0.45 * s, 0.33 * s).cyl("terracotta", x, z, 0.33 * s, 0.45 * s, 0.7 * s, 0.1 * s).cyl("terracotta", x, z, 0.1 * s, 0.7 * s, 0.95 * s, 0.17 * s).cyl("cloth_white", x, z, 0.35 * s, 0.4 * s, 0.47 * s)
    return v


def debris():
    v = Vox(2, 1, 2)
    r = np.random.default_rng(12)
    for _ in range(9):
        x, z, s = r.uniform(0.2, 1.6), r.uniform(0.2, 1.6), r.uniform(0.2, 0.45)
        v.box(("inca_stone", "inca_dark")[r.integers(2)], x, 0, z, x + s, s * 0.8, z + s * 1.2)
    v.ball("bone_wood", 1, 0.5, 1.1, 0.17), v.box("sun_gold", 0.4, 0.3, 1.4, 0.6, 0.36, 1.6)
    return v


def pillar():
    v = Vox(1, 5, 1)
    fit(v, 0.1, 0, 0.1, 0.9, 5, 0.9, seed=64)
    for y in (1.4, 3.4):
        v.box("sun_gold", 0.06, y, 0.06, 0.94, y + 0.18, 0.94)
    return v


def tablet(n):
    """A quipu on a post: cords with knots, so many."""
    v = Vox(1, 2, 1)
    v.box("inca_stone", 0.1, 0, 0.35, 0.9, 0.25, 0.75)
    for x in (0.14, 0.86):
        limb(v, "bark", (x, 0.2, 0.5), (x, 1.75, 0.5), 0.05)
    limb(v, "hemp_rope", (0.1, 1.65, 0.5), (0.9, 1.65, 0.5), 0.05)
    mats = ("qompi_red", "qompi_gold", "cloth_white", "woad", "qompi_red")
    for k in range(5):
        x = 0.24 + k * 0.13
        limb(v, mats[k], (x, 1.62, 0.52), (x, 0.55 + 0.08 * (k % 2), 0.55), 0.03)
    for k in range(n):  # the knots that count
        v.ball("sun_gold", 0.5, 1.4 - k * 0.24, 0.55, 0.085)
    return v


def condor():
    """The Condor, wings half open, who carries the dead over: he waits for his ears of golden corn."""
    v = Vox(2, 3, 2)
    fit(v, 0.3, 0, 0.3, 1.7, 0.5, 1.7, seed=65)
    v.ball("inca_dark", 1, 1.2, 0.95, 0.38, 0.62, 0.42)
    for q in (-1, 1):
        for k in range(5):
            limb(v, "inca_dark", (1 + q * 0.3, 1.6 - k * 0.06, 0.8), (1 + q * (0.85 - k * 0.05), 1.7 - k * 0.27, 0.7 - 0.02 * k), 0.09, 0.05)
        limb(v, "bronze", (1 + q * 0.18, 0.75, 1.05), (1 + q * 0.2, 0.52, 1.2), 0.07)
    v.where("cloth_white", lambda X, Y, Z: (abs(np.hypot(X - 1, Z - 0.98) - 0.22) < 0.09) & (abs(Y - 1.75) < 0.1))
    limb(v, "terracotta", (1, 1.75, 0.98), (1, 2.05, 1.08), 0.13), v.ball("terracotta", 1, 2.15, 1.12, 0.17, 0.16, 0.2), v.box("terracotta", 0.96, 2.28, 0.95, 1.04, 2.42, 1.25)
    limb(v, "sun_gold", (1, 2.12, 1.28), (1, 2.02, 1.5), 0.07, 0.03)
    for q in (0.86, 1.1):
        v.box("lib_flame", q, 2.18, 1.22, q + 0.05, 2.24, 1.28)
    v.cyl("sun_gold", 1, 1.55, 0.16, 0.5, 0.62, 0.3)
    return v


def corn():
    """An ear of maize, in gold."""
    v = Vox(1, 1, 1)
    v.ball("sun_gold", 0.5, 0.52, 0.5, 0.13, 0.3, 0.13)
    v.where("lib_flame", lambda X, Y, Z: (v.a == ids()["sun_gold"]) & ((np.floor(Y * 16) + np.floor(X * 16) + np.floor(Z * 16)) % 3 == 0))
    for q in (-1, 1):
        limb(v, "silver", (0.5, 0.2, 0.5), (0.5 + q * 0.22, 0.62, 0.5), 0.05, 0.03)
    return v


# ---------------------------------------------------------------- what players grow and set down
def nuts(stage):
    """1 to 4: a low bush with yellow flowers, and at last pods at its foot (5: the wild one)."""
    v = Vox(1, 1, 1)
    r = np.random.default_rng(stage + 20)
    n, high = ((3, 0.15), (6, 0.28), (9, 0.4), (10, 0.45), (11, 0.5))[stage - 1]
    for _ in range(n):
        a, q = r.uniform(0, 6.28), r.uniform(0.08, 0.34)
        x, z, h = 0.5 + np.cos(a) * q, 0.5 + np.sin(a) * q, high * r.uniform(0.7, 1)
        limb(v, "lib_leaf", (0.5 + (x - 0.5) * 0.3, 0, 0.5 + (z - 0.5) * 0.3), (x, h, z), 0.03)
        v.ball("lib_leaf_light" if r.random() < 0.5 else "lib_leaf", x, h, z, 0.11, 0.06, 0.11)
        if stage == 3 and r.random() < 0.6:
            v.ball("qompi_gold", x, h + 0.07, z, 0.05)
    if stage >= 4:
        for k in range(6):
            a = k * 1.05 + 0.3
            x, z = 0.5 + np.cos(a) * 0.36, 0.5 + np.sin(a) * 0.36
            v.ball("hemp_rope", x, 0.08, z, 0.09, 0.08, 0.06), v.ball("hemp_rope", x + 0.07, 0.09, z + 0.03, 0.06)
    return v


def seam():
    """Rock with veins of silver, one block."""
    v = Vox(1, 1, 1)
    v.box("rock", 0, 0, 0, 1, 1, 1)
    r = np.random.default_rng(4)
    for _ in range(9):
        p = r.uniform(0, 1, 3)
        p[r.integers(3)] = r.integers(2)
        q = p + r.normal(0, 0.3, 3)
        limb(v, "silver", p, q, 0.07, 0.04)
    return v


def javelin():
    """In flight, its point ahead."""
    v = Vox(22, 3, 3, 1)
    v.a[0:22, 1, 1] = ids()["bark"]
    v.a[18:22, 1, :] = v.a[18:21, :, 1] = ids()["sun_gold"]
    v.a[21, :, 0] = v.a[21, :, 2] = 0
    v.a[15:17, :, :] = ids()["qompi_red"]
    return v


def dais():
    """A corner of the halls, two metres high, a step before it: who stands there throws down. 3 x 3 m."""
    v = Vox(3, 2, 3)
    fit(v, 0, 0, 0, 3, 2, 3, seed=70)
    v.box("inca_dark", 0, 1.9, 0, 3, 2, 3).box("sun_gold", 0, 1.8, 0, 3, 1.9, 3).box("inca_stone", 0.1, 1.8, 0.1, 2.9, 2, 2.9)
    v.box(None, 1, 1, 2, 3, 2, 3)
    return v


def bolt():
    v = Vox(1, 1, 1)
    bale(v, 0, 0, 0)
    return v


PARTS = {
    "i_niche": niche, "i_arch": arch, "i_tomb": tomb, "i_brazier": lambda: brazier(False), "i_brazier_on": lambda: brazier(True), "i_sunlamp": lamp, "i_sunring": ring, "i_guardian": idol, "i_urns": urns, "i_rubble_debris": debris,
    "i_sunpillar": pillar, "i_condor": condor, "i_corn": corn, "i_dais": dais, "p_javelin": javelin, **{f"i_quipu{n}": lambda n=n: tablet(n) for n in (1, 2, 3, 4)},
    **{f"b_nuts{n}": lambda n=n: nuts(n) for n in (1, 2, 3, 4)}, "b_wild_nuts": lambda: nuts(5), "b_silver_ore": seam, "i_qompi": bolt,
}

if __name__ == "__main__":
    want = sys.argv[1:]
    for name, make in SITES.items():
        if not want or name in want:
            make().save_site(name, "a site of the mountains, made in sources/lands/inca.py", DEEP)
    from rome import spiral as winding
    for name, make in {**PARTS, **{f"i_spiral{w}_{k}": lambda w=w, k=k: winding(w, k, "inca_stone") for w in (3, 5) for k in range(4)}}.items():
        if not want or name in want:
            make().save(name, "a piece of the mountains, made in sources/lands/inca.py")
