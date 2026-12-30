"""Closes the seam of a looped clip. A recording never ends quite where it began, and the engine's curve ("flow") takes
its speed from the two keys round each one: a last key right before the end of the loop, a degree off the first, makes
the body swing far out in between. Here every part gets keys evenly over the loop, and the difference between end and
start is spread over its last third.

    python3 sources/motions/seams.py [rig ...]     says which loops of the game swing out (all rigs without names)
"""
import glob, math, os, sys, tomllib

def euler(r):
    x, y, z = (math.radians(a) / 2 for a in r)
    qx, qy, qz = (math.sin(x), 0, 0, math.cos(x)), (0, math.sin(y), 0, math.cos(y)), (0, 0, math.sin(z), math.cos(z))
    return mul(mul(qz, qy), qx)

def degrees(q):
    x, y, z, w = q
    s = max(-1.0, min(1.0, 2 * (w * y - z * x)))
    return [math.degrees(math.atan2(2 * (w * x + y * z), 1 - 2 * (x * x + y * y))), math.degrees(math.asin(s)), math.degrees(math.atan2(2 * (w * z + x * y), 1 - 2 * (y * y + z * z)))]

def mul(a, b):
    ax, ay, az, aw = a; bx, by, bz, bw = b
    return (aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx, aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz)

def inv(q):
    return (-q[0], -q[1], -q[2], q[3])

def exp(r):
    a = math.sqrt(sum(v * v for v in r))
    k = math.sin(a / 2) / a if a > 1e-9 else 0.5
    return (r[0] * k, r[1] * k, r[2] * k, math.cos(a / 2))

def log(q):
    if q[3] < 0:
        q = tuple(-v for v in q)
    s = math.sqrt(q[0] ** 2 + q[1] ** 2 + q[2] ** 2)
    k = 2 * math.atan2(s, q[3]) / s if s > 1e-9 else 2.0
    return [v * k for v in q[:3]]

TURN = (lambda a, b: log(mul(inv(a), b)), lambda a, d: mul(a, exp(d)))
MOVE = (lambda a, b: [q - p for p, q in zip(a, b)], lambda a, d: tuple(p + q for p, q in zip(a, d)))

def sample(keys, t, length, ways, loop):
    """The engine's curve (sample_flow in voxel-anim) through (time, value) keys."""
    to, step = ways
    n, i = len(keys), max((j for j, k in enumerate(keys) if k[0] <= t), default=-1)
    near = [(keys[j % n][0] + length * (j // n), keys[j % n][1]) for j in range(i - 1, i + 3) if loop or 0 <= j < n]
    i = max((j for j, k in enumerate(near) if k[0] <= t), default=-1)
    if i < 0:
        return near[0][1]
    if i + 1 >= len(near):
        return near[i][1]
    size = lambda d: math.sqrt(sum(v * v for v in d))
    def slope(j):
        k = near[j]
        v = lambda a, b: [x / max(b[0] - a[0], 1e-6) for x in to(a[1], b[1])]
        if j == 0:
            return v(k, near[1])
        if j == len(near) - 1:
            return v(near[j - 1], k)
        into, out, h0, h1 = v(near[j - 1], k), v(k, near[j + 1]), k[0] - near[j - 1][0], near[j + 1][0] - k[0]
        return [0, 0, 0] if size(into) < 1e-9 or size(out) < 1e-9 else [(p * h1 + q * h0) / (h0 + h1) for p, q in zip(into, out)]
    (ta, a), (tb, b) = near[i], near[i + 1]
    h, u = tb - ta, (t - ta) / (tb - ta)
    d0, d2 = [v * h / 3 for v in slope(i)], [v * h / 3 for v in slope(i + 1)]
    d1, w = to(step(a, d0), step(b, [-v for v in d2])), 1 - u
    q = step(a, [v * (1 - w ** 3) for v in d0])
    q = step(q, [v * u * u * (3 - 2 * u) for v in d1])
    return step(q, [v * u ** 3 for v in d2])

def curves(track):
    yield "rot", [(k["t"], euler(k.get("rot", [0, 0, 0]))) for k in track], TURN
    if any("pos" in k for k in track):
        yield "pos", [(k["t"], tuple(k.get("pos", [0, 0, 0]))) for k in track], MOVE

def swing(clip):
    """How far a loop swings past the straight way between its keys: degrees, and centimetres. And in which part."""
    worst = {"rot": (0, ""), "pos": (0, "")}
    for part, track in clip["tracks"].items():
        if len(track) < 2 or track[0].get("ease") != "flow":
            continue
        for what, keys, ways in curves(track):
            for (ta, a), (tb, b) in zip(keys, keys[1:] + [(keys[0][0] + clip["length"], keys[0][1])]):
                for u in (0.25, 0.5, 0.75):
                    if tb - ta < 1e-6:
                        continue
                    d = ways[0](ways[1](a, [v * u for v in ways[0](a, b)]), sample(keys, ta + (tb - ta) * u, clip["length"], ways, True))
                    d = math.sqrt(sum(v * v for v in d)) * (57.3 if what == "rot" else 100)
                    worst[what] = max(worst[what], (round(d, 1), part))
    return worst

def joined(name, clip):
    """The clip (as read from the rig's file) with its loop closed, as text for the file."""
    length = clip["length"]
    n = max(14, round(length / 0.045)) if length < 2.7 else round(length / 0.4)
    out = [f"[clips.{name}]", f"length = {length}", "looping = true"] + ([f"speed = {clip['speed']}"] if "speed" in clip else [])
    for part, track in sorted(clip["tracks"].items()):
        got = {}
        for what, keys, ways in curves(track):
            at = lambda t: sample(keys, t, length, ways, False)
            gap, values = ways[0](at(length), at(0)), []
            for i in range(n):
                x = max(0.0, (i / n - 0.67) / 0.33)
                v = ways[1](at(length * i / n), [g * x * x * (3 - 2 * x) for g in gap])
                values.append([round(a, 1) + 0.0 for a in degrees(v)] if what == "rot" else [round(a, 4) + 0.0 for a in v])
            got[what] = values
        still = all(max(abs(a - b) for a, b in zip(v, vs[0])) < (0.35 if w == "rot" else 0.002) for w, vs in got.items() for v in vs)
        for i in range(1 if still else n):
            out += ["", f"[[clips.{name}.tracks.{part}]]", f"t = {round(length * i / n, 4)}"] + [f"{w} = {vs[i]}" for w, vs in got.items()] + ['ease = "flow"']
    return "\n".join(out) + "\n"

if __name__ == "__main__":
    rigs = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../game/assets/rigs")
    for f in sorted(glob.glob(os.path.join(rigs, "*.toml"))):
        rig = os.path.basename(f)[:-5]
        if len(sys.argv) < 2 or rig in sys.argv[1:]:
            for name, clip in tomllib.load(open(f, "rb")).get("clips", {}).items():
                s = swing(clip)
                if clip.get("looping") and (s["rot"][0] > 12 or s["pos"][0] > 4):
                    print(rig, name, s)
