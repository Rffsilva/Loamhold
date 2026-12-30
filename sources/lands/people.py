"""The dead of the lands. Run: python3 sources/lands/people.py [names]"""
import sys
from figure import ball, body, box, clips, near, pair, rig, still


def usual(**more):
    c = {}
    c.update(clips("zombie_farmer", ["idle", "walk", "hurt"]))
    c.update(clips("town_warrior", ["attack", "shoot", "run", "jump", "fall"]))
    c.update(clips("shade_warrior", ["strike", "rise", "die"]))
    c.update(more)
    return c


# shield up, sword at the hip, knees a little bent
GUARD = still("guard", 2.4, [
    (0.0, {"spine": (0, 0, -8), "neck": (0, 0, 6), "arm_l": (0, 20, 45), "elbow_l": (0, 0, 60), "arm_r": (-8, 0, -20), "elbow_r": (0, 0, 80), "leg_r": (0, 0, -18), "knee_r": (0, 0, -12), "leg_l": (0, 0, 24), "knee_l": (0, 0, -24)}, {"hips": (0, -0.03, 0)}),
    (1.2, {"spine": (0, 0, -10), "neck": (0, 0, 7), "arm_l": (0, 20, 47), "elbow_l": (0, 0, 60), "arm_r": (-8, 0, -22), "elbow_r": (0, 0, 82), "leg_r": (0, 0, -18), "knee_r": (0, 0, -12), "leg_l": (0, 0, 24), "knee_l": (0, 0, -24)}, {"hips": (0, -0.035, 0)}),
    (2.4, {"spine": (0, 0, -8), "neck": (0, 0, 6), "arm_l": (0, 20, 45), "elbow_l": (0, 0, 60), "arm_r": (-8, 0, -20), "elbow_r": (0, 0, 80), "leg_r": (0, 0, -18), "knee_r": (0, 0, -12), "leg_l": (0, 0, 24), "knee_l": (0, 0, -24)}, {"hips": (0, -0.03, 0)}),
])


# ---------------------------------------------------------------- the plains: Rome
def roman(shield=True, crest=None, officer=False):
    s = body("skin", "tunic", "tunic", "leather", "leather", eyes="glow")
    # the skirt of straps, the plates round the body, the shoulders
    s += [box("hips", (0, -0.1, 0), (0.29, 0.14, 0.44), "tunic")]
    for k in range(5):
        s += [box("hips", (0.15, -0.07, 0.16 - 0.08 * k), (0.02, 0.22, 0.045), "leather"), box("hips", (0.156, -0.16, 0.16 - 0.08 * k), (0.02, 0.03, 0.045), "bronze")]
    for k in range(4):
        s += [box("spine" if k < 2 else "chest", (0, (0.03 + 0.11 * k) if k < 2 else (0.02 + 0.11 * (k - 2)), 0), (0.29, 0.09, 0.47), "iron" if not officer else "bronze")]
        s += [box("spine" if k < 2 else "chest", (0, (0.085 + 0.11 * k) if k < 2 else (0.075 + 0.11 * (k - 2)), 0), (0.275, 0.03, 0.455), "iron_dark")]
    s += [box("chest", (0, 0.25, 0), (0.29, 0.08, 0.47), "iron" if not officer else "bronze")]
    s += pair(box("arm_r", (0, 0.02, 0.01), (0.2, 0.09, 0.19), "iron")) + pair(box("arm_r", (0, -0.06, 0.01), (0.185, 0.06, 0.175), "iron_dark")) + pair(box("arm_r", (0, -0.15, 0), (0.155, 0.1, 0.145), "tunic"))
    # the helmet: bowl, brow, neck guard, cheeks
    s += [box("head", (-0.01, 0.27, 0), (0.35, 0.13, 0.35), "iron"), box("head", (-0.02, 0.35, 0), (0.25, 0.05, 0.25), "iron"), box("head", (0.175, 0.225, 0), (0.05, 0.04, 0.37), "bronze"),
          box("head", (-0.19, 0.1, 0), (0.1, 0.05, 0.36), "iron_dark"), box("head", (-0.16, 0.18, 0), (0.05, 0.2, 0.34), "iron")]
    s += pair(box("head", (0.09, 0.09, 0.165), (0.14, 0.2, 0.03), "bronze"))
    if crest == "along":
        s += [box("head", (-0.02, 0.45, 0), (0.42, 0.17, 0.055), "crest")]
    elif crest == "across":
        s += [box("head", (0, 0.47, 0), (0.06, 0.2, 0.52), "crest"), box("head", (0, 0.38, 0), (0.07, 0.03, 0.4), "bronze")]
    s += pair(box("knee_r", (0.085, -0.13, 0), (0.03, 0.26, 0.14), "bronze"))
    if shield:
        x, y, z = 0.36, -0.12, -0.1
        for dz, dx in ((0, 0), (0.13, -0.012), (-0.13, -0.012), (0.235, -0.04), (-0.235, -0.04)):
            s += [box("chest", (x + dx, y, z + dz), (0.05, 1.0, 0.14 if abs(dz) < 0.2 else 0.08), "red")]
            s += [box("chest", (x + dx, y + q * 0.49, z + dz), (0.06, 0.035, 0.14 if abs(dz) < 0.2 else 0.08), "bronze") for q in (-1, 1)]
        s += [box("chest", (x - 0.045, y, z + q * 0.27), (0.06, 1.0, 0.025), "bronze") for q in (-1, 1)]
        s += [box("chest", (x + 0.03, y, z), (0.03, 0.78, 0.035), "gold"), box("chest", (x + 0.028, y, z), (0.03, 0.035, 0.42), "gold")]
        for a in (-1, 1):
            for b in (-1, 1):
                s += [box("chest", (x + 0.02, y + a * 0.25, z + b * 0.13), (0.025, 0.05, 0.12), "gold"), box("chest", (x + 0.02, y + a * 0.31, z + b * 0.17), (0.025, 0.05, 0.05), "gold")]
        s += [box("chest", (x + 0.045, y, z), (0.05, 0.17, 0.17), "bronze"), ball("chest", (x + 0.07, y, z), (0.09, 0.13, 0.13), "iron")]
    return s


