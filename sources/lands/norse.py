"""What stands on the snowfields: a longship in the ice, halls, ships of stone, and the pieces of the halls below.
Run: python3 sources/lands/norse.py [names]    (see rome.py, celt.py, inca.py and egypt.py: the same way of building, the same sizes of pieces)"""
import sys
import numpy as np
from vox import Vox, ids
from celt import DEEP, limb

G = DEEP
W, L, B = "norse_wood", "city_planks", "bark"  # tarred timber, light timber, beams
ICE = "glacier"
COLD = "fx_storm_b"  # the light of runes


def snow(v, seed=1, drifts=()):
    """Snow for a site, and drifts on it: (x, z, wide in x, wide in z, high)."""
    sx, _, sz = [k / 16 for k in v.a.shape]
    v.box("snow", 0, 0, 0, sx, G, sz)
    for d in drifts:
        drift(v, *d)


def drift(v, x, z, a, b, h, y=G, m="snow"):
    sx, _, sz = [k / 16 for k in v.a.shape]
    v.where(m, lambda X, Y, Z: (Y >= y) & (Y < y + h * np.clip(1.15 * np.exp(-(((X - x) / a) ** 2 + ((Z - z) / b) ** 2)) - 0.15, 0, 1)) & (np.minimum(np.minimum(X, sx - X), np.minimum(Z, sz - Z)) > 0.3), over=False)


RUNES = [  # 3 wide, 6 high
    ("100", "110", "101", "110", "100", "100"), ("100", "111", "101", "101", "101", "101"), ("100", "110", "111", "101", "111", "110"), ("010", "010", "110", "011", "010", "010"),
    ("010", "111", "111", "010", "010", "010"), ("101", "111", "111", "101", "101", "101"), ("110", "101", "110", "110", "101", "101"), ("001", "010", "100", "100", "010", "001"),
    ("100", "111", "110", "100", "110", "111"), ("010", "010", "010", "010", "010", "010"), ("101", "010", "101", "101", "010", "101"), ("110", "101", "101", "110", "100", "100"),
]


def runes(v, x, y, z, n, seed, m="terracotta", px=0.0625, across=True, back=False):
    """A line of n runes on a face at z, along x (across) or downwards."""
    r = np.random.default_rng(seed)
    for i in range(n):
        g = RUNES[r.integers(len(RUNES))]
        ox, oy = (x + i * px * 4, y) if across else (x, y - i * px * 7)
        for a, row in enumerate(g):
            for b, on in enumerate(row):
                if on == "1":
                    v.box(m, ox + b * px, oy - (a + 1) * px, z - px, ox + (b + 1) * px, oy - a * px, z + px)


def shield(v, x, y, z, k, r=0.45, axis="z"):
    """A round shield whose face lies across the axis."""
    a, b = (("cloth_red", "sailcloth"), ("woad", "sailcloth"), ("sun_gold", "inca_dark"), ("cloth_red", "inca_dark"))[k % 4]
    n = (2, 4, 3, 6)[k % 4]
    def at(X, Y, Z):
        return (X, Z - z) if axis == "z" else (Z, X - x)
    c = x if axis == "z" else z
    d = lambda X, Y, Z: np.hypot(at(X, Y, Z)[0] - c, Y - y)
    turn = lambda X, Y, Z: np.floor((np.arctan2(Y - y, at(X, Y, Z)[0] - c) + np.pi) / (np.pi / n)) % 2 == 0
    flat = lambda X, Y, Z: abs(at(X, Y, Z)[1]) < 0.06
    v.where(a, lambda X, Y, Z: (d(X, Y, Z) < r) & flat(X, Y, Z) & turn(X, Y, Z))
    v.where(b, lambda X, Y, Z: (d(X, Y, Z) < r) & flat(X, Y, Z) & ~turn(X, Y, Z))
    v.where("lib_iron", lambda X, Y, Z: (d(X, Y, Z) < r * 0.28) & (abs(at(X, Y, Z)[1]) < 0.13))


def dragon(v, x, y, z, way=1, s=1.0, m=W, axis="x"):
    """A neck that rises and bends forward, and a head with teeth and a mane of spikes."""
    P = lambda a, b, c=0: (x + way * a * s, y + b * s, z + c * s) if axis == "x" else (x + c * s, y + b * s, z + way * a * s)
    pts = [(0, 0), (0.35, 0.9), (0.4, 1.7), (0.15, 2.5), (-0.05, 3.2), (0.25, 3.8), (0.75, 3.95)]
    for i, (p, q) in enumerate(zip(pts, pts[1:])):
        limb(v, m, P(*p), P(*q), (0.42 - i * 0.03) * s, (0.39 - i * 0.03) * s)
        limb(v, "sun_gold", P(p[0] - 0.32, p[1] + 0.35), P(p[0] - 0.62, p[1] + 0.6), 0.09 * s, 0.03 * s)
    limb(v, m, P(0.7, 4.0), P(1.6, 3.85), 0.3 * s, 0.16 * s), limb(v, m, P(0.7, 3.75), P(1.4, 3.4), 0.2 * s, 0.1 * s)
    for c in (-0.17, 0.17):
        limb(v, "sun_gold", P(0.95, 4.2, c), P(1.05, 4.2, c), 0.09 * s)
        limb(v, "bone_wood", P(1.35, 3.78, c * 0.6), P(1.37, 3.6, c * 0.6), 0.05 * s)
        limb(v, m, P(0.6, 4.1, c), P(0.15, 4.55, c * 1.8), 0.09 * s, 0.03 * s)


def hull(v, cx, cz, long, half, high, y0=G - 0.5, m=W, thick=0.22):
    """A clinker hull along x, open above: strakes, a keel, ends that rise."""
    t = lambda X: np.clip(abs(X - cx) / (long / 2), 0, 1)
    top = lambda X: y0 + high * (1 + 0.55 * t(X) ** 4)
    def wide(X, Y):
        f = np.clip((Y - y0 - 0.9 * high * t(X) ** 5) / high, 0, 1.4)
        lap = 0.07 * ((Y - y0) / 0.42 % 1)
        return half * np.sqrt(np.clip(1 - t(X) ** 2.4, 0, 1)) * np.clip(1.6 * f, 0, 1) ** 0.5 + lap * (f > 0)
    v.where(m, lambda X, Y, Z: (abs(Z - cz) < wide(X, Y)) & (Y < top(X)) & (Y > y0) & (t(X) < 1))
    v.where(L, lambda X, Y, Z: (abs(Z - cz) < wide(X, Y) + 0.03) & (Y < top(X)) & (Y > top(X) - 0.22) & (t(X) < 1))
    v.where(None, lambda X, Y, Z: (abs(Z - cz) < wide(X, Y) - thick - 0.05) & (Y > y0 + 0.4 + 0.9 * high * t(X) ** 5) & (t(X) < 0.97) & (Y < y0 + high * 1.6))
    return top, wide


def sail(v, x, y0, y1, cz, half, seed=1, torn=0.35, m=("cloth_red", "sailcloth"), turn=0.0):
    """A striped sail across the ship (turn: degrees it is braced round), bellied, holes and rags along its foot."""
    r = np.random.default_rng(seed)
    foot = y0 + (y1 - y0) * torn * r.random(int(half * 2 * 4) + 2)
    holes = [(r.uniform(-half, half), r.uniform(y0, y1), r.uniform(0.2, 0.7)) for _ in range(5)]
    c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn))
    along = lambda X, Z: (Z - cz) * c + (X - x) * s
    def on(X, Y, Z):
        q = along(X, Z)
        belly = 0.9 * np.sin(np.clip((Y - y0) / (y1 - y0), 0, 1) * np.pi) * np.cos(q / half * 1.3)
        o = (abs((X - x) * c - (Z - cz) * s - belly) < 0.07) & (abs(q) < half) & (Y < y1) & (Y > foot[np.clip(((q + half) * 4).astype(int), 0, len(foot) - 1)])
        for a, b, h in holes:
            o = o & (np.hypot(q - a, Y - b) > h)
        return o
    v.where(m[1], on)
    v.where(m[0], lambda X, Y, Z: on(X, Y, Z) & (np.floor((along(X, Z) + 20) / 0.9) % 2 == 0))


def crag(v, seed, n, area, high, keep=None, m=ICE):
    """Blocks of ice leaning on one another. area: x0, z0, x1, z1."""
    r = np.random.default_rng(seed)
    for _ in range(n):
        x, z, h, w = r.uniform(area[0], area[2]), r.uniform(area[1], area[3]), high * r.uniform(0.45, 1), r.uniform(0.7, 1.7)
        if keep and keep(x, z):
            continue
        ax, az = r.uniform(-0.25, 0.25, 2)
        turn = r.uniform(0, 1.5)
        c, s = np.cos(turn), np.sin(turn)
        def on(X, Y, Z):
            u, q = X - x - ax * (Y - G), Z - z - az * (Y - G)
            a, b = abs(u * c + q * s), abs(q * c - u * s)
            k = np.clip((Y - G) / h, 0, 1)
            return (np.maximum(a, b * 1.3) < w * (1 - 0.75 * k)) & (a + b < w * 1.5 * (1 - 0.7 * k)) & (Y >= G - 0.2) & (Y < G + h - 0.4 * a)
        v.where(m if r.random() < 0.8 else "su_ice", on, over=False)


