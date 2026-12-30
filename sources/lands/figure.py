"""People of the lands: bodies of boxes in the materials the game has already, so that they cost no new ones.
A body has the 17 parts and the size of the game's other people, and borrows their clips from rigs that exist."""
import os, re, tomllib
import numpy as np
from vox import Vox, GAME, ids

RIGS = os.path.join(GAME, "assets/rigs")
PARTS = [
    ("hips", None, (0, 0.84, 0)), ("spine", "hips", (0, 0.16, 0)), ("chest", "spine", (0, 0.17, 0)), ("neck", "chest", (0, 0.25, 0)), ("head", "neck", (0, 0.02, 0)),
    ("arm_r", "chest", (0, 0.22, 0.285)), ("arm_l", "chest", (0, 0.22, -0.285)), ("elbow_r", "arm_r", (0, -0.25, 0)), ("elbow_l", "arm_l", (0, -0.25, 0)),
    ("hand_r", "elbow_r", (0, -0.202, 0)), ("hand_l", "elbow_l", (0, -0.202, 0)), ("leg_r", "hips", (0, -0.01, 0.105)), ("leg_l", "hips", (0, -0.01, -0.105)),
    ("knee_r", "leg_r", (0, -0.394, 0)), ("knee_l", "leg_l", (0, -0.394, 0)), ("foot_r", "knee_r", (0, -0.336, 0)), ("foot_l", "knee_l", (0, -0.336, 0)),
]
FINE = 4  # voxels to a world voxel: 64 to the metre
_flat = None


def near(hex, glow=False):
    """The name of the plain material the game has that comes nearest to a colour."""
    global _flat
    if _flat is None:
        _flat = []
        d = tomllib.load(open(os.path.join(GAME, "materials.toml"), "rb"))
        for m in d["material"]:
            if not (m.get("liquid") or m.get("surface") or m.get("strands") or m.get("transparency") or m.get("metal")) and m.get("variation", 0) <= 0.12:
                c = m["color"].lstrip("#")
                _flat.append((m["name"], np.array([int(c[i : i + 2], 16) for i in (0, 2, 4)], float), m.get("emission", 0)))
    c = hex.lstrip("#")
    c = np.array([int(c[i : i + 2], 16) for i in (0, 2, 4)], float)
    pool = [f for f in _flat if (f[2] > 0.5) == glow and (glow or f[2] == 0)]
    return min(pool, key=lambda f: float((((f[1] - c) * (0.6, 1, 0.5)) ** 2).sum()))[0]


def box(part, at, size, mat, turn=0):
    return ("box", part, at, size, mat, turn)


def ball(part, at, size, mat):
    return ("ball", part, at, size, mat, 0)


def pair(shape):
    """The same on the left: parts _r become _l; on one part it is mirrored."""
    k, part, (x, y, z), size, mat, turn = shape
    other = part[:-2] + "_l" if part.endswith("_r") else part
    return [shape, (k, other, (x, y, -z), size, mat, -turn)]


def body(skin, cloth, dark, belt, boot, hair=None, sleeve=None, bare=False, eyes="glow"):
    """A dead person in plain clothes."""
    s = []
    s += [box("hips", (0, 0.05, 0), (0.25, 0.24, 0.42), dark), box("hips", (0, 0.135, 0), (0.27, 0.06, 0.44), belt)]
    s += [box("spine", (0, 0.09, 0), (0.24, 0.24, 0.41), skin if bare else cloth)]
    s += [box("chest", (0, 0.13, 0), (0.27, 0.3, 0.45), skin if bare else cloth)]
    s += [box("neck", (0, 0.02, 0), (0.14, 0.08, 0.14), skin)]
    s += [box("head", (0, 0.15, 0), (0.31, 0.31, 0.31), skin)]
    s += pair(box("head", (0.15, 0.17, 0.075), (0.03, 0.06, 0.06), eyes))
    s += [box("head", (0.15, 0.05, 0), (0.025, 0.045, 0.16), "gore"), box("head", (0.158, 0.05, 0.03), (0.02, 0.03, 0.02), "bone"), box("head", (0.158, 0.05, -0.04), (0.02, 0.03, 0.02), "bone")]
    if hair:
        s += [box("head", (-0.04, 0.29, 0), (0.25, 0.06, 0.33), hair), box("head", (-0.14, 0.2, 0), (0.06, 0.2, 0.33), hair)]
    s += pair(box("arm_r", (0, -0.1, 0), (0.145, 0.31, 0.135), sleeve or skin))
    s += pair(box("elbow_r", (0, -0.09, 0), (0.13, 0.25, 0.125), skin))
    s += pair(box("hand_r", (0.005, -0.055, 0), (0.13, 0.13, 0.12), skin))
    s += pair(box("leg_r", (0, -0.19, 0), (0.19, 0.43, 0.185), dark))
    s += pair(box("knee_r", (0, -0.14, 0), (0.17, 0.35, 0.17), skin))
    s += pair(box("knee_r", (0, -0.26, 0), (0.185, 0.14, 0.185), boot))
    s += pair(box("foot_r", (0.04, -0.035, 0), (0.28, 0.13, 0.19), boot))
    return s


