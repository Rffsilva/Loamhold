"""What stands in the forest: the silent grove, stone rings, round houses, camps, and the pieces of the barrow.
Run: python3 sources/lands/celt.py [names]    (see rome.py: the same way of building, the same sizes of pieces)"""
import sys
import numpy as np
from vox import Vox, ids

DEEP = 3


def limb(v, m, a, b, r0, r1=None, over=True):
    """A round beam from a to b (metres), r0 thick at a and r1 at b."""
    r1 = r0 if r1 is None else r1
    a, b = np.array(a, float), np.array(b, float)
    r = max(r0, r1)
    lo = np.maximum(0, np.floor((np.minimum(a, b) - r) * 16)).astype(int)
    hi = np.minimum(v.a.shape, np.ceil((np.maximum(a, b) + r) * 16).astype(int) + 1)
    if (hi <= lo).any():
        return
    X, Y, Z = np.meshgrid(*[(np.arange(p, q) + 0.5) / 16 for p, q in zip(lo, hi)], indexing="ij", sparse=True)
    d = b - a
    t = np.clip(((X - a[0]) * d[0] + (Y - a[1]) * d[1] + (Z - a[2]) * d[2]) / max(1e-6, d @ d), 0, 1)
    on = (X - a[0] - t * d[0]) ** 2 + (Y - a[1] - t * d[1]) ** 2 + (Z - a[2] - t * d[2]) ** 2 <= (r0 + (r1 - r0) * t) ** 2
    s = v.a[lo[0] : hi[0], lo[1] : hi[1], lo[2] : hi[2]]
    s[on if over else on & (s == 0)] = ids()[m] if m else 0


def branch(v, m, rnd, at, way, long, r, left, ends):
    """A bough that twists, thins and splits."""
    way = way / np.linalg.norm(way)
    for _ in range(2):
        to = at + way * long / 2
        limb(v, m, at, to, r, r * 0.82)
        at, r = to, r * 0.82
        way = way + rnd.normal(0, 0.28, 3)
        way /= np.linalg.norm(way)
    if left == 0 or r < 0.09:
        ends.append((at, way))
        return
    for k in range(2 if rnd.random() < 0.75 else 3):
        side = rnd.normal(0, 0.75, 3)
        side[1] = abs(side[1]) * 0.4
        branch(v, m, rnd, at, way + side, long * rnd.uniform(0.66, 0.86), r * rnd.uniform(0.62, 0.8), left - 1, ends)


def spiral(v, cx, cy, z, r, m="spiral_glow", turns=2.6):
    """An old spiral, cut into a face that looks along z."""
    for t in np.arange(0, turns * 2 * np.pi, 0.04):
        q = r * t / (turns * 2 * np.pi)
        x, y = cx + np.cos(t) * q, cy + np.sin(t) * q
        v.box(m, x - 0.035, y - 0.035, z, x + 0.035, y + 0.035, z + 0.0625 * 1.5)


def standing(h, w=1.1, d=0.7, seed=0, lean=0.0, carve=True, glow=True):
    """A standing stone: rough, leaning, moss at its foot, a spiral on its face. Its foot is at the middle of the floor."""
    v = Vox(4, int(h) + 2, 4)
    r = np.random.default_rng(seed)
    a, b, c = r.uniform(-0.12, 0.12, 3)
    v.where("menhir", lambda X, Y, Z: (abs(X - 2 - lean * Y - a * np.sin(Y * 2.1)) < w / 2 * (1 - 0.32 * (Y / h) ** 2) + b * np.sin(Y * 3 + 1)) & (abs(Z - 2 - c * np.sin(Y * 1.7)) < d / 2 * (1 - 0.25 * (Y / h) ** 3)) & (Y < h - 0.5 * abs(X - 2 - lean * h) * (1 + a * 5)))
    if carve:
        spiral(v, 2 + lean * h * 0.55, h * 0.58, 2 + d / 2 * 0.9 - 0.02, w * 0.33, "spiral_glow" if glow else "menhir_dark")
    v.grow(("menhir",), "moss_ground", 0.22, seed + 3, 0.8)
    return v


def skull(v, x, y, z, s=0.45, antlers=True, m="bone_wood"):
    """A stag's skull that looks along +z, its antlers wide."""
    v.box(m, x - s * 0.35, y, z, x + s * 0.35, y + s * 0.7, z + s * 0.55).box(m, x - s * 0.2, y - s * 0.55, z + s * 0.2, x + s * 0.2, y + s * 0.1, z + s * 0.62)
    v.box("barrow_earth", x - s * 0.28, y + s * 0.2, z + s * 0.5, x - s * 0.08, y + s * 0.45, z + s * 0.58).box("barrow_earth", x + s * 0.08, y + s * 0.2, z + s * 0.5, x + s * 0.28, y + s * 0.45, z + s * 0.58)
    if antlers:
        for q in (-1, 1):
            p = [(0.25, 0.7), (0.8, 1.2), (1.15, 1.9), (0.95, 2.6)]
            for (a, b), (c, d) in zip(p, p[1:]):
                limb(v, m, (x + q * a * s, y + b * s, z + s * 0.25), (x + q * c * s, y + d * s, z + s * 0.25), 0.07 * s / 0.45)
            limb(v, m, (x + q * 0.8 * s, y + 1.2 * s, z + s * 0.25), (x + q * 0.55 * s, y + 2 * s, z + s * 0.3), 0.055 * s / 0.45)
            limb(v, m, (x + q * 1.15 * s, y + 1.9 * s, z + s * 0.25), (x + q * 1.6 * s, y + 2.3 * s, z + s * 0.2), 0.055 * s / 0.45)


def ground(v, x0, z0, x1, z1, seed=1, m="moss_ground"):
    """The forest floor for a site: earth, moss over it, bare patches."""
    v.box("dirt", x0, 0, z0, x1, DEEP, z1).box(m, x0, DEEP - 0.0625 * 2, z0, x1, DEEP, z1)


def ferns(v, n, seed, keep=None, G=DEEP):
    """Ferns round about, in columns one can walk through."""
    r = np.random.default_rng(seed)
    sx, _, sz = [k / 16 for k in v.a.shape]
    for _ in range(n):
        x, z = r.uniform(0.6, sx - 0.6), r.uniform(0.6, sz - 0.6)
        if keep and keep(x, z):
            continue
        fern(v, x, G, z, r)