def roof(v, x0, x1, z0, z1, y, high, cover="snow", under=W, bow=0.0, out=0.5):
    """A steep roof along x, ridge in the middle; its line sags or bows; ends carved as crossed boards."""
    cz, half = (z0 + z1) / 2, (z1 - z0) / 2 + out
    ridge = lambda X: y + high + bow * (1 - ((X - (x0 + x1) / 2) / ((x1 - x0) / 2)) ** 2)
    at = lambda X, Z: y - out * high / half + (ridge(X) - y + out * high / half) * (1 - abs(Z - cz) / half)
    v.where(under, lambda X, Y, Z: (X > x0 - out) & (X < x1 + out) & (abs(Z - cz) < half) & (Y < at(X, Z)) & (Y > at(X, Z) - 0.35))
    if cover:
        v.where(cover, lambda X, Y, Z: (X > x0 - out + 0.12) & (X < x1 + out - 0.12) & (abs(Z - cz) < half - 0.05) & (Y >= at(X, Z)) & (Y < at(X, Z) + 0.22 + 0.1 * np.sin(X * 1.7) + 0.08 * np.sin(Z * 2.3 + X)))
    v.where(under, lambda X, Y, Z: (((X > x0) & (X < x0 + 0.3)) | ((X < x1) & (X > x1 - 0.3))) & (Y >= y) & (Y < at(X, Z) - 0.3) & (abs(Z - cz) < half - out), over=False)
    for x in (x0 - out + 0.1, x1 + out - 0.1):
        for q in (-1, 1):
            limb(v, L, (x, float(at(x, cz + q * half * 0.98)), cz + q * half * 0.98), (x, float(ridge(x)) + 0.75, cz - q * 0.6), 0.13)
            limb(v, L, (x, float(ridge(x)) + 0.75, cz - q * 0.6), (x, float(ridge(x)) + 0.95, cz - q * 1.05), 0.12, 0.05)
    return at


def boards(v, x0, z0, x1, z1, h, thick=0.3, y=G):
    """Walls of standing planks between posts."""
    v.box(W, x0, y, z0, x1, y + h, z1).box(None, x0 + thick, y, z0 + thick, x1 - thick, y + h, z1 - thick)
    v.where(B, lambda X, Y, Z: (v.a == ids()[W]) & (X > x0) & (X < x1) & (Z > z0) & (Z < z1) & (Y >= y) & (Y < y + h) & (((np.floor((X + 0.02) * 16) % 6 == 0) & ((Z < z0 + 0.0626) | (Z > z1 - 0.0626))) | ((np.floor((Z + 0.02) * 16) % 6 == 0) & ((X < x0 + 0.0626) | (X > x1 - 0.0626)))))
    for x in np.arange(x0, x1 + 0.01, (x1 - x0) / max(1, round((x1 - x0) / 3))):
        for z in (z0, z1):
            v.cyl(B, x, z, 0.2, y, y + h)


def hearth(v, x0, z0, x1, z1, lit=False, y=G):
    v.box("menhir_dark", x0, y, z0, x1, y + 0.3, z1).box("peat", x0 + 0.25, y + 0.1, z0 + 0.25, x1 - 0.25, y + 0.32, z1 - 0.25)
    if lit:
        v.box("lib_ember", x0 + 0.4, y + 0.3, z0 + 0.4, x1 - 0.4, y + 0.36, z1 - 0.4)
        for i in range(int((x1 - x0) * 1.3)):
            v.cyl("lib_flame", x0 + 0.6 + i * 0.7, (z0 + z1) / 2, 0.2, y + 0.34, y + 0.95, 0.03)
    else:
        v.box("snow", x0 + 0.3, y + 0.32, z0 + 0.3, (x0 + x1) / 2, y + 0.38, z1 - 0.4)


def barrel(v, x, z, y=G, s=1.0):
    v.cyl(L, x, z, 0.3 * s, y, y + 0.42 * s, 0.37 * s).cyl(L, x, z, 0.37 * s, y + 0.42 * s, y + 0.85 * s, 0.3 * s)
    for k in (0.12, 0.42, 0.7):
        v.cyl("inca_dark", x, z, (0.345 if k != 0.42 else 0.39) * s, y + k * s, y + (k + 0.07) * s)


def bale(v, x, y, z):
    """A block of folded sail, tied with rope."""
    v.box("sailcloth", x + 0.02, y, z + 0.02, x + 0.98, y + 1, z + 0.98)
    for k in range(5):
        v.box("cloth_red", x, y + 0.08 + k * 0.2, z, x + 1, y + 0.14 + k * 0.2, z + 1)
    v.box("sailcloth", x + 0.0626, y, z + 0.0626, x + 0.93, y + 1, z + 0.93)
    v.box("hemp_rope", x, y, z + 0.44, x + 1, y + 1, z + 0.56).box("hemp_rope", x + 0.44, y, z, x + 0.56, y + 1, z + 1)


def stone(v, x, z, h, w=0.9, seed=1, m="terracotta", glow=False):
    """A rune stone: a leaning slab with a round head, a snake of runes on it."""
    v.where("menhir", lambda X, Y, Z: (Y >= G - 0.3) & (Y < G + h) & (abs(X - x - 0.03 * (Y - G)) < w * (1 - 0.12 * (Y - G) / h) * np.sqrt(np.clip(1 - np.clip((Y - G - h + w) / w, 0, 1) ** 2, 0, 1))) & (abs(Z - z) < 0.26))
    c = COLD if glow else m
    v.where(c, lambda X, Y, Z: (abs(np.hypot((X - x) / w, (Y - G - h * 0.58) / (h * 0.42)) - 0.72) < 0.055) & (Z < z - 0.2) & (Z > z - 0.32))
    for k in range(int(h / 0.62)):
        runes(v, x - 0.33, G + h - 0.55 - k * 0.5, z - 0.26, 3, seed * 7 + k, c)
    v.where("snow", lambda X, Y, Z: (abs(X - x) < w * 0.7) & (abs(Z - z) < 0.3) & (Y >= G + h - 0.35 - 0.0) & (Y < G + h + 0.12 - 0.35 * ((X - x) / w) ** 2), over=False)


