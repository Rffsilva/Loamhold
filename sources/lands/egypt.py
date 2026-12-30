"""What stands in the desert: the face in the dune, temples, tombs, oases, and the pieces of the halls below.
Run: python3 sources/lands/egypt.py [names]    (see rome.py, celt.py and inca.py: the same way of building, the same sizes of pieces)"""
import sys
import numpy as np
from vox import Vox, ids
from celt import DEEP, limb

G = DEEP
S, D = "egypt_stone", "egypt_dark"


def sand(v, seed=1, dunes=(), keep=None):
    """Sand for a site, and dunes on it: (x, z, wide in x, wide in z, high)."""
    sx, _, sz = [k / 16 for k in v.a.shape]
    v.box("sand", 0, 0, 0, sx, G, sz)
    for x, z, a, b, h in dunes:
        v.where("sand", lambda X, Y, Z: (Y >= G) & (Y < G + h * np.clip(1.15 * np.exp(-(((X - x) / a) ** 2 + ((Z - z) / b) ** 2)) - 0.15, 0, 1)) & (np.minimum(np.minimum(X, sx - X), np.minimum(Z, sz - Z)) > 0.3), over=False)


def slope(v, m, x0, z0, x1, z1, h, lean=0.12, y0=G):
    """A wall that leans in on all sides, a round moulding and a hollow cornice on top."""
    v.where(m, lambda X, Y, Z: (Y >= y0) & (Y < y0 + h) & (X > x0 + (Y - y0) * lean) & (X < x1 - (Y - y0) * lean) & (Z > z0 + (Y - y0) * lean) & (Z < z1 - (Y - y0) * lean))
    k = h * lean
    v.box("sun_gold", x0 + k - 0.06, y0 + h, z0 + k - 0.06, x1 - k + 0.06, y0 + h + 0.125, z1 - k + 0.06)
    for i in range(5):
        o = 0.02 + 0.012 * i * i
        v.box(m if i % 2 else "woad", x0 + k - o, y0 + h + 0.125 + i * 0.1, z0 + k - o, x1 - k + o, y0 + h + 0.225 + i * 0.1, z1 - k + o)
    v.box("travertine", x0 + k + 0.2, y0 + h + 0.4, z0 + k + 0.2, x1 - k - 0.2, y0 + h + 0.65, z1 - k - 0.2)


SIGNS = {  # small pictures, 5 wide and 7 high, seen from the front
    "eye": ("00000", "01110", "10101", "01110", "00100", "00110", "00000"), "ankh": ("01110", "01010", "01110", "00100", "11111", "00100", "00100"),
    "bird": ("01100", "11100", "01110", "01111", "00110", "00100", "01100"), "water": ("00000", "10101", "01010", "00000", "10101", "01010", "00000"),
    "reed": ("00110", "01110", "01100", "00100", "00100", "00100", "00100"), "sun": ("00000", "01110", "11111", "11011", "11111", "01110", "00000"),
    "man": ("01100", "01100", "11110", "01101", "01100", "11110", "10010"), "leg": ("01100", "01100", "01100", "01100", "01110", "01111", "00000"),
}


def signs(v, x, y, z, rows, cols, seed, axis="x", mats=("woad", "terracotta", D), px=0.0625):
    """Carved and painted writing on a wall whose face is at z (axis x) or at x (axis z)."""
    r = np.random.default_rng(seed)
    names = list(SIGNS)
    for i in range(cols):
        for j in range(rows):
            m, sign = mats[r.integers(len(mats))], SIGNS[names[r.integers(len(names))]]
            for a, row in enumerate(sign):
                for b, on in enumerate(row):
                    if on == "1":
                        u, w = x + i * 0.44 + b * px, y - j * 0.56 - a * px
                        if axis == "x":
                            v.box(m, u, w - px, z - px, u + px, w, z + px)
                        else:
                            v.box(m, z - px, w - px, u, z + px, w, u + px)


def column(v, x, z, h, y0=G, r=0.62, broken=False):
    """A bundle of papyrus in stone, painted, its flower open under the roof."""
    v.cyl(D, x, z, r * 1.25, y0, y0 + 0.3)
    v.cyl(S, x, z, r, y0 + 0.3, y0 + h - (1.2 if not broken else 0), r * 0.86)
    v.where("lib_leaf", lambda X, Y, Z: (Y >= y0 + 0.3) & (Y < y0 + 0.9 - 0.5 * abs(np.sin(np.arctan2(Z - z, X - x) * 4))) & (np.hypot(X - x, Z - z) < r * 1.03) & (np.hypot(X - x, Z - z) > r * 0.85))
    for y, m in ((0.55, "woad"), (0.6, "terracotta"), (0.65, "sun_gold")):
        if not broken:
            v.cyl(m, x, z, r * 0.93, y0 + h * y, y0 + h * y + 0.13)
    if not broken:
        v.cyl("lib_leaf", x, z, r * 0.8, y0 + h - 1.2, y0 + h - 0.35, r * 1.5).cyl("sun_gold", x, z, r * 1.5, y0 + h - 0.35, y0 + h - 0.25).box(S, x - r, y0 + h - 0.25, z - r, x + r, y0 + h, z + r)


def palm(v, x, z, h, seed=1, y0=G):
    r = np.random.default_rng(seed)
    a = r.uniform(0, 6.28)
    top = (x + np.cos(a) * h * 0.18, y0 + h, z + np.sin(a) * h * 0.18)
    n = int(h * 2)
    for k in range(n):
        t0, t1 = k / n, (k + 1) / n
        p = lambda t: (x + (top[0] - x) * t * t, y0 - 0.5 + (h + 0.5) * t, z + (top[2] - z) * t * t)
        limb(v, "bark", p(t0), p(t1), 0.2, 0.14)
    for k in range(9):
        b, long = k * 0.7 + r.uniform(0, 0.3), r.uniform(1.6, 2.2)
        last = top
        for t in np.linspace(0.12, 1, 8):
            q = (top[0] + np.cos(b) * long * t, top[1] + 0.9 * np.sin(t * 2.6) - 0.9 * t * t, top[2] + np.sin(b) * long * t)
            limb(v, "lib_leaf" if k % 2 else "lib_leaf_light", last, q, 0.17 * (1.2 - t), 0.13 * (1.15 - t))
            for s in (-1, 1):
                e = (q[0] - np.sin(b) * s * 0.42 * (1.2 - t), q[1] - 0.2, q[2] + np.cos(b) * s * 0.42 * (1.2 - t))
                limb(v, "lib_leaf", q, e, 0.07, 0.04)
            last = q
    for k in range(5):
        v.ball("terracotta", top[0] + 0.24 * np.cos(k * 1.3), top[1] - 0.25, top[2] + 0.24 * np.sin(k * 1.3), 0.13)


