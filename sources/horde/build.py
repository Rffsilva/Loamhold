#!/usr/bin/env python3
"""The things in a camp of the dead (scripts/horde.luau): made of materials the game has already.

Run it from the repository: python3 sources/horde/build.py
"""
import json, os, subprocess, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
WOOD, DARK, BONE, HIDE, HIDE_D, RAG, SAC, ROPE = (
    "lib_bark", "zombie_nest_0", "lib_bone", "su_leather", "a_hide_chest_5", "zombie_nest_7", "zombie_nest_9", "city_rope")


def box(x0, y0, z0, x1, y1, z1, m, carve=False):
    shape = {"kind": "box", "min": [x0, y0, z0], "max": [x1, y1, z1]}
    return {"shape": shape, "carve": True} if carve else {"shape": shape, "material": m}


def rod(a, b, r, m):
    return {"shape": {"kind": "capsule", "a": a, "b": b, "radius": r}, "material": m}


def skull(x, y, z, s=1.0):
    """It looks along +x."""
    w = 0.16 * s
    return [
        box(x - w, y, z - w, x + w, y + 0.3 * s, z + w, BONE),
        box(x, y - 0.1 * s, z - 0.1 * s, x + w, y, z + 0.1 * s, BONE),
        box(x + w - 0.07, y + 0.08 * s, z - 0.12 * s, x + w, y + 0.18 * s, z - 0.03 * s, DARK),
        box(x + w - 0.07, y + 0.08 * s, z + 0.03 * s, x + w, y + 0.18 * s, z + 0.12 * s, DARK),
    ]


def stake():
    return [rod([0, 0, 0], [0.12, 1.9, 0.05], 0.08, WOOD), *skull(0.14, 1.85, 0.05),
            box(0.05, 1.15, -0.25, 0.13, 1.3, 0.35, RAG), box(0.05, 0.75, 0.15, 0.12, 1.2, 0.33, RAG),
            {"shape": {"kind": "sphere", "center": [0, 0, 0], "radius": 0.28}, "material": DARK}]


def tent():
    """Hides over bent poles; the mouth looks to -x, to the middle of the camp."""
    parts = []
    for i in range(14):
        half = 1.35 * (1 - (i / 14) ** 1.5)
        y = i * 0.125
        parts.append(box(-1.3 + 0.03 * i, y, -half, 1.35 - 0.05 * i, y + 0.125, half, HIDE if i % 5 else HIDE_D))
    for i in range(10):
        half = 0.85 * (1 - (i / 10) ** 1.6)
        parts.append(box(-1.5, i * 0.125, -half, 0.7, i * 0.125 + 0.125, half, None, True))
    for side in (-1, 1):
        parts.append(rod([-1.2, 0, 1.35 * side], [-0.95, 2.1, -0.2 * side], 0.06, WOOD))
        parts.append(rod([1.2, 0, 1.3 * side], [0.75, 1.95, -0.15 * side], 0.06, WOOD))
    parts += [box(-0.4, 0.55, 0.95, 0.35, 1.0, 1.25, RAG), *skull(-1.02, 1.75, 0, 0.9)]
    parts[-4]["shape"]["min"][0] -= 0.1
    return parts


def fence():
    """Four metres of sharpened stakes, leaning out (+x)."""
    parts = [rod([0.2, 0.75, -1.9], [0.2, 0.85, 1.9], 0.06, WOOD), rod([0.02, 0.35, -1.9], [0.02, 0.3, 1.9], 0.05, WOOD)]
    for i in range(9):
        z = -1.8 + 0.45 * i
        tall = 1.45 + 0.25 * ((i * 7) % 4) / 3
        lean = 0.45 + 0.12 * (i % 3)
        parts.append(rod([-0.1, 0, z], [lean, tall, z + 0.05 * ((i % 3) - 1)], 0.09, WOOD if i % 4 else DARK))
        parts.append(rod([lean, tall, z + 0.05 * ((i % 3) - 1)], [lean + 0.09, tall + 0.22, z], 0.045, BONE))
        parts.append(box(0.1, 0.72, z - 0.1, 0.32, 0.9, z + 0.1, ROPE))
    parts += skull(0.62, 1.4, -0.9, 0.9)
    return parts


