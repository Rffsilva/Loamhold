"""What stands on the plains: villas, farms, wells, aqueducts, camps, and the pieces of the catacombs.
Run: python3 sources/lands/rome.py [names]
Every site's model begins DEEP metres below the ground it stands on (its footing), see scripts/places.luau."""
import sys
import numpy as np
from vox import Vox, ids

DEEP = 3


def column(v, x, z, y0, h, r=0.38, m="marble", broken=0.0):
    v.box("travertine", x - r - 0.14, y0, z - r - 0.14, x + r + 0.14, y0 + 0.2, z + r + 0.14)
    v.cyl(m, x, z, r, y0 + 0.2, y0 + h - 0.35 - broken, r * 0.88)
    if not broken:
        v.cyl(m, x, z, r * 0.95, y0 + h - 0.42, y0 + h - 0.2, r * 1.3)
        v.box("travertine", x - r - 0.14, y0 + h - 0.2, z - r - 0.14, x + r + 0.14, y0 + h, z + r + 0.14)


def footing(v, x0, z0, x1, z1, m="tufa"):
    v.box(m, x0, 0, z0, x1, DEEP - 1, z1)
    v.box("travertine", x0, DEEP - 1, z0, x1, DEEP, z1)


def wall(v, x0, z0, x1, z1, h, y0=DEEP, m="stucco", dado="roman_red", inside=None):
    """A wall along x or z, one metre thick, painted red to the hip."""
    v.box(m, x0, y0, z0, x1, y0 + h, z1)
    if dado:
        v.box(dado, x0, y0, z0, x1, y0 + 1.1, z1)
        v.box("roman_ochre", x0, y0 + 1.1, z0, x1, y0 + 1.22, z1)