def fern(v, x, y, z, r):
    for k in range(7):
        a, long = k * 0.9 + r.uniform(0, 0.6), r.uniform(0.35, 0.6)
        for t in np.arange(0.08, 1, 0.07):
            px, pz, py = x + np.cos(a) * long * t, z + np.sin(a) * long * t, y + 0.55 * np.sin(t * 2.4) * long / 0.5
            for side in (-1, 0, 1):
                w = side * 0.1 * (1.1 - t)
                i, j, k2 = int((px - np.sin(a) * w) * 16), int(py * 16), int((pz + np.cos(a) * w) * 16)
                if 0 <= i < v.a.shape[0] and 0 <= k2 < v.a.shape[2] and 0 <= j < v.a.shape[1] and v.a[i, j, k2] == 0:
                    v.a[i, j, k2] = ids()["fern_tip" if t > 0.75 else "fern"]


def ribbons(v, ends, rnd, n, mats=("woad", "cloth_white", "cloth_red")):
    for i in rnd.permutation(len(ends))[:n]:
        (x, y, z), _ = ends[i]
        long = rnd.uniform(0.9, 2.2)
        m = mats[rnd.integers(len(mats))]
        for k in range(int(long * 8)):
            q = np.sin(k * 0.6 + i) * 0.06
            v.box(m, x - 0.06 + q, y - 0.1 - k / 8 - 0.125, z - 0.03, x + 0.07 + q, y - 0.1 - k / 8, z + 0.035)


# ---------------------------------------------------------------- the sites
def grove():
    """The silent grove: a giant dead tree, white as bone, in a ring of tilted stones; between its roots, a gap."""
    v = Vox(34, 32, 34)
    G = DEEP
    ground(v, 0, 0, 34, 34)
    X, Z = np.meshgrid((np.arange(544) + 0.5) / 16, (np.arange(544) + 0.5) / 16, indexing="ij")
    R = np.hypot(X - 17, Z - 18)
    ringy = np.sin(R * 1.6 + np.arctan2(Z - 18, X - 17)) > 0.86  # a spiral worn into the moss by many feet
    v.a[:, G * 16 - 2 : G * 16, :][np.broadcast_to((ringy & (R < 13.5) & (R > 5))[:, None, :], (544, 2, 544))] = ids()["dirt"]
    v.a[:, : G * 16, :][np.broadcast_to((R > 16.4)[:, None, :], (544, G * 16, 544))] = 0
    rnd = np.random.default_rng(11)
    c = np.array([17.5, G, 20.5])
    W, D = "bone_wood", "bone_wood_dark"
    # the trunk: strands that wind about each other
    for k in range(7):
        a0 = k * 2 * np.pi / 7
        p = None
        for y in np.arange(-1, 12.5, 0.5):
            a = a0 + y * 0.13
            r = 1.75 * (1 - 0.035 * y) + 1.4 * np.exp(-max(0, y) * 0.9)
            q = c + (np.cos(a) * r, y, np.sin(a) * r)
            if p is not None:
                limb(v, W if k % 3 else D, p, q, 0.95 - 0.028 * y)
            p = q
    v.cyl(W, c[0], c[2], 1.7, G, G + 12.5, 1.1)
    # roots, two of them on both sides of the gap
    for a, long in ((-2.05, 6.5), (-1.09, 6.5), (0.2, 7), (0.95, 6), (1.8, 7), (2.6, 6), (3.5, 7.5)):
        p = c + (np.cos(a) * 2, 1.7, np.sin(a) * 2)
        for t in np.linspace(0.15, 1, 7):
            b = a + np.sin(t * 5 + a * 3) * 0.12
            q = c + (np.cos(b) * (2 + long * t), 1.7 * (1 - t) ** 1.4 + 0.1, np.sin(b) * (2 + long * t))
            limb(v, W, p, q, 0.62 * (1.12 - t), 0.62 * (1.0 - t) + 0.1)
            p = q
    # the crown
    ends = []
    for k in range(6):
        a = k * 1.05 + 0.3
        branch(v, W, rnd, c + (np.cos(a) * 0.9, 11 + (k % 3) * 0.8, np.sin(a) * 0.9), np.array([np.cos(a), 0.55 + 0.25 * (k % 2), np.sin(a)]), 5.2, 0.62, 4, ends)
    for a, y in ((-1.2, 8), (2.4, 7.2), (0.4, 9)):
        branch(v, D, rnd, c + (np.cos(a) * 1.3, y, np.sin(a) * 1.3), np.array([np.cos(a), 0.35, np.sin(a)]), 3.6, 0.36, 2, ends)
    low = [e for e in ends if e[0][1] < G + 24 and 2 < e[0][0] < 32 and 2 < e[0][2] < 32]
    ribbons(v, low, rnd, 34)
    # skulls hang over the way in and look at who comes
    for x, y, z, s in ((17.5, G + 6.4, 17.2, 1.0), (14.9, G + 4.9, 16.9, 0.55), (20.1, G + 5.1, 16.9, 0.55)):
        b = Vox(4, 5, 2)
        skull(b, 2, 1.2, 0.4, s)
        b.a = b.a[:, :, ::-1]
        v.put(b, x - 2, y - 1.2, z - 1.9)
    # the gap: 5 x 5 m of dark between two roots
    v.box("barrow_earth", 14, 0, 11, 21, G, 18)
    v.box("menhir", 14.5, G - 0.5, 11.5, 20.5, G + 0.0625 * 2, 17.5)
    v.box(None, 15, 0, 12, 20, G + 3.4, 17)
    limb(v, W, (14.2, G + 0.2, 12), (15.2, G + 3.6, 17.2), 0.5, 0.75), limb(v, W, (20.8, G + 0.2, 12), (19.8, G + 3.6, 17.2), 0.5, 0.75)
    v.box(None, 15, 0, 12, 20, G + 2.4, 17)
    # the ring of stones
    for k in range(11):
        a = k * 2 * np.pi / 11 + np.pi / 2 + 0.285
        s = standing(3.2 + (k * 7 % 5) * 0.45, 1.2 + (k % 3) * 0.2, 0.8, k, (-0.16, 0.1, 0.2, -0.08, 0.13)[k % 5])
        x, z = 17 + np.cos(a) * 13, 18 + np.sin(a) * 13
        if z > 32 or z < 1.5:
            continue
        turn = 0 if np.sin(a) < -0.7 else 2 if np.sin(a) > 0.7 else (1 if np.cos(a) > 0 else 3)
        v.put(s, x - 2, G - 0.4, z - 2, turn)
    # a stone to lay gifts on, bowls, candles of tallow
    v.box("menhir_dark", 23.6, G, 11.6, 26.2, G + 0.9, 13).box("menhir", 23.3, G + 0.9, 11.3, 26.5, G + 1.15, 13.3)
    for x, z in ((23.8, 11.8), (25, 12.6), (26, 11.9), (11, 10.5), (11.5, 11.1), (13, 9.4), (22, 9.2)):
        y = G + 1.15 if x > 23 else G
        v.cyl("cloth_white", x, z, 0.08, y, y + 0.3).cyl("spiral_glow", x, z, 0.05, y + 0.3, y + 0.42)
    v.grow(("bone_wood", "bone_wood_dark"), "oak_moss", 0.05, 5, 1.4)
    ferns(v, 90, 4, lambda x, z: np.hypot(x - 17, z - 18) > 15.6 or np.hypot(x - 17, z - 18) < 8.5)
    return v