def totem():
    parts = [rod([0, 0, 0], [0, 2.95, 0], 0.15, WOOD), rod([0, 2.5, -0.95], [0, 2.75, 0.95], 0.09, WOOD),
             {"shape": {"kind": "sphere", "center": [0, 0, 0], "radius": 0.45}, "material": DARK},
             rod([0.1, 0.1, 0.2], [0.15, 1.6, 0.1], 0.07, "zombie_nest_4"), rod([-0.1, 0.1, -0.2], [-0.15, 2.1, -0.05], 0.06, "zombie_nest_6")]
    parts += skull(0, 2.9, 0, 1.6)
    for z, y in ((-0.85, 1.95), (0.85, 2.2)):
        parts += [rod([0, y + 0.3, z], [0, y + 0.55, z], 0.03, ROPE), *skull(0, y, z)]
    parts += [{"shape": {"kind": "sphere", "center": [0.1, 1.2, 0.12], "radius": 0.16}, "material": SAC},
              {"shape": {"kind": "sphere", "center": [-0.12, 1.75, -0.05], "radius": 0.13}, "material": SAC},
              box(-0.06, 1.5, -0.55, 0.02, 2.6, -0.2, RAG), box(-0.06, 1.75, 0.2, 0.02, 2.65, 0.5, RAG)]
    return parts



# ---- what each people of the dead builds: a home, a mark, a wall, and the hall of a stronghold.
# The front looks to -x, the middle of the camp; a wall's outside is +x and it is four metres long.

def cone(x, z, y0, y1, r, m, m2=None, power=1.0):
    """A round thatch roof, in steps."""
    parts, n = [], int((y1 - y0) / 0.25)
    for i in range(n):
        rr = max(0.12, r * (1 - (i / n) ** power))
        y = y0 + 0.25 * i
        parts.append(drum(x, z, y, y + 0.25, rr, m2 if m2 and i % 4 == 3 else m))
    return parts


def drum(x, z, y0, y1, r, m):
    return {"shape": {"kind": "cylinder", "base": [x, y0, z], "height": y1 - y0, "radius": r}, "material": m}


def disc(a, b, u, y, r, m, along="x"):
    """A round shield or sun that faces along x (centre z = u) or along z (centre x = u), row by row."""
    parts, step = [], 0.25 if along == "z" else 0.125
    n = round(r / step)
    for i in range(-n, n):
        w = max(0.0625, round((r * r - (step * (i + 0.5)) ** 2) ** 0.5 / 0.0625) * 0.0625)
        y0 = y + step * i
        parts.append(box(a, y0, u - w, b, y0 + step, u + w, m) if along == "x" else box(u - w, y0, a, u + w, y0 + step, b, m))
    return parts


def gable(x0, x1, half, y0, high, m, ridge, over=0.25):
    """A pitched roof whose ridge runs along x."""
    parts, n = [], max(1, int(high / 0.25))
    for i in range(n):
        w = (half + over) * (1 - i / n)
        parts.append(box(x0 - over, y0 + 0.25 * i, -w, x1 + over, y0 + 0.25 * (i + 1), w, m))
    parts.append(box(x0 - over - 0.1, y0 + high - 0.1, -0.15, x1 + over + 0.1, y0 + high + 0.15, 0.15, ridge))
    return parts


