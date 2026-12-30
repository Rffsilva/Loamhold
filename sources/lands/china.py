"""The fire caves under Emberpeaks: their three ways in, a tea house for the land, and what stands in the caves.
Run: python3 sources/lands/china.py [names]
As in rome.py: a site begins DEEP metres below the ground, a piece's back is at z = 0 and it faces +z.
All of it is made of materials the volcano has already (sources/volcano/build.py)."""
import sys
import numpy as np
from vox import Vox, ids

DEEP = 3
G = DEEP
RED, JADE, GOLD, STONE, DARK, WOOD, LAMP, WHITE = "red_lacquer", "jade_tile", "city_gold", "city_blocks", "basalt", "city_planks", "paper_lamp", "city_plaster"


def eaves(v, x0, z0, x1, z1, y, over=1.0, steps=4, up=0.5):
    """A tiled roof whose corners turn up."""
    for k in range(steps):
        a = k * 0.55
        if x0 - over + a >= x1 + over - a or z0 - over + a >= z1 + over - a:
            break
        v.box(JADE, x0 - over + a, y + k * 0.4, z0 - over + a, x1 + over - a, y + k * 0.4 + 0.45, z1 + over - a)
    for x in (x0 - over, x1 + over):
        for z in (z0 - over, z1 + over):
            for k, s in enumerate((0.75, 0.5, 0.25)):
                a, b = (x, x + s) if x < x0 else (x - s, x)
                c, d = (z, z + s) if z < z0 else (z - s, z)
                v.box(JADE if k < 2 else GOLD, a, y + 0.4 + k * up * 0.5, c, b, y + 0.7 + k * up * 0.5, d)
    top = y + min(steps, 8) * 0.4
    v.box(GOLD, (x0 + x1) / 2 - 0.9, top, (z0 + z1) / 2 - 0.12, (x0 + x1) / 2 + 0.9, top + 0.25, (z0 + z1) / 2 + 0.12)


def lantern(v, x, y, z, s=0.3):
    """A paper lantern hanging from y."""
    v.box(GOLD, x - 0.04, y - 0.3, z - 0.04, x + 0.04, y, z + 0.04)
    v.ball(LAMP, x, y - 0.3 - s, z, s, s * 1.05, s).box(GOLD, x - s * 0.5, y - 0.36, z - s * 0.5, x + s * 0.5, y - 0.28, z + s * 0.5)
    v.box(GOLD, x - s * 0.5, y - 0.34 - 2 * s, z - s * 0.5, x + s * 0.5, y - 0.26 - 2 * s, z + s * 0.5).box(RED, x - 0.04, y - 0.7 - 2 * s, z - 0.04, x + 0.04, y - 0.3 - 2 * s, z + 0.04)


def censer(v, x, y, z, lit=True):
    """A bronze bowl of ash with three sticks of incense."""
    v.cyl("bronze", x, z, 0.12, y, y + 0.1, 0.2).cyl("bronze", x, z, 0.2, y + 0.1, y + 0.4, 0.3).cyl("ash", x, z, 0.24, y + 0.35, y + 0.42)
    for d in (-0.13, 0, 0.13):
        v.box(RED, x + d - 0.03, y + 0.4, z - 0.03, x + d + 0.03, y + 0.85, z + 0.03)
        if lit:
            v.box("lib_ember", x + d - 0.03, y + 0.85, z - 0.03, x + d + 0.03, y + 0.92, z + 0.03)