def cane(v, x, z, r, n=4, y0=G):
    """Sugar cane, for the look of it: stalks one walks through (the ones to cut are blocks)."""
    for _ in range(n):
        a, q = r.uniform(0, 6.28), r.uniform(0, 0.4)
        px, pz, h = x + np.cos(a) * q, z + np.sin(a) * q, r.uniform(1.4, 2.4)
        limb(v, "fern", (px, y0 - 0.1, pz), (px + 0.1 * np.cos(a), y0 + h, pz + 0.1 * np.sin(a)), 0.04)
        for k in range(3):
            limb(v, "fern_tip", (px, y0 + h * (0.5 + k * 0.2), pz), (px + 0.4 * np.cos(a + k * 2), y0 + h * (0.5 + k * 0.2) + 0.25, pz + 0.4 * np.sin(a + k * 2)), 0.035)


def jackal(v, x, y, z, s=1.0, turn=0):
    """Anubis lying on his shrine, watching. Looks along -z. 1 x 1.3 x 2.4 m at s = 1."""
    m = Vox(1, 2, 3)
    B = "inca_dark"
    m.box(B, 0.22, 0, 0.7, 0.78, 0.42, 2.3).box(B, 0.3, 0.3, 0.55, 0.7, 0.95, 1.0).box(B, 0.3, 0.85, 0.4, 0.7, 1.2, 0.85).box(B, 0.38, 0.86, 0.05, 0.62, 1.03, 0.45)
    for q in (0.3, 0.58):
        m.box(B, q, 1.2, 0.62, q + 0.12, 1.6, 0.74)
        m.box("sun_gold", q + 0.02, 1.2, 0.6, q + 0.1, 1.5, 0.63)
        m.box("sun_gold", q + 0.02, 1.05, 0.385, q + 0.1, 1.1, 0.42)
    for q in (0.2, 0.62):
        m.box(B, q, 0, 0.1, q + 0.18, 0.16, 0.9)
    m.box("sun_gold", 0.28, 0.62, 0.53, 0.72, 0.76, 1.02).box("woad", 0.27, 0.66, 0.52, 0.73, 0.71, 1.03).box(B, 0.44, 0, 2.2, 0.56, 0.3, 2.9)
    v.put(m, x, y, z, turn)


def sphinx(v, x, z, turn=0):
    m = Vox(2, 4, 4)
    m.box(D, 0.1, 0, 0.1, 1.9, 0.7, 3.9)
    m.box(S, 0.5, 0.7, 1.1, 1.5, 1.5, 3.7).ball(S, 1, 1.2, 3.2, 0.62, 0.55, 0.55)
    for q in (0.42, 1.22):
        m.box(S, q, 0.7, 0.2, q + 0.36, 1.0, 1.6)
    head(m, 1, 2.05, 1.2, 0.55)
    v.put(m, x, G, z, turn)


def head(v, cx, cy, z, s, mouth=False, paint=True):
    """A king's head in his striped cloth, looks along -z. s: half as wide as the face, z: where the face is."""
    f = lambda a: a * s
    v.where(S, lambda X, Y, Z: (abs(X - cx) < f(1.55) - 0.28 * np.clip(Y - cy, 0, 9)) & (Y > cy - f(1.9)) & (Y < cy + f(1.15)) & (Z > z + f(0.35)) & (Z < z + f(1.7)))  # the cloth
    v.where(S, lambda X, Y, Z: (abs(X - cx) < f(1.2)) & (Y >= cy + f(1.0)) & (Y < cy + f(1.35)) & (Z > z + f(0.3)) & (Z < z + f(1.5)))
    if paint:
        v.where("woad", lambda X, Y, Z: (v.a == ids()[S]) & (Z < z + f(1.7)) & (Y > cy - f(1.9)) & (Y < cy + f(1.35)) & (np.floor((Y - cy + 50) / f(0.17)) % 2 == 0) & (Z > z + f(0.3)) & ((abs(X - cx) > f(0.95)) | (Y > cy + f(1.02))))
    v.where(S, lambda X, Y, Z: (((X - cx) / f(1.0)) ** 2 + ((Y - cy) / f(1.25)) ** 2 < 1) & (Z > z + 0.12 * ((X - cx) / f(1)) ** 2 * s * 3) & (Z < z + f(1.0)))  # the face
    v.box("sun_gold", cx - f(1.02), cy + f(0.85), z + f(0.05), cx + f(1.02), cy + f(1.05), z + f(0.6))
    for q in (-1, 1):
        a, b = sorted((cx + q * f(0.2), cx + q * f(0.72)))
        v.box("marble", a, cy + f(0.24), z - f(0.03), b, cy + f(0.48), z + f(0.3)).box("inca_dark", (a + b) / 2 - f(0.12), cy + f(0.24), z - f(0.06), (a + b) / 2 + f(0.12), cy + f(0.48), z + f(0.3))
        v.box("inca_dark", a - (f(0.2) if q < 0 else 0), cy + f(0.48), z - f(0.05), b + (f(0.2) if q > 0 else 0), cy + f(0.56), z + f(0.35)).box("woad", a, cy + f(0.62), z - f(0.03), b, cy + f(0.72), z + f(0.3))
        a, b = sorted((cx + q * f(0.98), cx + q * f(1.2)))
        v.box(S, a, cy - f(0.15), z + f(0.25), b, cy + f(0.42), z + f(0.5))
    v.where(S, lambda X, Y, Z: (abs(X - cx) < f(0.1) + (cy + f(0.45) - Y) * 0.17) & (Y > cy - f(0.18)) & (Y < cy + f(0.5)) & (Z > z - f(0.12) - (cy + f(0.45) - Y) * 0.2) & (Z < z + f(0.3)))  # nose
    if not mouth:
        v.box("terracotta", cx - f(0.36), cy - f(0.55), z - f(0.04), cx + f(0.36), cy - f(0.38), z + f(0.4)).box("sun_gold", cx - f(0.14), cy - f(1.75), z - f(0.05), cx + f(0.14), cy - f(1.05), z + f(0.35))
    # the snake on the brow
    v.box("sun_gold", cx - f(0.09), cy + f(0.95), z - f(0.12), cx + f(0.09), cy + f(1.5), z + f(0.2)).box("terracotta", cx - f(0.16), cy + f(1.25), z - f(0.16), cx + f(0.16), cy + f(1.45), z - f(0.04))