def roman():
    red, hide, gold, iron = "lib_cloth_red", "su_leather", "lib_gold", "city_rust"
    home = [*gable(-1.5, 1.5, 1.4, 0, 2.0, hide, WOOD, 0.1), box(-1.7, 0, -0.45, -0.9, 1.25, 0.45, None, True),
            box(-1.55, 0, -1.45, 1.55, 0.25, -1.3, red), box(-1.55, 0, 1.3, 1.55, 0.25, 1.45, red), rod([-1.6, 0, 0.55], [-1.6, 2.4, 0], 0.06, WOOD), rod([-1.6, 0, -0.55], [-1.6, 2.4, 0], 0.06, WOOD)]
    mark = [rod([0, 0, 0], [0, 3.0, 0], 0.07, WOOD), rod([0, 2.6, -0.5], [0, 2.6, 0.5], 0.06, gold), box(-0.05, 1.5, -0.42, 0.05, 2.55, 0.42, red),
            box(-0.08, 1.95, -0.2, 0.08, 2.15, 0.2, gold), {"shape": {"kind": "sphere", "center": [0, 3.05, 0], "radius": 0.17}, "material": gold}, box(-0.06, 3.1, -0.4, 0.06, 3.3, 0.4, gold), *skull(0.1, 0, 0.35, 0.9)]
    wall = [box(-0.5, 0, -2, 0.5, 0.375, 2, "dirt")]
    for i in range(8):
        z = -1.75 + 0.5 * i
        wall += [box(-0.2, 0, z - 0.22, 0.2, 2.0 + 0.125 * (i % 2), z + 0.22, "lib_bark" if i % 3 else "city_log"), box(-0.1, 2.0, z - 0.1, 0.1, 2.4, z + 0.1, "city_log")]
    wall += [box(-0.3, 1.25, -2, -0.2, 1.4, 2, WOOD)]
    for z in (-0.9, 0.9):
        wall += [box(0.2, 0.55, z - 0.35, 0.35, 1.6, z + 0.35, red), box(0.3, 0.95, z - 0.12, 0.45, 1.2, z + 0.12, gold)]
    hall = [box(-1.75, 0, -3, 1.75, 0.5, 3, "lib_stone"), box(-1, 0.5, -2.5, 1.5, 3, 2.5, "city_plaster"), box(-1.25, 0.5, -0.5, -0.5, 2.5, 0.5, None, True),
            box(-0.75, 0.5, -0.5, -0.5, 2.5, 0.5, "lib_black"), box(-1.05, 0.5, -2.5, 1.55, 1, 2.5, red), box(-1.3, 0.5, -0.5, -0.75, 2.5, 0.5, None, True)]
    for z in (-2.5, -1.25, 1.25, 2.5):
        hall.append(box(-1.7, 0.5, z - 0.2, -1.3, 3, z + 0.2, "lib_white"))
    for i in range(6):
        hall.append(box(-2 + 0.3 * i, 3 + 0.25 * i, -3.1, 2 - 0.3 * i, 3.25 + 0.25 * i, 3.1, "city_redtile"))
    hall += [box(-0.3, 4.5, -3.2, 0.3, 4.75, 3.2, "city_redtile"), box(-1.85, 1.2, -2.1, -1.7, 2.8, -1.6, red), box(-1.85, 1.2, 1.6, -1.7, 2.8, 2.1, red), box(-2.05, 2.6, -0.4, -1.85, 3.1, 0.4, gold)]
    return home, mark, wall, hall


def celtic():
    straw, wattle, moss = "su_straw_d", "su_bark", "city_moss"
    home = [drum(0, 0, 0, 1.25, 1.5, wattle), drum(0, 0, 0.5, 0.62, 1.56, WOOD), box(-1.8, 0, -0.45, -0.8, 1.25, 0.45, "lib_black"), box(-1.9, 0, -0.45, -1.3, 1.25, 0.45, None, True),
            *cone(0, 0, 1.25, 3.0, 1.95, straw, "su_straw", 1.1), *skull(-1.55, 1.3, 0)]
    mark = [box(-0.25, 0, -0.5, 0.25, 2.25, 0.5, "lib_stone"), box(-0.2, 2.25, -0.35, 0.2, 2.6, 0.25, "lib_stone"), box(-0.3, 0, -0.55, 0.3, 0.4, 0.55, moss), box(-0.05, 2.5, -0.35, 0.25, 2.7, 0.1, moss),
            box(-0.32, 1.1, -0.3, -0.2, 1.2, 0.3, "su_teal"), box(-0.32, 1.7, -0.3, -0.2, 1.8, 0.3, "su_teal"), box(-0.32, 1.2, 0.2, -0.2, 1.7, 0.3, "su_teal"), box(-0.32, 1.35, -0.3, -0.2, 1.7, -0.2, "su_teal"), box(-0.32, 1.35, -0.2, -0.2, 1.45, 0.05, "su_teal")]
    wall = []
    for i in range(9):
        wall.append(rod([0.12 * (-1) ** i, 0, -1.9 + 0.475 * i], [0.12 * (-1) ** i, 1.75 + 0.15 * (i % 3), -1.9 + 0.475 * i], 0.09, WOOD))
    for i in range(6):
        wall.append(box(-0.1, 0.1 + 0.27 * i, -2, 0.1, 0.27 + 0.27 * i, 2, wattle if i % 2 else "city_trunk"))
    wall += [*skull(0.12, 2.1, 0, 1.0), box(-0.2, 0, 0.5, 0.35, 0.3, 1.4, moss), box(-0.05, 1.7, -1.4, 0.2, 1.85, -0.7, moss)]
    hall = [drum(0, 0, 0, 1.75, 2.9, wattle), drum(0, 0, 0, 0.5, 3.0, "lib_stone"), box(-3.2, 0, -0.75, -2, 2, 0.75, "lib_black"), box(-3.3, 0, -0.75, -2.7, 2, 0.75, None, True),
            *cone(0, 0, 1.75, 5.5, 3.5, straw, "su_straw", 1.15)]
    for z in (-1, 1):
        hall += [box(-3.4, 0, z - 0.2, -3, 2.5, z + 0.2, "city_trunk"), *skull(-3.2, 2.5, z, 1.4), rod([-3.2, 2.9, z], [-3.3, 3.8, z * 1.5], 0.13, BONE), rod([-3.2, 3.2, z * 1.2], [-3.2, 3.7, z * 0.8], 0.13, BONE)]
    hall.append(box(-3.45, 2.1, -1.3, -2.95, 2.5, 1.3, "city_trunk"))
    return home, mark, wall, hall