# ---------------------------------------------------------------- the ways in
def gate():
    """A river of lava, one bridge without rails, a red gate, a court, and the mountain with a bull's face: its mouth is the way in."""
    v = Vox(25, 16, 35)
    v.box(DARK, 0, 0, 0, 25, G, 35).box("ash", 0, G - 0.25, 0, 25, G, 35)
    v.box(STONE, 9, G - 0.5, 0, 16, G, 3)
    # the river, two metres down
    v.box(None, 0, G - 2, 3, 25, G, 13).box("lava", 0, 0, 3, 25, G - 2, 13)
    r = np.random.default_rng(3)
    for k in range(26):  # its banks are ragged
        x = r.uniform(0, 24)
        if 9 < x < 15:
            continue
        s = r.uniform(0.5, 1.4)
        z = 3 if k % 2 else 13 - s
        v.box(DARK, x, G - 2, z, x + s, G - r.uniform(0.2, 1.2), z + s)
    # the bridge: three metres wide, an arch below, stumps of its rail
    v.where(STONE, lambda X, Y, Z: (abs(X - 12.5) < 1.5) & (Z >= 3) & (Z < 13) & (Y < G) & ((Y >= G - 0.5) | (np.hypot((Z - 8) / 4.2, (Y - G + 2) / 1.55) > 1) & (Y >= G - 2)))
    for x in (11.05, 13.7):
        for z in (3.2, 5.6, 10.2, 12.5):
            v.box(RED, x, G, z, x + 0.25, G + (0.9 if z in (3.2, 12.5) else 0.35), z + 0.25)
            if z in (3.2, 12.5):
                v.box(GOLD, x - 0.05, G + 0.9, z - 0.05, x + 0.3, G + 1.05, z + 0.3)
    # the landing, the blocks the lions stand on (they are alive: scripts/volcano.luau)
    v.box(STONE, 5, G - 0.5, 13, 20, G, 26)
    v.box(GOLD, 11, G - 0.0625, 18.5, 14, G, 24).box(STONE, 11.25, G - 0.0625, 18.75, 13.75, G, 23.75)
    # the gate: four pillars, two beams, three roofs
    for x, h in ((4.5, 5), (9.5, 7), (14.7, 7), (19.7, 5)):
        v.box(STONE, x - 0.2, G, 15.8, x + 1, G + 0.7, 17.2).box(RED, x, G + 0.7, 16.1, x + 0.8, G + h, 16.9).box(GOLD, x - 0.05, G + 0.7, 16.05, x + 0.85, G + 0.85, 16.95)
    v.box(RED, 4, G + 3.9, 16.25, 10, G + 4.5, 16.75).box(RED, 15, G + 3.9, 16.25, 21, G + 4.5, 16.75)
    v.box(RED, 9.3, G + 5.2, 16.2, 15.7, G + 6, 16.8).box(RED, 9.3, G + 6.6, 16.2, 15.7, G + 7, 16.8)
    v.box(DARK, 10.9, G + 5.1, 16.1, 14.1, G + 6.7, 16.2).box(GOLD, 11, G + 5.2, 16.05, 14, G + 6.6, 16.15).box(DARK, 11.15, G + 5.35, 16, 13.85, G + 6.45, 16.1)
    for x in (11.4, 12.25, 13.1):  # what is written there nobody reads any more
        v.box(GOLD, x, G + 5.5, 15.95, x + 0.5, G + 5.6, 16).box(GOLD, x + 0.2, G + 5.5, 15.95, x + 0.3, G + 6.3, 16).box(GOLD, x + 0.05, G + 5.9, 15.95, x + 0.45, G + 6.0, 16)
    eaves(v, 4.6, 16, 9, 17, G + 5, 0.6, 3), eaves(v, 16, 16, 20.4, 17, G + 5, 0.6, 3), eaves(v, 9.6, 15.9, 15.4, 17.1, G + 7, 0.9, 4)
    for x in (7.2, 17.8):
        lantern(v, x, G + 3.9, 16.5, 0.36)
    lantern(v, 10.9, G + 5.2, 16.5, 0.3), lantern(v, 14.1, G + 5.2, 16.5, 0.3)
    # the mountain
    top = np.random.default_rng(8).uniform(-1.1, 1.1, (14, 8))
    def hill(X, Y, Z):
        i, k = np.floor(X / 2).astype(int), np.clip(np.floor((Z - 24) / 2), 0, 7).astype(int)
        h = 11.6 - np.abs(X - 12.5) ** 1.9 * 0.05 - np.maximum(0, 27 - Z) * 1.2 + top[i, k]
        return (Y >= G) & (Z >= 25 + np.abs(X - 12.5) * 0.12) & (Y - G < np.floor(h * 2) / 2)
    v.where(DARK, hill)
    # the face: brows, eyes, a nose with its ring, the mouth and its teeth, the horns
    v.box(DARK, 7.5, G + 4.6, 24, 17.5, G + 9.2, 28)
    for q in (-1, 1):
        x = 12.5 + q * 3
        v.box("lib_ember", x - 0.8, G + 7, 23.94, x + 0.8, G + 7.7, 24.2).box("lib_flame", x - 0.3, G + 7.1, 23.9, x + 0.3, G + 7.6, 24)
        for k in range(5):
            v.box(DARK, x - 1.2 + (k * 0.5 if q > 0 else 2 - k * 0.5), G + 7.6 + k * 0.18, 23.5, x - 0.8 + (k * 0.5 if q > 0 else 2 - k * 0.5), G + 8.2 + k * 0.18, 24.2)
        for k in range(15):  # a horn: out, then up
            a = k / 14 * 1.45
            hx, hy, s = 12.5 + q * (4.6 + 5.6 * np.sin(a)), G + 8.2 + 4.2 * (1 - np.cos(a)), 0.85 - k * 0.048
            v.box("marble" if k > 1 else GOLD, hx - s, hy - s, 25.2 - s, hx + s, hy + s, 25.2 + s)
        v.box(DARK, 12.5 + q * 1.1 - 0.35, G + 5.3, 23.3, 12.5 + q * 1.1 + 0.35, G + 5.9, 24)
    v.box(DARK, 10.6, G + 4.9, 23.3, 14.4, G + 6.3, 24.2)
    for q in (-1, 1):
        v.box("lib_ember", 12.5 + q * 1.1 - 0.25, G + 5.4, 23.24, 12.5 + q * 1.1 + 0.25, G + 5.8, 23.4)
    v.where(GOLD, lambda X, Y, Z: (abs(np.hypot(X - 12.5, Y - G - 4.7) - 0.75) < 0.13) & (abs(Z - 23.2) < 0.13))
    # behind the mouth: a round hall, the stair in its floor
    v.box(None, 8, G, 25, 17, G + 5, 34).box(None, 10, G, 23, 15, G + 4, 26).box(STONE, 8, G - 0.5, 25, 17, G, 34)
    for x in (10, 10.9, 13.6, 14.5):
        v.box("marble", x, G + 3.3, 24.1, x + 0.5, G + 4.1, 24.6).box("marble", x + 0.12, G + 3, 24.2, x + 0.38, G + 3.3, 24.5)
    for x in (8, 16.2):
        for z in (26.4, 32.8):
            v.box(RED, x, G, z, x + 0.8, G + 5, z + 0.8).box(GOLD, x - 0.03, G + 4, z - 0.03, x + 0.83, G + 4.2, z + 0.83)
    lantern(v, 9.6, G + 5, 29.5, 0.35), lantern(v, 15.4, G + 5, 29.5, 0.35)
    v.box(None, 10, 0, 27, 15, G, 32)
    return v