def fallen(open=False):
    """A fallen oak as thick as a house, hollow; open: somebody has swept the floor inside, and dug."""
    v = Vox(16, 9, 9)
    G = DEEP
    ground(v, 0, 0, 16, 9, 2)
    cy = G + 2.0
    v.where("bark", lambda X, Y, Z: (np.hypot(Y - cy, Z - 4.5) < 2.75 + 0.12 * np.sin(np.arctan2(Y - cy, Z - 4.5) * 9)) & (X > 1.5 + 0.7 * np.sin(np.arctan2(Y - cy, Z - 4.5) * 5)) & (X < 13.6))
    v.where("lib_wood_dark", lambda X, Y, Z: (np.hypot(Y - cy, Z - 4.5) < 2.3) & (X > 1.5) & (X < 13.7) & (Y > G - 0.3))
    v.where(None, lambda X, Y, Z: (np.hypot(Y - cy, Z - 4.5) < 2.05) & (X < 12.9) & (Y >= G))
    for z, y in ((3, 1.2), (5.8, 1.6), (4.4, 3.4)):  # its roots, torn out of the ground
        limb(v, "bark", (13.4, G + y, z), (15.4, G + y * 1.5 - 0.6, z + (z - 4.5) * 0.8), 0.45, 0.14)
        limb(v, "bark", (14.4, G + y * 1.2, z), (15.6, G + y + 0.9, z + (4.5 - z) * 0.5), 0.2, 0.08)
    limb(v, "bark", (5, G + 4, 5.5), (4, G + 5.7, 7.6), 0.4, 0.2)
    v.grow(("bark",), "moss_ground", 0.42, 9, 1.8)
    if open:
        v.box("dirt", 1.5, G - 0.2, 3, 12.9, G, 6)
        v.box("menhir", 8.5, G - 0.4, 2.5, 12.5, G, 6.5).box(None, 9, 0, 3, 12, G + 1.4, 6)
        v.cyl("woad", 2.2, 2.55, 0.05, G + 1.9, G + 3.4)
        skull(v, 2.4, G + 0.05, 2.7, 0.35, False)
        v.cyl("cloth_white", 7.6, 3, 0.09, G, G + 0.35).cyl("spiral_glow", 7.6, 3, 0.05, G + 0.35, G + 0.47)
    ferns(v, 26, 6, lambda x, z: 1.5 < z < 7.5)
    return v


def boulder(open=False):
    """A great mossy stone. Open: one side of it is clean, and there is a hole where it was rolled from."""
    v = Vox(9, 8, 10)
    G = DEEP
    ground(v, 0, 0, 9, 10, 3)
    v.ball("menhir", 4.5, G + 1.2, 2.9, 2.7, 2.2, 2.0).ball("menhir", 3, G + 0.6, 3.2, 1.7, 1.5, 1.5)
    v.a[:, : G * 16 - 2, :][v.a[:, : G * 16 - 2, :] == ids()["menhir"]] = ids()["dirt"]
    v.grow(("menhir",), "moss_ground", 0.55, 21, 1.6)
    if open:
        v.box("barrow_earth", 2.4, G - 1, 5, 6.6, G, 9.4).box(None, 3, 0, 5, 6, G + 1.6, 9)
        v.box(None, 3, 0, 6, 6, G + 2, 9)
        for x in (2.5, 6.1):
            v.box("bark", x, G - 0.8, 5.6, x + 0.35, G + 0.2, 9.3)
        spiral(v, 4.6, G + 1.4, 4.86, 0.5)
        v.box("dirt", 0.8, G, 6.2, 2, G + 0.35, 8.6).box("dirt", 1, G + 0.35, 6.8, 1.7, G + 0.6, 8)
    ferns(v, 22, 8, lambda x, z: 2 < x < 7.2)
    return v


def spring(dry=False):
    """A holy spring under a thorn full of rags: each a wish. Dry: the water has gone, down."""
    v = Vox(7, 10, 7)
    G = DEEP
    ground(v, 0, 0, 7, 7, 4)
    for a in np.arange(0, 6.28, 0.52):
        x, z = 3.5 + np.cos(a) * 1.35, 3.5 + np.sin(a) * 1.35
        v.ball("menhir", x, G + 0.15, z, 0.45, 0.4 + 0.12 * np.sin(a * 3), 0.42)
    v.box("menhir_dark", 2.2, 0, 2.2, 4.8, G - 0.1, 4.8).box(None, 3, 0, 3, 4, G + 1, 4)
    if not dry:
        v.box("water", 3, 0, 3, 4, G - 0.2, 4)
    rnd, ends = np.random.default_rng(6), []
    limb(v, "bark", (1.2, G - 1, 5.7), (1.7, G + 2.3, 5.2), 0.32, 0.24)
    for w in ((1, 0.55, -0.7), (-0.3, 0.8, -0.5), (0.5, 0.9, 0.35)):
        branch(v, "bark", rnd, np.array([1.7, G + 2.2, 5.2]), np.array(w), 1.9, 0.2, 2, ends)
    ribbons(v, [e for e in ends if e[0][1] < G + 6.5], rnd, 14)
    v.grow(("menhir", "bark"), "moss_ground", 0.35, 14, 0.8)
    if dry:
        for x, z in ((2.2, 1.4), (5.3, 2.6), (4.9, 5.2)):
            v.cyl("bronze", x, z, 0.18, G, G + 0.12, 0.24)
        limb(v, "hemp_rope", (3.1, G + 0.55, 2.3), (3.45, 0.2, 3.2), 0.05)
    ferns(v, 14, 9, lambda x, z: np.hypot(x - 3.5, z - 3.5) < 2.4)
    return v