# ---------------------------------------------------------------- the ways in
def ship():
    """34 x 30 m: a longship that stands upright in a glacier as if it still sailed, its sail in rags, its crew on deck.
    One side is broken in. In there, where the keel was, the way down."""
    v = Vox(34, 20, 30)
    snow(v, 1, ((5, 5, 4, 3, 1.4), (29, 6, 3, 3, 1.2)))
    # the glacier behind it and round its ends
    n = lambda X, Z: 0.5 * np.sin(X * 0.9 + Z * 0.4) + 0.35 * np.sin(Z * 1.3 - X * 0.5)
    edge = lambda X, Z: np.minimum(np.minimum(X, 34 - X), 30 - Z)
    v.where(ICE, lambda X, Y, Z: (Y >= G - 0.3) & (Y < G + np.clip(np.minimum((Z - 12.5 + 0.35 * abs(X - 17)) * 1.5 - 2.2, edge(X, Z) * 1.9) + n(X, Z), 0, 7.2 + n(X, Z))))
    crag(v, 5, 22, (3, 15, 31, 27), 9.5, keep=lambda x, z: z < 19 and 5 < x < 29)
    crag(v, 6, 9, (1.5, 9, 6, 15), 4.5), crag(v, 8, 11, (4, 22, 30, 27), 15), crag(v, 7, 9, (28, 9, 32.5, 15), 4.5)
    # room for the ship, then the ship
    v.where(None, lambda X, Y, Z: (abs(Z - 14.5) < 3.9 * np.sqrt(np.clip(1 - ((X - 17) / 14.6) ** 2, 0, 1))) & (Y >= G))
    top, wide = hull(v, 17, 14.5, 29, 3.7, 4.9)
    # ribs, and the deck, open over the way down only by a hatch
    for x in np.arange(5.5, 29, 1.5):
        v.where(B, lambda X, Y, Z, x=x: (abs(X - x) < 0.13) & (abs(Z - 14.5) < wide(X, Y) - 0.1) & (abs(Z - 14.5) > wide(X, Y) - 0.55) & (Y < G + 4) & (Y > G - 0.2))
    v.where(L, lambda X, Y, Z: (abs(X - 17) < 12.2) & (abs(Z - 14.5) < wide(X, Y) - 0.1) & (Y >= G + 3.75) & (Y < G + 4))
    v.where(B, lambda X, Y, Z: (abs(X - 17) < 12.2) & (abs(Z - 14.5) < wide(X, Y) - 0.1) & (Y >= G + 3.94) & (Y < G + 4) & (np.floor(X * 16) % 6 == 0))
    v.where("norse_wood", lambda X, Y, Z: (abs(X - 17) < 12.6) & (abs(Z - 14.5) < wide(X, Y) - 0.1) & (Y >= G - 0.25) & (Y < G))
    # the hole in her side, its planks sprung
    r = np.random.default_rng(3)
    rag = r.uniform(-0.45, 0.45, 80)
    v.where(None, lambda X, Y, Z: (Z < 13.2) & (Y >= G) & (Y < G + 3.6) & (abs(X - 16.5) < 3.6 - 0.35 * (Y - G) + rag[np.clip(((Y - G) * 5).astype(int), 0, 79)]))
    for _ in range(12):
        x, q = r.uniform(12.6, 20.4), r.uniform(0, 1.2)
        limb(v, (W, L)[r.integers(2)], (x, G + 0.1, r.uniform(7.4, 10.4)), (x + r.uniform(-1.4, 1.4), G + q, r.uniform(7.4, 10.6)), 0.1)
    v.where("snow", lambda X, Y, Z: (Y >= G) & (Y < G + 0.9 - 0.5 * abs(X - 12.2) - 0.4 * abs(Z - 11)), over=False)
    for x in (13.2, 20):  # two fires that burn cold
        v.box("menhir_dark", x - 0.3, G, 11.6, x + 0.3, G + 0.6, 12.2).cyl(COLD, x, 11.9, 0.2, G + 0.6, G + 1.2, 0.03)
    # shields and oars along the side one sees
    for i, x in enumerate(np.arange(6.6, 28, 1.25)):
        z = 14.5 - float(wide(np.array(x), np.array(G + 3.6))) - 0.06
        if r.random() < 0.8 and abs(x - 16.5) > 0.1:
            shield(v, x, G + 4.15 + 0.6 * abs((x - 17) / 14.5) ** 4, z, i, 0.5)
        if abs(x - 16.5) > 4 and i % 2:
            limb(v, L, (x, G + 3.2, z + 0.3), (x + 0.9, G + 0.4, z - 3.2), 0.07), limb(v, L, (x + 0.85, G + 0.7, z - 3), (x + 1.05, G + 0.1, z - 3.6), 0.14)
    # the dragon, the tail, the mast
    dragon(v, 30.7, G + 5.2, 14.5, 1, 1.25)
    for a, b in (((3.3, G + 5.4, 14.5), (2.4, G + 7.6, 14.5)), ((2.4, G + 7.6, 14.5), (3.0, G + 9.4, 14.5)), ((3.0, G + 9.4, 14.5), (4.1, G + 9.5, 14.5)), ((4.1, G + 9.5, 14.5), (4.2, G + 8.6, 14.5))):
        limb(v, W, a, b, 0.32, 0.26)
    limb(v, B, (12, G, 14.5), (12, G + 14.8, 14.5), 0.3, 0.2), limb(v, B, (7.9, G + 13.4, 11.4), (16.5, G + 13.4, 17.6), 0.17)
    sail(v, 12.2, G + 6, G + 13.3, 14.5, 5.0, 4, turn=54)
    for z in (11.4, 17.6):
        limb(v, "hemp_rope", (12, G + 14.4, 14.5), (8.6, G + 4.8, z), 0.05), limb(v, "hemp_rope", (12, G + 14.4, 14.5), (15.4, G + 4.8, z), 0.05)
    limb(v, "hemp_rope", (12, G + 14.6, 14.5), (29.5, G + 7.4, 14.5), 0.05)
    # a slope of ice up to the deck
    v.where(ICE, lambda X, Y, Z: (Y >= G) & (Y < G + 4.1 - 0.62 * (12.2 - Z) - 0.9 * np.clip(abs(X - 25.4) - 1.2, 0, 9)) & (Z < 12.6) & (Z > 5), over=False)
    v.where(None, lambda X, Y, Z: (abs(X - 25.4) < 1.2) & (Z < 13.4) & (Z > 10) & (Y >= G + 4) & (Y < G + 6.5))
    # snow on everything flat, icicles under the rail
    for x in np.arange(5, 29, 0.42):
        z = 14.5 - float(wide(np.array(x), np.array(G + 4.2))) - 0.1
        if not 12.5 < x < 20.5:
            limb(v, "su_ice", (x, G + 3.7, z), (x, G + 3.7 - r.uniform(0.3, 1.1), z), 0.07, 0.02)
    v.where("snow", lambda X, Y, Z: (abs(X - 17) < 12) & (Z > 15.4 + 0.5 * np.sin(X)) & (abs(Z - 14.5) < wide(X, Y) - 0.3) & (Y >= G + 4) & (Y < G + 4.0 + 0.45 * (Z - 15.4)), over=False)
    v.where("snow", lambda X, Y, Z: (Z > 17.4) & (np.roll(v.a, 3, 1) == ids()[ICE]) & (v.a == 0), over=False)
    return v


def house(open=False):
    """A longhouse snowed in to the eaves, its hearth cold, and beside it a trapdoor (open: somebody left it so). 18 x 12 m, the hole 3 x 3."""
    v = Vox(18, 11, 12)
    snow(v, 2)
    boards(v, 2, 2.4, 16, 9.6, 2.5)
    v.box(L, 2.3, G - 0.125, 2.7, 15.7, G, 9.3)
    roof(v, 2, 16, 2.4, 9.6, G + 2.5, 3.1, bow=0.3)
    v.box(None, 3.2, G, 2, 5.2, G + 2.3, 3).box(B, 3.0, G, 2.2, 3.2, G + 2.5, 2.8).box(B, 5.2, G, 2.2, 5.4, G + 2.5, 2.8).box(B, 3.0, G + 2.3, 2.2, 5.4, G + 2.5, 2.8)
    limb(v, L, (5.4, G, 2.2), (6.9, G + 0.1, 1.2), 0.12)
    hearth(v, 5.8, 5.3, 8.6, 6.9)
    for z in (3, 8.2):  # benches with furs
        v.box(L, 6.4, G, z, 9.6, G + 0.5, z + 0.8).box("lib_fur_grey", 6.8, G + 0.5, z, 8.8, G + 0.58, z + 0.8)
    barrel(v, 14.9, 3.6), barrel(v, 14.8, 4.5), bale(v, 14.4, G, 8.1)
    shield(v, 15.6, G + 1.7, 6, 1, 0.45, "x")
    if open:
        v.box(None, 10, G - 1, 4, 13, G + 0.2, 7)
        for k in range(4):
            v.box((L, W)[k % 2], 9.8, G + k * 0.62, 7.1, 13.1, G + 0.6 + k * 0.62, 7.22)
        v.box("lib_iron", 10.3, G, 7.22, 10.5, G + 2.2, 7.28).box("lib_iron", 12.4, G, 7.22, 12.6, G + 2.2, 7.28)
    else:
        v.box(W, 10, G, 4, 13, G + 0.1, 7).box("lib_iron", 10.3, G + 0.1, 4, 10.5, G + 0.14, 7).box("lib_iron", 12.4, G + 0.1, 4, 12.6, G + 0.14, 7).box("lib_fur_grey", 10.8, G + 0.1, 4.8, 12.2, G + 0.16, 6.6)
    drift(v, 9, 11.4, 9, 2.2, 3.4), drift(v, 0.8, 6, 1.6, 5, 2.6), drift(v, 17.2, 7, 1.6, 4, 2.4), drift(v, 11.5, 1.1, 4, 1.3, 1.8)
    return v


def fishing(open=False):
    """A round pond, frozen. The hole in its ice is square and its edges are cut as if with a rule: under it there is no water. 14 x 13 m, the hole 3 x 3."""
    v = Vox(14, 7, 13)
    snow(v, 3, ((1.6, 11, 2, 2, 1.0), (12.6, 2, 1.8, 2, 0.9)))
    e = lambda X, Z: np.hypot((X - 7) / 5.8, (Z - 6.5) / 5.2) + 0.05 * np.sin(X * 1.6) + 0.04 * np.sin(Z * 2.1)
    v.where(ICE, lambda X, Y, Z: (e(X, Z) < 1) & (Y > G - 0.6) & (Y < G))
    v.where("su_ice", lambda X, Y, Z: (e(X, Z) < 1) & (Y > G - 0.1) & (Y < G) & (np.sin(X * 1.9 + 2 * np.sin(Z * 0.8)) > 0.86))
    v.box("su_ice", 5, G - 0.12, 5, 10, G + 0.0625, 10) if open else None
    if open:
        v.box(None, 6, G - 1, 6, 9, G + 1, 9)
        for x, z in ((5.1, 5.1), (9.5, 5.1), (5.1, 9.5), (9.5, 9.5)):
            v.box(COLD, x, G + 0.0625, z, x + 0.4, G + 0.1, z + 0.4)
    else:
        v.box("lib_water_blue", 6.6, G - 0.2, 6.6, 8.4, G, 8.4).box("su_ice", 6.4, G, 6.4, 8.6, G + 0.06, 6.6).box("su_ice", 6.4, G, 8.4, 8.6, G + 0.06, 8.6).box("su_ice", 6.4, G, 6.4, 6.6, G + 0.06, 8.6).box("su_ice", 8.4, G, 6.4, 8.6, G + 0.06, 8.6)
    # the cut block beside it, a stool, a rod, a sledge with fish
    v.box("su_ice", 10.4, G, 7, 11.6, G + 0.6, 8.2)
    v.cyl(L, 4.2, 8.2, 0.3, G + 0.4, G + 0.5)
    for k in range(3):
        limb(v, B, (4.2 + 0.2 * np.cos(k * 2.1), G, 8.2 + 0.2 * np.sin(k * 2.1)), (4.2, G + 0.42, 8.2), 0.05)
    limb(v, B, (4.7, G, 7.3), (6.3, G + 1.7, 7.4), 0.05), limb(v, "hemp_rope", (6.3, G + 1.7, 7.4), (6.7, G + 0.1, 7.4), 0.03)
    for z in (2.6, 3.6):
        limb(v, W, (3.2, G + 0.1, z), (6.2, G + 0.1, z), 0.08), limb(v, W, (6.2, G + 0.1, z), (6.6, G + 0.6, z), 0.07)
    v.box(L, 3.3, G + 0.25, 2.5, 6, G + 0.36, 3.7)
    for k in range(4):
        limb(v, "lib_iron", (3.6 + k * 0.55, G + 0.45, 2.7), (3.7 + k * 0.55, G + 0.45, 3.4), 0.12, 0.05)
    return v


