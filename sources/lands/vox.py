"""Voxel models drawn with numpy and written as the engine's own prefab files.
What a land is built of (plants, ruins, pieces of its dungeon) is made with this: see plains.py and the others.
Needs: pip install numpy blake3

A model is an array of material ids, [x, y, z], 16 voxels to the metre. Names of materials come from game/materials.toml."""
import datetime, os, re, struct, tomllib, zlib
import numpy as np
from blake3 import blake3

TOP = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GAME = os.path.join(TOP, "game")
_ids = None


def ids():
    global _ids
    if _ids is None:
        _ids = {}
        with open(os.path.join(GAME, "materials.toml"), "rb") as f:
            d = tomllib.load(f)
        for m in d.get("materials") or d.get("material"):
            _ids[m["name"]] = m["id"]
        _ids.update(BUILT_IN)
    return _ids


# the engine's own (material_list)
BUILT_IN = {'grass': 1, 'dirt': 2, 'rock': 3, 'snow': 4, 'sand': 5, 'bark': 6, 'leaves': 7, 'leaves_dark': 8, 'undergrowth': 9, 'concrete': 10, 'asphalt': 11, 'window': 12, 'brick_red': 13, 'roof': 14, 'moss_rock': 17, 'water': 19, 'glass': 20}


class Vox:
    def __init__(self, x, y, z, unit=16):
        """x, y, z in metres (a unit of 16 voxels) unless unit=1."""
        self.a = np.zeros((round(x * unit), round(y * unit), round(z * unit)), np.uint16)

    def box(self, m, x0, y0, z0, x1, y1, z1, u=16):
        """Fill a box given in metres; m None empties it."""
        s = tuple(slice(max(0, round(lo * u)), max(0, round(hi * u))) for lo, hi in ((x0, x1), (y0, y1), (z0, z1)))
        self.a[s] = ids()[m] if m else 0
        return self

    def cyl(self, m, cx, cz, r, y0, y1, r2=None, only=None):
        """An upright column (r2: its radius at the top)."""
        X, Z = np.ogrid[: self.a.shape[0], : self.a.shape[2]]
        d = (X + 0.5 - cx * 16) ** 2 + (Z + 0.5 - cz * 16) ** 2
        lo, hi = max(0, round(y0 * 16)), min(self.a.shape[1], round(y1 * 16))
        for y in range(lo, hi):
            k = (y - lo) / max(1, hi - lo - 1)
            rr = (r + ((r2 if r2 is not None else r) - r) * k) * 16
            on = d <= rr * rr
            if only is not None:
                on &= self.a[:, y, :] == (ids()[only] if only else 0)
            self.a[:, y, :][on] = ids()[m] if m else 0
        return self

    def ball(self, m, cx, cy, cz, rx, ry=None, rz=None, over=True):
        ry, rz = ry or rx, rz or rx
        X, Y, Z = np.ogrid[: self.a.shape[0], : self.a.shape[1], : self.a.shape[2]]
        on = ((X + 0.5 - cx * 16) / (rx * 16)) ** 2 + ((Y + 0.5 - cy * 16) / (ry * 16)) ** 2 + ((Z + 0.5 - cz * 16) / (rz * 16)) ** 2 <= 1
        if not over:
            on &= self.a == 0
        self.a[on] = ids()[m] if m else 0
        return self

    def where(self, m, fn, over=True):
        """fn(x, y, z) with arrays of metres says where m goes."""
        X, Y, Z = np.meshgrid(*[(np.arange(n) + 0.5) / 16 for n in self.a.shape], indexing="ij", sparse=True)
        on = np.broadcast_to(fn(X, Y, Z), self.a.shape)
        if not over:
            on = on & (self.a == 0)
        self.a[on] = ids()[m] if m else 0
        return self

    def swap(self, a, b, share, seed=0, size=1):
        """Some of a becomes b, in patches of size voxels: weathered, cracked, overgrown."""
        r = np.random.default_rng(seed)
        n = [s // size + 1 for s in self.a.shape]
        p = r.random(n) < share
        for ax in range(3):
            p = np.repeat(p, size, axis=ax)
        p = p[tuple(slice(0, s) for s in self.a.shape)]
        self.a[(self.a == ids()[a]) & p] = ids()[b] if b else 0
        return self

    def grow(self, mats, b, share, seed=0, patch=1.6, leaf=2):
        """b creeps over some of mats in patches about patch metres wide, ragged at the edge: ivy, moss, sand."""
        r = np.random.default_rng(seed)
        g = r.random([int(s / 16 / patch) + 3 for s in self.a.shape])
        for ax, s in enumerate(self.a.shape):
            at = np.arange(s) / 16 / patch
            i, f = at.astype(int), at % 1
            f = f * f * (3 - 2 * f)
            shape = [1, 1, 1]
            shape[ax] = s
            f = f.reshape(shape).astype(np.float32)
            g = np.take(g, i, ax) * (1 - f) + np.take(g, i + 1, ax) * f
        fine = r.random([s // leaf + 1 for s in self.a.shape]).astype(np.float32)
        for ax in range(3):
            fine = np.repeat(fine, leaf, axis=ax)
        g = g + 0.3 * fine[tuple(slice(0, s) for s in self.a.shape)]
        m = np.isin(self.a, [ids()[k] for k in mats])
        if m.any():
            self.a[m & (g > np.quantile(g[m], 1 - share))] = ids()[b]
        return self

    def ruin(self, seed, low, high, step=1.0, keep=None):
        """Broken off along the top: each step x step column ends somewhere between low and high metres."""
        r = np.random.default_rng(seed)
        n = round(step * 16)
        sx, sy, sz = self.a.shape
        g = r.random((sx // n + 3, sz // n + 3))
        g = (g[:-1, :-1] + g[1:, :-1] + g[:-1, 1:] + g[1:, 1:]) / 4
        g = np.clip((g - 0.25) * 2, 0, 1)
        top = np.repeat(np.repeat(low + (high - low) * g, n, 0), n, 1)[:sx, :sz]
        Y = (np.arange(sy) / 16)[None, :, None]
        cut = Y >= np.round(top)[:, None, :]
        if keep:
            for m in keep:
                cut &= self.a != ids()[m]
        self.a[cut] = 0
        return self

    def put(self, other, x, y, z, turn=0):
        b = np.rot90(other.a, turn, (0, 2)) if turn else other.a
        x, y, z = round(x * 16), round(y * 16), round(z * 16)
        s = self.a[x : x + b.shape[0], y : y + b.shape[1], z : z + b.shape[2]]
        b = b[: s.shape[0], : s.shape[1], : s.shape[2]]
        s[b > 0] = b[b > 0]
        return self

    def save(self, name, about):
        _save(name, about, self.a)

    def save_site(self, name, about, deep=3):
        """Something big, in pieces of at most 16 x 16 m (a model holds so many voxels). Writes where they
        belong into scripts/sites.luau: size in metres, metres below the ground, the pieces with their middles."""
        a = self.a
        assert a.shape[0] % 16 == 0 and a.shape[2] % 16 == 0, "whole metres"
        top = int(np.flatnonzero(a.any(axis=(0, 2))).max()) + 1
        rows, k = [], 0
        for x in range(0, a.shape[0], 256):
            for z in range(0, a.shape[2], 256):
                for low in range(0, top, 256):  # (a model holds 16 x 16 x 16 m at most)
                    p = a[x : x + 256, low : min(top, low + 256), z : z + 256]
                    ys = np.flatnonzero(p.any(axis=(0, 2)))
                    if not ys.size:
                        continue
                    k += 1
                    _save(f"{name}-{k}", about, p[:, ys[0] : ys[-1] + 1, :], quiet=True)
                    rows.append(f'{{ "{name}-{k}", {(x + p.shape[0] / 2) / 16:g}, {(low + ys[0]) / 16:g}, {(z + p.shape[2] / 2) / 16:g} }}')
        d = os.path.join(GAME, "assets/prefabs")
        while os.path.exists(os.path.join(d, f"{name}-{k + 1}.toml")):
            k += 1
            os.remove(os.path.join(d, f"{name}-{k}.toml"))
        line = f'    {name} = {{ {a.shape[0] // 16}, {a.shape[2] // 16}, tall = {-(-top // 16)}, deep = {deep:g}, {", ".join(rows)} }},\n'
        f = os.path.join(GAME, "scripts/sites.luau")
        text = open(f).read() if os.path.exists(f) else "-- Big models and the pieces they are made of: written by sources/lands/vox.py, not by hand.\n-- name = { size along x, along z, tall, deep (metres of it below the ground), { model, middle x, bottom y, middle z }, ... }\n-- world: none\nreturn {\n}\n"
        text = re.sub(rf"^    {name} = .*\n", "", text, flags=re.M)
        lines = re.findall(r"^    \w+ = .*\n", text, re.M) + [line]
        open(f, "w").write(text[: text.index("return {\n") + 9] + "".join(sorted(lines)) + "}\n")
        print(f"{name}: {a.shape[0] // 16} x {a.shape[2] // 16} m, {len(rows)} pieces")

    def save_part(self, name, about, fine):
        """A part of a figure: drawn finer than the world, and a rough copy with the world's own voxels for hits."""
        a = self.a
        n = [k // fine for k in a.shape]
        b = a.reshape(n[0], fine, n[1], fine, n[2], fine).transpose(0, 2, 4, 1, 3, 5).reshape(*n, fine**3)
        rough = np.zeros(n, np.uint16)
        for i in np.ndindex(*n):
            k, c = np.unique(b[i], return_counts=True)
            if (b[i] > 0).sum() * 3 >= fine**3:
                c[k == 0] = 0
                rough[i] = k[c.argmax()]
        if not rough.any():
            rough[tuple(k // 2 for k in n)] = a[a > 0][0]
        _save(name, about, rough, a, fine)


def _pack(a):
    sx, sy, sz = a.shape
    flat = a.transpose(2, 1, 0).reshape(-1)  # x fastest, then y, then z
    start = np.concatenate([[0], np.flatnonzero(np.diff(flat)) + 1])
    runs = np.zeros(start.size, dtype=[("n", "<u4"), ("m", "<u2")])
    runs["n"], runs["m"] = np.diff(np.concatenate([start, [flat.size]])), flat[start]
    plain = b"VXM1" + struct.pack("<4I", sx, sy, sz, start.size) + runs.tobytes()
    h = blake3(plain).hexdigest()[:32]
    if len(plain) >= 1 << 16:
        c = zlib.compressobj(6, zlib.DEFLATED, -15)
        z = b"VXMZ" + c.compress(plain) + c.flush()
        plain = min(plain, z, key=len)
    with open(os.path.join(GAME, "assets/models", h + ".vxm"), "wb") as f:
        f.write(plain)
    return h, len(plain)


def _save(name, about, a, fine=None, detail=0, quiet=False):
    toml = os.path.join(GAME, "assets/prefabs", name + ".toml")
    old = re.findall(r'^model = "(\w+)"', open(toml).read(), re.M) if os.path.exists(toml) else []
    h, big = _pack(a)
    new = [h]
    kinds, n = np.unique(a[a > 0], return_counts=True)
    size = lambda b: "size = [\n" + "".join(f"    {k},\n" for k in b.shape) + "]\n"
    when = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    text = f'format = 1\nmodel = "{h}"\n{size(a)}solid = {int(n.sum())}\ndescription = "{about}"\nsource = "sources/lands"\ncreated = "{when}"\nmaterials = [\n'
    text += "".join(f"    [\n    {k},\n    {c},\n],\n" for k, c in zip(kinds, n)) + "]\n"
    if fine is not None:
        f, _ = _pack(fine)
        new.append(f)
        text += f'\n[fine]\nmodel = "{f}"\n{size(fine)}detail = {detail}\n'
    if new != old:
        with open(toml, "w") as f:
            f.write(text)
        for o in set(old) - set(new) - _used():
            os.remove(os.path.join(GAME, "assets/models", o + ".vxm"))
    if fine is None and not quiet:
        print(f"{name}: {a.shape[0]}x{a.shape[1]}x{a.shape[2]}, {big // 1024} KB")


def _used():
    d = os.path.join(GAME, "assets/prefabs")
    return {m for f in os.listdir(d) if f.endswith(".toml") for m in re.findall(r'^model = "(\w+)"', open(os.path.join(d, f)).read(), re.M)}