def inca():
    stone, dark, straw, gold = "lib_stone", "lib_stone_dark", "su_straw_d", "lib_gold"
    def blocks(x0, x1, z0, z1, y0, y1, lean=0.0):
        out, y, k = [], y0, 0
        while y < y1 - 0.01:
            d = lean * (y - y0)
            out.append(box(x0 + d, y, z0 + d, x1 - d, min(y1, y + 0.5), z1 - d, stone if k % 2 == 0 else "city_cobble"))
            y, k = y + 0.5, k + 1
        return out
    home = [*blocks(-1.4, 1.4, -1.5, 1.5, 0, 1.5, 0.08), box(-1.6, 0, -0.4, -0.8, 1.2, 0.4, "lib_black"), box(-1.7, 0, -0.4, -1.2, 1.2, 0.4, None, True)]
    for i in range(6):
        home.append(box(-1.6 + 0.24 * i, 1.5 + 0.25 * i, -1.7, 1.6 - 0.24 * i, 1.75 + 0.25 * i, 1.7, straw if i % 3 else "su_straw"))
    mark = [box(-0.5, 0, -0.5, 0.5, 0.5, 0.5, dark), box(-0.2, 0.5, -0.2, 0.2, 1.3, 0.2, stone), *disc(-0.1, 0.1, 0, 2, 0.625, gold),
            *disc(-0.2, 0.2, 0, 2, 0.25, "city_rust")]
    for y, z in ((2.7, 0), (2, 0.8), (2, -0.8), (2.5, 0.55), (2.5, -0.55), (1.5, 0.55), (1.5, -0.55)):
        mark.append(box(-0.1, y - 0.12, z - 0.12, 0.1, y + 0.12, z + 0.12, gold))
    wall = [*blocks(-0.5, 0.5, -2, 2, 0, 1.75, 0.0)]
    for i in range(4):
        wall += [box(-0.52, 0.5 * (i % 3), -1.6 + i, 0.52, 0.5 * (i % 3) + 0.5, -1.0 + i, dark)]
    wall += [box(-0.4, 1.75, -2, 0.4, 2.1, -1, stone), box(-0.4, 1.75, 0, 0.4, 2.1, 1, stone), *skull(0.1, 1.75, -0.5, 1.0), *skull(0.1, 1.75, 1.5, 1.0)]
    hall = [box(-3, 0, -3.25, 3, 1, 3.25, "city_cobble"), box(-2.1, 1, -2.5, 3, 2, 2.5, stone), box(-1.25, 2, -1.75, 2.5, 4, 1.75, "city_cobble"), box(-1.3, 2, -0.5, -0.9, 3.5, 0.5, "lib_black"), box(-1.4, 2, -0.5, -1.1, 3.5, 0.5, None, True)]
    for i in range(8):
        hall.append(box(-4 + 0.25 * i, 0, -0.75, -2, 0.25 + 0.25 * i, 0.75, dark))
    for i in range(4):
        hall.append(box(-1.5 + 0.4 * i, 4 + 0.25 * i, -2, 2.75 - 0.4 * i, 4.25 + 0.25 * i, 2, straw))
    for z in (-1.4, 1.4):
        hall.append(box(-1.5, 2.5, z - 0.35, -1.2, 3.25, z + 0.35, gold))
    return home, mark, wall, hall