def melt(open=False):
    """A rune stone in a round patch where no snow stays. In the open one a square of the bare ground is gone. 12 x 11 m, the hole 3 x 3."""
    v = Vox(12, 9, 11)
    snow(v, 4, ((1.2, 1.5, 1.6, 1.6, 0.8),))
    d = lambda X, Z: np.hypot(X - 6, Z - 5.5) + 0.12 * np.sin(np.arctan2(Z - 5.5, X - 6) * 5)
    v.where("snow", lambda X, Y, Z: (d(X, Z) < 5.3) & (d(X, Z) > 4.4) & (Y >= G) & (Y < G + 0.35 - 0.8 * abs(d(X, Z) - 4.85)))
    v.where("moss_ground", lambda X, Y, Z: (d(X, Z) < 4.5) & (Y > G - 0.3) & (Y < G))
    stone(v, 6.4, 9, 4.2, 1.05, 3, glow=open)
    for k in range(9):
        a = k * 0.7 + 0.3
        if not (0.9 < a < 2.2):
            v.ball("menhir_dark", 6 + 4.1 * np.cos(a), G + 0.1, 5.5 + 4.1 * np.sin(a), 0.32, 0.3, 0.28)
    if open:
        v.box("menhir_dark", 4, G - 0.5, 4, 9, G + 0.0625, 8.4).box(None, 5, G - 1, 5, 8, G + 1, 8)
        limb(v, COLD, (6.4, G + 0.02, 8.05), (6.4, G + 0.02, 8.7), 0.09)
    return v


# ---------------------------------------------------------------- lost places
def hall():
    """The hall of a jarl: posts, long fires, a high seat, dragons on the gables. 30 x 16 m."""
    v = Vox(30, 16, 16)
    snow(v, 5, ((2, 14, 2.4, 2, 1.6), (27.5, 2, 2.4, 1.8, 1.4)))
    v.box("menhir_dark", 1.6, G - 0.5, 2.6, 28.4, G + 0.1, 13.4)
    boards(v, 2, 3, 28, 13, 3.4), v.box(L, 2.3, G - 0.0625, 3.3, 27.7, G + 0.125, 12.7)
    roof(v, 2, 28, 3, 13, G + 3.4, 5.2, bow=0.7, out=0.8)
    for x in (0.9, 29.1):
        dragon(v, x, G + 8.6, 8, -1 if x < 2 else 1, 0.62)
    for z in (2, 12):  # two doors in the long sides
        v.box(None, 6, G + 0.125, z, 8.4, G + 2.7, z + 2)
        for x in (5.7, 8.4):
            v.box(L, x, G, 2.7 if z < 5 else 12.6, x + 0.3, G + 3, 3.4 if z < 5 else 13.3)
        v.box(L, 5.5, G + 2.7, 2.7 if z < 5 else 12.6, 8.9, G + 3.05, 3.4 if z < 5 else 13.3)
    runes(v, 5.7, G + 3, 2.7, 13, 4)
    for x in (6, 11, 16, 21):
        for z in (5.6, 10.4):
            v.cyl(B, x, z, 0.25, G, G + 6.1).cyl("cloth_red", x, z, 0.27, G + 1.6, G + 1.75).cyl("sun_gold", x, z, 0.27, G + 1.75, G + 1.85)
        limb(v, B, (x, G + 5.5, 4.6), (x, G + 5.5, 11.4), 0.16)
    hearth(v, 9, 7.2, 13, 8.8, True, G + 0.125), hearth(v, 15, 7.2, 19, 8.8, False, G + 0.125)
    for x0, x1 in ((9.6, 19.6),):
        for z in (3.5, 11.6):
            v.box(L, x0, G, z, x1, G + 0.6, z + 0.9).box("lib_fur_grey", x0 + 1, G + 0.6, z, x0 + 3.4, G + 0.68, z + 0.9).box("bone_wood", x0 + 6, G + 0.6, z, x0 + 8, G + 0.68, z + 0.9)
    for x, z in ((12, 5.4), (16, 10.2)):
        v.box(L, x, G + 0.75, z, x + 3, G + 0.87, z + 0.9), v.box(B, x + 0.2, G, z + 0.3, x + 0.4, G + 0.75, z + 0.6), v.box(B, x + 2.6, G, z + 0.3, x + 2.8, G + 0.75, z + 0.6)
        v.cyl("terracotta", x + 1, z + 0.4, 0.1, G + 0.87, G + 1.1), v.cyl("bone_wood", x + 2, z + 0.5, 0.18, G + 0.87, G + 0.95)
    # the high seat
    v.box(L, 23.4, G, 5.6, 27.6, G + 0.5, 10.4).box(W, 25.6, G + 0.5, 7, 26.9, G + 1.1, 9).box(W, 26.7, G + 0.5, 6.9, 27, G + 3.4, 9.1).box("cloth_red", 25.6, G + 1.1, 7.2, 26.7, G + 1.18, 8.8)
    for z in (6.8, 9.0):
        v.box("sun_gold", 25.7, G + 1.1, z, 26.8, G + 1.6, z + 0.2), v.cyl(B, 26.8, z + 0.1, 0.16, G + 0.5, G + 4), v.ball("sun_gold", 26.8, G + 4.05, z + 0.1, 0.22)
    for z in (5, 11):
        shield(v, 27.62, G + 2.2, z, int(z) % 4, 0.5, "x")
    for i, x in enumerate((10, 13, 16, 19)):
        shield(v, x, G + 2.3, 12.62, i, 0.45), shield(v, x, G + 2.3, 3.38, i + 1, 0.45)
    barrel(v, 3.1, 11.8), barrel(v, 4, 12), barrel(v, 3.4, 10.9), bale(v, 3, G, 4)
    # a corner of the roof fell in, and the snow after it
    v.where(None, lambda X, Y, Z: (Y > G + 3.6) & (np.hypot((X - 19) / 2.6, (Z - 12.5) / 3) + 0.2 * np.sin(X * 3) * np.sin(Y * 2 + Z) < 1))
    drift(v, 19, 11.4, 1.7, 1.5, 1.3), drift(v, 14, 15.2, 9, 1.3, 1.6)
    return v