# ---------------------------------------------------------------- the ways in
def face():
    """34 x 34 m: a way between sphinxes, and at its end a king's face as high as a house, buried to the chin in a dune.
    His mouth stands open. One can walk in; the hole is where his throat would be."""
    v = Vox(34, 17, 34)
    sand(v, 1, ((17, 24, 13, 9, 11), (6, 27, 6, 6, 5), (28, 26, 6, 7, 6)))
    v.box(None, 13, G, 0, 21, G + 14, 12)
    head(v, 17, G + 5.8, 12, 5.4, mouth=True)
    v.where(None, lambda X, Y, Z: (Y >= G + 14))
    # the dune lies against one cheek and over the back of the head
    v.where("sand", lambda X, Y, Z: (Y >= G) & (Y < G + 6.5 - abs(X - 27) * 0.75 - abs(Z - 13) * 0.6 + 0.2 * np.sin(X * 2)), over=False)
    v.where("sand", lambda X, Y, Z: (Y >= G) & (Y < G + 3.4 - abs(X - 8) * 0.6 - abs(Z - 11) * 0.55), over=False)
    # the mouth: lips, and the room behind them
    v.where("terracotta", lambda X, Y, Z: (abs(X - 17) < 3.7 - 0.12 * (Y - G)) & (Y >= G) & (Y < G + 4.1 - 0.05 * (X - 17) ** 2) & (Z > 11.5) & (Z < 12.4))
    v.where(None, lambda X, Y, Z: (abs(X - 17) < 2.9) & (Y >= G) & (Y < G + 3.4 - 0.05 * (X - 17) ** 2) & (Z > 11) & (Z < 14.2))
    v.box(S, 12.6, G, 14, 21.4, G + 5.2, 23).box(None, 13.6, G, 14, 20.4, G + 4.4, 22.2)
    v.box(S, 13, G - 0.1875, 10, 21, G, 23)
    for k in range(5):  # teeth
        v.box("marble", 14.75 + k * 0.95, G + 3.05, 12, 15.45 + k * 0.95, G + 3.5, 12.35)
    signs(v, 14.4, G + 3.6, 22.2, 4, 12, 3)
    for x, k in ((13.6, 5), (20.4, 6)):
        signs(v, 14.6, G + 3.4, x, 3, 16, k, "z")
    for x in (13.7, 19.6):
        v.box(D, x, G, 20.9, x + 0.7, G + 0.8, 21.6).cyl("sun_gold", x + 0.35, 21.25, 0.18, G + 0.8, G + 1.0, 0.34).cyl("lib_flame", x + 0.35, 21.25, 0.22, G + 1.0, G + 1.5, 0.04)
    # the way there
    v.box(S, 15, G - 0.125, 0, 19, G, 12)
    for z in (0.6, 5.2):
        sphinx(v, 11.6, z, 0), sphinx(v, 20.4, z, 0)
    v.swap("egypt_stone", D, 0.06, 4, 3)
    r = np.random.default_rng(4)
    for _ in range(14):
        x, z, s = r.uniform(1, 33), r.uniform(1, 10), r.uniform(0.2, 0.5)
        if not 11 < x < 23:
            v.box(S, x, G, z, x + s * 1.4, G + s, z + s)
    return v


def pillar(open=False):
    """A lone pillar in the sand; its shadow lies on a slab. In the open one somebody pushed it aside. 12 x 9 m, the hole 3 x 3."""
    v = Vox(12, 11, 9)
    sand(v, 2, ((2, 7, 2, 2, 0.8),))
    column(v, 2.5, 2.5, 6.6), v.box(S, 1.4, G + 6.6, 1.4, 3.6, G + 7.1, 3.6)
    v.where(D, lambda X, Y, Z: (Y >= G - 0.07) & (Y < G) & (abs(Z - 2.5 - (X - 2.5) * 0.32) < 0.55) & (X > 3) & (X < 11))  # a shadow of darker stone
    v.box(S, 6, G - 0.5, 3, 11, G + 0.125, 8)
    if open:
        v.box(None, 7, G - 1, 4, 10, G + 1, 7)
        v.box(D, 7, G - 1, 4, 10, G - 0.25, 7).box(None, 8, G - 1, 5, 9, G + 1, 6)
        v.box(D, 9.4, G + 0.125, 1.0, 11.8, G + 0.4, 3.4), signs(v, 9.8, G + 0.42, 1.0, 1, 4, 3)
        limb(v, "bark", (10.6, G + 0.2, 4.2), (11.4, G + 2.1, 3.2), 0.07)
    else:
        v.box(D, 6.8, G + 0.125, 3.8, 10.2, G + 0.3, 7.2).box("sun_gold", 8, G + 0.3, 5, 9, G + 0.34, 6).box(D, 8.2, G + 0.3, 5.2, 8.8, G + 0.36, 5.8)
    v.box(S, 4.4, G, 7.2, 5.4, G + 0.6, 8.1)
    return v


def oasis(dry=False):
    """A pool with palms and cane round it. Dry: the palms are dead, and in the bed of the pool a stair goes down. 16 x 16 m, the hole 3 x 3."""
    v = Vox(16, 12, 16)
    sand(v, 3, ((2, 13, 2, 2.4, 1.0), (14, 3, 2.2, 2, 0.9)))
    r = np.random.default_rng(8)
    edge = lambda X, Z: np.hypot((X - 8) / 4.6, (Z - 8) / 3.9) + 0.07 * np.sin(X * 1.7) + 0.05 * np.sin(Z * 2.3)
    if dry:
        v.where("egypt_dark", lambda X, Y, Z: (edge(X, Z) < 1.12) & (Y > G - 0.15) & (Y < G))
        for k in range(26):  # cracks
            x, z, a = r.uniform(4, 12), r.uniform(4.6, 11.4), r.uniform(0, 3.1)
            v.where("barrow_earth", lambda X, Y, Z: (abs((X - x) * np.sin(a) - (Z - z) * np.cos(a)) < 0.05) & (np.hypot(X - x, Z - z) < 0.8) & (Y > G - 0.15) & (Y < G) & (edge(X, Z) < 1.05))
        v.box(S, 6, G - 0.5, 6, 11, G + 0.0625, 11).box(None, 7, G - 1, 7, 10, G + 1, 10)
        for x, z in ((6.1, 6.1), (10.2, 6.1), (6.1, 10.2), (10.2, 10.2)):
            v.box(D, x, G, z, x + 0.7, G + 0.7, z + 0.7).box("sun_gold", x + 0.1, G + 0.7, z + 0.1, x + 0.6, G + 0.76, z + 0.6)
        for x, z, h in ((2.4, 4.4, 3.2), (12.6, 12.4, 2.6), (13.2, 5.8, 3.6)):
            limb(v, "bone_wood_dark", (x, G - 0.4, z), (x + 0.5, G + h, z + 0.2), 0.2, 0.12)
            for k in range(4):
                limb(v, "bone_wood_dark", (x + 0.5, G + h, z + 0.2), (x + 0.5 + 0.8 * np.cos(k * 1.6), G + h - 0.9, z + 0.2 + 0.8 * np.sin(k * 1.6)), 0.05)
        return v
    v.where("moss_ground", lambda X, Y, Z: (edge(X, Z) < 1.45) & (Y > G - 0.125) & (Y < G))
    v.where(None, lambda X, Y, Z: (edge(X, Z) < 1) & (Y > G - 1) & (Y < G))
    v.where("water", lambda X, Y, Z: (edge(X, Z) < 1) & (Y > G - 1) & (Y < G - 0.125))
    for x, z, h, s in ((2.6, 5, 5.4, 1), (4.2, 12.4, 6.2, 2), (13, 11, 5.6, 3), (12.4, 3.6, 4.6, 4)):
        palm(v, x, z, h, s)
    for _ in range(26):
        a = r.uniform(0, 6.28)
        cane(v, 8 + np.cos(a) * 5.1, 8 + np.sin(a) * 4.4, r, 3)
    return v