def henge():
    """A small ring of stones, some fallen, a flat one in the middle."""
    v = Vox(17, 9, 17)
    G = DEEP
    ground(v, 0, 0, 17, 17, 5)
    for k in range(9):
        a = k * 2 * np.pi / 9 + 0.2
        x, z = 8.5 + np.cos(a) * 6.4, 8.5 + np.sin(a) * 6.4
        turn = 0 if np.sin(a) < -0.7 else 2 if np.sin(a) > 0.7 else (1 if np.cos(a) > 0 else 3)
        if k in (2, 6):
            v.box("menhir", x - 1.4, G, z - 0.5, x + 1.4, G + 0.6, z + 0.5)
        else:
            v.put(standing(2.4 + (k * 5 % 4) * 0.4, 1.0, 0.65, 30 + k, (0.1, -0.12, 0.05)[k % 3], True, k % 2 == 0), x - 2, G - 0.3, z - 2, turn)
    v.box("menhir_dark", 7, G, 7.6, 7.6, G + 0.7, 9.4).box("menhir_dark", 9.4, G, 7.6, 10, G + 0.7, 9.4).box("menhir", 6.6, G + 0.7, 7.3, 10.4, G + 1.05, 9.7)
    v.grow(("menhir",), "moss_ground", 0.3, 17, 1.0)
    ferns(v, 40, 12, lambda x, z: np.hypot(x - 8.5, z - 8.5) < 5)
    return v


def dolmen():
    """Three stones and a roof: somebody great was laid here."""
    v = Vox(9, 8, 8)
    G = DEEP
    ground(v, 0, 0, 9, 8, 6)
    for x, z, w, d in ((2, 2.2, 0.9, 3.4), (6.1, 2.2, 0.9, 3.4), (2.6, 5.2, 3.8, 0.8)):
        v.box("menhir", x, G - 1, z, x + w, G + 2.4, z + d)
    v.where("menhir", lambda X, Y, Z: (abs(Y - G - 2.9 - (X - 4.5) * 0.07) < 0.5) & (np.hypot((X - 4.5) / 3.7, (Z - 4) / 2.9) < 1))
    v.box("dirt", 2.9, G - 0.2, 2, 6.1, G, 5.2)
    spiral(v, 4.5, G + 1.4, 5.13, 0.6)
    v.a[:, :, : 5 * 16 + 1][v.a[:, :, : 5 * 16 + 1] == ids()["spiral_glow"]] = 0
    for t in np.arange(0, 16, 0.05):
        v.box("spiral_glow", 4.5 + np.cos(t) * t * 0.04 - 0.03, G + 1.4 + np.sin(t) * t * 0.04 - 0.03, 5.13, 4.5 + np.cos(t) * t * 0.04 + 0.03, G + 1.4 + np.sin(t) * t * 0.04 + 0.03, 5.2)
    v.grow(("menhir",), "moss_ground", 0.4, 19, 1.3)
    ferns(v, 20, 13, lambda x, z: 1.6 < x < 7.4 and z < 6.4)
    return v


def house(v, cx, cz, r, G=DEEP, door=-np.pi / 2, broken=0, seed=1):
    """A round house: a wattle wall, a cone of thatch down to a man's height, a door."""
    v.where("stucco", lambda X, Y, Z: (abs(np.hypot(X - cx, Z - cz) - r + 0.2) < 0.2) & (Y >= G) & (Y < G + 2.1))
    n = int(r * 9)
    for k in range(n):
        a = k * 2 * np.pi / n
        limb(v, "bark", (cx + np.cos(a) * r, G, cz + np.sin(a) * r), (cx + np.cos(a) * r, G + 2.2, cz + np.sin(a) * r), 0.09)
    high = r * 1.15
    v.where("thatch", lambda X, Y, Z: (Y >= G + 1.6) & (abs(np.hypot(X - cx, Z - cz) - np.floor((r + 0.9) * (1 - (Y - G - 1.6) / (high + 0.9)) * 5) / 5) < 0.42) & (Y < G + 1.6 + high))
    v.cyl("thatch", cx, cz, 0.7, G + 1.1 + high, G + 1.9 + high, 0.15)
    v.where("hemp_rope", lambda X, Y, Z: (Y >= G + 2.3) & (Y < G + 2.42) & (abs(np.hypot(X - cx, Z - cz) - (r + 0.9) * (1 - 0.75 / (high + 0.9)) - 0.35) < 0.14))
    dx, dz = np.cos(door), np.sin(door)
    v.where(None, lambda X, Y, Z: (Y >= G) & (Y < G + 2.6) & (abs((X - cx) * -dz + (Z - cz) * dx) < 0.95) & ((X - cx) * dx + (Z - cz) * dz > r - 1))
    for q in (-1.05, 1.05):
        x, z = cx + dx * r - dz * q, cz + dz * r + dx * q
        limb(v, "bark", (x, G, z), (x, G + 2.8, z), 0.16)
    limb(v, "bark", (cx + dx * r + dz * 1.2, G + 2.75, cz + dz * r - dx * 1.2), (cx + dx * r - dz * 1.2, G + 2.75, cz + dz * r + dx * 1.2), 0.15)
    v.where("dirt", lambda X, Y, Z: (np.hypot(X - cx, Z - cz) < r - 0.4) & (Y >= G - 0.15) & (Y < G))
    if broken:
        rnd = np.random.default_rng(seed)
        for _ in range(broken):
            a, q = rnd.uniform(0, 6.28), rnd.uniform(0.3, 0.8) * r
            v.cyl(None, cx + np.cos(a) * q, cz + np.sin(a) * q, rnd.uniform(0.7, 1.3), G + 2.45, G + 3 + high)