def shrine():
    """A shrine as there are many, but somebody lit the incense, and behind it a slab was pushed aside."""
    v = Vox(9, 9, 11)
    v.box(DARK, 0, 0, 0, 9, G, 11).box("ash", 0, G - 0.5, 0, 9, G, 11).box(STONE, 1.5, G - 0.5, 0.5, 7.5, G, 6)
    v.box(WHITE, 2.5, G, 4.8, 6.5, G + 3, 5.2)
    for x in (2, 6.4):
        v.box(RED, x, G, 4.7, x + 0.6, G + 3, 5.3).box(RED, x, G, 1.6, x + 0.5, G + 3, 2.1).box(STONE, x - 0.1, G, 1.5, x + 0.6, G + 0.3, 2.2)
    v.box(RED, 1.8, G + 2.7, 1.6, 7.2, G + 3, 2).box(GOLD, 3.7, G + 1.2, 4.72, 5.3, G + 2.6, 4.8).box(RED, 3.85, G + 1.35, 4.66, 5.15, G + 2.45, 4.74)
    eaves(v, 2, 1.5, 7, 5.5, G + 3, 0.8, 4)
    v.box(STONE, 3, G, 3.2, 6, G + 1, 4.4).box(RED, 2.9, G + 1, 3.1, 6.1, G + 1.1, 4.5)
    censer(v, 4.5, G + 1.1, 3.7)
    for x in (3.4, 5.6):
        v.cyl(WHITE, x, 3.8, 0.2, G + 1.1, G + 1.2).ball(LAMP, x, G + 1.27, 3.8, 0.12)
    lantern(v, 2.9, G + 2.7, 1.8, 0.2), lantern(v, 6.1, G + 2.7, 1.8, 0.2)
    # behind it
    v.box(STONE, 2, G - 0.75, 6, 7, G, 11).box(None, 3, 0, 7, 6, G, 10).box(STONE, 6.4, G, 6.8, 8.4, G + 0.25, 9.8).box(DARK, 6.6, G + 0.25, 7, 8.2, G + 0.3125, 9.6)
    return v