ROME = dict(skin=near("#8f9a78"), tunic=near("#8c2f26"), leather=near("#5a3c26"), bronze=near("#b5803a"), iron=near("#9aa0a6"), iron_dark=near("#5f656c"), red=near("#a02a20"), gold=near("#e0b040"),
            crest=near("#b8281e"), glow=near("#ffb84a", True), gore=near("#6d2424"), bone=near("#ddd3b4"))


def sword():
    return [box("hand_r", (0.1, -0.06, 0), (0.1, 0.035, 0.035), "leather"), box("hand_r", (0.15, -0.06, 0), (0.03, 0.05, 0.13), "bronze"), box("hand_r", (0.41, -0.06, 0), (0.5, 0.055, 0.025), "iron"), box("hand_r", (0.67, -0.06, 0), (0.05, 0.03, 0.025), "iron")]


def archer():
    s = roman(shield=False)
    s = [q for q in s if not (q[1] == "chest" and q[4] == "iron")]
    s += [box("chest", (-0.17, 0.08, 0.05), (0.09, 0.42, 0.13), "leather", 12), box("chest", (-0.2, 0.31, 0.05), (0.06, 0.08, 0.1), "bone", 12)]
    return s


def legate():
    """Harrow: gold plates, a red cloak, a torn laurel, a sword as long as a man, the eagle on his back."""
    s = [q for q in roman(shield=False, crest="across", officer=True) if q[4] != "iron_dark"]
    s += [box("chest", (-0.17, -0.1, 0), (0.04, 0.72, 0.5), "red"), box("chest", (-0.2, -0.45, 0.05), (0.04, 0.4, 0.44), "red"), box("chest", (-0.19, -0.7, -0.12), (0.04, 0.2, 0.16), "red")]
    s += [box("chest", (0.15, 0.1, 0), (0.03, 0.2, 0.2), "gold"), box("chest", (0.165, 0.1, 0), (0.03, 0.08, 0.08), "glow"), box("spine", (0.15, 0.03, 0), (0.03, 0.06, 0.46), "gold")]
    s += pair(box("arm_r", (0, 0.09, 0.03), (0.25, 0.08, 0.25), "gold")) + pair(box("elbow_r", (0, -0.12, 0), (0.15, 0.16, 0.145), "gold"))
    s += [box("chest", (-0.24, 0.35, -0.16), (0.04, 1.3, 0.04), "leather"), box("chest", (-0.24, 1.02, -0.16), (0.07, 0.14, 0.12), "gold"), box("chest", (-0.24, 1.1, -0.02), (0.05, 0.1, 0.2), "gold"), box("chest", (-0.24, 1.1, -0.3), (0.05, 0.1, 0.2), "gold"),
          box("chest", (-0.24, 0.85, -0.16), (0.04, 0.05, 0.34), "bronze"), box("chest", (-0.24, 0.66, -0.16), (0.03, 0.32, 0.28), "red")]
    s += [box("hand_r", (0.1, -0.06, 0), (0.2, 0.045, 0.045), "leather"), box("hand_r", (0.21, -0.06, 0), (0.04, 0.07, 0.24), "gold"), box("hand_r", (0.7, -0.06, 0), (0.95, 0.09, 0.03), "iron"), box("hand_r", (0.68, -0.06, 0), (0.85, 0.03, 0.04), "glow"), box("hand_r", (1.2, -0.06, 0), (0.08, 0.05, 0.03), "iron")]
    return s


def of_harrow():
    """The moves of the boss before him, without the tracks of the parts he no longer has."""
    import re
    c = clips("boss_harrow", ["attack", "doom", "fall", "idle", "jump", "roar", "run", "slam", "sprint", "throw", "walk"])
    keep = lambda t: "".join(b for b in re.split(r"(?=^\[)", t, flags=re.M) if not re.match(r"\[\[clips\.\w+\.tracks\.(crown|sickle_r)\]\]", b))
    return {k: keep(t) for k, t in c.items()}


FIGURES = {
    "boss_harrow": lambda n: rig(n, "Harrow, the last legate of the plains: gold plates, a red cloak, the eagle on his back", legate(), ROME, of_harrow()),
    "dead_legionary": lambda n: rig(n, "a dead soldier of the plains behind his great shield", roman() + sword(), ROME, usual(guard=GUARD)),
    "dead_archer": lambda n: rig(n, "a dead archer of the plains", archer(), ROME, usual()),
    "dead_centurion": lambda n: rig(n, "a dead officer: his crest stands across the helmet", roman(crest="across", officer=True) + sword(), ROME, usual(guard=GUARD)),
}

if __name__ == "__main__":
    want = sys.argv[1:]
    for name, make in FIGURES.items():
        if not want or name in want:
            make(name)