def egyptian():
    sand, clay, dark, blue, gold = "city_sandstone", "city_adobe", "city_adobe_d", "city_teal", "lib_gold"
    home = [box(-1.5, 0, -1.5, 1.5, 1.75, 1.5, clay), box(-1.6, 1.75, -1.6, 1.6, 2, 1.6, dark), box(-1.25, 1.8, -1.25, 1.25, 2.1, 1.25, None, True), box(-1.6, 0, -0.4, -1, 1.35, 0.4, "lib_black"), box(-1.7, 0, -0.4, -1.3, 1.35, 0.4, None, True)]
    for z in (-1, 0, 1):
        home.append(rod([-1.9, 1.55, z], [-1.4, 1.55, z], 0.08, WOOD))
    home += [box(-2.2, 1.6, -1.4, -1.5, 1.7, 1.4, "su_linen_d"), rod([-2.15, 0, -1.3], [-2.15, 1.6, -1.3], 0.06, WOOD), rod([-2.15, 0, 1.3], [-2.15, 1.6, 1.3], 0.06, WOOD)]
    mark = [box(-0.5, 0, -0.5, 0.5, 0.375, 0.5, dark)]
    for i in range(10):
        w = 0.36 - 0.014 * i
        mark.append(box(-w, 0.375 + 0.25 * i, -w, w, 0.625 + 0.25 * i, w, sand))
    mark += [box(-0.2, 2.85, -0.2, 0.2, 3.05, 0.2, gold), box(-0.1, 3.05, -0.1, 0.1, 3.2, 0.1, gold)]
    for i, (z0, z1) in enumerate(((-0.12, 0.12), (-0.2, 0), (0, 0.2), (-0.12, 0.12), (-0.2, 0.05))):
        mark.append(box(-0.42, 0.75 + 0.38 * i, z0, -0.2, 0.93 + 0.38 * i, z1, blue))
    wall = [box(-0.5, 0, -2, 0.5, 1, 2, sand), box(-0.4, 1, -2, 0.4, 2, 2, clay), box(-0.5, 2, -2, 0.5, 2.25, 2, sand), box(0.35, 1.3, -2, 0.45, 1.5, 2, blue)]
    for z in (-1.5, -0.5, 0.5, 1.5):
        wall.append(box(-0.3, 2.25, z - 0.25, 0.3, 2.6, z + 0.25, sand))
    hall = [box(-0.75, 0, -0.9, 1, 3.25, 0.9, sand), box(-1.25, 0, -0.6, 1.25, 2.5, 0.6, None, True), box(0.75, 0, -0.6, 1, 2.5, 0.6, "lib_black"), box(-0.9, 2.75, -0.5, -0.75, 3.05, 0.5, gold)]
    for side in (-1, 1):
        for i in range(10):
            d = 0.06 * i
            z0, z1 = sorted((side * 0.8, side * (3.5 - d)))
            hall.append(box(-1.25 + d, 0.5 * i, z0, 1.25 - d, 0.5 * i + 0.5, z1, sand if i % 4 != 3 else clay))
        z0, z1 = sorted((side * 0.75, side * 3.25))
        hall += [box(-0.9, 5, z0, 0.9, 5.3, z1, dark), box(-1.25, 3.1, side * 1.9 - 0.5, -0.9, 3.4, side * 1.9 + 0.5, blue), box(-1.3, 1.25, side * 1.9 - 0.25, -0.9, 2.75, side * 1.9 + 0.25, blue),
                 rod([-1.5, 0, side * 1.2], [-1.5, 6, side * 1.2], 0.12, WOOD), box(-1.55, 5, min(side * 1.2, side * 2), -1.45, 5.75, max(side * 1.2, side * 2), "lib_cloth_red")]
    return home, mark, wall, hall