def tea_house(stair=False):
    """A tea house nobody comes to: tables, bowls, a cold stove. (stair: and what lies behind the stove.)"""
    v = Vox(15, 12, 13)
    v.box(DARK, 0, 0, 0, 15, G, 13).box("ash", 0, G - 0.25, 0, 15, G, 13).box(WOOD, 1, G - 0.5, 1, 14, G, 12)
    for a in ((1, 11.5, 14, 12), (1, 3, 1.5, 12), (13.5, 3, 14, 12), (1, 3, 5.5, 3.5), (9.5, 3, 14, 3.5)):
        v.box(WHITE, a[0], G, a[1], a[2], G + 3.5, a[3]).box(WOOD, a[0], G, a[1], a[2], G + 0.9, a[3])
    for x in (1, 5.25, 9.25, 13.5):
        for z in (1, 3, 11.5):
            v.box(RED, x - 0.05, G, z - 0.05, x + 0.55, G + 3.5, z + 0.55)
    v.box(RED, 1, G + 3.2, 1, 14, G + 3.6, 1.5).box(RED, 1, G + 3.2, 3, 14, G + 3.6, 3.5)
    for x0, z0, x1, z1 in ((2.4, 3, 4.4, 3.5), (10.6, 3, 12.6, 3.5), (1, 5.5, 1.5, 7.5), (13.5, 5, 14, 7)):  # round-cornered windows with bars
        v.box(None, x0, G + 1.2, z0, x1, G + 2.8, z1)
        if x1 - x0 > 1:
            for k in range(4):
                v.box(RED, x0 + 0.35 + k * 0.4, G + 1.2, z0 + 0.2, x0 + 0.45 + k * 0.4, G + 2.8, z0 + 0.3)
    eaves(v, 1, 1, 14, 12, G + 3.6, 0.9, 8)
    r = np.random.default_rng(5)
    for _ in range(4):  # the roof lets the rain in
        v.cyl(None, r.uniform(3, 9), r.uniform(4, 9), r.uniform(0.6, 1.2), G + 3.6, G + 7.5, only=None)
    v.box(None, 1.5, G, 3.5, 13.5, G + 3.6, 11.5)
    # tables with stools, bowls and a pot
    for x, z in ((3.2, 5.4), (3.4, 8.8), (7.4, 6)):
        v.cyl(RED, x, z, 0.12, G, G + 0.75).box(WOOD, x - 0.65, G + 0.75, z - 0.65, x + 0.65, G + 0.88, z + 0.65)
        for dx, dz in ((-1, 0), (1, 0.1)):
            v.cyl(WOOD, x + dx, z + dz, 0.24, G, G + 0.45)
        v.cyl(WHITE, x - 0.3, z + 0.2, 0.07, G + 0.88, G + 1.02, 0.13).cyl(WHITE, x + 0.3, z - 0.25, 0.07, G + 0.88, G + 1.02, 0.13).ball(DARK, x, G + 1.02, z, 0.17, 0.14)
    v.cyl(WOOD, 8.7, 8.2, 0.24, G, G + 0.3)
    # shelves with jars of tea on the west wall
    for y in (1, 1.9):
        v.box(WOOD, 1.5, G + y, 8.2, 2, G + y + 0.08, 11.2)
        for z in np.arange(8.5, 11, 0.55):
            v.cyl((JADE, WHITE, RED)[int(z * 2) % 3], 1.75, z, 0.17, G + y + 0.08, G + y + 0.48, 0.12)
    # the stove, across the corner: behind it there is more room than there should be
    v.box(STONE, 9, G, 6.6, 13.5, G + 1.1, 7.4).box(STONE, 9, G, 7.4, 9.5, G + 2.2, 9.3).box(DARK, 10, G + 0.2, 6.55, 10.8, G + 0.8, 6.8).box(DARK, 11.7, G + 0.2, 6.55, 12.5, G + 0.8, 6.8)
    v.box(STONE, 9, G, 7, 13.5, G + 2.4, 7.4)
    for x in (10.4, 12.1):
        v.cyl(DARK, x, 6.95, 0.33, G + 1.1, G + 1.35, 0.42)
    v.box(STONE, 12.6, G + 1.1, 6.7, 13.4, G + 3.6, 7.4)
    if stair:
        v.box(STONE, 9.5, G - 0.75, 7.4, 13.5, G, 11.5).box(None, 10, 0, 8, 13, G, 11)
        v.box(None, 9, G, 9.4, 9.5, G + 2.2, 11.5)
    else:
        for x, z in ((10.2, 8.4), (11.4, 8.3), (10.6, 9.8), (12.4, 9.6)):
            v.cyl(WOOD, x + 0.4, z + 0.4, 0.36, G, G + 0.9, 0.42).cyl(GOLD, x + 0.4, z + 0.4, 0.42, G + 0.4, G + 0.5)
    lantern(v, 3.4, G + 3.3, 1.2, 0.28), lantern(v, 11.6, G + 3.3, 1.2, 0.28)
    return v