def cart(open=False):
    """A broken cart that sank to its axle beside a door in the sand. 11 x 10 m, the hole 3 x 3."""
    v = Vox(11, 8, 10)
    sand(v, 4, ((7.5, 8.5, 3.5, 2, 2.2), (1.5, 2, 1.5, 1.5, 0.6)))
    # the door: two leaning posts, a lintel with a winged sun, the shaft behind it
    v.box(S, 5, G - 0.5, 3.4, 10, G + 0.0625, 9.4)
    for x in (5, 9):
        v.box(S, x, G, 4, x + 1, G + 2.6, 9)
    v.box(S, 5, G, 8, 10, G + 2.6, 9).box(S, 4.8, G + 2.6, 3.9, 10.2, G + 3.3, 5.4).box(S, 5, G + 2.6, 5, 10, G + 2.9, 9)
    v.box("sun_gold", 7.2, G + 2.75, 3.85, 7.8, G + 3.2, 3.95)
    for q in (-1, 1):
        for k in range(5):
            a, b = sorted((7.5 + q * (0.3 + k * 0.36), 7.5 + q * (0.66 + k * 0.36)))
            v.box(("woad", "terracotta")[k % 2], a, G + 2.85 + k * 0.03, 3.86, b, G + 3.1, 3.95)
    if open:
        v.box(None, 6, G - 1, 5, 9, G + 2.6, 8), v.box(None, 6, G, 3.8, 9, G + 2.6, 5)
        v.box(D, 4.2, G, 2.2, 4.9, G + 2.3, 3.6)
    else:
        v.box(D, 6, G, 4.4, 9, G + 2.6, 8).box("sun_gold", 7.3, G + 1.1, 4.33, 7.7, G + 1.5, 4.42).box("egypt_stone", 7.46, G, 4.36, 7.54, G + 2.6, 4.41)
    v.where("sand", lambda X, Y, Z: (Y >= G) & (Y < G + 1.4 - abs(X - 10) * 0.7 - abs(Z - 4) * 0.4), over=False)
    # the cart
    for k in range(6):
        limb(v, "lib_wood_dark", (0.9, G + 0.5 + k * 0.05, 2.2 + k * 0.42), (3.4, G + 1.0 + k * 0.05, 2.2 + k * 0.42), 0.13)
    limb(v, "bark", (2.2, G + 0.6, 1.4), (2.2, G + 1.0, 5.4), 0.1), limb(v, "bark", (3.3, G + 1.0, 3.2), (5.0, G + 0.1, 2.4), 0.09)
    for z in (1.4, 5.3):
        c = G + (0.6 if z < 3 else 0.95)
        v.where("bark", lambda X, Y, Z: (abs(np.hypot(X - 2.2, Y - c) - 0.72) < 0.09) & (abs(Z - z) < 0.09) & (Y > G))
        for k in range(6):
            limb(v, "bark", (2.2, c, z), (2.2 + 0.7 * np.cos(k * 1.05), max(G + 0.05, c + 0.7 * np.sin(k * 1.05)), z), 0.045)
    for x, z in ((1.4, 6.6), (2.4, 7.2)):
        v.cyl("terracotta", x, z, 0.14, G, G + 0.4, 0.3).cyl("terracotta", x, z, 0.3, G + 0.4, G + 0.8, 0.12)
    return v


# ---------------------------------------------------------------- lost places
def temple():
    """A gate between two leaning towers, a court with columns, a small dark room for the god. 24 x 30 m."""
    v = Vox(24, 16, 30)
    sand(v, 5, ((21, 27, 4, 5, 3), (2, 18, 2.5, 5, 1.6)))
    v.box(S, 1, G - 0.125, 2, 23, G, 29)
    slope(v, S, 1, 2, 10, 5.6, 9.5, 0.09), slope(v, S, 14, 2, 23, 5.6, 9.5, 0.09)
    v.box(S, 9.4, G + 4.6, 2.6, 14.6, G + 6.4, 5).box("sun_gold", 11.4, G + 5, 2.5, 12.6, G + 6, 2.65)
    for q in (-1, 1):
        a, b = sorted((12 + q * 0.6, 12 + q * 2.5))
        v.box("woad", a, G + 5.3, 2.52, b, G + 5.75, 2.65).box("terracotta", a, G + 5.2, 2.52, b, G + 5.3, 2.65)
    for x, k in ((2.7, 1), (15.7, 2)):
        for j in range(9):
            signs(v, x + (0 if j < 5 else 0.25), G + 8.3 - j * 0.8, 2 + (7.9 - j * 0.8) * 0.09, 1, 12 if j < 5 else 13, k * 20 + j)
    for x in (4, 18.6):  # masts with a flag
        limb(v, "bark", (x, G, 1.6), (x, G + 11.5, 1.9), 0.12), v.box("cloth_red", x + 0.1, G + 10.4, 1.8, x + 1.7, G + 11.2, 1.88)
    for x in (2, 21):
        v.box(S, x, G, 5.4, x + 1, G + 5, 28)
    for z in (8, 11.5, 15):
        for x in (5, 19):
            column(v, x, z, 5.4, broken=(x == 19 and z == 15))
    v.box(S, 3.9, G + 5.4, 7, 6.1, G + 6, 16).box(S, 17.9, G + 5.4, 7, 20.1, G + 6, 12.4)
    v.box(D, 18.4, G, 17, 21, G + 0.9, 18.6)
    slope(v, S, 5, 19, 19, 28, 5.6, 0.05), v.box(None, 6.6, G, 20.4, 17.4, G + 4.6, 26.8), v.box(None, 10.6, G, 18.5, 13.4, G + 3.6, 21)
    signs(v, 7, G + 4.2, 26.8, 6, 22, 9)
    v.box(D, 10.4, G, 24.2, 13.6, G + 0.9, 26), jackal(v, 11.5, G + 0.9, 24.3)
    for x in (7, 16):
        v.cyl("sun_gold", x + 0.5, 22, 0.16, G + 0.7, G + 1.0, 0.36).cyl(D, x + 0.5, 22, 0.3, G, G + 0.7, 0.14).cyl("lib_flame", x + 0.5, 22, 0.24, G + 1.0, G + 1.5, 0.04)
    scrolls(v, 7, G, 25), scrolls(v, 7, G + 1, 25), scrolls(v, 16, G, 25)
    v.ruin(5, G + 4.2, G + 11, 1.3, keep=("bark", "cloth_red"))
    return v


def scrolls(v, x, y, z):
    """A block of rolled papyrus, tied."""
    v.box("papyrus", x + 0.05, y, z + 0.05, x + 0.95, y + 1, z + 0.95)
    for i in range(4):
        for j in range(4):
            cx, cy = x + 0.125 + i * 0.25, y + 0.125 + j * 0.25
            v.where("papyrus", lambda X, Y, Z: (np.hypot(X - cx, Y - cy) < 0.115) & (Z > z) & (Z < z + 1))
            for q in (z, z + 0.9375):
                v.box(D, cx - 0.04, cy - 0.04, q, cx + 0.04, cy + 0.04, q + 0.0625)
    v.box("cloth_red", x, y + 0.45, z + 0.3, x + 1, y + 0.55, z + 0.4).box("cloth_red", x, y + 0.45, z + 0.62, x + 1, y + 0.55, z + 0.72)