def norse():
    log, turf, dark, bone = "city_log", "su_moss_d", "lib_wood_dark", BONE
    home = [box(-1.5, 0, -1.2, 1.5, 0.75, 1.2, log), *gable(-1.5, 1.5, 1.35, 0.5, 2.0, dark, log, 0.2), box(-1.9, 0, -0.4, -1.2, 1.25, 0.4, "lib_black"), box(-1.95, 0, -0.4, -1.5, 1.25, 0.4, None, True),
            box(-1.2, 0.9, -1.6, 1.2, 1.1, -1.2, "snow"), box(-1.2, 0.9, 1.2, 1.2, 1.1, 1.6, "snow"), rod([-1.75, 2.0, 0.35], [-1.75, 2.9, -0.45], 0.07, log), rod([-1.75, 2.0, -0.35], [-1.75, 2.9, 0.45], 0.07, log)]
    mark = [box(-0.2, 0, -0.6, 0.2, 2, 0.6, "lib_stone_dark"), box(-0.2, 2, -0.4, 0.2, 2.3, 0.4, "lib_stone_dark"), box(-0.35, 0, -0.75, 0.35, 0.2, 0.75, "snow"), box(-0.2, 2.3, -0.4, 0.2, 2.4, 0.4, "snow")]
    for z in (-0.35, 0.05, 0.3):
        mark.append(box(-0.28, 0.6, z, -0.15, 1.85, z + 0.1, "lib_red"))
    mark += [box(-0.28, 1.4, -0.25, -0.15, 1.52, -0.1, "lib_red"), box(-0.28, 1.1, 0.15, -0.15, 1.22, 0.3, "lib_red")]
    wall = []
    for i in range(8):
        z = -1.75 + 0.5 * i
        wall += [box(-0.22, 0, z - 0.24, 0.22, 1.9 + 0.2 * (i % 3), z + 0.24, log if i % 2 else dark), box(-0.12, 1.9 + 0.2 * (i % 3), z - 0.12, 0.12, 2.2 + 0.2 * (i % 3), z + 0.12, dark)]
    for i, (z, m) in enumerate(((-1.3, "su_navy"), (0, "lib_cloth_red"), (1.3, "su_straw"))):
        wall += [*disc(0.2, 0.38, z, 1.15, 0.5, m), *disc(0.3, 0.5, z, 1.15, 0.125, "lib_iron")]
    hall = [box(-3.25, 0, -1.75, 3.25, 1.5, 1.75, log), *gable(-3.25, 3.25, 2.0, 1.25, 3.25, dark, log, 0.25), box(-3.6, 0, -0.5, -2.5, 1.75, 0.5, "lib_black"), box(-3.6, 0, -0.5, -3.1, 1.75, 0.5, None, True)]
    for z in (-1, 1):
        hall += [box(-2.75, 2.25, min(z * 1.4, z * 1.8), 2.75, 2.5, max(z * 1.4, z * 1.8), "snow")]
        for x in (-2, 0, 2):
            y = z * 1.75
            hall += disc(min(y, y + 0.25 * z), max(y, y + 0.25 * z), x, 0.9, 0.5, "lib_cloth_red" if x else "su_navy", "z")
    for x, d in ((-3.4, -1), (3.4, 1)): # the dragon heads at both ends of the ridge
        hall += [rod([x, 4.3, 0], [x + 0.45 * d, 5.5, 0], 0.2, log), box(min(x + 0.3 * d, x + 1.0 * d), 5.4, -0.2, max(x + 0.3 * d, x + 1.0 * d), 5.8, 0.2, log)]
    return home, mark, wall, hall