def hamlet():
    """Two round houses round a fire; the doors stand open."""
    v = Vox(24, 12, 20)
    G = DEEP
    ground(v, 0, 0, 24, 20, 7)
    v.where("dirt", lambda X, Y, Z: (Y >= G - 0.125) & (Y < G) & (np.hypot((X - 12) / 7, (Z - 9) / 5) < 1))
    house(v, 7, 13.4, 4.2, G, -1.1, 3, 2)
    house(v, 17.6, 12.6, 3.7, G, -2.2, 2, 5)
    for a in np.arange(0, 6.28, 0.7):
        v.ball("menhir_dark", 12 + np.cos(a) * 0.9, G + 0.1, 6 + np.sin(a) * 0.9, 0.24)
    limb(v, "bark", (11.4, G + 0.1, 6), (12.6, G + 0.1, 6.1), 0.12), v.box("lib_ember", 11.8, G + 0.16, 5.8, 12.3, G + 0.3, 6.3)
    # hides on a frame, tied with rope; a stack of wood; a post with a skull
    for x in (3, 5.6):
        limb(v, "bark", (x, G, 4), (x, G + 2.3, 4), 0.1)
    limb(v, "bark", (2.7, G + 2.2, 4), (5.9, G + 2.2, 4), 0.09)
    v.box("su_leather", 3.4, G + 0.5, 3.96, 5.2, G + 1.9, 4.05)
    for x in (3.2, 4.2, 5.2):
        limb(v, "hemp_rope", (x, G + 1.9, 4), (x, G + 2.3, 4), 0.06)
    for k in range(4):
        for j in range(4 - k):
            limb(v, "bark", (19 + j * 0.5 + k * 0.25, G + 0.24 + k * 0.42, 3), (19 + j * 0.5 + k * 0.25, G + 0.24 + k * 0.42, 5), 0.24)
    limb(v, "bark", (15.4, G, 5), (15.4, G + 2.6, 5), 0.11), skull(v, 15.4, G + 2.6, 4.8, 0.5)
    ferns(v, 34, 15, lambda x, z: np.hypot((x - 12) / 11, (z - 10) / 8.6) < 1)
    roll(v, 14, DEEP, 13), roll(v, 15, DEEP, 13)
    return v


def tent(v, x, z, m, G=DEEP):
    """A hide over a ridge pole, held by ropes and pegs: rope to take."""
    for k in range(11):
        v.box(m, x + k * 0.17, G + k * 0.22, z, x + 4 - k * 0.17, G + k * 0.22 + 0.25, z + 4.4)
    v.where(None, lambda X, Y, Z: (Z > z + 0.12) & (Z < z + 4.5) & (Y >= G) & (Y < G + 2.1) & (abs(X - x - 2) < 1.8 - (Y - G) * 0.78 - 0.14))
    v.box("woad", x + 0.6, G + 0.75, z - 0.05, x + 3.4, G + 0.95, z + 0.02) if False else None
    limb(v, "bark", (x + 2, G + 2.45, z - 0.5), (x + 2, G + 2.45, z + 5), 0.09)
    limb(v, "bark", (x + 2, G, z + 4.6), (x + 2, G + 2.6, z + 4.6), 0.09)
    for q in (z + 0.5, z + 3.9):
        for s in (-1, 1):
            limb(v, "hemp_rope", (x + 2 + s * 1.2, G + 1.1, q), (x + 2 + s * 2.6, G + 0.05, q), 0.07)
            limb(v, "bark", (x + 2 + s * 2.6, G - 0.3, q), (x + 2 + s * 2.7, G + 0.3, q), 0.07)
    limb(v, "hemp_rope", (x + 2, G + 2.5, z + 5), (x + 2, G + 0.1, z + 6.4), 0.07)


def roll(v, x, y, z):
    """A roll of rope, one block."""
    v.where("hemp_rope", lambda X, Y, Z: (np.hypot(X - x - 0.5, Z - z - 0.5) < 0.43 + 0.05 * np.sin((Y - y) * 25)) & (Y >= y) & (Y < y + 1))


def camp():
    """A camp of the clans: four tents on ropes, nets between posts, an idol, a fire that smokes."""
    v = Vox(22, 9, 22)
    G = DEEP
    ground(v, 0, 0, 22, 22, 8)
    v.where("dirt", lambda X, Y, Z: (Y >= G - 0.125) & (Y < G) & (np.hypot(X - 11, Z - 10) < 7.5))
    for x, z, m in ((3, 14, "bark"), (9, 15, "woad"), (15, 14, "bark")):
        tent(v, x, z, m if m != "bark" else "tent_hide" if "tent_hide" in ids() else "thatch")
    # nets hung to dry
    # (a block is known by what is in its middle, near its top: strings run through there, so each metre cut gives rope)
    for x in (2, 7):
        limb(v, "bark", (x, G, 5.5), (x, G + 3, 5.5), 0.11)
    for k in range(6):
        limb(v, "hemp_rope", (2, G + 0.45 + k * 0.5, 5.5), (7, G + 0.45 + k * 0.5, 5.5), 0.06)
    for k in range(9):
        limb(v, "hemp_rope", (2.5 + k * 0.5, G + 0.2, 5.5), (2.5 + k * 0.5, G + 3, 5.5), 0.06)
    for x, y, z in ((13, 0, 11), (13, 1, 11), (14, 0, 11), (7, 0, 17)):  # rope wound into rolls
        roll(v, x, G + y, z)
    v.put(idol(), 17, G, 5)
    for a in np.arange(0, 6.28, 0.7):
        v.ball("menhir_dark", 11 + np.cos(a) * 0.9, G + 0.1, 8 + np.sin(a) * 0.9, 0.24)
    limb(v, "bark", (10.4, G + 0.1, 8), (11.6, G + 0.1, 8.1), 0.12), v.box("lib_ember", 10.7, G + 0.16, 7.7, 11.3, G + 0.32, 8.3)
    # coils of rope on a log
    limb(v, "bark", (15, G + 0.3, 10.5), (18.5, G + 0.3, 10.5), 0.3)
    for x in (15.7, 16.8, 17.8):
        v.where("hemp_rope", lambda X, Y, Z, x=x: (abs(np.hypot(X - x, Z - 10.5) - 0.28) < 0.12) & (Y >= G + 0.55) & (Y < G + 0.85))
    ferns(v, 26, 16, lambda x, z: 1.5 < x < 20.5 and 1.5 < z < 20.5)
    return v