def stave():
    """A house of the old gods: roof above roof, shingles, dragons; three carved gods within. 18 x 18 m."""
    v = Vox(18, 19, 18)
    snow(v, 6, ((15.8, 15.6, 2, 2, 1.4),))
    v.box("menhir_dark", 1.4, G - 0.5, 1.4, 16.6, G + 0.25, 16.6)
    c = 9
    sq = lambda X, Z: np.maximum(abs(X - c), abs(Z - c))
    def tier(y, half, h, over, high):
        v.where(W, lambda X, Y, Z: (sq(X, Z) < half) & (sq(X, Z) > half - 0.3) & (Y >= y) & (Y < y + h))
        v.where(B, lambda X, Y, Z: (sq(X, Z) < half + 0.05) & (sq(X, Z) > half - 0.06) & (Y >= y) & (Y < y + h) & (np.floor(np.where(abs(X - c) > abs(Z - c), Z, X) * 16) % 7 == 0))
        k = half + over
        at = lambda X, Z: y + h + (k - sq(X, Z)) * high / k
        lap = lambda Y: 0.1 * ((Y * 2.4) % 1)
        v.where(W, lambda X, Y, Z: (sq(X, Z) < k) & (Y < at(X, Z) + lap(Y)) & (Y > at(X, Z) - 0.4) & (Y < y + h + high * 0.62))
        v.where("snow", lambda X, Y, Z: (sq(X, Z) < k - 0.1) & (Y >= at(X, Z)) & (Y < at(X, Z) + 0.3 + 0.12 * np.sin(X * 2 + Z)) & (Y < y + h + high * 0.62) & (np.sin(X * 0.8) + np.sin(Z * 1.1 + 1) > -0.5), over=False)
        for a in (-1, 1):
            for b in (-1, 1):
                p = (c + a * (k - 0.1), y + h + 0.1, c + b * (k - 0.1))
                limb(v, L, p, (p[0] + a * 0.35, p[1] + 0.9, p[2] + b * 0.35), 0.11, 0.05)
    v.box(L, 2.6, G + 0.1875, 2.6, 15.4, G + 0.25, 15.4)
    tier(G + 0.25, 6.3, 3.0, 1.0, 5.0)
    v.where(None, lambda X, Y, Z: (sq(X, Z) < 3.9) & (Y > G + 3) & (Y < G + 7))
    tier(G + 5.9, 4.0, 1.8, 0.8, 4.2)
    v.where(None, lambda X, Y, Z: (sq(X, Z) < 2.0) & (Y > G + 7.6) & (Y < G + 10.6))
    tier(G + 10.0, 2.1, 1.3, 0.6, 5.2)
    v.where(W, lambda X, Y, Z: (sq(X, Z) < 1.0 - (Y - G - 13) * 0.35) & (Y > G + 13) & (Y < G + 15.6))
    limb(v, "sun_gold", (c, G + 14.8, c), (c, G + 15.9, c), 0.08)
    for x in (5.6, 12.4):
        for z in (5.6, 12.4):
            v.cyl(B, x, z, 0.32, G, G + 8.5).cyl("sun_gold", x, z, 0.34, G + 2.6, G + 2.75)
    # the door, carved
    v.box(None, 7.7, G + 0.25, 2, 10.3, G + 3.0, 4)
    for x in (7.2, 10.3):
        v.box(L, x, G + 0.25, 2.5, x + 0.5, G + 3.4, 3.1), runes(v, x + 0.15, G + 3.2, 2.5, 6, int(x), "cloth_red", across=False)
    v.box(L, 6.9, G + 3.0, 2.4, 11.1, G + 3.5, 3.1), v.box("menhir_dark", 7.2, G - 0.1, 0.6, 10.8, G + 0.125, 2.6)
    # three gods and their table
    for k, (x, h) in enumerate(((6.6, 2.7), (9, 3.4), (11.4, 2.7))):
        god(v, x, G + 0.25, 13.4, h, k)
    v.box("menhir", 7.6, G + 0.25, 10.8, 10.4, G + 1.1, 11.7).cyl("sun_gold", 9, 11.2, 0.3, G + 1.1, G + 1.3, 0.42).cyl("cloth_red", 9, 11.2, 0.34, G + 1.24, G + 1.29)
    for x in (4.2, 13.8):
        v.cyl("inca_dark", x, 9, 0.12, G + 0.25, G + 1.2).cyl("inca_dark", x, 9, 0.2, G + 1.2, G + 1.45, 0.42).cyl("lib_flame", x, 9, 0.3, G + 1.45, G + 2.1, 0.04)
    return v


def god(v, x, y, z, h, k):
    """A post with a face: one has one eye, one a hammer, one a sword."""
    v.where(L, lambda X, Y, Z: (np.hypot(X - x, Z - z) < 0.42 + 0.05 * np.sin((Y - y) * 7)) & (Y >= y) & (Y < y + h - 0.9))
    v.ball(L, x, y + h - 0.5, z, 0.46, 0.55, 0.46).box(L, x - 0.09, y + h - 0.6, z - 0.58, x + 0.09, y + h - 0.35, z)
    for i, q in enumerate((-0.18, 0.18)):
        v.ball("inca_dark" if (k == 1 and i == 0) else COLD, x + q, y + h - 0.35, z - 0.42, 0.08)
    v.where(("lib_fur_grey", "bone_wood", "terracotta")[k], lambda X, Y, Z: (abs(X - x) < 0.34 - 0.3 * (y + h - 0.65 - Y)) & (Y < y + h - 0.62) & (Y > y + h - 1.6) & (Z < z - 0.2) & (Z > z - 0.52))
    v.cyl(("sun_gold", "sun_gold", "lib_iron")[k], x, z, 0.5, y + h - 0.12, y + h + 0.03, 0.42)
    if k == 0:
        limb(v, B, (x + 0.1, y + 0.7, z - 0.5), (x + 0.1, y + 1.4, z - 0.5), 0.06), v.box("lib_iron", x - 0.25, y + 0.45, z - 0.65, x + 0.45, y + 0.75, z - 0.38)
    elif k == 1:
        limb(v, B, (x + 0.55, y, z - 0.45), (x + 0.55, y + 2.9, z - 0.45), 0.05), limb(v, "lib_iron", (x + 0.55, y + 2.9, z - 0.45), (x + 0.55, y + 3.3, z - 0.45), 0.1, 0.02)
    else:
        v.box("lib_iron", x - 0.05, y + 0.2, z - 0.55, x + 0.05, y + 1.2, z - 0.45).box("sun_gold", x - 0.2, y + 1.2, z - 0.57, x + 0.2, y + 1.28, z - 0.43)


def stones():
    """Standing stones in the shape of a ship, a mound in its middle. 22 x 12 m."""
    v = Vox(22, 8, 12)
    snow(v, 7, ((11, 6, 4.2, 2.2, 1.5),))
    r = np.random.default_rng(5)
    for k in range(26):
        a = k / 26 * 2 * np.pi
        t = np.cos(a)
        x, z = 11 + 9.6 * t, 6 + 4.3 * np.sign(np.sin(a) or 1) * (1 - abs(t) ** 2.2) ** 0.9
        h = 0.9 + 2.5 * abs(t) ** 3 + r.uniform(0, 0.3)
        v.where("menhir", lambda X, Y, Z: (abs(X - x) < 0.36 - 0.05 * (Y - G)) & (abs(Z - z) < 0.27 - 0.03 * (Y - G)) & (Y >= G - 0.3) & (Y < G + h - 0.5 * abs(X - x)))
        v.where("snow", lambda X, Y, Z: (abs(X - x) < 0.3) & (abs(Z - z) < 0.22) & (Y >= G + h - 0.3) & (Y < G + h + 0.08), over=False)
    limb(v, W, (11, G + 1, 6), (11, G + 3.4, 6), 0.09), shield(v, 11, G + 1.9, 5.3, 0, 0.5)
    return v