# ---------------------------------------------------------------- in the caves
def niche():
    """Three shelves cut in the lava rock: clay soldiers, helmets, a mask that still glows."""
    v = Vox(3, 3, 1)
    v.box(DARK, 0, 0, 0, 3, 3, 1)
    for k in range(2):
        y = 0.2 + k * 1.45
        v.box(None, 0.2, y, 0.3, 2.8, y + 1.2, 1).box(RED, 0.2, y - 0.1, 0.3, 2.8, y, 1)
    for i, x in enumerate((0.55, 1.2, 1.85, 2.45)):  # soldiers of clay
        y = 0.2
        v.box("terracotta", x - 0.16, y, 0.5, x + 0.16, y + 0.62, 0.78).box("terracotta", x - 0.21, y + 0.35, 0.52, x + 0.21, y + 0.6, 0.76).box("terracotta", x - 0.1, y + 0.62, 0.54, x + 0.1, y + 0.86, 0.76).box("tufa_dark", x - 0.05, y + 0.86, 0.6, x + 0.05, y + 0.97, 0.7)
    y = 1.65  # a mask between two helmets
    v.box(RED, 1.15, y + 0.1, 0.5, 1.85, y + 0.95, 0.75).box("lib_ember", 1.27, y + 0.55, 0.72, 1.43, y + 0.65, 0.78).box("lib_ember", 1.57, y + 0.55, 0.72, 1.73, y + 0.65, 0.78).box("marble", 1.3, y + 0.22, 0.72, 1.7, y + 0.32, 0.79)
    v.box("marble", 1.05, y + 0.85, 0.55, 1.2, y + 1.15, 0.7).box("marble", 1.8, y + 0.85, 0.55, 1.95, y + 1.15, 0.7)
    for x in (0.65, 2.35):
        v.ball("bronze", x, y + 0.12, 0.62, 0.26, 0.34).box(None, x - 0.3, y - 0.3, 0.3, x + 0.3, y - 0.1, 1).box(RED, x - 0.03, y + 0.4, 0.59, x + 0.03, y + 0.75, 0.65)
        v.box(RED, x - 0.3, y - 0.1, 0.3, x + 0.3, y, 1)
    return v


def arch():
    """A red gate frame in the wall."""
    v = Vox(5, 5, 1)
    for x in (1, 3.6):
        v.box(RED, x, 0, 0, x + 0.4, 3.4, 1).box(GOLD, x, 0.4, 0.94, x + 0.4, 0.5, 1).box(STONE, x, 0, 0, x + 0.4, 0.4, 1)
    v.box(RED, 1, 3.2, 0, 4, 4, 1).box(GOLD, 1.9, 3.35, 0.9, 3.1, 3.85, 1).box(DARK, 2, 3.45, 0.94, 3, 3.75, 1)
    v.box(JADE, 1, 4, 0, 4, 4.25, 1)
    return v