def idol():
    """A god cut from a trunk: a long face, folded arms, woad in the grooves. 2 x 5 x 2 m."""
    v = Vox(2, 5, 2)
    v.cyl("bark", 1, 1, 0.42, 0, 3.6, 0.38)
    v.box("lib_wood_dark", 0.62, 2.3, 1.1, 1.38, 3.5, 1.42).box("lib_wood_dark", 0.92, 2.6, 1.4, 1.08, 3.1, 1.6)
    v.box("spiral_glow", 0.7, 3.0, 1.4, 0.86, 3.12, 1.46).box("spiral_glow", 1.14, 3.0, 1.4, 1.3, 3.12, 1.46).box("barrow_earth", 0.76, 2.42, 1.4, 1.24, 2.5, 1.46)
    for k in range(3):
        v.where("woad", lambda X, Y, Z, k=k: (Y > 0.5 + k * 0.5) & (Y < 0.6 + k * 0.5) & (np.hypot(X - 1, Z - 1) < 0.46) & (np.hypot(X - 1, Z - 1) > 0.3))
    v.box("lib_wood_dark", 0.55, 1.7, 1.2, 1.45, 1.9, 1.5)
    for q in (-1, 1):
        limb(v, "bone_wood", (1 + q * 0.3, 3.5, 1), (1 + q * 0.7, 4.1, 1), 0.08), limb(v, "bone_wood", (1 + q * 0.7, 4.1, 1), (1 + q * 0.6, 4.8, 1), 0.07), limb(v, "bone_wood", (1 + q * 0.65, 4.3, 1), (1 + q * 0.92, 4.6, 1), 0.05)
    return v


def idol_site():
    v = Vox(5, 9, 5)
    ground(v, 0, 0, 5, 5, 9)
    v.put(idol(), 1.5, DEEP, 1.5)
    skull(v, 1, DEEP, 3.4, 0.3, False), skull(v, 3.9, DEEP, 3.6, 0.34, False)
    ferns(v, 10, 17, lambda x, z: 1 < x < 4 and 1 < z < 5)
    return v


def oak():
    """A huge old oak, moss all over it."""
    v = Vox(15, 21, 15)
    G = DEEP
    rnd, ends = np.random.default_rng(23), []
    c = np.array([7.5, G, 7.5])
    v.cyl("bark", 7.5, 7.5, 1.25, 0, G + 6.5, 0.85)
    for k in range(6):
        a = k * 1.047
        limb(v, "bark", c + (np.cos(a) * 0.8, 1.3, np.sin(a) * 0.8), c + (np.cos(a) * 2.8, -0.2, np.sin(a) * 2.8), 0.6, 0.25)
    for k in range(5):
        a = k * 1.256 + 0.4
        branch(v, "bark", rnd, c + (np.cos(a) * 0.4, 5.4 + (k % 2), np.sin(a) * 0.4), np.array([np.cos(a), 0.55, np.sin(a)]), 3.4, 0.45, 2, ends)
    v.grow(("bark",), "oak_moss", 0.42, 24, 1.4)
    for (x, y, z), _ in ends:
        s = rnd.uniform(1.5, 2.2)
        v.where("lib_leaf_dark" if rnd.random() < 0.6 else "lib_leaf", lambda X, Y, Z: np.hypot(np.hypot(np.floor(X * 2) / 2 + 0.25 - x, np.floor(Z * 2) / 2 + 0.25 - z), (np.floor(Y * 2) / 2 + 0.25 - y) * 1.5) < s, over=False)
    # beards of moss
    for (x, y, z), _ in ends:
        for _ in range(3):
            a, b = x + rnd.uniform(-1.4, 1.4), z + rnd.uniform(-1.4, 1.4)
            v.box("oak_moss", a, y - 1.2 - rnd.uniform(0.4, 1.6), b, a + 0.12, y - 0.6, b + 0.12)
    return v


# ---------------------------------------------------------------- the barrow (scripts/dungeon.luau puts them together; sizes as in rome.py)
def niche():
    """A shelf of rough stone with somebody on it, wrapped in a cloak, and skulls beside."""
    v = Vox(3, 3, 1)
    v.box("barrow_earth", 0, 0, 0, 3, 3, 1)
    for y in (0.15, 1.55):
        v.box(None, 0.3, y + 0.15, 0.25, 2.7, y + 1.1, 1).box("menhir", 0.15, y, 0.2, 2.85, y + 0.17, 1)
    v.box("woad", 0.7, 0.32, 0.45, 2.5, 0.6, 0.9).box("bone_wood", 0.38, 0.32, 0.5, 0.66, 0.6, 0.8)
    for x, s in ((0.5, 0.34), (1.0, 0.3), (1.5, 0.36), (2.05, 0.3), (2.45, 0.32)):
        skull(v, x, 1.85, 0.5, s, False)
    for x in (0.6, 1.4, 2.3):
        limb(v, "bark", (x, 3, 0.8), (x + 0.15, 2.6, 0.9), 0.06, 0.03)
    return v


def arch():
    """Two stones and a third across; roots hang over the way."""
    v = Vox(5, 5, 1)
    v.where("menhir", lambda X, Y, Z: (abs(X - 2.5) > 1.42 + 0.06 * np.sin(Y * 4)) & (abs(X - 2.5) < 1.5) & (Y < 3.9))
    v.box("menhir", 1, 3.55, 0, 4, 4.6, 1).box("menhir", 1, 0, 0, 1.1, 3.6, 1).box("menhir", 3.9, 0, 0, 4, 3.6, 1)
    b = Vox(2, 2, 1)
    spiral(b, 1, 1, 0.9, 0.34)
    v.put(b, 1.5, 3.05, 0)
    for x, l in ((1.4, 0.7), (1.9, 0.3), (2.9, 0.4), (3.5, 0.8)):
        limb(v, "bark", (x, 3.7, 0.5), (x + 0.1, 3.6 - l, 0.6), 0.07, 0.03)
    return v