def mastaba():
    """A tomb like a bench of stone; its door looks real, and one is. 18 x 13 m."""
    v = Vox(18, 10, 13)
    sand(v, 6, ((16, 10, 2.5, 3, 2.2),))
    slope(v, S, 1, 2.6, 17, 12, 4, 0.14)
    v.box(None, 3.4, G, 5, 9.4, G + 3, 10.4), v.box(None, 5.4, G, 2, 7.4, G + 2.6, 6)
    for x in (12,):  # the false door
        for k in range(4):
            v.box((D, "terracotta", S, "woad")[k], x - 1.3 + k * 0.28, G, 2.6 + k * 0.12, x + 1.3 - k * 0.28, G + 3 - k * 0.3, 3.4)
        v.box("sun_gold", x - 0.2, G + 1.3, 2.9, x + 0.2, G + 1.6, 3.05)
    signs(v, 3.6, G + 2.8, 10.4, 4, 13, 5)
    v.put(tomb(), 6, G, 7.4, 0)
    v.cyl("terracotta", 4, 9.8, 0.2, G, G + 0.6, 0.36).cyl("terracotta", 4, 9.8, 0.36, G + 0.6, G + 1.2, 0.16)
    scrolls(v, 8, G, 9)
    v.ruin(8, G + 3, G + 6, 1.0)
    return v


def pyramid():
    """A small one, its white coat half gone, the point still gold. 20 x 20 m."""
    v = Vox(20, 17, 20)
    sand(v, 7, ((3, 17, 3, 3, 2.4), (17, 4, 3, 2.4, 1.6)))
    for k in range(12):
        v.box(S if k % 3 else D, 1 + k * 0.75, G + k, 1 + k * 0.75, 19 - k * 0.75, G + k + 1, 19 - k * 0.75)
    v.where("travertine", lambda X, Y, Z: (Y >= G + 5.6 + 0.8 * np.sin(X * 1.3) + 0.6 * np.sin(Z * 1.9)) & (np.maximum(abs(X - 10), abs(Z - 10)) < 9 - (Y - G) * 0.75 + 0.75) & (Y < G + 11))
    v.where("sun_gold", lambda X, Y, Z: (Y >= G + 11) & (np.maximum(abs(X - 10), abs(Z - 10)) < (G + 13.2 - Y) * 0.75))
    v.where(None, lambda X, Y, Z: (Y >= G + 11) & (np.maximum(abs(X - 10), abs(Z - 10)) >= (G + 13.2 - Y) * 0.75))
    # a niche at its foot for whoever brings something
    v.box(None, 8.6, G, 0.9, 11.4, G + 2.6, 3).box(D, 8.2, G + 2.6, 0.9, 11.8, G + 3, 2)
    signs(v, 8.8, G + 2.4, 3, 3, 6, 6)
    return v


def obelisk():
    """A needle of one stone, a point of gold; a second one lies broken. 14 x 7 m."""
    v = Vox(14, 14, 7)
    sand(v, 8, ((12, 5, 2, 1.5, 0.8),))
    v.box(D, 1.4, G, 1.9, 4.6, G + 0.7, 5.1)
    v.where(S, lambda X, Y, Z: (Y >= G + 0.7) & (Y < G + 8.6) & (np.maximum(abs(X - 3), abs(Z - 3.5)) < 0.85 - 0.04 * (Y - G)))
    v.where("sun_gold", lambda X, Y, Z: (Y >= G + 8.6) & (np.maximum(abs(X - 3), abs(Z - 3.5)) < (G + 9.7 - Y) * 0.5))
    for j in range(12):
        signs(v, 2.85, G + 8 - j * 0.6, 3.5 - 0.85 + 0.04 * (7.6 - j * 0.6), 1, 1, 40 + j)
    v.box(S, 7, G - 0.2, 2.8, 12, G + 1.1, 4.2).box(D, 6.2, G - 0.2, 2.4, 6.9, G + 0.8, 4.6)
    signs(v, 7.3, G + 0.9, 2.8, 1, 10, 50)
    return v


def colossi():
    """Two kings on their thrones, as they sat when there was a palace behind them. 15 x 9 m."""
    v = Vox(15, 14, 9)
    sand(v, 9, ((13, 7, 2, 2, 1.2),))
    for x, whole in ((4, True), (11, False)):
        v.box(D, x - 2, G, 1.4, x + 2, G + 1, 7.6).box(S, x - 1.7, G + 1, 4.4, x + 1.7, G + 3.6, 7.2).box(S, x - 1.7, G + 3.6, 6.4, x + 1.7, G + 5.4, 7.2)
        for q in (-1, 1):
            a, b = sorted((x + q * 0.25, x + q * 1.15))
            v.box(S, a, G + 1, 2.4, b, G + 3.6, 3.5).box(S, a, G + 3, 2.4, b, G + 4, 6).box(S, a, G + 1, 1.6, b, G + 1.4, 2.8)
            a, b = sorted((x + q * 1.2, x + q * 1.8))
            v.box(S, a, G + 4, 4.6, b, G + 6.6, 5.5).box(S, a, G + 3.9, 2.8, b, G + 4.4, 5)
        v.box(S, x - 1.25, G + 3.6, 4.6, x + 1.25, G + 7, 6.2).box("sun_gold", x - 1, G + 6.3, 4.5, x + 1, G + 6.7, 6.2).box("woad", x - 0.9, G + 6.05, 4.52, x + 0.9, G + 6.3, 6)
        signs(v, x - 1.6, G + 0.85, 1.4, 1, 7, x)
        if whole:
            head(v, x, G + 8.2, 4.3, 0.95)
    m = Vox(4, 4, 3)
    head(m, 2, 2, 0.4, 0.95)
    v.put(m, 7, G - 1.3, 0.3)
    return v


def embalmers():
    """Where the dead were made ready: linen under an awning, jars, rolls of papyrus. 22 x 18 m."""
    v = Vox(22, 9, 18)
    sand(v, 10, ((20, 15, 3, 3, 1.6),))
    for x, z, w, d, m in ((2, 9, 8, 6, "cloth_white"), (12.5, 10, 7, 5.5, "bone_wood")):
        for a in (x, x + w):
            for b in (z, z + d):
                limb(v, "bark", (a, G, b), (a, G + 3, b), 0.09)
        v.where(m, lambda X, Y, Z: (X > x - 0.4) & (X < x + w + 0.4) & (Z > z - 0.4) & (Z < z + d + 0.4) & (abs(Y - G - 3 + 0.35 * np.sin((X - x) / w * np.pi) * np.sin((Z - z) / d * np.pi)) < 0.06))
        v.where("woad", lambda X, Y, Z: (v.a == ids()[m]) & (np.floor(X - x + 20) % 2 == 0))
    v.box(D, 4, G, 11, 8, G + 0.8, 12.4).box("cloth_white", 4.4, G + 0.8, 11.3, 7.6, G + 1.2, 12.1).box("bone_wood", 7.0, G + 0.85, 11.35, 7.5, G + 1.3, 12.05)
    for k in range(4):
        jar(v, 13.4 + k * 0.9, G, 14.6, k)
    for x, y, z in ((16, 0, 11), (17, 0, 11), (16, 1, 11), (18, 0, 12), (3, 0, 13)):
        scrolls(v, x, G + y, z)
    v.box("lib_wood_dark", 9, G, 3, 13, G + 0.12, 4.6), limb(v, "bark", (8.4, G + 0.2, 3), (13.8, G + 0.2, 3), 0.07), limb(v, "bark", (8.4, G + 0.2, 4.6), (13.8, G + 0.2, 4.6), 0.07)
    for a in np.arange(0, 6.28, 0.7):
        v.ball(D, 11 + np.cos(a) * 0.9, G + 0.1, 7 + np.sin(a) * 0.9, 0.24)
    v.box("lib_ember", 10.6, G, 6.6, 11.4, G + 0.22, 7.4)
    return v


