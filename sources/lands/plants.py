"""The plants one walks through: wheat, high grass, in pieces of 1 x 1 m and 4 x 4 m (fields.luau lays them).
Run: python3 sources/lands/plants.py"""
import random
from vox import Vox, ids

LIMIT = 6  # voxels of a plant in one column at most: see materials.py


def patch(seed, wide, per, low, high, stem, tip, ear, ground, flowers=None):
    """Stalks that bend one voxel aside every 0.375 m, so that no column of voxels holds more than that."""
    rnd, full = random.Random(seed), {}
    v = Vox(wide, 1, wide)
    n, edge, tries = per * wide * wide, wide * 16, 0
    while n and tries < 100000:
        tries += 1
        at = (rnd.randrange(edge), rnd.randrange(edge))
        h = rnd.randrange(int(low * 16), int(high * 16) + 1)
        way, y = [], 0
        while y < h:
            top = min(h, y + LIMIT)
            way.append((at, y, top))
            y, (dx, dz) = top, rnd.choice([(1, 0), (0, 1), (-1, 0), (0, -1)])
            at = (max(0, min(edge - 1, at[0] + dx)), max(0, min(edge - 1, at[1] + dz)))
        cols = {}
        for c, a, b in way:
            cols[c] = cols.get(c, 0) + b - a
        if any(full.get(c, 0) + k > LIMIT for c, k in cols.items()):
            continue
        for c, k in cols.items():
            full[c] = full.get(c, 0) + k
        n -= 1
        red = flowers and rnd.random() < flowers
        for (x, z), a, b in way:
            cut = min(b, max(a, h - (1 if red else ear)))
            v.a[x, a:cut, z] = ids()["tall_blade" if red else stem]
            v.a[x, cut:b, z] = ids()["poppy" if red else tip]
    out = Vox(wide * 16, 16, wide * 16, 1)
    out.a[:, 0, :] = ids()[ground]  # the blades near by grow from it, and far off it has the field's colour
    out.a[:, 1:, :] = v.a[:, :15, :]
    return out


def ferns(seed, wide, n):
    """Fronds that bow outwards, thinned until no column holds more than a body may wade in."""
    import numpy as np
    from celt import fern
    v, r = Vox(wide, 1, wide), np.random.default_rng(seed)
    for _ in range(n):
        fern(v, r.uniform(0.5, wide - 0.5), 0, r.uniform(0.5, wide - 0.5), r)
    high = np.cumsum(v.a > 0, axis=1)
    v.a[high > LIMIT] = 0
    out = Vox(wide * 16, 16, wide * 16, 1)
    out.a[:, 0, :] = ids()["moss_ground"]
    out.a[:, 1:, :] = v.a[:, :15, :]
    return out


def main():
    for k in range(3):
        ferns(40 + k, 4, 11 + k * 2).save(f"f_fern{k + 1}", "Loamhold's own ferns, 4 x 4 m")
    ferns(50, 1, 1).save("f_fern", "Loamhold's own ferns, 1 x 1 m")
    for k in range(3):
        patch(10 + k, 4, 10, 0.7, 0.93, "wheat_stem", "wheat_ear", 5, "wheat_ground", 0.02 if k else 0.12).save(f"f_wheat{k + 1}", "Loamhold's own wheat, 4 x 4 m")
        patch(20 + k, 4, 3, 0.4, 0.93, "tall_blade", "tall_tip", 2, "grass_ground", 0.0 if k else 0.1).save(f"f_grass{k + 1}", "Loamhold's own high grass, 4 x 4 m")
    patch(30, 1, 9, 0.7, 0.93, "wheat_stem", "wheat_ear", 5, "wheat_ground").save("f_wheat", "Loamhold's own wheat, 1 x 1 m")
    patch(31, 1, 3, 0.4, 0.93, "tall_blade", "tall_tip", 2, "grass_ground").save("f_grass", "Loamhold's own high grass, 1 x 1 m")


if __name__ == "__main__":
    main()