def tomb():
    """A log cut in two and hollowed: a coffin of oak, a cloak and a sword on it."""
    v = Vox(2, 2, 3)
    v.where("bark", lambda X, Y, Z: (np.hypot(X - 1, Y - 0.55) < 0.62) & (Z > 0.2) & (Z < 2.8))
    v.where("lib_wood_dark", lambda X, Y, Z: (np.hypot(X - 1, Y - 0.55) < 0.52) & ((abs(Z - 0.24) < 0.05) | (abs(Z - 2.76) < 0.05)))
    v.box("menhir", 0.3, 0, 0.5, 1.7, 0.18, 0.9).box("menhir", 0.3, 0, 2.1, 1.7, 0.18, 2.5)
    v.where("woad", lambda X, Y, Z: (abs(np.hypot(X - 1, Y - 0.55) - 0.64) < 0.05) & (Y > 0.75) & (Z > 1.1) & (Z < 1.9))
    v.box("bronze", 0.94, 1.18, 0.7, 1.06, 1.25, 2.3).box("bronze", 0.75, 1.18, 1.95, 1.25, 1.25, 2.05)
    return v


def brazier(on):
    """A fire bowl on three antlers."""
    v = Vox(1, 2, 1)
    for a in (0.5, 2.6, 4.7):
        limb(v, "bone_wood", (0.5 + np.cos(a) * 0.38, 0.05, 0.5 + np.sin(a) * 0.38), (0.5 + np.cos(a) * 0.12, 0.55, 0.5 + np.sin(a) * 0.12), 0.05)
        limb(v, "bone_wood", (0.5 + np.cos(a) * 0.12, 0.55, 0.5 + np.sin(a) * 0.12), (0.5 + np.cos(a) * 0.36, 0.95, 0.5 + np.sin(a) * 0.36), 0.05)
    v.cyl("bronze", 0.5, 0.5, 0.2, 0.72, 1.1, 0.44).cyl("barrow_earth", 0.5, 0.5, 0.36, 1.04, 1.1)
    if on:
        v.cyl("lib_ember", 0.5, 0.5, 0.34, 1.06, 1.18).cyl("spiral_glow", 0.5, 0.5, 0.27, 1.18, 1.52, 0.15).cyl("spiral_glow", 0.45, 0.5, 0.13, 1.52, 1.85, 0.03)
    return v


def lamp():
    """Mushrooms that shine, on a root."""
    v = Vox(1, 1, 1)
    limb(v, "bark", (0.1, 0.2, 0.05), (0.9, 0.35, 0.08), 0.08)
    for x, y, s in ((0.24, 0.26, 1.1), (0.56, 0.4, 1.6), (0.82, 0.3, 1)):
        v.cyl("cloth_white", x, 0.2, 0.04 * s, y, y + 0.18 * s).cyl("spiral_glow", x, 0.2, 0.17 * s, y + 0.18 * s, y + 0.3 * s, 0.07 * s)
    return v


def ring():
    """A wreath of antlers hung from the roof, candles on its points."""
    v = Vox(3, 2, 3)
    p = [(1.5 + np.cos(a) * 1.02, 0.5 + 0.08 * np.sin(a * 5), 1.5 + np.sin(a) * 1.02) for a in np.arange(0, 6.4, 0.3)]
    for a, b in zip(p, p[1:]):
        limb(v, "bone_wood", a, b, 0.07)
    for k in range(8):
        a = k * np.pi / 4
        x, z = 1.5 + np.cos(a) * 1.05, 1.5 + np.sin(a) * 1.05
        limb(v, "bone_wood", (x, 0.5, z), (1.5 + np.cos(a) * 1.3, 0.8, 1.5 + np.sin(a) * 1.3), 0.05)
        v.cyl("cloth_white", x, z, 0.13, 0.5, 0.7).cyl("lib_flame", x, z, 0.12, 0.7, 1.02, 0.04)
    for a in (0.4, 2.5, 4.6):
        limb(v, "hemp_rope", (1.5 + np.cos(a), 0.55, 1.5 + np.sin(a)), (1.5, 2, 1.5), 0.04)
    return v


def small_idol():
    v = Vox(1, 4, 1)
    b = idol().a[8:24, :, 8:24]
    v.a[:, :64, :] = b[:, :64, :]
    return v


def urns():
    v = Vox(2, 1, 1)
    for x, z, s in ((0.4, 0.4, 1), (1, 0.55, 0.8), (1.55, 0.35, 1.05)):
        v.cyl("barrow_earth", x, z, 0.2 * s, 0, 0.4 * s, 0.3 * s).cyl("barrow_earth", x, z, 0.3 * s, 0.4 * s, 0.7 * s, 0.2 * s).cyl("bone_wood_dark", x, z, 0.29 * s, 0.36 * s, 0.42 * s)
    return v


def debris():
    v = Vox(2, 1, 2)
    r = np.random.default_rng(12)
    for _ in range(12):
        x, z, s = r.uniform(0.2, 1.7), r.uniform(0.2, 1.7), r.uniform(0.12, 0.3)
        v.ball(("menhir", "menhir_dark", "barrow_earth")[r.integers(3)], x, s * 0.5, z, s)
    skull(v, 1.1, 0.25, 1.2, 0.34, False)
    limb(v, "bark", (0.1, 0.1, 0.3), (1.9, 0.5, 1.5), 0.07, 0.03)
    return v


def pillar():
    """A trunk that holds the roof, its bark still on, a spiral burnt into it."""
    v = Vox(1, 5, 1)
    v.cyl("bark", 0.5, 0.5, 0.36, 0, 5, 0.32)
    for t in np.arange(0, 5, 0.03):
        a = t * 2.2
        v.box("woad", 0.5 + np.cos(a) * 0.35 - 0.05, t, 0.5 + np.sin(a) * 0.35 - 0.05, 0.5 + np.cos(a) * 0.35 + 0.05, t + 0.12, 0.5 + np.sin(a) * 0.35 + 0.05)
    for q in (0, 1.6, 3.1, 4.7):
        limb(v, "bark", (0.5, 4.3, 0.5), (0.5 + np.cos(q) * 0.45, 5, 0.5 + np.sin(q) * 0.45), 0.13)
    return v