def jar(v, x, y, z, k):
    """One of the four jars: a man, a jackal, a hawk and an ape for lids."""
    v.cyl("travertine", x, z, 0.2, y, y + 0.55, 0.3).cyl("sun_gold", x, z, 0.31, y + 0.5, y + 0.57)
    if k == 0:
        v.ball("terracotta", x, y + 0.72, z, 0.18).box("woad", x - 0.2, y + 0.62, z - 0.05, x + 0.2, y + 0.92, z + 0.2)
    elif k == 1:
        v.box("inca_dark", x - 0.13, y + 0.57, z - 0.13, x + 0.13, y + 0.8, z + 0.13).box("inca_dark", x - 0.13, y + 0.8, z, x - 0.05, y + 0.98, z + 0.08).box("inca_dark", x + 0.05, y + 0.8, z, x + 0.13, y + 0.98, z + 0.08).box("inca_dark", x - 0.06, y + 0.6, z - 0.28, x + 0.06, y + 0.7, z)
    elif k == 2:
        v.ball("bone_wood", x, y + 0.73, z, 0.17).box("sun_gold", x - 0.04, y + 0.64, z - 0.24, x + 0.04, y + 0.74, z - 0.1)
    else:
        v.ball("bark", x, y + 0.73, z, 0.18).ball("terracotta", x, y + 0.68, z - 0.13, 0.1)


def saltpan():
    """Where a lake dried up: a crust of salt, broken in plates, heaps that somebody raked together. 16 x 14 m."""
    v = Vox(16, 6, 14)
    sand(v, 11)
    edge = lambda X, Z: np.hypot((X - 8) / 7.2, (Z - 7) / 6.2) + 0.08 * np.sin(X * 1.4) + 0.06 * np.sin(Z * 2.1)
    v.where("salt", lambda X, Y, Z: (edge(X, Z) < 1) & (Y > G - 1) & (Y < G))
    r = np.random.default_rng(6)
    p = [(r.uniform(1, 15), r.uniform(1, 13)) for _ in range(34)]
    X, Z = np.meshgrid((np.arange(256) + 0.5) / 16, (np.arange(224) + 0.5) / 16, indexing="ij")
    d = np.sort(np.stack([np.hypot(X - a, Z - b) for a, b in p]), 0)
    crack = ((d[1] - d[0]) < 0.09) & (edge(X, Z) < 1)
    top = int(G * 16)
    v.a[:, top - 1, :][crack] = ids()["bone_wood"]
    for x, z, s in ((4, 5, 1.0), (9.5, 9.4, 1.3), (11.8, 4.4, 0.9)):
        v.where("salt", lambda X, Y, Z: (Y >= G) & (np.hypot(X - x, Z - z) < s * 1.1 - (Y - G) * 0.8))
    limb(v, "bark", (9, G + 0.2, 7.6), (10.4, G + 1.9, 8.8), 0.05)
    return v


def boat():
    """A boat of papyrus on a sledge, for a journey nobody came back from. 14 x 7 m."""
    v = Vox(14, 9, 7)
    sand(v, 12, ((3, 5.5, 3, 1.4, 0.9),))
    v.where("papyrus", lambda X, Y, Z: (abs(Z - 3.5) < 1.25 * np.sqrt(np.clip(1 - ((X - 7) / 6) ** 2, 0, 1)) * np.clip((Y - G + 0.5 - 0.035 * (X - 7) ** 2 * 1.4) * 1.6, 0, 1)) & (Y > G - 0.2) & (Y < G + 1.0 + 0.05 * (X - 7) ** 2))
    v.where(None, lambda X, Y, Z: (abs(Z - 3.5) < 0.95 * np.sqrt(np.clip(1 - ((X - 7) / 4.8) ** 2, 0, 1))) & (Y > G + 0.55 + 0.03 * (X - 7) ** 2) & (Y < G + 6))
    for x in (3.4, 5.2, 7, 8.8, 10.6):
        v.where("cloth_red", lambda X, Y, Z, x=x: (abs(X - x) < 0.07) & (v.a == ids()["papyrus"]))
    for a, q in ((1.4, -1), (12.6, 1)):
        limb(v, "papyrus", (a, G + 1.9, 3.5), (a + q * 0.5, G + 3.4, 3.5), 0.22, 0.16), limb(v, "sun_gold", (a + q * 0.5, G + 3.4, 3.5), (a + q * 0.2, G + 4, 3.5), 0.2, 0.28)
    for x in (5.6, 8.4):
        for z in (2.8, 4.2):
            limb(v, "bark", (x, G + 0.6, z), (x, G + 2.9, z), 0.07)
    v.box("cloth_white", 5.2, G + 2.9, 2.4, 8.8, G + 3.02, 4.6)
    return v


def palms():
    v = Vox(7, 10, 7)
    palm(v, 2.6, 3, 4.9, 5), palm(v, 4.6, 4.4, 3.6, 6)
    return v


SITES = {
    "e_face": face, "e_pillar": pillar, "e_pillar_open": lambda: pillar(True), "e_oasis": oasis, "e_oasis_dry": lambda: oasis(True), "e_cart": cart, "e_cart_open": lambda: cart(True),
    "e_temple": temple, "e_mastaba": mastaba, "e_pyramid": pyramid, "e_obelisk": obelisk, "e_colossi": colossi, "e_embalmers": embalmers, "e_saltpan": saltpan, "e_boat": boat, "e_palm": palms,
}


# ---------------------------------------------------------------- the halls below
def niche():
    """A wall of writing, a coffin standing in it, its eyes open."""
    v = Vox(3, 3, 1)
    v.box(S, 0, 0, 0, 3, 3, 1).box(None, 0.85, 0.25, 0.15, 2.15, 2.7, 1).box("sun_gold", 0.75, 2.7, 0.9, 2.25, 2.78, 1.0)
    v.where("woad", lambda X, Y, Z: (Y > 0.25) & (Y < 2.6) & (Z > 0.15) & (Z < 0.6) & (abs(X - 1.5) < np.where(Y < 1.9, 0.3 + 0.14 * (Y - 0.25), 0.3)))
    for y in (0.7, 1.1, 1.5):
        v.box("sun_gold", 1.12, y, 0.55, 1.88, y + 0.07, 0.64)
    v.box("terracotta", 1.28, 1.95, 0.6, 1.72, 2.4, 0.7)
    for x in (1.36, 1.56):
        v.box("marble", x, 2.18, 0.68, x + 0.1, 2.26, 0.74)
    signs(v, 0.2, 2.8, 1, 5, 1, 2), signs(v, 2.4, 2.8, 1, 5, 1, 3)
    return v