def lamp():
    v = Vox(1, 1, 1)
    v.box("bronze", 0.45, 0.85, 0, 0.55, 0.95, 0.55).box("bronze", 0.4, 0.6, 0, 0.6, 1, 0.07)
    v.ball(LAMP, 0.5, 0.45, 0.5, 0.26, 0.28, 0.26).box(GOLD, 0.38, 0.7, 0.38, 0.62, 0.77, 0.62).box(GOLD, 0.38, 0.13, 0.38, 0.62, 0.2, 0.62).box("bronze", 0.47, 0.75, 0.47, 0.53, 0.9, 0.53)
    return v


def ring():
    """Four paper lanterns and a great one, under the vault."""
    v = Vox(3, 2, 3)
    v.box(RED, 0.3, 1.5, 1.42, 2.7, 1.62, 1.58).box(RED, 1.42, 1.5, 0.3, 1.58, 1.62, 2.7).box("bronze", 1.46, 1.6, 1.46, 1.54, 2, 1.54)
    for x, z in ((0.4, 1.5), (2.6, 1.5), (1.5, 0.4), (1.5, 2.6)):
        lantern(v, x, 1.5, z, 0.22)
    lantern(v, 1.5, 1.6, 1.5, 0.42)
    return v


def pillar():
    """Red, with a gold dragon wound round it."""
    v = Vox(1, 5, 1)
    v.box(STONE, 0.05, 0, 0.05, 0.95, 0.35, 0.95).cyl(RED, 0.5, 0.5, 0.32, 0.35, 4.7).box(GOLD, 0.05, 4.7, 0.05, 0.95, 5, 0.95)
    v.where(GOLD, lambda X, Y, Z: (Y > 0.7) & (Y < 4.3) & (np.hypot(X - 0.5, Z - 0.5) < 0.42) & (np.hypot(X - 0.5, Z - 0.5) > 0.27) & (abs((np.arctan2(Z - 0.5, X - 0.5) / (2 * np.pi) - Y / 1.3 + 0.5) % 1 - 0.5) < 0.09))
    v.box("lib_ember", 0.86, 4.05, 0.42, 0.93, 4.2, 0.58)
    return v


def coffin():
    """Black lacquer, higher at the head, gold clouds on its sides."""
    v = Vox(2, 2, 3)
    v.box(STONE, 0.3, 0, 0.2, 1.7, 0.2, 2.8).box(DARK, 0.45, 0.2, 0.3, 1.55, 0.95, 2.7).box(RED, 0.5, 0.45, 0.26, 1.5, 0.7, 2.74)
    for z in (0.7, 1.3, 1.9):
        v.box(GOLD, 0.42, 0.5, z, 1.58, 0.6, z + 0.35).box(GOLD, 0.42, 0.6, z + 0.1, 1.58, 0.68, z + 0.25)
    for k in range(6):
        v.box(DARK, 0.35, 0.95, 0.2 + k * 0.43, 1.65, 1.1 + k * 0.05, 0.2 + (k + 1) * 0.45)
    v.box(GOLD, 0.7, 0.9, 2.76, 1.3, 1.3, 2.85)
    return v