def tablet(n):
    """A stone with ogham on its edge: so many strokes."""
    v = Vox(1, 2, 1)
    v.where("menhir", lambda X, Y, Z: (abs(X - 0.5) < 0.38 - 0.1 * Y / 1.8) & (abs(Z - 0.5) < 0.2) & (Y < 1.75 - abs(X - 0.45) * 0.5))
    v.box("menhir_dark", 0.47, 0.3, 0.68, 0.53, 1.5, 0.72)
    for k in range(n):
        y = 1.3 - k * 0.24
        v.box("spiral_glow", 0.26, y, 0.68, 0.74, y + 0.07, 0.74)
    v.grow(("menhir",), "moss_ground", 0.25, n, 0.5)
    return v


def horned():
    """The horned one, cross-legged, a hand held out: he waits for his torcs."""
    v = Vox(2, 3, 2)
    v.cyl("menhir_dark", 1, 1, 0.85, 0, 0.35)
    m = "bone_wood_dark"
    limb(v, m, (0.35, 0.5, 1.1), (1, 0.5, 1.5), 0.17), limb(v, m, (1.65, 0.5, 1.1), (1, 0.5, 1.5), 0.17)
    v.cyl(m, 1, 0.95, 0.36, 0.35, 1.35, 0.42)
    limb(v, m, (0.55, 1.3, 0.95), (0.4, 0.85, 1.35), 0.12), limb(v, m, (1.45, 1.3, 0.95), (1.62, 1.0, 1.6), 0.12)
    v.box(m, 1.45, 0.98, 1.55, 1.8, 1.08, 1.85)
    v.where("bronze", lambda X, Y, Z: (abs(np.hypot(X - 1, Z - 0.95) - 0.24) < 0.06) & (Y > 1.38) & (Y < 1.5))
    v.ball(m, 1, 1.75, 0.98, 0.26, 0.32, 0.27)
    v.box("spiral_glow", 0.86, 1.78, 1.2, 0.94, 1.84, 1.27).box("spiral_glow", 1.06, 1.78, 1.2, 1.14, 1.84, 1.27)
    for q in (-1, 1):
        limb(v, "bone_wood", (1 + q * 0.15, 1.95, 0.95), (1 + q * 0.5, 2.3, 0.95), 0.06), limb(v, "bone_wood", (1 + q * 0.5, 2.3, 0.95), (1 + q * 0.62, 2.85, 0.95), 0.055), limb(v, "bone_wood", (1 + q * 0.55, 2.45, 0.95), (1 + q * 0.88, 2.7, 0.95), 0.045)
    return v


def torc():
    """A neck ring of twisted gold, open in front."""
    v = Vox(1, 1, 1)
    v.where("bronze", lambda X, Y, Z: (abs(np.hypot(X - 0.5, Y - 0.5) - 0.24) < 0.055) & (abs(Z - 0.5) < 0.06) & ~((Y < 0.42) & (abs(X - 0.5) < 0.09)))
    v.ball("lib_flame", 0.39, 0.29, 0.5, 0.07).ball("lib_flame", 0.61, 0.29, 0.5, 0.07)
    return v


# ---------------------------------------------------------------- what players grow and set down
def vervain(stage):
    """1 to 4: from two leaves to spikes of small violet flowers (5: the wild bush)."""
    v = Vox(1, 1, 1)
    r = np.random.default_rng(stage)
    n, high = ((3, 0.18), (5, 0.4), (7, 0.62), (8, 0.85), (9, 0.9))[stage - 1]
    for _ in range(n):
        x, z, h = r.uniform(0.2, 0.8), r.uniform(0.2, 0.8), high * r.uniform(0.75, 1)
        tx, tz = x + r.uniform(-0.12, 0.12), z + r.uniform(-0.12, 0.12)
        limb(v, "fern", (x, 0, z), (tx, h, tz), 0.035)
        for t in np.arange(0.15, 0.7, 0.18):
            a = r.uniform(0, 6.28)
            limb(v, "lib_leaf_light", (x, h * t, z), (x + np.cos(a) * 0.14, h * t + 0.06, z + np.sin(a) * 0.14), 0.04)
        if stage >= 4:
            limb(v, "vervain_bloom", (x + (tx - x) * 0.65, h * 0.65, z + (tz - z) * 0.65), (tx, h, tz), 0.06, 0.03)
    v.a[v.a == ids()["fern"]] = ids()["lib_leaf"]
    return v


def coil():
    v = Vox(1, 1, 1)
    for k in range(4):
        v.where("hemp_rope", lambda X, Y, Z, k=k: (np.hypot(np.hypot(X - 0.5, Z - 0.5) - 0.3, Y - 0.08 - k * 0.11) < 0.075))
    limb(v, "hemp_rope", (0.78, 0.4, 0.5), (0.9, 0.05, 0.85), 0.05)
    return v


PARTS = {
    "k_niche": niche, "k_arch": arch, "k_tomb": tomb, "k_brazier": lambda: brazier(False), "k_brazier_on": lambda: brazier(True), "k_lamp": lamp, "k_ring": ring,
    "k_idol": small_idol, "k_urns": urns, "k_debris": debris, "k_pillar": pillar, "k_horned": horned, "k_torc": torc,
    **{f"k_tablet{n}": lambda n=n: tablet(n) for n in (1, 2, 3, 4)},
    **{f"b_vervain{n}": lambda n=n: vervain(n) for n in (1, 2, 3, 4)}, "b_wild_vervain": lambda: vervain(5), "i_rope": coil,
}

SITES = {
    "k_grove": grove, "k_log": fallen, "k_log_open": lambda: fallen(True), "k_stone": boulder, "k_stone_open": lambda: boulder(True), "k_spring": spring, "k_spring_dry": lambda: spring(True),
    "k_henge": henge, "k_dolmen": dolmen, "k_hamlet": hamlet, "k_camp": camp, "k_idol_site": idol_site, "k_oak": oak,
}

if __name__ == "__main__":
    want = sys.argv[1:]
    for name, make in SITES.items():
        if not want or name in want:
            make().save_site(name, "a site of the forest, made in sources/lands/celt.py", DEEP)
    from rome import spiral as winding
    for name, make in {**PARTS, **{f"k_spiral{w}_{k}": lambda w=w, k=k: winding(w, k, "menhir") for w in (3, 5) for k in range(4)}}.items():
        if not want or name in want:
            make().save(name, "a piece of the barrow, made in sources/lands/celt.py")