def arch():
    v = Vox(5, 5, 1)
    v.box(S, 1, 0, 0, 4, 4.4, 1).box(None, 1.08, 0, 0, 3.92, 3.55, 1)
    v.box("terracotta", 1, 3.55, 0, 4, 3.65, 1)
    for i in range(4):
        v.box("woad" if i % 2 else S, 1 - 0, 4.0 + i * 0.12, 0, 4, 4.12 + i * 0.12, 1)
    v.where("sun_gold", lambda X, Y, Z: (np.hypot(X - 2.5, Y - 3.85) < 0.2) & (Z > 0.93))
    for q in (-1, 1):
        for k in range(4):
            a, b = sorted((2.5 + q * (0.24 + k * 0.28), 2.5 + q * (0.5 + k * 0.28)))
            v.box(("woad", "terracotta")[k % 2], a, 3.76, 0.93, b, 3.95, 1)
    return v


def tomb():
    """A coffin of painted wood on a step: gold face, striped cloth, crossed arms."""
    v = Vox(2, 2, 3)
    v.box(D, 0.15, 0, 0.1, 1.85, 0.4, 2.9)
    wide = lambda Z: np.where(Z < 0.95, 0.42, 0.62 - 0.13 * (Z - 0.95))
    v.where("sun_gold", lambda X, Y, Z: (Y >= 0.4) & (Y < 1.0) & (Z > 0.3) & (Z < 2.7) & (abs(X - 1) < wide(Z)))
    v.where("woad", lambda X, Y, Z: (Y >= 0.95) & (Y < 1.05 - 0.2 * (X - 1) ** 2) & (Z > 1.3) & (Z < 2.65) & (abs(X - 1) < wide(Z) - 0.06) & (np.floor(Z * 6) % 2 == 0))
    v.box("woad", 0.62, 0.6, 0.35, 1.38, 1.2, 1.0).box("sun_gold", 0.76, 0.9, 0.42, 1.24, 1.32, 0.94)
    for x in (0.84, 1.06):
        v.box("inca_dark", x, 1.3, 0.62, x + 0.1, 1.35, 0.7)
    limb(v, "terracotta", (0.6, 1.02, 1.45), (1.25, 1.08, 1.1), 0.08), limb(v, "terracotta", (1.4, 1.02, 1.45), (0.75, 1.08, 1.1), 0.08)
    return v


def brazier(on):
    v = Vox(1, 2, 1)
    v.box(D, 0.1, 0, 0.1, 0.9, 0.18, 0.9)
    for a in range(3):
        b = a * 2.1
        limb(v, "sun_gold", (0.5 + 0.3 * np.cos(b), 0.15, 0.5 + 0.3 * np.sin(b)), (0.5 + 0.22 * np.cos(b), 1.0, 0.5 + 0.22 * np.sin(b)), 0.05)
    v.cyl("sun_gold", 0.5, 0.5, 0.2, 0.85, 1.12, 0.45).cyl("woad", 0.5, 0.5, 0.455, 1.0, 1.05).cyl("inca_dark", 0.5, 0.5, 0.37, 1.06, 1.12)
    if on:
        v.cyl("lib_ember", 0.5, 0.5, 0.36, 1.08, 1.2).cyl("lib_flame", 0.5, 0.5, 0.28, 1.2, 1.55, 0.16).cyl("lib_flame", 0.53, 0.5, 0.14, 1.55, 1.9, 0.03)
    return v


def lamp():
    """An arm of bronze with a bowl of fire."""
    v = Vox(1, 1, 1)
    v.box("bronze", 0.42, 0.1, 0, 0.58, 0.4, 0.06)
    limb(v, "bronze", (0.5, 0.18, 0.03), (0.5, 0.18, 0.4), 0.05)
    v.cyl("sun_gold", 0.5, 0.42, 0.1, 0.16, 0.32, 0.26).cyl("lib_flame", 0.5, 0.42, 0.23, 0.32, 0.92, 0.06)
    return v


def ring():
    """A boat of gold hung from the roof, lamps along its sides."""
    v = Vox(3, 2, 3)
    v.where("sun_gold", lambda X, Y, Z: (abs(Z - 1.5) < 0.38 * np.sqrt(np.clip(1 - ((X - 1.5) / 1.45) ** 2, 0, 1))) & (Y > 0.3 + 0.28 * (X - 1.5) ** 2) & (Y < 0.55 + 0.32 * (X - 1.5) ** 2))
    for x in (0.55, 1.03, 1.5, 1.97, 2.45):
        for q in (-1, 1):
            y = 0.5 + 0.28 * (x - 1.5) ** 2
            v.cyl("bronze", x, 1.5 + q * 0.46, 0.12, y, y + 0.12, 0.2).cyl("lib_flame", x, 1.5 + q * 0.46, 0.18, y + 0.12, min(2, y + 0.65), 0.05)
    for x in (0.4, 2.6):
        limb(v, "hemp_rope", (x, 0.8, 1.5), (1.5 + (x - 1.5) * 0.5, 2, 1.5), 0.04)
    return v


def idol():
    """Anubis, standing guard, a staff before him."""
    v = Vox(1, 4, 1)
    B = "inca_dark"
    v.box(D, 0.05, 0, 0.05, 0.95, 0.35, 0.95)
    for q in (0.24, 0.54):
        v.box(B, q, 0.35, 0.35, q + 0.22, 1.5, 0.62)
    v.box("sun_gold", 0.2, 1.1, 0.3, 0.8, 1.75, 0.68).box("woad", 0.42, 1.0, 0.64, 0.58, 1.7, 0.72)
    v.box(B, 0.2, 1.75, 0.32, 0.8, 2.6, 0.66).box("sun_gold", 0.18, 2.35, 0.3, 0.82, 2.6, 0.7).box("woad", 0.18, 2.42, 0.29, 0.82, 2.5, 0.71)
    for q in (0.06, 0.8):
        v.box(B, q, 1.5, 0.38, q + 0.14, 2.58, 0.6)
    v.box(B, 0.32, 2.6, 0.3, 0.68, 3.05, 0.68).box(B, 0.4, 2.65, 0.62, 0.6, 2.85, 0.98)
    for q in (0.3, 0.58):
        v.box(B, q, 3.05, 0.36, q + 0.12, 3.5, 0.48).box("lib_flame", q + 0.02, 2.88, 0.66, q + 0.1, 2.94, 0.7)
    v.box("sun_gold", 0.86, 0.35, 0.72, 0.94, 2.9, 0.8)
    return v


def urns():
    v = Vox(2, 1, 1)
    for k in range(4):
        jar(v, 0.3 + k * 0.46, 0, 0.5, k) if k < 3 else None
    v.cyl("terracotta", 1.7, 0.5, 0.12, 0, 0.4, 0.27).cyl("terracotta", 1.7, 0.5, 0.27, 0.4, 0.75, 0.1)
    return v