def chinese():
    red, tile, stone, gold = "lib_red", "city_slate", "lib_stone_dark", "lib_gold"
    def roof(x0, x1, z0, z1, y, high, m=tile):
        out = [box(x0 - 0.5, y, z0 - 0.5, x1 + 0.5, y + 0.25, z1 + 0.5, m)]
        for x in (x0 - 0.5, x1 + 0.25):
            for z in (z0 - 0.5, z1 + 0.25):
                out.append(box(x, y + 0.25, z, x + 0.25, y + 0.5, z + 0.25, gold))
        n = int(high / 0.25)
        for i in range(n):
            k = (i + 1) / (n + 1)
            dx, dz = (x1 - x0) / 2 * k, (z1 - z0) / 2 * k
            out.append(box(x0 - 0.25 + dx, y + 0.25 + 0.25 * i, z0 - 0.25 + dz, x1 + 0.25 - dx, y + 0.5 + 0.25 * i, z1 + 0.25 - dz, m))
        return out
    home = [box(-1.4, 0, -1.4, 1.4, 0.25, 1.4, stone), box(-1.2, 0.25, -1.2, 1.2, 1.75, 1.2, "city_plaster"), box(-1.4, 0.25, -0.4, -0.8, 1.5, 0.4, "lib_black"), box(-1.5, 0.25, -0.4, -1.1, 1.5, 0.4, None, True)]
    for z in (-1.2, 1.2):
        for x in (-1.2, 1.2):
            home.append(box(x - 0.125, 0.25, z - 0.125, x + 0.125, 1.75, z + 0.125, red))
    home += roof(-1.2, 1.2, -1.2, 1.2, 1.75, 1.0)
    mark = [box(-0.35, 0, -0.35, 0.35, 0.375, 0.35, stone), box(-0.15, 0.375, -0.15, 0.15, 1.25, 0.15, stone), box(-0.4, 1.25, -0.4, 0.4, 1.4, 0.4, stone), box(-0.25, 1.4, -0.25, 0.25, 1.9, 0.25, "lib_ember"),
            box(-0.55, 1.9, -0.55, 0.55, 2.05, 0.55, tile), box(-0.3, 2.05, -0.3, 0.3, 2.2, 0.3, tile), box(-0.1, 2.2, -0.1, 0.1, 2.45, 0.1, gold)]
    for x in (-0.27, 0.27):
        for z in (-0.27, 0.27):
            mark.append(box(x - 0.06, 1.4, z - 0.06, x + 0.06, 1.9, z + 0.06, red))
    wall = [box(-0.4, 0, -2, 0.4, 0.5, 2, stone), box(-0.25, 0.5, -2, 0.25, 1.75, 2, red), box(-0.5, 1.75, -2, 0.5, 1.9, 2, tile), box(-0.25, 1.9, -2, 0.25, 2.1, 2, tile)]
    for z in (-1.8, 0, 1.8):
        wall.append(box(-0.35, 0.5, z - 0.15, 0.35, 1.75, z + 0.15, WOOD))
    hall = [box(-3, 0, -3, 3, 0.75, 3, stone), box(-3.5, 0, -0.75, -3, 0.375, 0.75, stone), box(-2, 0.75, -2, 2, 2.75, 2, "city_plaster"), box(-2.2, 0.75, -0.6, -1.5, 2.5, 0.6, "lib_black"), box(-2.3, 0.75, -0.6, -1.9, 2.5, 0.6, None, True)]
    for z in (-2, -0.75, 0.75, 2):
        hall += [box(-2.25, 0.75, z - 0.15, -1.95, 2.75, z + 0.15, red), box(1.95, 0.75, z - 0.15, 2.25, 2.75, z + 0.15, red)]
    hall += roof(-2.2, 2.2, -2.2, 2.2, 2.75, 0.5)
    hall += [box(-1.25, 3.5, -1.25, 1.25, 4.75, 1.25, red), box(-1.35, 3.75, -0.5, -1.2, 4.5, 0.5, "lib_ember")]
    hall += [*roof(-1.4, 1.4, -1.4, 1.4, 4.75, 1.0), box(-0.12, 5.75, -0.12, 0.12, 6.75, 0.12, gold)]
    return home, mark, wall, hall


LIST = [
    ("horde_stake", stake(), "a skull on a stake, at the edge of a camp of the dead"),
    ("horde_tent", tent(), "a tent of torn hides"),
    ("horde_fence", fence(), "sharpened stakes that lean outward"),
    ("horde_totem", totem(), "a pole of skulls grown over by the nest"),
]
for people in (roman, celtic, inca, egyptian, norse, chinese):
    home, mark, wall, hall = people()
    n = people.__name__
    LIST += [(f"horde_{n}_home", home, f"a home in a camp of the {n} dead"), (f"horde_{n}_mark", mark, f"what the {n} dead set up at the edge of a camp"),
             (f"horde_{n}_wall", wall, f"four metres of wall round an outpost of the {n} dead"), (f"horde_{n}_hall", hall, f"the hall of a stronghold of the {n} dead")]

for name, parts, about in LIST:
    if len(sys.argv) > 1 and not any(w in name for w in sys.argv[1:]):
        continue
    args = json.dumps({"name": name, "parts": parts, "description": about, "detail": 1 if name.endswith("_hall") else 2, "overwrite": True})
    done = subprocess.run([os.path.join(ROOT, "tools", "cubiq"), "tool", "--project", os.path.join(ROOT, "game"), "prefab_from_shapes", args], capture_output=True, text=True)
    print(name, done.returncode, (done.stdout + done.stderr)[-300:] if done.returncode else "made")