def idol():
    """The Bull King in bronze: horns, a ring in the nose, his fork."""
    v = Vox(1, 4, 1)
    m = "bronze"
    v.box(STONE, 0.05, 0, 0.05, 0.95, 0.6, 0.95).box(GOLD, 0.2, 0.2, 0.94, 0.8, 0.4, 0.96)
    v.box(m, 0.25, 0.6, 0.35, 0.45, 1.5, 0.65).box(m, 0.55, 0.6, 0.35, 0.75, 1.5, 0.65).box(m, 0.2, 1.4, 0.3, 0.8, 1.7, 0.7).box(m, 0.17, 1.7, 0.3, 0.83, 2.4, 0.72).box(GOLD, 0.2, 1.6, 0.29, 0.8, 1.7, 0.73)
    v.box(m, 0.33, 2.4, 0.33, 0.67, 2.85, 0.7).box(m, 0.38, 2.42, 0.7, 0.62, 2.62, 0.88).box(GOLD, 0.44, 2.36, 0.86, 0.56, 2.48, 0.92).box("lib_ember", 0.38, 2.68, 0.69, 0.46, 2.74, 0.72).box("lib_ember", 0.54, 2.68, 0.69, 0.62, 2.74, 0.72)
    for q in (-1, 1):
        for k in range(4):
            v.box("marble", 0.5 + q * (0.2 + k * 0.07) - 0.05, 2.75 + k * 0.1, 0.45, 0.5 + q * (0.2 + k * 0.07) + 0.05, 2.9 + k * 0.1, 0.57)
    v.box(m, 0.05, 1.6, 0.4, 0.17, 2.35, 0.6).box(m, 0.83, 2.1, 0.4, 0.95, 2.35, 0.85)
    v.box(GOLD, 0.86, 0.6, 0.8, 0.92, 3.2, 0.86).box(GOLD, 0.72, 3.2, 0.8, 1, 3.26, 0.86)
    for x in (0.72, 0.86, 0.94):
        v.box("bronze", x, 3.2, 0.8, x + 0.06, 3.6, 0.86)
    return v


def brazier(on):
    """A square bronze vessel on three legs."""
    v = Vox(1, 2, 1)
    for x, z in ((0.15, 0.15), (0.73, 0.15), (0.15, 0.73), (0.73, 0.73)):
        v.box("bronze", x, 0, z, x + 0.12, 0.5, z + 0.12)
    v.box("bronze", 0.12, 0.45, 0.12, 0.88, 1.05, 0.88).box("tufa_dark", 0.11, 0.65, 0.11, 0.89, 0.8, 0.89).box(None, 0.2, 0.95, 0.2, 0.8, 1.05, 0.8).box("ash", 0.2, 0.9, 0.2, 0.8, 0.97, 0.8)
    v.box("bronze", 0.12, 1.05, 0.42, 0.18, 1.3, 0.58).box("bronze", 0.82, 1.05, 0.42, 0.88, 1.3, 0.58)
    if on:
        v.box("lib_ember", 0.2, 0.95, 0.2, 0.8, 1.05, 0.8).cyl("lib_flame", 0.5, 0.5, 0.27, 1.05, 1.5, 0.15).cyl("lib_flame", 0.45, 0.52, 0.14, 1.5, 1.85, 0.03)
    return v


def jars():
    v = Vox(2, 1, 1)
    for x, z, s, m in ((0.4, 0.45, 1, JADE), (1.05, 0.5, 0.85, WHITE), (1.6, 0.42, 1, RED)):
        v.cyl(m, x, z, 0.15 * s, 0, 0.4 * s, 0.3 * s).cyl(m, x, z, 0.3 * s, 0.4 * s, 0.7 * s, 0.14 * s).cyl(GOLD, x, z, 0.16 * s, 0.7 * s, 0.78 * s)
    return v


def arms():
    """A rack with a halberd, a fork and a staff laid across."""
    v = Vox(2, 1, 1)
    for x in (0.2, 1.68):
        v.box(RED, x, 0, 0.2, x + 0.12, 0.95, 0.32).box(RED, x, 0, 0.1, x + 0.12, 0.1, 0.7)
    for k, m in enumerate(("bark", "bronze", "bark")):
        y = 0.25 + k * 0.25
        v.box(m, 0.02, y, 0.32, 1.98, y + 0.06, 0.38)
        v.box("iron_dark" if "iron_dark" in ids() else "bronze", 0.02, y - 0.06, 0.32, 0.3, y + 0.12, 0.38) if k != 1 else None
    return v


def tablet(n):
    """A spirit tablet: red, with a gold frame, so many strokes."""
    v = Vox(1, 2, 1)
    v.box(STONE, 0, 0, 0.2, 1, 0.25, 0.9).box(GOLD, 0.12, 0.25, 0.35, 0.88, 0.4, 0.75).box(GOLD, 0.15, 0.4, 0.4, 0.85, 1.65, 0.62).box(RED, 0.22, 0.47, 0.6, 0.78, 1.55, 0.66).box(JADE, 0.08, 1.65, 0.35, 0.92, 1.8, 0.7)
    for k in range(n):
        y = 1.32 - k * 0.22
        v.box(GOLD, 0.3, y, 0.66, 0.7, y + 0.09, 0.72)
    return v