def debris():
    v = Vox(2, 1, 2)
    r = np.random.default_rng(14)
    for _ in range(8):
        x, z, s = r.uniform(0.2, 1.6), r.uniform(0.2, 1.6), r.uniform(0.2, 0.45)
        v.box((S, D)[r.integers(2)], x, 0, z, x + s, s * 0.8, z + s * 1.2)
    v.where("sand", lambda X, Y, Z: Y < 0.35 - 0.3 * np.hypot(X - 1, Z - 1), over=False)
    v.ball("bone_wood", 1, 0.42, 1.1, 0.17)
    return v


def tablet(n):
    """A stone with a round top: under a sun a stroke for each year somebody ruled."""
    v = Vox(1, 2, 1)
    v.box(D, 0.05, 0, 0.25, 0.95, 0.25, 0.8)
    v.where(S, lambda X, Y, Z: (Z > 0.38) & (Z < 0.62) & (Y >= 0.25) & (abs(X - 0.5) < 0.4) & ((Y < 1.5) | (np.hypot(X - 0.5, Y - 1.5) < 0.4)))
    v.where("sun_gold", lambda X, Y, Z: (Z > 0.58) & (Z < 0.68) & (np.hypot(X - 0.5, Y - 1.6) < 0.14))
    for q in (-1, 1):
        a, b = sorted((0.5 + q * 0.16, 0.5 + q * 0.34))
        v.box("woad", a, 1.55, 0.6, b, 1.66, 0.67)
    for k in range(n):
        x = 0.5 + (k - (n - 1) / 2) * 0.17
        v.box("woad", x - 0.045, 0.7, 0.6, x + 0.045, 1.3, 0.67)
    v.box("terracotta", 0.14, 0.52, 0.6, 0.86, 0.58, 0.66)
    return v


def weigher():
    """The Weigher of Hearts: Anubis with his scales. One bowl waits."""
    v = Vox(2, 3, 2)
    v.box(D, 0.1, 0, 0.3, 1.9, 0.3, 1.7)
    m = idol()
    m.a[:, : int(0.35 * 16), :] = 0
    small = m.a[:, int(0.35 * 16) : int(3.0 * 16) + 6, :]
    v.a[8:24, 4 : 4 + min(small.shape[1], 44), 4:20][small[:, :44, :] > 0] = small[:, :44, :][small[:, :44, :] > 0]
    limb(v, "bark", (0.15, 1.75, 1.35), (1.85, 1.6, 1.35), 0.05)
    for x, y in ((0.2, 1.72), (1.8, 1.6)):
        for q in (-0.12, 0.12):
            limb(v, "hemp_rope", (x, y, 1.35), (x + q, y - 0.7, 1.35), 0.025)
        v.cyl("sun_gold", x, 1.35, 0.12, y - 0.8, y - 0.68, 0.2)
    v.box("cloth_white", 1.72, 0.9, 1.3, 1.86, 1.15, 1.38)
    return v


def scarab():
    v = Vox(1, 1, 1)
    v.ball("woad", 0.5, 0.45, 0.46, 0.2, 0.14, 0.26).ball("sun_gold", 0.5, 0.45, 0.72, 0.13, 0.11, 0.09).box("sun_gold", 0.485, 0.5, 0.22, 0.515, 0.6, 0.66)
    for q in (-1, 1):
        for z in (0.34, 0.5, 0.64):
            limb(v, "sun_gold", (0.5 + q * 0.16, 0.42, z), (0.5 + q * 0.34, 0.36, z + 0.06), 0.03)
        limb(v, "sun_gold", (0.5 + q * 0.08, 0.45, 0.78), (0.5 + q * 0.12, 0.6, 0.86), 0.03)
    return v


def hall_pillar():
    v = Vox(1, 5, 1)
    v.cyl(D, 0.5, 0.5, 0.48, 0, 0.25).cyl(S, 0.5, 0.5, 0.4, 0.25, 4, 0.34).cyl("lib_leaf", 0.5, 0.5, 0.3, 4, 4.7, 0.49).box(S, 0.05, 4.7, 0.05, 0.95, 5, 0.95)
    for y, m in ((1.2, "woad"), (1.32, "sun_gold"), (3.0, "terracotta"), (3.12, "sun_gold"), (3.24, "woad")):
        v.cyl(m, 0.5, 0.5, 0.42, y, y + 0.1)
    return v


# ---------------------------------------------------------------- what players grow and set down
def sugar(stage):
    """1: shoots, 2: half grown (one block), 3: ripe, two blocks high (the wild ones too)."""
    v = Vox(1, 2 if stage == 3 else 1, 1)
    r = np.random.default_rng(stage + 60)
    for _ in range((4, 6, 8)[stage - 1]):
        a, q = r.uniform(0, 6.28), r.uniform(0.05, 0.34)
        x, z, h = 0.5 + np.cos(a) * q, 0.5 + np.sin(a) * q, (0.4, 0.85, 1.75)[stage - 1] * r.uniform(0.8, 1.05)
        for k in range(int(h / 0.22)):
            v.cyl("lib_leaf_light", x, z, 0.05, k * 0.22, k * 0.22 + 0.19).cyl("papyrus", x, z, 0.06, k * 0.22 + 0.17, k * 0.22 + 0.22)
        for k in range(3):
            limb(v, "lib_leaf", (x, h * (0.55 + 0.2 * k), z), (np.clip(x + 0.34 * np.cos(a + k * 2.1), 0.03, 0.97), min(h * (0.55 + 0.2 * k) + 0.18, v.a.shape[1] / 16 - 0.03), np.clip(z + 0.34 * np.sin(a + k * 2.1), 0.03, 0.97)), 0.03)
    return v


def cube_salt():
    v = Vox(1, 1, 1)
    v.box("salt", 0, 0, 0, 1, 1, 1)
    r = np.random.default_rng(9)
    for _ in range(7):
        x, y, z = r.uniform(0.1, 0.8, 3)
        v.box("marble", x, y, 0, x + 0.2, y + 0.2, 1).box("marble", x, 0, z, x + 0.2, 1, z + 0.2)
    return v


def rolls():
    v = Vox(1, 1, 1)
    scrolls(v, 0, 0, 0)
    return v


PARTS = {
    "e_niche": niche, "e_arch": arch, "e_tomb": tomb, "e_brazier": lambda: brazier(False), "e_brazier_on": lambda: brazier(True), "e_lamp": lamp, "e_sunboat": ring, "e_anubis": idol, "e_jars": urns, "e_debris": debris,
    "e_hall_pillar": hall_pillar, "e_weigher": weigher, "e_scarab": scarab, **{f"e_stela{n}": lambda n=n: tablet(n) for n in (1, 2, 3, 4)},
    **{f"b_cane{n}": lambda n=n: sugar(n) for n in (1, 2, 3)}, "i_salt": cube_salt, "i_papyrus": rolls,
}

if __name__ == "__main__":
    want = sys.argv[1:]
    for name, make in SITES.items():
        if not want or name in want:
            make().save_site(name, "a site of the desert, made in sources/lands/egypt.py", DEEP)
    from rome import spiral as winding
    for name, make in {**PARTS, **{f"e_spiral{w}_{k}": lambda w=w, k=k: winding(w, k, S) for w in (3, 5) for k in range(4)}}.items():
        if not want or name in want:
            make().save(name, "a piece of the desert, made in sources/lands/egypt.py")