def yard():
    """Where ships were built: one on its stocks, half planked, sails in bales. 26 x 18 m."""
    v = Vox(26, 12, 18)
    snow(v, 8, ((23, 3, 2.5, 2, 1.2), (3, 15.6, 2.6, 1.8, 1.4)))
    top, wide = hull(v, 13, 7, 21, 2.6, 3.2, y0=G + 0.6)
    r = np.random.default_rng(6)
    cut = r.uniform(-0.9, 0.9, 64)
    v.where(None, lambda X, Y, Z: (Z < 7) & (X < 13 + cut[np.clip((Y * 5).astype(int) % 64, 0, 63)] * 1.6) & (Y > G + 1.4) & (Y < G + 9))
    for x in np.arange(5, 22, 1.4):
        v.where(B, lambda X, Y, Z, x=x: (abs(X - x) < 0.12) & (abs(Z - 7) < wide(X, Y) - 0.05) & (abs(Z - 7) > wide(X, Y) - 0.32) & (Y < top(X) + 0.1) & (Y > G + 0.7))
        if int(x) % 3 == 0:
            for q in (-1, 1):
                limb(v, B, (x, G, 7 + q * 3.2), (x, G + 2.2, 7 + q * 2.3), 0.11)
            v.box(B, x - 0.3, G, 6.2, x + 0.3, G + 0.75, 7.8)
    dragon(v, 23, G + 3.6, 7, 1, 0.72)
    # a roof of sail over the bales, planks, a barrel of tar
    for x in (3.4, 9.4):
        for z in (12, 16):
            limb(v, B, (x, G, z), (x, G + (3.2 if z == 12 else 2.6), z), 0.1)
    v.where("sailcloth", lambda X, Y, Z: (X > 3) & (X < 9.8) & (Z > 11.6) & (Z < 16.4) & (abs(Y - G - 3.2 + (Z - 12) * 0.15 + 0.25 * np.sin((X - 3) / 6.8 * np.pi)) < 0.07))
    v.where("cloth_red", lambda X, Y, Z: (v.a == ids()["sailcloth"]) & (np.floor(X / 0.8) % 2 == 0))
    for x, y, z in ((4, 0, 14), (5, 0, 14), (4, 1, 14), (6, 0, 15), (4, 0, 12.0)):
        bale(v, x, G + y, z)
    for k in range(7):
        v.box((L, W)[k % 2], 13, G + (k // 4) * 0.2, 12.4 + (k % 4) * 0.5, 19.6 - (k % 3) * 0.5, G + 0.18 + (k // 4) * 0.2, 12.8 + (k % 4) * 0.5)
    barrel(v, 21.4, 13), barrel(v, 22.3, 13.4), v.cyl("inca_dark", 21.4, 13, 0.26, G + 0.8, G + 0.87)
    for k in range(3):
        limb(v, L, (14 + k * 2, G + 0.1, 15.6), (15.4 + k * 2, G + 0.1, 16.8), 0.22)
    return v


def tents():
    """A camp of two tents: crossed boards with dragon heads, sails for walls, a fire between. 18 x 14 m."""
    v = Vox(18, 9, 14)
    snow(v, 9, ((16, 12, 2, 1.8, 1.0),))
    for x0, z0, k in ((1.6, 7, 0), (10.4, 7.4, 1)):
        x1, z1, c, half, h = x0 + 5.6, z0 + 5.2, x0 + 2.8, 2.8, 3.2
        cloth = lambda X, Y, Z: (abs(abs(X - c) / half + (Y - G) / h - 1) < 0.045) & (Y >= G) & (Z > z0) & (Z < z1)
        v.where("sailcloth", cloth)
        v.where(("cloth_red", "woad")[k], lambda X, Y, Z: cloth(X, Y, Z) & (np.floor((Z - z0) / 0.65) % 2 == 0))
        v.where("sailcloth", lambda X, Y, Z: (abs(X - c) / half + (Y - G) / h < 1) & (Z > z1 - 0.12) & (Z < z1) & (Y >= G))
        for z in (z0, z1):
            for q in (-1, 1):
                limb(v, L, (c + q * (half + 0.15), G, z), (c - q * 0.55, G + h * 1.2, z), 0.11), limb(v, L, (c - q * 0.55, G + h * 1.2, z), (c - q * 1.0, G + h * 1.22, z), 0.14, 0.05)
        limb(v, B, (c, G + h, z0 - 0.3), (c, G + h, z1 + 0.3), 0.09)
        v.box("lib_fur_grey", c - 1.4, G, z0 + 1.6, c - 0.3, G + 0.15, z0 + 4)
    bale(v, 5, G, 9.8) if False else bale(v, 5, G, 10), bale(v, 14, G, 11)
    hearth(v, 7.7, 3.6, 10, 5.4, True)
    for x in (7.3, 10.4):
        limb(v, B, (x, G, 4.5), (x, G + 1.7, 4.5), 0.07)
    limb(v, B, (7, G + 1.65, 4.5), (10.7, G + 1.65, 4.5), 0.05), v.ball("inca_dark", 8.8, G + 1.0, 4.5, 0.36), limb(v, "hemp_rope", (8.8, G + 1.3, 4.5), (8.8, G + 1.6, 4.5), 0.03)
    for z, x in ((2.4, 8), (6.4, 9.6)):
        limb(v, B, (x - 0.9, G + 0.2, z), (x + 0.9, G + 0.2, z), 0.24)
    for i in range(3):
        limb(v, B, (15.6, G, 2.6 + i * 0.9), (15.9, G + 1.6, 2.6 + i * 0.9), 0.05), shield(v, 15.5, G + 0.8, 2.6 + i * 0.9, i, 0.42, "x")
    return v


def whale():
    """Ribs as high as a house, a jaw one walks through. 20 x 10 m."""
    v = Vox(20, 9, 10)
    snow(v, 10, ((14, 5, 5, 2, 0.9),))
    limb(v, "bone_wood", (6.6, G + 0.5, 5), (18.6, G + 0.15, 5.4), 0.32, 0.16)
    for k in range(8):
        x, s = 7.4 + k * 1.25, (0.8, 1, 1.05, 1, 0.9, 0.75, 0.6, 0.42)[k]
        for q in (-1, 1):
            p = [(x, G + 0.4, 5), (x + 0.1, G + 0.8 * s, 5 + q * 2.0 * s), (x + 0.2, G + 2.6 * s, 5 + q * 2.6 * s), (x + 0.5, G + 4.0 * s, 5 + q * 1.7 * s)]
            if (k, q) in ((3, 1), (5, -1)):
                p = p[:3]
            for a, b in zip(p, p[1:]):
                limb(v, "bone_wood", a, b, 0.17, 0.13)
    v.where("bone_wood", lambda X, Y, Z: (((X - 5) / 1.9) ** 2 + ((Y - G - 0.7) / 1.1) ** 2 + ((Z - 5) / 1.3) ** 2 < 1) & (Y >= G))
    for q in (-1, 1):
        limb(v, "bone_wood", (4.4, G + 0.6, 5 + q * 1.1), (2.6, G + 0.2, 5 + q * 1.9), 0.22), limb(v, "bone_wood", (2.6, G + 0.2, 5 + q * 1.9), (1.0, G + 2.8, 5 + q * 0.5), 0.22, 0.12)
        v.ball("inca_dark", 5.2, G + 1.0, 5 + q * 1.15, 0.3)
    return v


def cutting():
    """A bog where peat was cut: a trench, bricks set up to dry, a spade, a low hut of turf. 18 x 14 m."""
    v = Vox(18, 7, 14)
    snow(v, 11)
    e = lambda X, Z: np.hypot((X - 7) / 6.2, (Z - 7) / 5.4) + 0.06 * np.sin(X * 1.5) + 0.05 * np.sin(Z * 2)
    v.where("peat", lambda X, Y, Z: (e(X, Z) < 1) & (Y > G - 2) & (Y < G))
    v.where("moss_ground", lambda X, Y, Z: (e(X, Z) < 1) & (e(X, Z) > 0.74) & (Y > G - 0.2) & (Y < G))
    for i in range(3):
        for k in range(4):
            x, z = 9.6 + k * 0.8, 3.2 + i * 0.9
            for y in range(3 - (i + k) % 2):
                v.box("peat", x + (y % 2) * 0.1, G + y * 0.24, z, x + 0.55 + (y % 2) * 0.1, G + 0.22 + y * 0.24, z + 0.6 - (y % 2) * 0.15)
    limb(v, B, (8.7, G - 0.1, 8.8), (9.1, G + 1.4, 9.2), 0.05), v.box("lib_iron", 8.5, G - 0.05, 8.6, 8.95, G + 0.35, 8.85)
    # the hut
    boards(v, 13, 7.4, 17, 12.4, 1.9), v.box(None, 12.9, G, 9.2, 13.6, G + 1.8, 10.6)
    v.where("moss_ground", lambda X, Y, Z: (X > 12.7) & (X < 17.4) & (Z > 7) & (Z < 12.8) & (Y >= G + 1.9) & (Y < G + 3.5 - abs(Z - 9.9) * 0.55) & ~((X > 13.3) & (X < 16.7) & (Y < G + 3.1 - abs(Z - 9.9) * 0.55)))
    v.where("snow", lambda X, Y, Z: (X > 12.8) & (X < 17.3) & (Z > 7.1) & (Z < 12.7) & (Y >= G + 3.5 - abs(Z - 9.9) * 0.55) & (Y < G + 3.7 - abs(Z - 9.9) * 0.55))
    barrel(v, 16.1, 8.4), v.box("lib_fur_grey", 14.4, G, 11, 16.4, G + 0.2, 12)
    return v


def rows():
    """Rune stones by a way nobody walks any more. 14 x 8 m."""
    v = Vox(14, 9, 8)
    snow(v, 12)
    for x, z, h, w, s in ((3, 5, 3.4, 0.95, 1), (7.4, 5.8, 4.4, 1.15, 2), (11.4, 4.6, 2.7, 0.85, 3)):
        stone(v, x, z, h, w, s)
        drift(v, x + 0.6, z + 0.9, 1.3, 0.8, 0.8)
    return v


def catch():
    """Fishers' racks, a boat turned over, barrels. 16 x 12 m."""
    v = Vox(16, 8, 12)
    snow(v, 13, ((14.4, 10.6, 1.6, 1.4, 0.8),))
    for z in (2, 4.4):
        for x in (1.6, 5, 8.4):
            for q in (-0.7, 0.7):
                limb(v, B, (x, G, z + q), (x, G + 2.7, z - q * 0.15), 0.08)
        limb(v, B, (1.2, G + 2.5, z), (8.8, G + 2.5, z), 0.07)
        for k in range(11):
            x = 1.9 + k * 0.6
            limb(v, "lib_iron" if k % 3 else "bone_wood", (x, G + 2.4, z), (x, G + 1.75, z), 0.06, 0.13), limb(v, "bone_wood", (x, G + 1.75, z), (x, G + 1.6, z), 0.03, 0.09)
    v.where(W, lambda X, Y, Z: (Y >= G) & (Y < G + 1.4) & (abs(Z - 9) < 1.5 * np.sqrt(np.clip(1 - ((X - 6) / 4.4) ** 2, 0, 1)) * np.sqrt(np.clip(1 - ((Y - G) / 1.4) ** 2, 0, 1)) + 0.05 * (((Y - G) / 0.3) % 1) * (abs(X - 6) < 4.2)))
    limb(v, B, (1.8, G + 1.0, 9), (10.2, G + 1.0, 9), 0.1), limb(v, B, (3, G + 1.42, 9), (9, G + 1.42, 9), 0.09)
    v.where("snow", lambda X, Y, Z: (np.roll(v.a, 2, 1) == ids()[W]) & (Y > G + 1.0) & (Y < G + 1.7) & (Z > 8.8), over=False)
    barrel(v, 12, 3), barrel(v, 12.9, 3.4), barrel(v, 12.2, 4)
    limb(v, L, (11.4, G + 0.1, 7), (15, G + 0.1, 8.2), 0.07), limb(v, L, (11.2, G + 0.1, 7.6), (14.8, G + 0.1, 8.8), 0.07)
    return v


SITES = {
    "n_ship": ship, "n_house": house, "n_house_open": lambda: house(True), "n_fishing": fishing, "n_fishing_open": lambda: fishing(True), "n_melt": melt, "n_melt_open": lambda: melt(True),
    "n_hall": hall, "n_stave": stave, "n_stones": stones, "n_yard": yard, "n_tents": tents, "n_whale": whale, "n_cutting": cutting, "n_rows": rows, "n_catch": catch,
}


# ---------------------------------------------------------------- the halls below
def niche():
    """A berth in the wall: one who sleeps standing, ice over him."""
    v = Vox(3, 3, 1)
    v.box("menhir_dark", 0, 0, 0, 3, 3, 1).box(None, 0.7, 0.2, 0.2, 2.3, 2.8, 1)
    for x in (0.5, 2.3):
        v.box(W, x, 0, 0.8, x + 0.2, 3, 1.0)
    v.box(W, 0.5, 2.75, 0.8, 2.5, 3, 1.0), runes(v, 0.75, 2.95, 1, 6, 3, "cloth_red")
    limb(v, "lib_fur_grey", (1.5, 0.3, 0.5), (1.5, 1.7, 0.5), 0.34, 0.4), v.ball("bone_wood", 1.5, 2.0, 0.5, 0.22).cyl("inca_dark", 1.5, 0.5, 0.25, 2.05, 2.4, 0.05)
    for x in (1.42, 1.58):
        v.ball(COLD, x, 2.02, 0.71, 0.04)
    shield(v, 1.5, 1.2, 0.84, 0, 0.42)
    v.where("su_ice", lambda X, Y, Z: (X > 0.7) & (X < 2.3) & (Y < 0.75 + 0.35 * np.sin(X * 4)) & (Y > 0.2) & (Z > 0.86) & (Z < 0.95), over=False)
    return v


def arch():
    v = Vox(5, 5, 1)
    v.box("menhir_dark", 1, 0, 0, 4, 4.4, 1).box(None, 1.08, 0, 0, 3.92, 3.55, 1)
    for x in (1, 3.75):
        v.box(W, x, 0, 0.7, x + 0.25, 3.6, 1), runes(v, x + 0.03, 3.3, 1, 7, int(x * 4), "cloth_red", across=False)
    v.box(W, 1, 3.55, 0, 4, 3.8, 1)
    for q in (-1, 1):
        limb(v, L, (2.5 - q * 0.5, 3.75, 0.9), (2.5 + q * 1.1, 4.35, 0.9), 0.1, 0.06)
    v.ball("sun_gold", 2.5, 4.05, 0.95, 0.16)
    return v


def tomb():
    """A small boat for a grave: someone lies in it under his shield."""
    v = Vox(2, 2, 3)
    v.box("menhir_dark", 0.3, 0, 0.3, 1.7, 0.15, 2.7)
    w = lambda Y, Z: 0.85 * np.sqrt(np.clip(1 - ((Z - 1.5) / 1.45) ** 2, 0, 1)) * np.sqrt(np.clip((Y - 0.1) * 1.5, 0, 1))
    h = lambda Z: 0.75 + 0.5 * abs((Z - 1.5) / 1.45) ** 3
    v.where(W, lambda X, Y, Z: (abs(X - 1) < w(Y, Z)) & (Y < h(Z)) & (Y > 0.1))
    v.where("lib_fur_grey", lambda X, Y, Z: (abs(X - 1) < w(Y, Z) - 0.14) & (Y > 0.55) & (Y < 0.68))
    v.where(None, lambda X, Y, Z: (abs(X - 1) < w(Y, Z) - 0.12) & (Y >= 0.68))
    limb(v, "lib_fur_grey", (1, 0.75, 0.9), (1, 0.75, 2.2), 0.25, 0.15), v.ball("bone_wood", 1, 0.85, 0.62, 0.17)
    v.where("cloth_red", lambda X, Y, Z: (np.hypot(X - 1, Z - 1.35) < 0.4) & (Y > 0.96) & (Y < 1.04)), v.ball("lib_iron", 1, 1.05, 1.35, 0.1)
    v.box("lib_iron", 0.45, 0.95, 1.0, 0.52, 1.0, 2.0)
    limb(v, W, (1, 1.1, 0.12), (1, 1.75, 0.2), 0.09, 0.07), v.ball(W, 1, 1.75, 0.3, 0.14)
    return v


def brazier(on):
    """A bowl of iron on three legs."""
    v = Vox(1, 2, 1)
    for a in range(3):
        b = a * 2.1 + 0.5
        limb(v, "inca_dark", (0.5 + 0.36 * np.cos(b), 0, 0.5 + 0.36 * np.sin(b)), (0.5 + 0.14 * np.cos(b), 0.95, 0.5 + 0.14 * np.sin(b)), 0.05)
    v.cyl("inca_dark", 0.5, 0.5, 0.16, 0.75, 1.12, 0.46).cyl("lib_iron", 0.5, 0.5, 0.465, 1.04, 1.1).cyl("peat", 0.5, 0.5, 0.38, 1.06, 1.16)
    if on:
        v.cyl("lib_ember", 0.5, 0.5, 0.36, 1.12, 1.22).cyl("lib_flame", 0.5, 0.5, 0.28, 1.22, 1.6, 0.15).cyl("lib_flame", 0.47, 0.52, 0.13, 1.6, 1.94, 0.03)
    return v


def lamp():
    v = Vox(1, 1, 1)
    v.box("inca_dark", 0.44, 0.1, 0, 0.56, 0.5, 0.06)
    limb(v, "inca_dark", (0.5, 0.2, 0.03), (0.5, 0.2, 0.42), 0.05)
    v.cyl("inca_dark", 0.5, 0.45, 0.12, 0.16, 0.32, 0.24).cyl("lib_flame", 0.5, 0.45, 0.2, 0.32, 0.9, 0.04)
    return v


def ring():
    """A wheel hung from the roof, candles round it."""
    v = Vox(3, 2, 3)
    v.where(L, lambda X, Y, Z: (abs(np.hypot(X - 1.5, Z - 1.5) - 1.2) < 0.11) & (Y > 0.4) & (Y < 0.6))
    for k in range(4):
        limb(v, L, (1.5 + 1.2 * np.cos(k * np.pi / 4), 0.5, 1.5 + 1.2 * np.sin(k * np.pi / 4)), (1.5 - 1.2 * np.cos(k * np.pi / 4), 0.5, 1.5 - 1.2 * np.sin(k * np.pi / 4)), 0.06)
    for k in range(8):
        x, z = 1.5 + 1.2 * np.cos(k * np.pi / 4), 1.5 + 1.2 * np.sin(k * np.pi / 4)
        v.cyl("bone_wood", x, z, 0.08, 0.6, 0.85).cyl("lib_flame", x, z, 0.08, 0.85, 1.15, 0.02)
        if k % 2 == 0:
            limb(v, "hemp_rope", (x, 0.6, z), (1.5, 1.95, 1.5), 0.03)
    return v


def idol():
    v = Vox(1, 4, 1)
    god(v, 0.5, 0, 0.55, 3.3, 1)
    return v


def goods():
    v = Vox(2, 1, 1)
    barrel(v, 0.45, 0.5, 0, 1.05), barrel(v, 1.2, 0.62, 0, 0.8)
    v.box(L, 1.45, 0, 0.1, 1.95, 0.4, 0.5).box("inca_dark", 1.45, 0.16, 0.09, 1.95, 0.22, 0.51)
    return v


def debris():
    v = Vox(2, 1, 2)
    r = np.random.default_rng(15)
    for k in range(6):
        a, x, z = r.uniform(0, 3.1), r.uniform(0.6, 1.4), r.uniform(0.6, 1.4)
        limb(v, (W, L)[k % 2], (x - 0.7 * np.cos(a), 0.08 + k * 0.05, z - 0.7 * np.sin(a)), (x + 0.7 * np.cos(a), 0.1 + k * 0.08, z + 0.7 * np.sin(a)), 0.08)
    v.where("snow", lambda X, Y, Z: Y < 0.35 - 0.3 * np.hypot(X - 1, Z - 1), over=False)
    v.ball("bone_wood", 1.2, 0.5, 0.9, 0.16)
    return v


def tablet(n):
    """A small rune stone: over a line of runes a stroke for each winter somebody ruled."""
    v = Vox(1, 2, 1)
    v.where("menhir", lambda X, Y, Z: (Z > 0.36) & (Z < 0.64) & (abs(X - 0.5) < 0.42 - 0.04 * Y) & ((Y < 1.45) | (np.hypot(X - 0.5, Y - 1.45) < 0.37)))
    v.box("snow", 0.05, 0, 0.2, 0.95, 0.12, 0.85)
    v.where("cloth_red", lambda X, Y, Z: (Z > 0.6) & (Z < 0.69) & (abs(np.hypot((X - 0.5) / 0.3, (Y - 1.5) / 0.2) - 0.85) < 0.13))
    for k in range(n):
        x = 0.5 + (k - (n - 1) / 2) * 0.16
        v.box("cloth_red", x - 0.045, 0.72, 0.6, x + 0.045, 1.2, 0.69)
    runes(v, 0.2, 0.62, 0.64, 3, n + 20, "inca_dark")
    return v


def ferryman():
    """The Ferrywoman: a hooded one of wood in the bow of a small boat, a hand held out."""
    v = Vox(2, 3, 2)
    w = lambda Y, X: 0.62 * np.sqrt(np.clip(1 - ((X - 1) / 0.98) ** 2, 0, 1)) * np.sqrt(np.clip(Y * 2, 0, 1))
    v.where(W, lambda X, Y, Z: (abs(Z - 1) < w(Y, X)) & (Y < 0.55 + 0.4 * abs(X - 1) ** 3))
    v.where(None, lambda X, Y, Z: (abs(Z - 1) < w(Y, X) - 0.12) & (Y > 0.3))
    v.where("inca_dark", lambda X, Y, Z: (np.hypot(X - 0.75, Z - 1) < 0.42 - 0.12 * (Y - 0.3)) & (Y > 0.3) & (Y < 2.0))
    v.ball("inca_dark", 0.75, 2.1, 1, 0.3, 0.36, 0.3).ball("bone_wood", 0.78, 2.05, 1.12, 0.2)
    for q in (0.68, 0.88):
        v.ball(COLD, q, 2.1, 1.31, 0.045)
    limb(v, "inca_dark", (0.95, 1.6, 1.1), (1.15, 1.25, 1.55), 0.11, 0.08), v.ball("bone_wood", 1.17, 1.2, 1.62, 0.1, 0.05, 0.12)
    limb(v, B, (1.6, 0.2, 0.8), (1.45, 2.7, 0.9), 0.05)
    v.box("inca_dark", 1.3, 2.3, 0.75, 1.62, 2.7, 1.05).box("lib_flame", 1.36, 2.36, 1.0, 1.56, 2.62, 1.08)
    return v


def armring():
    v = Vox(1, 1, 1)
    v.where("sun_gold", lambda X, Y, Z: (np.hypot(np.hypot(X - 0.5, Z - 0.5) - 0.24, Y - 0.4) < 0.07 + 0.02 * np.sin(np.arctan2(Z - 0.5, X - 0.5) * 9)) & ~((abs(X - 0.5) < 0.07) & (Z > 0.5)))
    for x in (0.4, 0.6):
        v.ball("sun_gold", x, 0.4, 0.73, 0.1)
    return v


def post():
    v = Vox(1, 5, 1)
    v.cyl("menhir_dark", 0.5, 0.5, 0.48, 0, 0.3).cyl(L, 0.5, 0.5, 0.36, 0.3, 5, 0.33)
    for k in range(48):
        a = k * 0.42
        v.ball(W, 0.5 + 0.34 * np.cos(a), 0.6 + k * 0.08, 0.5 + 0.34 * np.sin(a), 0.09)
    v.cyl("sun_gold", 0.5, 0.5, 0.42, 4.5, 4.62).box(W, 0.05, 4.7, 0.05, 0.95, 5, 0.95)
    return v


# ---------------------------------------------------------------- what players grow, burn, build and set down
def barley(stage):
    """1 to 4: from shoots to ears with long beards; 5: a wild tuft."""
    v = Vox(1, 1, 1)
    r = np.random.default_rng(stage + 80)
    h = (0.22, 0.45, 0.72, 0.8, 0.78)[stage - 1]
    ripe = stage >= 4
    for _ in range((9, 13, 16, 18, 14)[stage - 1]):
        x, z = r.uniform(0.12, 0.88, 2)
        k, a = h * r.uniform(0.8, 1.05), r.uniform(0, 6.28)
        tx, tz = np.clip([x + 0.1 * np.cos(a), z + 0.1 * np.sin(a)], 0.06, 0.94)
        limb(v, "thatch" if ripe else "lib_leaf_light", (x, 0, z), (tx, k, tz), 0.03)
        if stage >= 3:
            limb(v, "sun_gold" if False else ("bone_wood" if ripe else "lib_leaf_light"), (tx, k - 0.12, tz), (np.clip(tx + 0.09 * np.cos(a), 0.05, 0.95), min(0.97, k + 0.1), np.clip(tz + 0.09 * np.sin(a), 0.05, 0.95)), 0.055, 0.04)
    return v


def folded():
    v = Vox(1, 1, 1)
    bale(v, 0, 0, 0)
    return v


def bricks():
    """Peat, cut in bricks."""
    v = Vox(1, 1, 1)
    v.box("peat", 0, 0, 0, 1, 1, 1)
    return v


def fireplace():
    """A hearth of stones with a peat fire that keeps."""
    v = Vox(1, 1, 1)
    v.cyl("peat", 0.5, 0.5, 0.42, 0, 0.12)
    for k in range(9):
        a = k * 0.7
        v.ball(("menhir", "menhir_dark")[k % 2], 0.5 + 0.38 * np.cos(a), 0.12, 0.5 + 0.38 * np.sin(a), 0.13, 0.13, 0.12)
    for x, z in ((0.32, 0.4), (0.5, 0.55), (0.42, 0.28)):
        v.box("peat", x, 0.1, z, x + 0.28, 0.24, z + 0.16)
    v.cyl("lib_ember", 0.5, 0.5, 0.24, 0.2, 0.28).cyl("lib_flame", 0.5, 0.5, 0.2, 0.28, 0.55, 0.12).cyl("lib_flame", 0.46, 0.53, 0.1, 0.55, 0.82, 0.02)
    return v


def skiff():
    """A boat for two, with a striped sail. Its bow looks along +x. 5 x 5 x 2.4 m, the water at 0.45 m."""
    v = Vox(5, 5, 3)
    hull(v, 2.5, 1.5, 4.9, 0.82, 0.95, y0=0, thick=0.12)
    v.where(L, lambda X, Y, Z: (abs(X - 2.5) < 1.75) & (abs(Z - 1.5) < 0.62 * np.sqrt(np.clip(1 - ((X - 2.5) / 2.3) ** 2, 0, 1))) & (Y > 0.4) & (Y < 0.5))
    for x in (0.95, 2.0):
        v.box(B, x, 0.62, 0.95, x + 0.3, 0.72, 2.05)
    limb(v, B, (2.9, 0.4, 1.5), (2.9, 4.8, 1.5), 0.08, 0.06), limb(v, B, (3.0, 4.4, 0.3), (3.0, 4.4, 2.7), 0.06)
    on = lambda X, Y, Z: (abs(X - 3.05 - 0.45 * np.sin(np.clip((Y - 2.0) / 2.4, 0, 1) * np.pi) * np.cos((Z - 1.5) / 1.2 * 1.2)) < 0.05) & (abs(Z - 1.5) < 1.15) & (Y > 2.0) & (Y < 4.4)
    v.where("sailcloth", on), v.where("cloth_red", lambda X, Y, Z: on(X, Y, Z) & (np.floor((Z + 0.05) / 0.4) % 2 == 0))
    for z in (0.75, 2.25):
        limb(v, "hemp_rope", (2.9, 4.7, 1.5), (2.2, 0.9, z), 0.025)
    dragon(v, 4.55, 1.05, 1.5, 1, 0.24), limb(v, L, (0.25, 1.0, 2.1), (0.1, 0.05, 2.15), 0.06, 0.1)
    return v


PARTS = {
    "n_niche": niche, "n_arch": arch, "n_tomb": tomb, "n_brazier": lambda: brazier(False), "n_brazier_on": lambda: brazier(True), "n_lamp": lamp, "n_wheel": ring, "n_god": idol, "n_goods": goods, "n_debris": debris,
    "n_post": post, "n_ferry": ferryman, "n_armring": armring, **{f"n_tablet{n}": lambda n=n: tablet(n) for n in (1, 2, 3, 4)},
    **{f"b_barley{n}": lambda n=n: barley(n) for n in (1, 2, 3, 4)}, "b_wild_barley": lambda: barley(5), "i_sailcloth": folded, "i_peat": bricks, "i_hearth": fireplace, "skiff": skiff,
}

if __name__ == "__main__":
    want = sys.argv[1:]
    for name, make in SITES.items():
        if not want or name in want:
            make().save_site(name, "a site of the snowfields, made in sources/lands/norse.py", DEEP)
    from rome import spiral as winding
    for name, make in {**PARTS, **{f"n_spiral{w}_{k}": lambda w=w, k=k: winding(w, k, "menhir_dark") for w in (3, 5) for k in range(4)}}.items():
        if not want or name in want:
            make().save(name, "a piece of the snowfields, made in sources/lands/norse.py")