def ox_head():
    """Ox-Head, who keeps the gate of the underworld: a fork in one hand, the other held out."""
    v = Vox(2, 3, 2)
    v.box(DARK, 0.3, 0, 0.3, 1.7, 0.35, 1.7).box("bark", 0.65, 0.35, 0.75, 0.93, 1.1, 1.2).box("bark", 1.07, 0.35, 0.75, 1.35, 1.1, 1.2)
    v.box(RED, 0.6, 0.85, 0.7, 1.4, 1.25, 1.25).box(GOLD, 0.58, 1.2, 0.68, 1.42, 1.3, 1.27).box("bark", 0.55, 1.3, 0.7, 1.45, 2, 1.25)
    v.box("bark", 0.78, 2, 0.75, 1.22, 2.5, 1.25).box("bark", 0.84, 2.02, 1.25, 1.16, 2.28, 1.5).box(GOLD, 0.93, 1.96, 1.46, 1.07, 2.1, 1.54).box("lib_ember", 0.83, 2.32, 1.23, 0.93, 2.38, 1.28).box("lib_ember", 1.07, 2.32, 1.23, 1.17, 2.38, 1.28)
    for q in (-1, 1):
        for k in range(5):
            v.box("marble", 1 + q * (0.26 + k * 0.07) - 0.06, 2.4 + k * 0.1, 0.92, 1 + q * (0.26 + k * 0.07) + 0.06, 2.53 + k * 0.1, 1.06)
    v.box("bark", 1.45, 1.55, 0.85, 1.65, 1.95, 1.1).box("bark", 1.45, 1.5, 1.05, 1.65, 1.7, 1.7).box("bark", 1.44, 1.48, 1.7, 1.66, 1.56, 1.92)
    v.box("bark", 0.33, 1.2, 0.85, 0.55, 1.95, 1.1).box("bronze", 0.35, 0.35, 1.12, 0.43, 2.6, 1.2)
    for x in (0.2, 0.36, 0.52):
        v.box("bronze", x, 2.55, 1.12, x + 0.07, 2.92, 1.2)
    v.box("bronze", 0.2, 2.5, 1.12, 0.59, 2.58, 1.2)
    return v


def cash():
    """A coin with a square hole."""
    v = Vox(1, 1, 1)
    v.where("bronze", lambda X, Y, Z: (np.hypot(X - 0.5, Y - 0.5) < 0.3) & (abs(Z - 0.5) < 0.05) & (np.maximum(abs(X - 0.5), abs(Y - 0.5)) > 0.09))
    v.where("lib_flame", lambda X, Y, Z: (abs(np.hypot(X - 0.5, Y - 0.5) - 0.27) < 0.035) & (abs(Z - 0.5) < 0.07))
    return v


SITES = {"v_gate": gate, "v_shrine_door": shrine, "v_teahouse": tea_house, "v_teahouse_stair": lambda: tea_house(True)}
PIECES = {"v_niche": niche, "v_arch": arch, "v_lamp": lamp, "v_ring": ring, "v_pillar": pillar, "v_coffin": coffin, "v_idol": idol, "v_brazier": lambda: brazier(False), "v_brazier_on": lambda: brazier(True),
          "v_jars": jars, "v_arms": arms, "v_oxhead": ox_head, "v_cash": cash}
for n in (1, 2, 3, 4):
    PIECES[f"v_tablet{n}"] = lambda n=n: tablet(n)
from rome import spiral
for wide in (3, 5):
    for k in range(4):
        PIECES[f"v_spiral{wide}_{k}"] = lambda wide=wide, k=k: spiral(wide, k, STONE)

if __name__ == "__main__":
    want = sys.argv[1:]
    for name, make in SITES.items():
        if not want or name in want:
            make().save_site(name, (make.__doc__ or "a tea house").split(":")[0].split("(")[0].strip().rstrip("."), DEEP)
    for name, make in PIECES.items():
        if not want or name in want:
            make().save(name, "of the fire caves: " + name[2:].replace("_", " "))