def clips(rig, names):
    """The text of clips of a rig that exists: {name: text}."""
    text = open(os.path.join(RIGS, rig + ".toml")).read()
    out = {}
    for block in re.split(r"(?=^\[)", text, flags=re.M):
        m = re.match(r"\[+clips\.([\w]+)", block)
        if m and m.group(1) in names:
            out[m.group(1)] = out.get(m.group(1), "") + block
    return out


def still(name, length, poses, loop=True):
    """A clip of our own: poses = [(t, {part: (x, y, z) degrees}, {part: (x, y, z) metres})]."""
    s = f"[clips.{name}]\nlength = {length}\nlooping = {'true' if loop else 'false'}\n\n"
    parts = sorted({p for _, r, *_ in poses for p in r} | {p for q in poses if len(q) > 2 for p in q[2]})
    for p in parts:
        for q in poses:
            s += f"[[clips.{name}.tracks.{p}]]\nt = {q[0]}\nrot = {[float(v) for v in q[1].get(p, (0, 0, 0))]}\n"
            if len(q) > 2 and p in q[2]:
                s += f"pos = {[float(v) for v in q[2][p]]}\n"
            s += 'ease = "flow"\n\n'
    return s


def rig(name, about, shapes, colors, moves):
    """shapes: a list as body() makes it, with colour words; colors: word -> material name; moves: clip name -> text."""
    toml = [f'description = "{about}"\n']
    for part, parent, pivot in PARTS:
        mine = [s for s in shapes if s[1] == part]
        lo, hi = np.full(3, 9.0), np.full(3, -9.0)
        for _, _, at, size, _, turn in mine:
            c, h = np.array(at, float), np.array(size, float) / 2
            if turn:
                h = np.array([np.hypot(h[0], h[1]), np.hypot(h[0], h[1]), h[2]])
            lo, hi = np.minimum(lo, c - h), np.maximum(hi, c + h)
        n = 16 * FINE
        a0 = np.floor(lo * 16 + 1e-6).astype(int)
        a1 = np.ceil(hi * 16 - 1e-6).astype(int)
        v = Vox(*((a1 - a0) * FINE), unit=1)
        X, Y, Z = np.meshgrid(*[(np.arange(k) + 0.5) / n + a0[i] / 16 for i, k in enumerate(v.a.shape)], indexing="ij", sparse=True)
        for kind, _, at, size, mat, turn in mine:
            x, y, z = X - at[0], Y - at[1], Z - at[2]
            if turn:
                c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn))
                x, y = x * c + y * s, y * c - x * s
            if kind == "box":
                on = (abs(x) <= size[0] / 2) & (abs(y) <= size[1] / 2) & (abs(z) <= size[2] / 2)
            else:
                on = (2 * x / size[0]) ** 2 + (2 * y / size[1]) ** 2 + (2 * z / size[2]) ** 2 <= 1
            v.a[np.broadcast_to(on, v.a.shape)] = ids()[colors.get(mat, mat)]
        mid = (a0 + a1) / 32
        v.save_part(f"{name}--{part}", f"part of the figure {name}", FINE)
        toml.append(f'[[parts]]\nname = "{part}"\nmodel = "{name}--{part}"\n' + (f'parent = "{parent}"\n' if parent else "") + f"pivot = {[float(p) for p in pivot]}\noffset = {[float(m) for m in mid]}\n")
    toml += [t.rstrip("\n") + "\n" for t in moves.values()]
    open(os.path.join(RIGS, name + ".toml"), "w").write("\n".join(toml))
    print("figure", name, len(shapes), "shapes")