def mosaic(v, x0, z0, x1, z1, y=DEEP):
    """A floor of small stones: a border, waves, a sun in the middle."""
    v.box("marble", x0, y - 0.0625 * 2, z0, x1, y, z1)
    a, b, c, d = (round(q * 16) for q in (x0, x1, z0, z1))
    X, Z = np.meshgrid(np.arange(a, b), np.arange(c, d), indexing="ij")
    e = np.minimum(np.minimum(X - a, b - 1 - X), np.minimum(Z - c, d - 1 - Z))
    from vox import ids
    top = v.a[a:b, round(y * 16) - 1, c:d]
    top[(e >= 4) & (e < 7)] = ids()["basalt"]
    top[(e >= 10) & (e < 14) & ((X // 4 + Z // 4) % 2 == 0)] = ids()["roman_red"]
    R = np.hypot(X - (a + b) / 2, Z - (c + d) / 2)
    T = np.arctan2(Z - (c + d) / 2, X - (a + b) / 2)
    r = min(b - a, d - c) * 0.27
    top[(R < r)] = ids()["roman_ochre"]
    top[(R < r) & (np.sin(T * 12) > 0.2) & (R > r * 0.45)] = ids()["roman_red"]
    top[(R < r * 0.4)] = ids()["marble"]
    top[(R < r * 0.25)] = ids()["basalt"]


def gable(v, x0, z0, x1, z1, y, along="x", over=0.5, holes=0.0, seed=1):
    """A roof of tiles in steps of half a metre."""
    wide = (z1 - z0) if along == "x" else (x1 - x0)
    n = int(wide)
    for k in range(n + 1):
        a = k * 0.5
        if along == "x":
            v.box("terracotta", x0 - over, y + a, z0 - over + a, x1 + over, y + a + 0.5, z0 - over + a + 0.75)
            v.box("terracotta", x0 - over, y + a, z1 + over - a - 0.75, x1 + over, y + a + 0.5, z1 + over - a)
            v.box("stucco", x0, y + a, z0 + a + 0.25, x0 + 1, y + a + 0.5, z1 - a - 0.25) if z0 + a + 0.25 < z1 - a - 0.25 else None
            v.box("stucco", x1 - 1, y + a, z0 + a + 0.25, x1, y + a + 0.5, z1 - a - 0.25) if z0 + a + 0.25 < z1 - a - 0.25 else None
        else:
            v.box("terracotta", x0 - over + a, y + a, z0 - over, x0 - over + a + 0.75, y + a + 0.5, z1 + over)
            v.box("terracotta", x1 + over - a - 0.75, y + a, z0 - over, x1 + over - a, y + a + 0.5, z1 + over)
            if x0 + a + 0.25 < x1 - a - 0.25:
                v.box("stucco", x0 + a + 0.25, y + a, z0, x1 - a - 0.25, y + a + 0.5, z0 + 1)
                v.box("stucco", x0 + a + 0.25, y + a, z1 - 1, x1 - a - 0.25, y + a + 0.5, z1)
        if (k + 1) * 0.5 > wide / 2 + over:
            break
    if holes:
        r = np.random.default_rng(seed)
        for _ in range(int(holes)):
            cx, cz, rr = r.uniform(x0, x1), r.uniform(z0, z1), r.uniform(1.2, 2.6)
            v.cyl(None, cx, cz, rr, y, y + n, only="terracotta")


def rubble(v, n, x0, z0, x1, z1, seed, mats=("terracotta", "stucco", "travertine")):
    r = np.random.default_rng(seed)
    for _ in range(n):
        x, z, s = r.uniform(x0, x1 - 0.8), r.uniform(z0, z1 - 0.8), r.uniform(0.25, 0.8)
        m = mats[r.integers(len(mats))]
        v.box(m, x, DEEP, z, x + s, DEEP + s * r.uniform(0.3, 0.8), z + s * r.uniform(0.6, 1.2))


def ivy(v, seed, share=0.06):
    """Green over what is broken."""
    v.grow(("stucco", "travertine"), "leaves_dark", share, seed)


# ---------------------------------------------------------------- the sites
def villa(cellar=False):
    """A house round a court with a pool; the roofs have come down, the paint still shows."""
    v = Vox(28, 16, 24)
    footing(v, 0, 0, 28, 24)
    G = DEEP
    # rooms round the court
    for a in ((0, 0, 28, 1), (0, 23, 28, 24), (0, 0, 1, 24), (27, 0, 28, 24), (0, 7, 28, 8), (0, 16, 28, 17), (8, 0, 9, 24), (19, 0, 20, 24)):
        wall(v, *a, 5)
    v.box(None, 9, G, 8, 19, G + 6, 16)
    v.box(None, 1, G, 8, 8, G + 6, 16)
    v.box(None, 20, G, 8, 27, G + 6, 16)
    # doors and windows
    for x0, z0, x1, z1 in ((13, 0, 15, 1), (13, 7, 15, 8), (13, 16, 15, 17), (8, 11, 9, 13), (19, 11, 20, 13), (4, 7, 6, 8), (22, 7, 24, 8), (4, 16, 6, 17), (22, 16, 24, 17), (8, 3, 9, 5), (19, 19, 20, 21)):
        v.box(None, x0, G, z0, x1, G + 3, z1)
    for x in (3, 5, 22, 24):
        v.box(None, x, G + 2, 0, x + 1, G + 4, 1).box(None, x, G + 2, 23, x + 1, G + 4, 24)
    for z in (3, 10, 13, 19):
        v.box(None, 0, G + 2, z, 1, G + 4, z + 1).box(None, 27, G + 2, z, 28, G + 4, z + 1)
    mosaic(v, 9, 1, 19, 7)
    mosaic(v, 1, 17, 8, 23)
    mosaic(v, 20, 8, 27, 16)
    # the pool and the columns round it
    v.box("marble", 11, G, 10, 17, G + 0.4, 14).box(None, 11.5, G - 0.75, 10.5, 16.5, G + 1, 13.5)
    v.box("water", 11.5, G - 0.75, 10.5, 16.5, G - 0.2, 13.5)
    for i, (x, z) in enumerate(((10, 9), (14, 9), (18, 9), (10, 15), (14, 15), (18, 15))):
        column(v, x, z, G, 4, broken=(0, 0, 1.6, 0, 2.4, 0)[i])
    v.box("travertine", 9.4, G + 4, 8.5, 14.6, G + 4.5, 9.5)
    v.ruin(4, G + 1.5, G + 7.5, 1.0)
    for x, z in ((10, 9), (14, 9)):
        column(v, x, z, G, 4)
    v.box("travertine", 9.4, G + 4, 8.5, 14.6, G + 4.5, 9.5)
    gable(v, 20, 17, 28, 24, G + 5, "x", 0.5, 3, 5)
    wall(v, 20, 23, 28, 24, 5), wall(v, 27, 17, 28, 24, 5)
    v.box(None, 22, G + 2, 23, 24, G + 4, 24)
    rubble(v, 36, 1, 1, 27, 23, 6)
    if cellar:
        v.box(None, 1, G, 1, 8, G + 6, 7)  # the room over the cellar: swept, a loose slab
        v.box("roman_red", 1, G - 0.125, 1, 8, G, 7)
        v.box("basalt", 2, G, 5.6, 3, G + 1, 6.6).box("bronze", 2.25, G + 1, 5.85, 2.75, G + 1.3, 6.35)
    ivy(v, 8)
    return v


def farm():
    """The old farmhouse: a long house, a tower for the grain, a barn, a yard with a wall."""
    v = Vox(34, 17, 30)
    footing(v, 0, 0, 34, 30, "tufa")
    G = DEEP
    v.box("dirt", 1, G - 1, 1, 33, G, 29).box("basalt", 15, G - 0.25, 1, 19, G, 14)
    # the yard's wall, its gate to the south
    for a in ((0, 0, 34, 1), (0, 29, 34, 30), (0, 0, 1, 30), (33, 0, 34, 30)):
        wall(v, *a, 2, dado=None)
        v.box("terracotta", a[0], G + 2, a[1], a[2], G + 2.25, a[3])
    v.box(None, 14, G, 0, 20, G + 5, 1)
    for x in (13, 20):
        v.box("travertine", x, G, 0, x + 1, G + 5, 1)
    v.box("travertine", 13, G + 5, 0, 21, G + 6, 1).box("roman_red", 14, G + 5.2, 0, 20, G + 5.8, 0.0625)
    # the long house
    for a in ((3, 14, 27, 15), (3, 23, 27, 24), (3, 14, 4, 24), (26, 14, 27, 24)):
        wall(v, *a, 5)
    wall(v, 11, 15, 12, 23, 5), wall(v, 19, 15, 20, 23, 5)
    v.box(None, 15, G, 14, 18, G + 3.5, 15)
    for x in (5, 8, 21, 24):
        v.box(None, x, G + 2, 14, x + 1, G + 4, 15).box(None, x, G + 2, 23, x + 1, G + 4, 24)
    v.box(None, 11, G, 18, 12, G + 3, 20).box(None, 19, G, 18, 20, G + 3, 20)
    v.box("planks", 4, G - 0.25, 15, 26, G, 23)
    gable(v, 3, 14, 27, 24, G + 5, "x", 0.5, 4, 11)
    # a porch on columns
    for x in (5, 9.5, 13.5, 19.5, 23.5):
        column(v, x, 12.5, G, 3.5, 0.3)
    v.box("terracotta", 3, G + 3.5, 11.6, 27, G + 4, 14)
    # the tower
    for a in ((27, 18, 33, 19), (27, 24, 33, 25), (27, 18, 28, 25), (32, 18, 33, 25)):
        wall(v, *a, 9, dado=None)
    v.box(None, 28, G, 19, 32, G + 9, 24).box("planks", 28, G + 4.75, 19, 32, G + 5, 24).box(None, 29, G, 18, 31, G + 3, 19)
    for y in (6,):
        v.box(None, 29, G + y, 18, 31, G + y + 2, 19).box(None, 32, G + y, 21, 33, G + y + 2, 23)
    gable(v, 27, 18, 33, 25, G + 9, "x", 0.5, 1, 3)
    # the barn, open to the yard
    for x in (3, 9):
        for z in (3, 9):
            v.box("bark", x, G, z, x + 0.6, G + 3.5, z + 0.6)
    gable(v, 3, 3, 9.6, 9.6, G + 3.5, "z", 0.5, 1, 9)
    for x, z in ((4, 4), (5.4, 4.2), (4.2, 5.6), (4.7, 4.8)):
        v.ball("thatch", x + 0.6, G + (0.5 if x != 4.7 else 1.3), z + 0.6, 0.7, 0.55)
    # things of the house: jars, a cart, a loaf stone, a small altar with a flame gone out
    for x, z in ((22, 13), (23, 12.9), (24.2, 13.2), (6.2, 13.2)):
        v.cyl("terracotta", x, z, 0.16, G, G + 0.5, 0.34).cyl("terracotta", x, z, 0.34, G + 0.5, G + 0.85, 0.14).cyl("terracotta", x, z, 0.19, G + 0.85, G + 0.95)
    v.box("planks", 25, G + 0.7, 5, 28.5, G + 0.85, 7).box("planks", 25, G + 0.85, 5, 28.5, G + 1.3, 5.12).box("planks", 25, G + 0.85, 6.88, 28.5, G + 1.3, 7).box("bark", 22.8, G + 0.7, 5.9, 25, G + 0.85, 6.1)
    for z in (4.85, 7):
        v.where("bark", lambda X, Y, Z, z=z: (np.hypot(X - 27, Y - G - 0.65) < 0.65) & (np.hypot(X - 27, Y - G - 0.65) > 0.45) & (Z >= z) & (Z < z + 0.15))
        v.box("bark", 26.4, G + 0.6, z, 27.6, G + 0.7, z + 0.15).box("bark", 26.95, G + 0.05, z, 27.05, G + 1.25, z + 0.15)
    ivy(v, 5, 0.03)
    return v


def well(dry=False):
    v = Vox(7, 9, 7)
    v.box("tufa", 1, 0, 1, 6, DEEP, 6).box("travertine", 0.5, DEEP - 1, 0.5, 6.5, DEEP, 6.5)
    v.box("travertine", 2, DEEP, 2, 5, DEEP + 1, 5).box("tufa_dark", 2.12, DEEP, 2.12, 4.88, DEEP + 0.85, 4.88)
    v.box(None, 3, 0, 3, 4, DEEP + 1, 4)
    if not dry:
        v.box("water", 3, 0, 3, 4, DEEP - 1, 4)
    for x in (1.6, 5):
        v.box("bark", x, DEEP, 3.3, x + 0.4, DEEP + 3.2, 3.7)
    v.box("bark", 1.6, DEEP + 3, 3.4, 5.4, DEEP + 3.2, 3.6)
    for k in range(5):
        v.box("terracotta", 1.3, DEEP + 3.2 + k * 0.25, 2 + k * 0.3, 5.7, DEEP + 3.45 + k * 0.25, 2.4 + k * 0.3).box("terracotta", 1.3, DEEP + 3.2 + k * 0.25, 4.6 - k * 0.3, 5.7, DEEP + 3.45 + k * 0.25, 5 - k * 0.3)
    v.box("cloth_white" if not dry else "bark", 3.46, DEEP + (1.9 if not dry else 0.0), 3.46, 3.54, DEEP + 3, 3.54)
    if not dry:
        v.cyl("bark", 3.5, 3.5, 0.25, DEEP + 1.5, DEEP + 1.95)
    return v


def aqueduct(broken):
    """Five arches on tall piers, the channel along the top; it ends in the air."""
    v = Vox(45, 18, 4)
    G = DEEP
    for k in range(6):
        x = k * 8.4
        v.box("tufa", x, 0, 0, x + 3, G, 4)
        v.box("travertine", x, G, 0, x + 3, G + 13, 4).box("tufa", x + 0.25, G + 0.5, -1, x + 2.75, G + 12.5, 0.12).box("travertine", x - 0.25, G + 7, 0, x + 3.25, G + 7.5, 4)
    for k in range(5):
        cx = k * 8.4 + 3 + 2.7
        v.where("travertine", lambda X, Y, Z, cx=cx: (abs(X - cx) < 2.7) & (Y >= G + 7.5) & (Y < G + 12) & (np.hypot(X - cx, Y - G - 7.5) > 2.7))
        v.where("roman_ochre", lambda X, Y, Z, cx=cx: (abs(X - cx) < 3.2) & (Y >= G + 7.5) & (abs(np.hypot(X - cx, Y - G - 7.5) - 2.95) < 0.25) & ((Z < 0.1) | (Z > 3.9)))
    v.box("travertine", 0, G + 12, 0, 45, G + 13, 4).box("travertine", 0, G + 13, 0, 45, G + 14.5, 1).box("travertine", 0, G + 13, 3, 45, G + 14.5, 4)
    v.swap("travertine", "tufa", 0.12, 3, 8)
    r = np.random.default_rng(7 + broken)
    if broken:
        cut = 27 + 2 * broken
        X = (np.arange(v.a.shape[0]) / 16)[:, None, None]
        Y = (np.arange(v.a.shape[1]) / 16)[None, :, None]
        jag = np.repeat(r.uniform(-1.5, 1.5, v.a.shape[1] // 12 + 1), 12)[: v.a.shape[1]][None, :, None]
        v.a[np.broadcast_to((X > cut + jag + (G + 12 - Y) * 0.5) & (Y > G + 2 + (X * 7 % 3)), v.a.shape)] = 0
    ivy(v, 9 + broken, 0.05)
    return v


def shrine():
    v = Vox(9, 9, 7)
    G = DEEP
    footing(v, 1, 1, 8, 6)
    v.box("marble", 1.5, G, 1.5, 7.5, G + 0.5, 5.5)
    v.box("stucco", 2, G + 0.5, 4, 7, G + 3.5, 5).box("roman_red", 2.6, G + 0.9, 3.95, 6.4, G + 3.1, 4.02)
    for x in (2.4, 6.6):
        column(v, x, 2.3, G + 0.5, 3, 0.26)
    v.box("marble", 1.7, G + 3.5, 1.7, 7.3, G + 3.9, 5.3)
    for k in range(5):
        v.box("terracotta", 1.5 + k * 0.6, G + 3.9 + k * 0.25, 1.5, 7.5 - k * 0.6, G + 4.15 + k * 0.25, 5.5)
    v.box("marble", 4, G + 0.5, 3, 5, G + 1.5, 3.7).cyl("bronze", 4.5, 3.35, 0.18, G + 1.5, G + 2.2, 0.14).ball("bronze", 4.5, G + 2.35, 3.35, 0.15)
    return v


def tent(v, x, z, m="cloth_red"):
    G = DEEP
    for k in range(6):
        v.box("figure_cloth_sand" if False else m, x + k * 0.35, G + k * 0.4, z, x + 4 - k * 0.35, G + k * 0.4 + 0.45, z + 5)
    v.box(None, x + 0.6, G, z + 0.12, x + 3.4, G + 0.9, z + 5)
    v.box(None, x + 1.1, G + 0.9, z + 0.12, x + 2.9, G + 1.5, z + 5)
    v.box("bark", x + 1.95, G, z + 4.8, x + 2.05, G + 2.6, z + 4.9)


def camp():
    """A marching camp: stakes, four tents, the standard, a fire."""
    v = Vox(22, 9, 22)
    G = DEEP
    r = np.random.default_rng(3)
    for k in range(44):
        a = k * 0.5
        for x, z in ((a, 0), (a, 21.5), (0, a), (21.5, a)):
            if 9 < x < 13 and z == 0:
                continue
            v.box("bark", x, 0.5, z, x + 0.42, G + 1.6 + r.uniform(0, 0.5), z + 0.42)
    v.box("dirt", 1, G - 1, 1, 21, G, 21)
    for x, z in ((2, 14), (8.5, 15), (16, 14), (2, 5)):
        tent(v, x, z)
    v.box("bark", 11, G, 9, 11.2, G + 5, 9.2).box("gold_trim" if False else "bronze", 10.4, G + 4.4, 9.02, 11.8, G + 4.6, 9.18).box("cloth_red", 10.55, G + 2.9, 9.06, 11.65, G + 4.4, 9.12)
    v.box("bronze", 10.8, G + 5, 9, 11.4, G + 5.3, 9.2).box("bronze", 10.3, G + 5.2, 9.05, 10.9, G + 5.65, 9.15).box("bronze", 11.3, G + 5.2, 9.05, 11.9, G + 5.65, 9.15)
    for a in range(8):
        x, z = 11.1 + np.cos(a * 0.785) * 0.8, 5 + np.sin(a * 0.785) * 0.8
        v.box("basalt", x - 0.2, G, z - 0.2, x + 0.2, G + 0.3, z + 0.2)
    v.box("bark", 10.7, G, 4.9, 11.6, G + 0.2, 5.1).box("lib_ember", 10.9, G + 0.15, 4.8, 11.4, G + 0.35, 5.3)
    for x, z in ((17, 5), (18, 5.4), (17.4, 6.4)):
        v.box("planks", x, G, z, x + 0.9, G + 0.9, z + 0.9).box("bronze", x, G + 0.4, z, x + 0.9, G + 0.5, z + 0.9)
    return v


def cypress():
    v = Vox(3, 13, 3)
    v.box("bark", 1.3, 0, 1.3, 1.7, DEEP + 1.2, 1.7)
    v.where("cypress", lambda X, Y, Z: (Y > DEEP + 0.8) & (np.maximum(abs(X - 1.5), abs(Z - 1.5)) + 0.35 * np.minimum(abs(X - 1.5), abs(Z - 1.5)) < np.floor(np.clip(np.minimum((Y - DEEP) * 1.2, (12.6 - Y) * 0.2 + 0.15), 0, 1.05) * 8) / 8))
    return v


def olive():
    v = Vox(7, 9, 7)
    v.box("bark", 3.1, 0, 3.1, 3.9, DEEP + 1.4, 3.9).box("bark", 2.4, DEEP + 1.2, 3.2, 3.4, DEEP + 2.4, 3.7).box("bark", 3.6, DEEP + 1.3, 3.4, 4.6, DEEP + 2.6, 3.9)
    for x, y, z, s in ((2.2, 2.8, 3.2, 1.5), (4.8, 3.1, 3.8, 1.5), (3.4, 3.8, 2.4, 1.4), (3.6, 3.6, 4.9, 1.3)):
        v.where("olive_leaf", lambda X, Y, Z: (np.floor(abs(X - x) * 2) / 2 + np.floor(abs(Y - DEEP - y) * 2) / 1.4 + np.floor(abs(Z - z) * 2) / 2 < s), over=False)
    return v


def broken_tree(open=False):
    """A dead olive split by lightning, beside a stone somebody has cut (open: and dragged aside)."""
    v = Vox(8, 9, 9 if open else 7)
    G = DEEP
    v.box("bark", 1.2, 0, 3, 2.4, G + 1.8, 4.2).box("bark", 1.2, G + 1.8, 3, 1.9, G + 3.4, 3.8).box("bark", 2.2, G + 0.8, 3.3, 5.6, G + 1.3, 3.8).box("bark", 5, G + 0.4, 3.1, 6.6, G + 0.8, 3.5).box("bark", 0.6, G + 2.6, 3.2, 1.3, G + 2.9, 3.6)
    if open:
        v.box("basalt", 5.2, G, 0.6, 7.8, G + 0.25, 2.8).box("travertine", 5.5, G + 0.25, 0.9, 7.5, G + 0.3125, 2.5)
        v.box("travertine", 3, G - 1, 4, 8, G + 0.125, 9).box(None, 4, 0, 5, 7, G + 1, 8)
    else:
        v.box("travertine", 3, G - 1, 5, 6, G + 0.25, 7).box("basalt", 3.4, G + 0.25, 5.4, 5.6, G + 0.3125, 6.6)
    return v


# ---------------------------------------------------------------- the catacombs (scripts/dungeon.luau puts them together)
# A piece's back is at z = 0, it faces +z. Its size is whole metres, so that it stands on whole blocks.
def skull(v, x, y, z, s=0.3):
    v.box("marble", x, y, z, x + s, y + s * 0.8, z + s).box("basalt", x + s * 0.15, y + s * 0.35, z + s - 0.0625, x + s * 0.4, y + s * 0.6, z + s).box("basalt", x + s * 0.6, y + s * 0.35, z + s - 0.0625, x + s * 0.85, y + s * 0.6, z + s)


def niche():
    """Three shelves in a wall, somebody on each. Goes into a hole of its size."""
    v = Vox(3, 3, 1)
    v.box("tufa_dark", 0, 0, 0, 3, 3, 1)
    r = np.random.default_rng(4)
    for k in range(3):
        y = 0.2 + k * 0.95
        v.box(None, 0.25, y, 0.25, 2.75, y + 0.65, 1).box("travertine", 0.25, y - 0.12, 0.25, 2.75, y, 1)
        if k == 1:
            skull(v, 0.4, y, 0.55), skull(v, 0.8, y, 0.5, 0.35), skull(v, 1.3, y, 0.6), skull(v, 1.75, y, 0.5), skull(v, 2.2, y, 0.55, 0.35)
        else:
            skull(v, 0.4, y, 0.5)
            v.box("cloth_red" if k == 0 else "cloth_white", 0.8, y, 0.45, 2.55, y + 0.22, 0.85)
            for _ in range(5):
                x = r.uniform(0.9, 2.3)
                v.box("marble", x, y + 0.2, 0.5, x + 0.1, y + 0.32, 0.9)
    return v


def arch():
    v = Vox(5, 5, 1)
    v.where("travertine", lambda X, Y, Z: (abs(X - 2.5) > 1.4) & (Y < 3) | (Y >= 3) & (Y < 4.6) & (np.hypot(X - 2.5, Y - 2.8) > 1.45))
    v.where("roman_red", lambda X, Y, Z: (Y >= 3) & (abs(np.hypot(X - 2.5, Y - 2.8) - 1.65) < 0.1) & (Z > 0.9))
    v.box("marble", 2.2, 4.1, 0.2, 2.8, 4.8, 1)
    v.box(None, 0, 0, 0, 1, 5, 1).box(None, 4, 0, 0, 5, 5, 1)
    return v


def sarcophagus():
    v = Vox(2, 2, 3)
    v.box("marble", 0.3, 0, 0.2, 1.7, 0.15, 2.8).box("marble", 0.4, 0.15, 0.3, 1.6, 0.95, 2.7).box("roman_red", 0.4, 0.4, 0.5, 1.6, 0.7, 2.5).box("marble", 0.45, 0.4, 0.55, 1.55, 0.7, 2.45)
    v.box("marble", 0.25, 0.95, 0.15, 1.75, 1.15, 2.85).box("marble", 0.45, 1.15, 0.35, 1.55, 1.3, 2.65).box("bronze", 0.8, 1.3, 1, 1.2, 1.36, 2.2).box("bronze", 0.6, 1.3, 1.5, 1.4, 1.36, 1.7)
    return v


def brazier(on):
    v = Vox(1, 2, 1)
    v.box("bronze", 0.15, 0, 0.15, 0.85, 0.1, 0.85).cyl("bronze", 0.5, 0.5, 0.1, 0.1, 0.8).cyl("bronze", 0.5, 0.5, 0.2, 0.75, 1.1, 0.46).cyl("basalt", 0.5, 0.5, 0.38, 1.04, 1.1)
    if on:
        v.cyl("lib_ember", 0.5, 0.5, 0.36, 1.06, 1.2).cyl("lib_flame", 0.5, 0.5, 0.28, 1.2, 1.55, 0.16).cyl("lib_flame", 0.45, 0.5, 0.14, 1.55, 1.85, 0.03)
    return v


def lamp():
    """An oil lamp on a bracket, for a wall behind it."""
    v = Vox(1, 1, 1)
    v.box("bronze", 0.42, 0.1, 0, 0.58, 0.5, 0.08).box("bronze", 0.46, 0.2, 0, 0.54, 0.28, 0.4).cyl("terracotta", 0.5, 0.45, 0.15, 0.28, 0.42, 0.2).cyl("lib_flame", 0.5, 0.45, 0.13, 0.42, 0.8, 0.04)
    return v


def ring():
    """A ring of flames that hangs from the vault."""
    v = Vox(3, 2, 3)
    v.where("bronze", lambda X, Y, Z: (abs(np.hypot(X - 1.5, Z - 1.5) - 1.05) < 0.09) & (Y > 0.4) & (Y < 0.56))
    for a in range(8):
        x, z = 1.5 + np.cos(a * np.pi / 4) * 1.05, 1.5 + np.sin(a * np.pi / 4) * 1.05
        v.cyl("terracotta", x, z, 0.13, 0.5, 0.66, 0.17).cyl("lib_flame", x, z, 0.11, 0.66, 0.98, 0.04)
    v.box("bronze", 1.47, 0.45, 0.45, 1.53, 0.52, 2.55).box("bronze", 0.45, 0.45, 1.47, 2.55, 0.52, 1.53).box("bronze", 1.46, 0.5, 1.46, 1.54, 2, 1.54)
    return v


def statue(m="marble", y=0.6):
    """A soldier of better days, in marble."""
    v = Vox(1, 4, 1)
    v.box("travertine", 0.05, 0, 0.05, 0.95, y, 0.95).box("bronze", 0.25, 0.2, 0.94, 0.75, 0.4, 0.95)
    v.box(m, 0.3, y, 0.35, 0.46, y + 0.9, 0.6).box(m, 0.54, y, 0.4, 0.7, y + 0.9, 0.65).box(m, 0.25, y + 0.75, 0.32, 0.75, y + 1.05, 0.68).box(m, 0.25, y + 1.05, 0.33, 0.75, y + 1.65, 0.67)
    v.box(m, 0.36, y + 1.7, 0.36, 0.64, y + 2, 0.64).box(m, 0.33, y + 1.9, 0.33, 0.67, y + 2.1, 0.67).box(m, 0.45, y + 2.1, 0.3, 0.55, y + 2.35, 0.7)
    v.box(m, 0.1, y + 1, 0.4, 0.25, y + 1.6, 0.6).box(m, 0.75, y + 1.4, 0.4, 0.9, y + 1.6, 0.95).box(m, 0.8, y + 0.3, 0.84, 0.88, y + 2.7, 0.92).box(m, 0.1, y + 0.1, 0.66, 0.5, y + 1.1, 0.78)
    return v


def tablet(n):
    """A name stone: so many years of service, so many strokes."""
    v = Vox(1, 2, 1)
    v.box("travertine", 0, 0, 0.2, 1, 0.3, 0.9).box("marble", 0.1, 0.3, 0.35, 0.9, 1.6, 0.65).box("marble", 0.2, 1.6, 0.35, 0.8, 1.75, 0.65)
    for k in range(n):
        x = round(8 + (k - (n - 1) / 2) * 3 - 0.5) / 16
        v.box("roman_red", x, 0.85, 0.65, x + 0.0625, 1.4, 0.72)
    v.box("basalt", 0.25, 0.6, 0.65, 0.75, 0.67, 0.72).box("basalt", 0.3, 0.45, 0.65, 0.7, 0.52, 0.72)
    return v


def ferryman():
    """The ferryman of the dead: a hood, an oar, a hand held out."""
    v = Vox(2, 3, 2)
    v.box("basalt", 0.3, 0, 0.3, 1.7, 0.4, 1.7)
    v.where("tufa_dark", lambda X, Y, Z: (Y > 0.4) & (Y < 2.1) & (np.maximum(abs(X - 1), abs(Z - 1)) < np.floor((0.52 - (Y - 0.4) * 0.14) * 8) / 8))
    v.box("tufa_dark", 0.72, 2.05, 0.72, 1.28, 2.65, 1.28).box("basalt", 0.8, 2.12, 1.1, 1.2, 2.5, 1.28).box("lib_ember", 0.88, 2.3, 1.09, 0.96, 2.36, 1.12).box("lib_ember", 1.04, 2.3, 1.09, 1.12, 2.36, 1.12)
    v.box("tufa_dark", 1.3, 1.4, 0.9, 1.55, 1.7, 1.6).box("marble", 1.32, 1.42, 1.6, 1.53, 1.5, 1.85)
    v.box("bark", 0.38, 0.4, 1.2, 0.48, 2.9, 1.3).box("bark", 0.28, 0.4, 1.22, 0.58, 1.1, 1.28)
    return v


def coin():
    v = Vox(1, 1, 1)
    v.cyl("gold_ore", 0.5, 0.5, 0.0, 0, 0.1)
    v.where("bronze", lambda X, Y, Z: (np.hypot(X - 0.5, Y - 0.5) < 0.24) & (abs(Z - 0.5) < 0.05)).where("lib_flame", lambda X, Y, Z: (np.hypot(X - 0.5, Y - 0.5) < 0.1) & (abs(Z - 0.5) < 0.07))
    return v


def urns():
    v = Vox(2, 1, 1)
    for x, z, s in ((0.4, 0.4, 1), (1, 0.55, 0.8), (1.55, 0.35, 1.05)):
        v.cyl("terracotta", x, z, 0.14 * s, 0, 0.45 * s, 0.28 * s).cyl("terracotta", x, z, 0.28 * s, 0.45 * s, 0.72 * s, 0.12 * s).cyl("terracotta", x, z, 0.16 * s, 0.72 * s, 0.82 * s)
    return v


def debris():
    v = Vox(2, 1, 2)
    r = np.random.default_rng(12)
    for _ in range(16):
        x, z, s = r.uniform(0, 1.5), r.uniform(0, 1.5), r.uniform(0.15, 0.45)
        v.box(("tufa", "tufa_dark", "travertine")[r.integers(3)], x, 0, z, x + s, s * r.uniform(0.4, 0.9), z + s)
    skull(v, 0.9, 0.1, 1.2)
    return v


def pillar():
    v = Vox(1, 5, 1)
    column(v, 0.5, 0.5, 0, 5, 0.36, "travertine")
    return v


def spiral(wide, k, m="travertine"):
    """One metre of a winding stair in a shaft of wide x wide metres: a quarter of the way round, four steps."""
    v = Vox(wide, 1, wide)
    c = wide / 2
    X, Z = np.ogrid[: v.a.shape[0], : v.a.shape[2]]
    turn = (np.arctan2(Z + 0.5 - c * 16, X + 0.5 - c * 16) / (2 * np.pi)) % 1
    from vox import ids
    for y in range(16):
        # a step is as thick as it is high, and a little more
        for s in range(16):
            on = (turn >= s / 16) & (turn < (s + 1) / 16)
            top = (s + 1) * 4 - 1
            if (top - (k * 16 + y)) % 64 < 6:
                v.a[:, y, :][on] = ids()[m]
    v.cyl(m, c, c, 0.5 if wide > 3 else 0.25, 0, 1)
    return v


def temple():
    """A temple of the state: steps, a podium cast in concrete, six columns in front, the roof half gone."""
    v = Vox(18, 17, 26)
    G = DEEP
    footing(v, 0, 0, 18, 26)
    v.box("roman_concrete", 1, G, 5, 17, G + 2, 25).box("travertine", 0.75, G + 1.75, 4.75, 17.25, G + 2, 25.25)
    for k in range(4):
        v.box("travertine", 4, G, 1 + k, 14, G + 0.5 * (k + 1), 5)
    v.box("roman_concrete", 3, G, 1, 4, G + 2, 5).box("roman_concrete", 14, G, 1, 15, G + 2, 5)
    F = G + 2
    v.box("marble", 2, F - 0.125, 6, 16, F, 24)
    # the room of the god: concrete behind painted plaster
    for a in ((3, 12, 15, 13), (3, 23, 15, 24), (3, 12, 4, 24), (14, 12, 15, 24)):
        v.box("roman_concrete", a[0], F, a[1], a[2], F + 6, a[3])
    v.box("roman_red", 4, F, 13, 14, F + 2, 13.1).box("roman_red", 4, F, 22.9, 14, F + 2, 23).box("roman_red", 4, F, 13, 4.1, F + 2, 23).box("roman_red", 13.9, F, 13, 14, F + 2, 23)
    v.box(None, 8, F, 12, 10, F + 4, 13.2)
    v.ruin(21, F + 2.5, F + 8.5, 1.0)
    for i, x in enumerate((2.5, 5.1, 7.7, 10.3, 12.9, 15.5)):
        column(v, x, 6.5, F, 6, 0.5, broken=(0, 0, 0, 0, 2.2, 3.6)[i])
    for i, x in enumerate((2.5, 15.5)):
        column(v, x, 9.5, F, 6, 0.5, broken=(0, 1.5)[i])
    v.box("marble", 1.7, F + 6, 5.8, 11.2, F + 7, 7.2).box("roman_red", 2, F + 6.3, 5.75, 11, F + 6.7, 5.8)
    for k in range(6):
        v.box("marble", 1.7 + k * 1.1, F + 7 + k * 0.5, 5.8, 11.2 - max(0, k - 3) * 1.2, F + 7.5 + k * 0.5, 7)
    # the statue inside, on its block
    v.box("travertine", 8, F, 20, 10, F + 1, 22).put(statue(y=0.0), 8.5, F + 1, 20.5, 2)
    rubble(v, 26, 1, 1, 17, 25, 22, ("roman_concrete", "marble", "travertine"))
    ivy(v, 23)
    return v


def triumph():
    """An arch for a victory nobody remembers: concrete, faced with travertine, marble panels."""
    v = Vox(14, 16, 5)
    G = DEEP
    footing(v, 0, 0, 14, 5)
    v.box("roman_concrete", 1, G, 1, 13, G + 11, 4).box("travertine", 1, G, 1, 5, G + 8, 4).box("travertine", 9, G, 1, 13, G + 8, 4).grow(("travertine",), "roman_concrete", 0.4, 33, 2.5)
    v.where(None, lambda X, Y, Z: (abs(X - 7) < 2.5) & (Y >= G) & ((Y < G + 5) | (np.hypot(X - 7, Y - G - 5) < 2.5)))
    v.where("roman_ochre", lambda X, Y, Z: (Y >= G + 5) & (abs(np.hypot(X - 7, Y - G - 5) - 2.75) < 0.25) & ((abs(Z - 1) < 0.1) | (abs(Z - 4) < 0.1)))
    for z0, z1 in ((0.75, 1), (4, 4.25)):
        v.box("travertine", 0.75, G + 8, z0, 13.25, G + 8.5, z1).box("travertine", 0.75, G, z0, 4.5, G + 1, z1).box("travertine", 9.5, G, z0, 13.25, G + 1, z1).box("marble", 2, G + 9, z0 + 0.1, 12, G + 10.4, z1)
        v.box("marble", 1.75, G + 3, z0 + 0.1, 3.75, G + 5, z1).box("marble", 10.25, G + 3, z0 + 0.1, 12.25, G + 5, z1)
        for k in range(8):
            v.box("bronze", 2.8 + k * 1.1, G + 9.3, z0, 3.4 + k * 1.1, G + 10, z1)
    v.box("travertine", 0.75, G + 11, 0.75, 13.25, G + 11.5, 4.25)
    v.ruin(31, G + 8, G + 14, 1.5)
    ivy(v, 32, 0.08)
    return v


def monument():
    """A soldier on a block, alone in the wheat."""
    v = Vox(5, 11, 5)
    footing(v, 0, 0, 5, 5)
    v.box("travertine", 0.5, DEEP, 0.5, 4.5, DEEP + 0.5, 4.5).box("roman_concrete", 1, DEEP + 0.5, 1, 4, DEEP + 2, 4).box("marble", 1.5, DEEP + 1, 3.95, 3.5, DEEP + 1.7, 4.05)
    m, y = "marble", DEEP + 2
    v.cyl(m, 2.15, 2.4, 0.22, y, y + 1.5, 0.27).cyl(m, 2.85, 2.65, 0.22, y, y + 1.5, 0.27)  # legs
    v.cyl(m, 2.5, 2.5, 0.62, y + 1.2, y + 1.9, 0.48).cyl(m, 2.5, 2.5, 0.46, y + 1.9, y + 3, 0.62)  # skirt, chest
    v.ball(m, 1.9, y + 2.9, 2.5, 0.28).ball(m, 3.1, y + 2.9, 2.5, 0.28).cyl(m, 2.5, 2.5, 0.16, y + 2.95, y + 3.25)
    v.ball(m, 2.5, y + 3.5, 2.5, 0.32, 0.38, 0.32).box(m, 2.44, y + 3.7, 2.05, 2.56, y + 4.1, 2.95)  # head, crest
    v.box(m, 1.65, y + 1.8, 2.35, 1.95, y + 2.9, 2.65).box(m, 3.0, y + 2.6, 2.4, 3.3, y + 2.9, 3.4)  # arms
    v.box(m, 3.05, y, 3.2, 3.2, y + 4.6, 3.35).box("bronze", 3.02, y + 4.6, 3.17, 3.23, y + 5, 3.38)  # spear
    v.where(m, lambda X, Y, Z: (np.hypot((X - 1.7) / 0.6, (Y - y - 1.0) / 1.0) < 1) & (abs(Z - 2.95) < 0.09))  # shield
    v.ball("bronze", 1.7, y + 1.0, 3.05, 0.16)
    return v


def quarry():
    """A cut in the plain, three steps down into white marble; a column half freed from the rock, a crane."""
    v = Vox(20, 11, 18)
    G = DEEP
    v.box("marble", 0, 0, 0, 20, G, 18)
    v.box("meadow", 0, G - 0.125, 0, 20, G, 18)
    for k, (a, b) in enumerate(((2, 16), (4, 14), (7, 12))):
        v.box(None, a, G - 1 - k, 2 + k * 2, 18 - k * 2, G + 1, b)
    # what still stands of the hill, with the seams where blocks were split off
    for x, z, w, d, h in ((0, 0, 7, 2, 4), (7, 0, 6, 2, 3), (0, 2, 2, 9, 3), (0, 11, 2, 5, 2), (13, 0, 5, 2, 2), (2, 2, 3, 1, 2), (2, 3, 1, 4, 1), (9, 2, 2, 1, 1)):
        v.box("marble", x, G, z, x + w, G + h, z + d)
    full = v.a == ids()["marble"]
    X, Y, Z = np.ogrid[: v.a.shape[0], : v.a.shape[1], : v.a.shape[2]]
    row = Y // 16
    v.a[full & ((Y % 16 == 0) | ((X + row * 8) % 32 == 0) | ((Z + row * 8) % 32 == 0)) & (Y < (G + 4) * 16 - 1)] = ids()["travertine"]
    r = np.random.default_rng(40)
    for _ in range(9):
        x, z = r.integers(0, 13), r.integers(0, 2)
        v.box(None, x, G + 2, z, x + 1, G + 5, z + 1)
    for k in range(9):
        v.box("basalt", 0.7 + k * 1.3, G + 1.2, 1.94, 0.8 + k * 1.3, G + 1.9, 2)
    # a column lying in its bed, blocks ready to go, ropes, the crane
    v.where("marble", lambda X, Y, Z: (np.hypot(Y - G + 0.4, Z - 13.5) < 0.6) & (X > 8) & (X < 14))
    for x, z in ((14.5, 6), (16, 8.4), (3, 8), (17, 14.6)):
        v.box("marble", x, G - 1, z, x + 1, G, z + 1)
    v.box("marble", 14.5, G, 6, 15.5, G + 1, 7).box("bark", 17.2, 0.5, 4, 17.6, G + 6, 4.4).box("bark", 13, G + 5.4, 4.05, 17.6, G + 5.7, 4.35).box("bark", 13.2, G + 3, 4.15, 13.3, G + 5.4, 4.25).box("marble", 12.8, G + 2.2, 3.7, 13.8, G + 3, 4.7)
    rubble(v, 12, 2, 2, 17, 15, 41, ("marble", "travertine"))
    return v


# what players plant, and what they make (one block each, or a little tree)
def olive_tree(kind):
    if kind == 1:
        v = Vox(1, 1, 1)
        v.box("bark", 0.44, 0, 0.44, 0.56, 0.5, 0.56)
        for x, y, z in ((0.3, 0.4, 0.4), (0.5, 0.55, 0.5), (0.45, 0.45, 0.62), (0.6, 0.38, 0.3)):
            v.box("olive_leaf", x - 0.12, y, z - 0.12, x + 0.18, y + 0.25, z + 0.18)
        return v
    v = Vox(3, 3, 3)
    v.box("bark", 1.3, 0, 1.3, 1.7, 0.6, 1.7).box("bark", 1.2, 0.5, 1.35, 1.55, 1.3, 1.65).box("bark", 1.5, 0.45, 1.3, 1.85, 1.35, 1.6)
    for x, y, z, s in ((0.95, 1.75, 1.3, 0.85), (2.0, 1.8, 1.5, 0.85), (1.5, 2.2, 1.2, 0.8), (1.45, 2.05, 2.0, 0.8)):
        v.where("olive_leaf", lambda X, Y, Z: (Y > 1) & (np.floor(abs(X - x) * 4) / 4 + np.floor(abs(Y - y) * 4) / 3 + np.floor(abs(Z - z) * 4) / 4 < s), over=False)
    if kind == 3:
        r = np.random.default_rng(5)
        leaf, fruit = ids()["olive_leaf"], ids()["olive_fruit"]
        full = np.pad(v.a > 0, 1)
        air = np.zeros_like(full)
        for ax in range(3):
            for d in (1, -1):
                air |= ~np.roll(full, d, ax)
        out = np.argwhere((v.a == leaf) & air[1:-1, 1:-1, 1:-1])
        for x, y, z in out[r.choice(len(out), 90, replace=False)]:
            v.a[x : x + 2, max(0, y - 1) : y + 1, z : z + 2] = fruit
    return v


def cube(m):
    return Vox(1, 1, 1).box(m, 0, 0, 0, 1, 1, 1)


def small_statue():
    v = Vox(1, 2, 1)
    s = statue(y=0.0).a[:, :44, :]
    small = s[::2, ::2, ::2]
    v.box("travertine", 0.1, 0, 0.1, 0.9, 0.4, 0.9).box("bronze", 0.3, 0.12, 0.88, 0.7, 0.28, 0.92)
    b = Vox(1, 2, 1)
    b.a = small
    return v.put(b, 0.25, 0.4, 0.25)


def oil_lamp():
    v = Vox(1, 1, 1)
    v.cyl("terracotta", 0.5, 0.5, 0.22, 0, 0.08).cyl("terracotta", 0.5, 0.5, 0.12, 0.08, 0.2).cyl("terracotta", 0.5, 0.5, 0.2, 0.2, 0.45, 0.32).cyl("olive_fruit", 0.5, 0.5, 0.24, 0.42, 0.45)
    v.cyl("lib_flame", 0.5, 0.5, 0.16, 0.45, 0.9, 0.04)
    return v


PARTS = {
    "b_olive1": lambda: olive_tree(1), "b_olive2": lambda: olive_tree(2), "b_olive3": lambda: olive_tree(3),
    "i_marble": lambda: cube("marble"), "i_concrete": lambda: cube("roman_concrete"), "i_marble_statue": small_statue, "i_oil_lamp": oil_lamp,
    "c_niche": niche, "c_arch": arch, "c_sarcophagus": sarcophagus, "c_brazier": lambda: brazier(False), "c_brazier_on": lambda: brazier(True), "c_lamp": lamp, "c_ring": ring,
    "c_statue": statue, "c_ferryman": ferryman, "c_coin": coin, "c_urns": urns, "c_debris": debris, "c_pillar": pillar,
    **{f"c_tablet{n}": lambda n=n: tablet(n) for n in (1, 2, 3, 4)},
    **{f"c_spiral{w}_{k}": lambda w=w, k=k: spiral(w, k) for w in (3, 5) for k in range(4)},
}

SITES = {
    "r_temple": temple, "r_triumph": triumph, "r_monument": monument, "r_quarry": quarry,
    "r_villa": villa, "r_villa_cellar": lambda: villa(True), "r_farm": farm, "r_well": well, "r_well_dry": lambda: well(True),
    "r_aqueduct1": lambda: aqueduct(0), "r_aqueduct2": lambda: aqueduct(1), "r_aqueduct3": lambda: aqueduct(3), "r_shrine": shrine, "r_camp": camp,
    "r_cypress": cypress, "r_olive": olive, "r_broken_tree": broken_tree, "r_broken_tree_open": lambda: broken_tree(True),
}

if __name__ == "__main__":
    want = sys.argv[1:]
    for name, make in SITES.items():
        if not want or name in want:
            make().save_site(name, "a site of the plains, made in sources/lands/rome.py", DEEP)
    for name, make in PARTS.items():
        if not want or name in want:
            make().save(name, "a piece of the catacombs, made in sources/lands/rome.py")
