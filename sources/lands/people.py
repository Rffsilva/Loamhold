"""The dead of the lands. Run: python3 sources/lands/people.py [names]"""
import sys
import numpy as np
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


# ---------------------------------------------------------------- the forest: the Celts
# on one knee, still, the head low: in the ferns
KNEEL = still("kneel", 3.0, [
    (t, {"spine": (0, 0, -16 - b), "chest": (0, 0, -10), "neck": (0, 0, 14), "arm_l": (0, 0, 30), "elbow_l": (0, 0, 50), "arm_r": (0, 0, 14), "elbow_r": (0, 0, 40), "leg_r": (0, 0, -8), "knee_r": (0, 0, -96), "foot_r": (0, 0, 40), "leg_l": (0, 0, 88), "knee_l": (0, 0, -88)}, {"hips": (0, -0.4 - b * 0.004, 0)})
    for t, b in ((0.0, 0), (1.5, 3), (3.0, 0))
])
# both hands to the sky, swaying
PRAY = still("pray", 4.0, [
    (t, {"spine": (0, 0, 6 + b), "neck": (0, 0, 16), "arm_l": (-18, 0, 140 + b), "elbow_l": (0, 0, 18), "arm_r": (18, 0, 140 + b), "elbow_r": (0, 0, 18)}, {"hips": (0, 0, 0)})
    for t, b in ((0.0, 0), (2.0, 8), (4.0, 0))
])


def leafy(s, thick=1.0):
    """A cloak of leaves and moss over the shoulders and down the back."""
    s += [box("chest", (-0.15, 0.02, 0), (0.09, 0.56, 0.52), "leaf"), box("chest", (-0.19, -0.3, 0.06), (0.06, 0.34, 0.36), "leaf_dark"), box("chest", (-0.18, -0.2, -0.16), (0.08, 0.3, 0.16), "moss")]
    for x, y, z in ((-0.03, 0.31, 0.2), (0.06, 0.3, -0.22), (-0.12, 0.33, -0.05), (-0.2, 0.18, 0.18), (-0.21, 0.05, -0.1), (-0.2, -0.12, 0.12), (0.02, 0.33, 0.1)):
        s += [box("chest", (x, y, z), (0.13, 0.09, 0.15), "leaf" if z > 0 else "moss", 25)]
    s += pair(box("arm_r", (-0.02, 0.05, 0.03), (0.19, 0.1, 0.19), "leaf_dark"))
    return s


def celt(hood=False):
    s = body("skin", "skin", "plaid", "leather", "leather", hair=None if hood else "hair", bare=True, eyes="glow")
    # plaid trousers, woad on the skin, a ring of bronze round the neck
    for y in (-0.08, -0.2, -0.32):
        s += pair(box("leg_r", (0, y, 0), (0.2, 0.035, 0.195), "plaid_line"))
    s += pair(box("leg_r", (0, -0.19, 0.03), (0.2, 0.43, 0.03), "plaid_line"))
    s += [box("chest", (0.137, 0.2, 0.1), (0.012, 0.05, 0.2), "woad", 0), box("chest", (0.137, 0.12, -0.08), (0.012, 0.05, 0.24), "woad"), box("chest", (0.137, 0.04, 0.05), (0.012, 0.04, 0.3), "woad"), box("spine", (0.122, 0.08, 0), (0.012, 0.05, 0.22), "woad")]
    s += pair(box("elbow_r", (0, -0.06, 0), (0.136, 0.04, 0.131), "woad")) + pair(box("elbow_r", (0, -0.15, 0), (0.136, 0.04, 0.131), "woad"))
    s += [box("head", (0.157, 0.24, 0), (0.012, 0.05, 0.3), "woad"), box("head", (0.157, 0.1, 0.11), (0.012, 0.13, 0.04), "woad"), box("head", (0.157, 0.1, -0.11), (0.012, 0.13, 0.04), "woad")]
    s += [box("neck", (0.02, 0.0, 0), (0.21, 0.05, 0.23), "bronze")]
    leafy(s)
    if hood:
        s += [box("head", (-0.03, 0.31, 0), (0.34, 0.08, 0.37), "leaf_dark"), box("head", (-0.17, 0.14, 0), (0.07, 0.34, 0.37), "leaf_dark")] + pair(box("head", (-0.02, 0.17, 0.175), (0.3, 0.3, 0.04), "leaf_dark"))
        s += [box("head", (0.02, 0.37, 0.09), (0.16, 0.07, 0.14), "leaf", 20), box("head", (-0.1, 0.36, -0.1), (0.14, 0.08, 0.14), "moss", -15)]
    else: # limed hair, stiff and swept back
        for k, z in enumerate((-0.12, -0.04, 0.04, 0.12)):
            s += [box("head", (-0.1 - 0.03 * (k % 2), 0.37, z), (0.32, 0.09, 0.07), "hair", -28)]
        s += [box("head", (0.16, 0.0, 0), (0.05, 0.12, 0.2), "hair"), box("head", (0.17, 0.07, 0), (0.04, 0.03, 0.24), "hair")]
    return s


def axe():
    return [box("hand_r", (0.3, -0.06, 0), (0.85, 0.045, 0.045), "wood"), box("hand_r", (0.62, -0.06, 0.12), (0.17, 0.035, 0.2), "iron"), box("hand_r", (0.62, -0.06, 0.23), (0.27, 0.03, 0.05), "iron"), box("hand_r", (0.62, -0.06, 0), (0.12, 0.07, 0.07), "bronze")]


def robed(great=False):
    """A druid: a pale robe to the ground, a stag's skull over the face, a staff with a stone that shines."""
    s = body("skin", "robe", "robe", "leather", "robe_dark", sleeve="robe", eyes="glow")
    s += [box("hips", (0, -0.12, 0), (0.31, 0.3, 0.46), "robe"), box("hips", (0, -0.4, 0), (0.36, 0.34, 0.5), "robe"), box("hips", (0, -0.62, 0), (0.4, 0.14, 0.54), "robe_dark")]
    s += pair(box("elbow_r", (0, -0.1, 0), (0.19, 0.22, 0.19), "robe"))
    s += [box("chest", (0.142, 0.05, 0), (0.02, 0.4, 0.09), "woad"), box("hips", (0.165, -0.25, 0), (0.03, 0.6, 0.09), "woad")]
    s += [box("head", (0.15, 0.2, 0), (0.08, 0.17, 0.24), "bone"), box("head", (0.2, 0.06, 0), (0.09, 0.16, 0.13), "bone"), box("head", (-0.02, 0.31, 0), (0.33, 0.07, 0.35), "robe"), box("head", (-0.165, 0.14, 0), (0.05, 0.36, 0.36), "robe")]
    s += pair(box("head", (0.195, 0.2, 0.07), (0.02, 0.05, 0.06), "glow")) + pair(box("head", (-0.01, 0.15, 0.17), (0.3, 0.33, 0.04), "robe"))
    s += [box("head", (0.13, -0.09, 0), (0.09, 0.2, 0.17), "hair")]
    k = 1.35 if great else 1
    for q in ((0.03, 0.42, 0.13, 0.05, 0.2, 0.05), (0.02, 0.54 * k, 0.21, 0.045, 0.045, 0.2), (0.02, 0.62 * k, 0.3, 0.045, 0.24 * k, 0.045), (0.08, 0.6 * k, 0.2, 0.045, 0.16, 0.045), (-0.03, 0.74 * k, 0.37, 0.045, 0.045, 0.14)):
        s += pair(box("head", q[:3], q[3:], "bone"))
    s += [box("hand_r", (0.0, 0.2, 0), (0.05, 1.7, 0.05), "wood"), box("hand_r", (0.0, 1.08, 0), (0.05, 0.05, 0.26), "wood"), box("hand_r", (0, 1.18, 0.12), (0.05, 0.2, 0.05), "wood"), box("hand_r", (0, 1.18, -0.12), (0.05, 0.2, 0.05), "wood"), ball("hand_r", (0, 1.2, 0), (0.16, 0.18, 0.16), "glow")]
    if great:
        leafy(s)
        s += [box("chest", (0.15, 0.1, 0), (0.03, 0.18, 0.18), "gold"), box("neck", (0.02, 0, 0), (0.24, 0.07, 0.26), "gold")] + pair(box("elbow_r", (0, -0.17, 0), (0.205, 0.05, 0.205), "gold"))
    return s


def wicker():
    """A man of woven willow, fire inside him."""
    s = []
    parts = (("hips", (0, 0.03, 0), (0.34, 0.26, 0.5)), ("spine", (0, 0.09, 0), (0.34, 0.24, 0.5)), ("chest", (0, 0.15, 0), (0.42, 0.36, 0.62)), ("head", (0, 0.19, 0), (0.32, 0.36, 0.32)), ("neck", (0, 0.02, 0), (0.18, 0.08, 0.18)))
    limbs = (("arm_r", (0, -0.1, 0), (0.2, 0.34, 0.2)), ("elbow_r", (0, -0.1, 0), (0.18, 0.28, 0.18)), ("hand_r", (0, -0.07, 0), (0.2, 0.18, 0.2)), ("leg_r", (0, -0.2, 0), (0.24, 0.44, 0.23)), ("knee_r", (0, -0.18, 0), (0.22, 0.4, 0.21)), ("foot_r", (0.03, -0.04, 0), (0.3, 0.13, 0.22)))
    for part, at, size in parts + limbs:
        here = [box(part, at, tuple(k * 0.66 for k in size), "fire")]
        x, y, z = size
        for k in range(max(2, round(y / 0.075))):
            t = at[1] - y / 2 + (k + 0.5) * y / max(2, round(y / 0.075))
            here += [box(part, (at[0], t, at[2]), (x, 0.03, z), "willow" if k % 2 else "willow_dark")]
        for q in (-0.42, 0, 0.42):
            for a in (-1, 1):
                here += [box(part, (at[0] + a * x * 0.48, at[1], at[2] + q * z), (0.035, y, 0.035), "willow_dark"), box(part, (at[0] + q * x, at[1], at[2] + a * z * 0.48), (0.035, y, 0.035), "willow_dark")]
        for h in here:
            s += pair(h) if part.endswith("_r") else [h]
    s += pair(box("head", (0.155, 0.23, 0.075), (0.04, 0.07, 0.08), "fire")) + [box("head", (0.155, 0.09, 0), (0.04, 0.05, 0.17), "fire")]
    return s


CELT = dict(skin=near("#93a08c"), plaid=near("#4a5a34"), plaid_line=near("#8a3a26"), leather=near("#5a3c26"), hair=near("#d8c48a"), woad=near("#2f5596"), bronze=near("#b5803a"), gold=near("#e0b040"), iron=near("#9aa0a6"), wood=near("#6a4a2c"),
            leaf=near("#5f8a3a"), leaf_dark=near("#35582c"), moss=near("#7d8a3e"), robe=near("#d9d4c2"), robe_dark=near("#8d8468"), bone=near("#e4dcc4"), glow=near("#8ff0b8", True), gore=near("#6d2424"),
            willow=near("#a5814c"), willow_dark=near("#70522e"), fire=near("#ff9a30", True))

# ---------------------------------------------------------------- the mountains: the Inca
# the arm goes far back, and whips over
HURL = still("hurl", 1.1, [
    (0.0, {"chest": (0, 0, 0), "arm_r": (0, 0, 10), "elbow_r": (0, 0, 30)}, {"hips": (0, 0, 0)}),
    (0.5, {"spine": (0, 0, 10), "chest": (0, -34, 12), "arm_r": (-20, 0, 168), "elbow_r": (0, 0, 70), "arm_l": (0, 0, 70), "leg_r": (0, 0, -20), "knee_r": (0, 0, -18), "leg_l": (0, 0, 22)}, {"hips": (0, -0.03, 0)}),
    (0.62, {"spine": (0, 0, -16), "chest": (0, 26, -14), "arm_r": (0, 0, 74), "elbow_r": (0, 0, 8), "arm_l": (0, 0, -20), "leg_r": (0, 0, -24), "leg_l": (0, 0, 28), "knee_l": (0, 0, -20)}, {"hips": (0.06, -0.05, 0)}),
    (1.1, {"chest": (0, 0, 0), "arm_r": (0, 0, 10), "elbow_r": (0, 0, 30)}, {"hips": (0, 0, 0)}),
], loop=False)
# a sling round and round over the head, let go at 0.95
WHIRL = still("whirl", 1.3, [
    (0.0, {"arm_r": (0, 0, 60), "elbow_r": (0, 0, 40)}, {"hips": (0, 0, 0)}),
    (0.2, {"arm_r": (20, 0, 165), "elbow_r": (0, 0, 20), "arm_l": (0, 0, 50)}, {"hips": (0, 0, 0)}),
    (0.38, {"arm_r": (-24, 0, 150), "elbow_r": (0, 0, 44), "arm_l": (0, 0, 60)}, {"hips": (0, -0.01, 0)}),
    (0.56, {"arm_r": (22, 0, 166), "elbow_r": (0, 0, 18), "arm_l": (0, 0, 66)}, {"hips": (0, 0, 0)}),
    (0.74, {"arm_r": (-26, 0, 150), "elbow_r": (0, 0, 46), "arm_l": (0, 0, 72), "chest": (0, -20, 6)}, {"hips": (0, -0.01, 0)}),
    (0.95, {"arm_r": (0, 0, 80), "elbow_r": (0, 0, 6), "arm_l": (0, 0, -10), "chest": (0, 22, -14)}, {"hips": (0.04, -0.03, 0)}),
    (1.3, {"arm_r": (0, 0, 10), "elbow_r": (0, 0, 30)}, {"hips": (0, 0, 0)}),
], loop=False)


def inca(crown="band"):
    """A tunic of small squares to the knee, a band round the head, gold in the ears."""
    s = body("skin", "red", "red", "dark", "sandal", hair="hair", sleeve="red", eyes="glow")
    s += [box("hips", (0, -0.12, 0), (0.29, 0.26, 0.45), "red"), box("hips", (0, -0.235, 0), (0.3, 0.05, 0.46), "gold")]
    for part, y0, rows, w, x in (("chest", 0.02, 3, 0.45, 0.137), ("hips", -0.17, 2, 0.45, 0.147)):
        for j in range(rows):  # tocapu: small squares
            for k in range(5):
                c = ("gold", "white", "black", "gold", "blue")[(k * 2 + j * 3) % 5]
                if (k + j) % 2 == 0:
                    s += [box(part, (q * x, y0 + j * 0.085, -0.17 + k * 0.085), (0.012, 0.07, 0.07), c) for q in (-1, 1)]
    s += [box("spine", (0, 0.1, 0), (0.262, 0.07, 0.43), "gold"), box("spine", (0, 0.1, 0), (0.268, 0.025, 0.436), "black")]
    s += pair(box("arm_r", (0, -0.2, 0), (0.155, 0.05, 0.145), "gold")) + pair(box("elbow_r", (0, -0.17, 0), (0.142, 0.05, 0.137), "metal")) + pair(box("knee_r", (0, -0.03, 0), (0.18, 0.05, 0.18), "white"))
    s += pair(ball("head", (0, 0.09, 0.18), (0.11, 0.11, 0.05), "metal"))
    s += [box("head", (0, 0.26, 0), (0.335, 0.055, 0.335), "red"), box("head", (0, 0.285, 0), (0.33, 0.02, 0.33), "gold")]
    if crown == "helmet":
        s += [box("head", (0, 0.33, 0), (0.35, 0.1, 0.35), "wood"), box("head", (0, 0.4, 0), (0.27, 0.06, 0.27), "wood"), box("head", (0.17, 0.33, 0), (0.03, 0.07, 0.12), "metal"), box("head", (-0.02, 0.47, 0), (0.28, 0.12, 0.05), "red")]
    elif crown == "feather":
        s += [box("head", (0.13, 0.4, 0.05), (0.03, 0.26, 0.05), "white", -8), box("head", (0.13, 0.36, -0.03), (0.03, 0.18, 0.05), "red", -8)]
    elif crown == "sun":  # a wreath of rays behind the head
        s += [ball("head", (-0.18, 0.24, 0), (0.05, 0.6, 0.6), "metal"), ball("head", (-0.15, 0.24, 0), (0.04, 0.46, 0.46), "gold")]
        for k in range(12):
            a = k * np.pi / 6
            s += [box("head", (-0.18, 0.24 + 0.36 * np.cos(a), 0.36 * np.sin(a)), (0.03, 0.12, 0.05) if abs(np.cos(a)) > 0.6 else (0.03, 0.05, 0.12), "metal")]
        s += [box("head", (0.17, 0.33, 0), (0.03, 0.12, 0.1), "metal"), box("head", (0.17, 0.2, 0), (0.02, 0.07, 0.3), "red")]
        s += [ball("chest", (0.16, 0.13, 0), (0.05, 0.26, 0.26), "metal"), box("chest", (-0.17, -0.05, 0), (0.05, 0.62, 0.5), "gold"), box("chest", (-0.19, -0.33, 0), (0.05, 0.12, 0.52), "red")]
    return s


def sling():
    return [box("hand_r", (0.1, -0.09, 0), (0.05, 0.04, 0.04), "white"), box("hand_r", (0.02, -0.28, 0.02), (0.022, 0.36, 0.022), "rope"), box("hand_r", (-0.03, -0.28, -0.02), (0.022, 0.36, 0.022), "rope"), box("hand_r", (0, -0.47, 0), (0.1, 0.04, 0.09), "dark"), ball("hand_r", (0, -0.43, 0), (0.08, 0.08, 0.08), "stone"),
            box("hips", (0.03, -0.05, 0.24), (0.17, 0.2, 0.08), "dark"), box("hips", (0.03, 0.05, 0.24), (0.18, 0.03, 0.09), "gold")]


def spears():
    s = [box("hand_r", (0.05, -0.06, 0), (1.5, 0.035, 0.035), "wood"), box("hand_r", (0.86, -0.06, 0), (0.18, 0.02, 0.07), "metal"), box("hand_r", (0.72, -0.06, 0), (0.06, 0.06, 0.06), "red")]
    for k, z in enumerate((-0.12, 0, 0.12)):  # more on the back
        s += [box("chest", (-0.19, 0.12, z), (0.035, 1.0, 0.035), "wood", 8 - k * 8), box("chest", (-0.19 - 0.07 * (1 - k), 0.66, z), (0.03, 0.14, 0.06), "metal", 8 - k * 8)]
    return s


def starclub():
    """A stick with a star of bronze at its end, and a square shield of quilted cloth."""
    s = [box("hand_r", (0.3, -0.06, 0), (0.75, 0.045, 0.045), "wood")]
    s += [box("hand_r", (0.65, -0.06, 0), (0.09, 0.26, 0.07), "bronze"), box("hand_r", (0.65, -0.06, 0), (0.09, 0.07, 0.26), "bronze"), box("hand_r", (0.65, -0.06, 0), (0.11, 0.15, 0.15), "bronze")]
    s += [box("elbow_l", (0.09, -0.1, -0.05), (0.05, 0.42, 0.42), "gold"), box("elbow_l", (0.12, -0.1, -0.05), (0.03, 0.34, 0.34), "red"), box("elbow_l", (0.14, -0.1, -0.05), (0.02, 0.18, 0.18), "white"), box("elbow_l", (0.15, -0.1, -0.05), (0.02, 0.09, 0.09), "black")]
    return s


def sunstaff():
    s = [box("hand_r", (0, 0.2, 0), (0.05, 1.7, 0.05), "metal"), ball("hand_r", (0, 1.16, 0), (0.08, 0.34, 0.34), "metal"), ball("hand_r", (0.03, 1.16, 0), (0.07, 0.17, 0.17), "fire")]
    for k in range(8):
        a = k * np.pi / 4
        s += [box("hand_r", (0, 1.16 + 0.21 * np.cos(a), 0.21 * np.sin(a)), (0.04, 0.08, 0.05), "metal")]
    return s


# both hands up with what they hold, and held there
RAISE = still("raise", 2.4, [
    (0.0, {"arm_r": (0, 0, 40), "elbow_r": (0, 0, 60), "arm_l": (0, 0, 40), "elbow_l": (0, 0, 60)}, {"hips": (0, 0, 0)}),
    (0.6, {"spine": (0, 0, 8), "neck": (0, 0, 16), "arm_r": (14, 0, 158), "elbow_r": (0, 0, 24), "arm_l": (-14, 0, 158), "elbow_l": (0, 0, 24)}, {"hips": (0, 0, 0)}),
    (1.3, {"spine": (0, 0, 10), "neck": (0, 0, 20), "arm_r": (18, 0, 164), "elbow_r": (0, 0, 16), "arm_l": (-18, 0, 164), "elbow_l": (0, 0, 16)}, {"hips": (0, 0.01, 0)}),
    (2.0, {"spine": (0, 0, 8), "neck": (0, 0, 16), "arm_r": (14, 0, 160), "elbow_r": (0, 0, 20), "arm_l": (-14, 0, 160), "elbow_l": (0, 0, 20)}, {"hips": (0, 0, 0)}),
    (2.4, {"arm_r": (0, 0, 40), "elbow_r": (0, 0, 60), "arm_l": (0, 0, 40), "elbow_l": (0, 0, 60)}, {"hips": (0, 0, 0)}),
], loop=False)


def wrapped():
    """Linen round everything, one eye out, ends that hang loose."""
    s = [b for b in body("linen", "linen", "linen", "old", "linen", sleeve="linen", eyes="glow") if b[4] not in ("gore", "bone")]
    turns = {"chest": (0.13, 0.28, 0.46, 4), "spine": (0.08, 0.27, 0.42, 3), "head": (0.17, 0.32, 0.32, 4), "arm_r": (-0.1, 0.152, 0.142, 3), "arm_l": (-0.1, 0.152, 0.142, 3), "elbow_r": (-0.09, 0.138, 0.133, 3), "elbow_l": (-0.09, 0.138, 0.133, 3), "leg_r": (-0.19, 0.198, 0.193, 4), "leg_l": (-0.19, 0.198, 0.193, 4), "knee_r": (-0.18, 0.192, 0.192, 4), "knee_l": (-0.18, 0.192, 0.192, 4)}
    for part, (y, x, z, n) in turns.items():
        for k in range(n):
            yy = y + (k - (n - 1) / 2) * 0.085
            if part == "head" and abs(yy - 0.17) < 0.06:
                continue
            s += [box(part, (0, yy, 0), (x, 0.025, z), "old", (-1) ** k * 7)]
    s += [box("head", (0.158, 0.17, -0.06), (0.02, 0.09, 0.17), "linen"), box("head", (0.155, 0.17, 0.075), (0.012, 0.075, 0.1), "black")] + pair(box("head", (0.168, 0.17, 0.075), (0.01, 0.045, 0.045), "glow"))[:1]
    s += [box("elbow_r", (-0.02, -0.28, 0.07), (0.03, 0.26, 0.05), "linen", 6), box("chest", (-0.15, -0.12, 0.12), (0.03, 0.3, 0.06), "old", -5), box("hips", (0.13, -0.16, -0.1), (0.03, 0.3, 0.06), "linen", 4)]
    return s


def kilt(crown=None):
    """A pleated kilt, a broad collar of blue and gold."""
    s = body("skin", "skin", "white", "metal", "sandal", bare=True, eyes="glow")
    s += [box("hips", (0, -0.12, 0), (0.29, 0.27, 0.45), "white")] + [box("hips", (0.146, -0.12, -0.18 + k * 0.09), (0.012, 0.26, 0.03), "old") for k in range(5)]
    s += [box("hips", (0.155, -0.12, 0), (0.02, 0.28, 0.1), "blue"), box("hips", (0.165, -0.12, 0), (0.015, 0.24, 0.04), "metal")]
    s += [box("chest", (0, 0.26, 0), (0.29, 0.06, 0.47), "metal"), box("chest", (0, 0.2, 0), (0.285, 0.05, 0.4), "blue"), box("chest", (0, 0.155, 0), (0.28, 0.035, 0.32), "red")]
    s += pair(box("arm_r", (0, -0.12, 0), (0.155, 0.05, 0.145), "metal")) + pair(box("elbow_r", (0, -0.17, 0), (0.142, 0.06, 0.137), "metal")) + pair(box("leg_r", (0, -0.3, 0), (0.18, 0.2, 0.175), "skin"))
    if crown in ("cloth", "king"):  # the striped cloth round the head
        a, b = ("metal", "blue") if crown == "king" else ("white", "blue")
        s += [box("head", (-0.02, 0.3, 0), (0.35, 0.08, 0.36), a), box("head", (-0.12, 0.14, 0), (0.12, 0.34, 0.42), a)] + pair(box("head", (-0.0, 0.08, 0.2), (0.16, 0.36, 0.06), a))
        for k in range(4):
            s += pair(box("head", (0.0, -0.05 + k * 0.09, 0.2), (0.168, 0.035, 0.068), b)) + [box("head", (-0.12, -0.02 + k * 0.09, 0), (0.128, 0.035, 0.426), b)]
        s += [box("head", (0.16, 0.29, 0), (0.03, 0.05, 0.3), "metal")]
    if crown == "king":
        s += [box("head", (0.18, 0.37, 0), (0.04, 0.13, 0.05), "metal"), box("head", (0.2, 0.4, 0), (0.03, 0.05, 0.09), "red"), box("head", (0.16, -0.09, 0), (0.06, 0.2, 0.06), "metal")]
        s += [box("head", (-0.02, 0.45, 0), (0.26, 0.24, 0.26), "red"), box("head", (-0.02, 0.62, 0), (0.18, 0.2, 0.18), "white"), ball("head", (-0.02, 0.75, 0), (0.13, 0.12, 0.13), "white")]
        s += [box("chest", (-0.17, -0.1, 0), (0.05, 0.72, 0.5), "white"), box("chest", (-0.19, -0.1, 0), (0.03, 0.72, 0.1), "metal"), box("chest", (0.145, 0.06, 0), (0.02, 0.1, 0.3), "blue"), box("chest", (0.155, 0.06, 0), (0.02, 0.05, 0.12), "metal")]
    return s


def khopesh():
    """A sickle of bronze and a shield of hide with a round top."""
    s = [box("hand_r", (0.12, -0.06, 0), (0.36, 0.045, 0.045), "wood"), box("hand_r", (0.36, -0.06, 0), (0.18, 0.06, 0.03), "bronze"), box("hand_r", (0.5, -0.02, 0), (0.2, 0.07, 0.03), "bronze", 24), box("hand_r", (0.64, -0.03, 0), (0.18, 0.07, 0.03), "bronze", -14), box("hand_r", (0.74, -0.1, 0), (0.08, 0.07, 0.03), "bronze", -50)]
    s += [box("elbow_l", (0.1, -0.16, -0.05), (0.05, 0.62, 0.46), "dark"), ball("elbow_l", (0.1, 0.15, -0.05), (0.05, 0.34, 0.46), "dark"), box("elbow_l", (0.13, -0.16, -0.05), (0.02, 0.56, 0.38), "old")]
    s += [ball("elbow_l", (0.14, 0.02, -0.05), (0.04, 0.2, 0.2), "metal"), box("elbow_l", (0.142, -0.24, -0.05), (0.015, 0.3, 0.05), "blue"), box("elbow_l", (0.142, -0.18, -0.05), (0.015, 0.05, 0.2), "blue")]
    return s


def jackalhead():
    s = [b for b in body("wrap", "white", "white", "metal", "sandal", sleeve="white", eyes="glow") if b[4] not in ("gore", "bone")]
    s = [b for b in s if b[1] != "head"]
    s += [box("head", (0, 0.15, 0), (0.29, 0.3, 0.28), "black"), box("head", (0.23, 0.1, 0), (0.26, 0.13, 0.13), "black"), box("head", (0.35, 0.13, 0), (0.04, 0.05, 0.06), "wrap")] + pair(box("head", (0.13, 0.2, 0.09), (0.05, 0.04, 0.06), "glow")) + pair(box("head", (-0.03, 0.43, 0.09), (0.05, 0.32, 0.08), "black", -4)) + pair(box("head", (0.0, 0.41, 0.09), (0.03, 0.22, 0.04), "metal", -4))
    s += [box("head", (-0.13, 0.05, 0), (0.1, 0.36, 0.34), "blue")] + pair(box("head", (-0.05, -0.02, 0.16), (0.16, 0.26, 0.05), "blue")) + pair(box("head", (-0.05, -0.08, 0.16), (0.168, 0.05, 0.056), "metal"))
    s += [box("hips", (0, -0.26, 0), (0.32, 0.56, 0.47), "white"), box("hips", (0.165, -0.26, 0), (0.02, 0.56, 0.12), "blue"), box("hips", (0.175, -0.26, 0), (0.015, 0.5, 0.04), "metal"), box("hips", (0, -0.53, 0), (0.33, 0.04, 0.48), "metal")]
    s += [box("chest", (0, 0.26, 0), (0.29, 0.06, 0.47), "metal"), box("chest", (0, 0.2, 0), (0.285, 0.05, 0.4), "blue"), box("chest", (0.02, 0.05, 0), (0.28, 0.5, 0.14), "spots", 18)]
    # the jar
    s += [ball("hand_r", (0.12, -0.02, 0), (0.24, 0.3, 0.24), "jar"), box("hand_r", (0.12, 0.05, 0), (0.25, 0.04, 0.25), "metal"), box("hand_r", (0.12, 0.17, 0), (0.12, 0.12, 0.12), "black"), box("hand_r", (0.19, 0.15, 0), (0.08, 0.05, 0.05), "black")] + pair(box("hand_r", (0.1, 0.26, 0.04), (0.03, 0.09, 0.03), "black"))[:1] + [box("hand_r", (0.1, 0.26, -0.04), (0.03, 0.09, 0.03), "black"), box("hand_r", (0.12, -0.03, 0), (0.255, 0.035, 0.1), "glow")]
    return s


def crook():
    return [box("hand_r", (0, 0.1, 0), (0.05, 1.5, 0.05), "metal")] + [box("hand_r", (0, -0.55 + k * 0.2, 0), (0.056, 0.08, 0.056), "blue") for k in range(8)] + [box("hand_r", (0.07, 0.88, 0), (0.18, 0.05, 0.05), "metal"), box("hand_r", (0.15, 0.8, 0), (0.05, 0.16, 0.05), "metal"),
            box("hand_l", (0.08, -0.05, 0), (0.3, 0.04, 0.04), "metal"), box("hand_l", (0.24, -0.16, 0.05), (0.03, 0.24, 0.03), "blue"), box("hand_l", (0.24, -0.16, 0), (0.03, 0.24, 0.03), "metal"), box("hand_l", (0.24, -0.16, -0.05), (0.03, 0.24, 0.03), "blue")]


def quiver():
    s = [box("chest", (-0.18, 0.08, 0.05), (0.1, 0.5, 0.13), "dark", -12), box("chest", (-0.18, 0.3, 0.05), (0.11, 0.05, 0.14), "metal", -12)]
    return s + [box("chest", (-0.24, 0.4, 0.02 + k * 0.035), (0.02, 0.14, 0.02), "white", -12) for k in range(3)]


EGYPT = dict(skin=near("#7d6248"), linen=near("#d8cba6"), old=near("#a8966c"), wrap=near("#b09a70"), white=near("#ece4cf"), black=near("#1f1c1c"), blue="woad", red=near("#a8452c"), metal="sun_gold", bronze=near("#b5803a"), dark=near("#6a4a2c"), wood=near("#5a3c26"),
             sandal=near("#8a6a40"), spots=near("#c08a3e"), jar=near("#d9cbb0"), glow=near("#7fe0c0", True), gore=near("#6d2424"), bone=near("#ddd3b4"))

# ---------------------------------------------------------------- the snowfields: the Norse
# the chest filled, the head thrown back, both arms wide: he calls the others
HOWL = still("howl", 2.2, [
    (0.0, {"spine": (0, 0, -10), "neck": (0, 0, -14), "arm_r": (0, 0, 20), "elbow_r": (0, 0, 40), "arm_l": (0, 0, 20), "elbow_l": (0, 0, 40)}, {"hips": (0, -0.03, 0)}),
    (0.45, {"spine": (0, 0, -20), "chest": (0, 0, -8), "neck": (0, 0, -20), "arm_r": (10, 0, 30), "elbow_r": (0, 0, 70), "arm_l": (-10, 0, 30), "elbow_l": (0, 0, 70), "leg_r": (0, 0, 14), "knee_r": (0, 0, -28), "leg_l": (0, 0, 14), "knee_l": (0, 0, -28)}, {"hips": (0, -0.08, 0)}),
    (0.8, {"spine": (0, 0, 16), "chest": (0, 0, 10), "neck": (0, 0, 34), "arm_r": (62, 0, -14), "elbow_r": (0, 0, 24), "arm_l": (-62, 0, -14), "elbow_l": (0, 0, 24)}, {"hips": (0, 0.0, 0)}),
    (1.8, {"spine": (0, 0, 18), "chest": (0, 0, 12), "neck": (0, 0, 38), "arm_r": (68, 0, -18), "elbow_r": (0, 0, 20), "arm_l": (-68, 0, -18), "elbow_l": (0, 0, 20)}, {"hips": (0, 0.0, 0)}),
    (2.2, {"spine": (0, 0, -6), "arm_r": (0, 0, 20), "elbow_r": (0, 0, 40), "arm_l": (0, 0, 20), "elbow_l": (0, 0, 40)}, {"hips": (0, -0.02, 0)}),
], loop=False)


def norse(top="helm", mail=False, bare=False):
    """Blue of the cold, a braided beard, wool and fur, straps round the legs."""
    s = body("skin", "skin" if bare else ("mail" if mail else "wool"), "trousers", "leather", "fur", hair="hair" if top != "bear" else None, sleeve=None if bare else ("mail" if mail else "wool"), bare=bare, eyes="glow")
    if not bare:
        s += [box("hips", (0, -0.1, 0), (0.29, 0.24, 0.46), "mail" if mail else "wool"), box("hips", (0, -0.21, 0), (0.3, 0.035, 0.47), "trim")]
        s += [box("chest", (0.0, 0.05, 0), (0.28, 0.05, 0.13), "leather", 40), box("spine", (0, 0.1, 0), (0.255, 0.03, 0.42), "leather")]
    else:  # painted, scarred
        s += [box("chest", (0.137, 0.12, 0.1), (0.01, 0.22, 0.04), "blue", 0), box("chest", (0.137, 0.12, -0.1), (0.01, 0.22, 0.04), "blue"), box("chest", (0.137, 0.05, 0), (0.01, 0.03, 0.26), "blue"), box("spine", (0.125, 0.1, 0.05), (0.01, 0.16, 0.03), "gore")]
        s += pair(box("arm_r", (0.0, -0.16, 0), (0.152, 0.04, 0.142), "blue")) + pair(box("arm_r", (0.0, -0.08, 0), (0.152, 0.025, 0.142), "blue"))
    s += [box("hips", (0.15, 0.135, 0), (0.03, 0.08, 0.09), "metal")]
    for y in (-0.02, -0.1, -0.18):
        s += pair(box("knee_r", (0, y, 0), (0.18, 0.03, 0.18), "strap"))
    # fur on the shoulders
    s += [box("chest", (-0.05, 0.27, 0), (0.33, 0.11, 0.53), "fur"), box("chest", (-0.17, 0.12, 0), (0.08, 0.36, 0.48), "fur"), box("chest", (-0.19, -0.12, 0.05), (0.06, 0.24, 0.34), "fur_dark")]
    s += pair(box("arm_r", (-0.01, 0.06, 0.02), (0.2, 0.1, 0.19), "fur_dark")) + pair(box("elbow_r", (0, -0.12, 0), (0.145, 0.13, 0.14), "leather"))
    # the beard
    s += [box("head", (0.14, 0.02, 0), (0.07, 0.13, 0.25), "beard"), box("head", (0.15, -0.09, 0), (0.06, 0.14, 0.16), "beard"), box("head", (0.15, -0.2, 0), (0.05, 0.1, 0.07), "beard"), box("head", (0.155, -0.17, 0), (0.055, 0.025, 0.08), "metal"), box("head", (0.165, 0.09, 0), (0.03, 0.03, 0.22), "beard")]
    if top in ("helm", "gold"):
        a, b = ("iron", "bronze") if top == "helm" else ("metal", "iron")
        s += [box("head", (-0.01, 0.28, 0), (0.35, 0.12, 0.35), a), box("head", (-0.01, 0.37, 0), (0.26, 0.08, 0.26), a), box("head", (-0.01, 0.43, 0), (0.13, 0.07, 0.13), a), box("head", (0.0, 0.23, 0), (0.365, 0.035, 0.365), b), box("head", (0.0, 0.36, 0), (0.3, 0.14, 0.035), b)]
        s += [box("head", (0.18, 0.15, 0), (0.03, 0.16, 0.04), b)] + pair(box("head", (0.175, 0.215, 0.075), (0.03, 0.03, 0.12), b)) + pair(box("head", (0.175, 0.17, 0.135), (0.03, 0.09, 0.025), b)) + [box("head", (-0.17, 0.1, 0), (0.04, 0.2, 0.3), "mail")]
    if top == "gold":
        s += pair(box("head", (0.0, 0.42, 0.17), (0.12, 0.06, 0.06), "metal")) + pair(box("head", (-0.07, 0.52, 0.2), (0.05, 0.2, 0.05), "metal", 18))  # wings of gold
        s += [box("chest", (-0.22, -0.2, 0), (0.04, 0.8, 0.5), "red"), box("chest", (-0.225, -0.58, 0), (0.045, 0.05, 0.51), "metal"), box("chest", (0.15, 0.24, 0.12), (0.03, 0.09, 0.09), "metal"), box("spine", (0.13, 0.02, 0), (0.02, 0.07, 0.42), "metal")] + pair(box("elbow_r", (0, -0.05, 0), (0.15, 0.05, 0.145), "metal"))
    if top == "bear":  # the head of a bear over his own
        s += [box("head", (-0.04, 0.32, 0), (0.36, 0.14, 0.38), "bear"), box("head", (-0.17, 0.15, 0), (0.1, 0.34, 0.38), "bear"), box("head", (0.2, 0.34, 0), (0.2, 0.09, 0.2), "bear"), box("head", (0.31, 0.36, 0), (0.03, 0.05, 0.08), "black"), box("head", (0.2, 0.275, 0), (0.17, 0.02, 0.16), "bone")]
        s += pair(box("head", (0.0, 0.42, 0.15), (0.06, 0.1, 0.1), "bear")) + pair(box("head", (0.13, 0.4, 0.09), (0.03, 0.03, 0.04), "black")) + pair(box("head", (0.02, 0.12, 0.18), (0.16, 0.3, 0.05), "bear"))
        s += [box("chest", (-0.2, -0.2, 0), (0.07, 0.6, 0.46), "bear"), box("chest", (-0.21, -0.53, 0.12), (0.05, 0.2, 0.12), "bear"), box("chest", (-0.21, -0.52, -0.14), (0.05, 0.16, 0.12), "bear")]
    return s


def handaxe(hand="hand_r"):
    return [box(hand, (0.2, -0.06, 0), (0.56, 0.04, 0.04), "wood"), box(hand, (0.42, -0.12, 0), (0.1, 0.14, 0.03), "iron"), box(hand, (0.42, -0.2, 0), (0.2, 0.05, 0.025), "iron"), box(hand, (0.42, -0.228, 0), (0.22, 0.02, 0.015), "edge"), box(hand, (0.42, -0.06, 0), (0.09, 0.055, 0.055), "iron")]


def roundshield():
    s = []
    for k in range(8):
        dz = -0.245 + k * 0.07
        h = 2 * (0.3 ** 2 - min(0.29, abs(dz)) ** 2) ** 0.5
        s += [box("elbow_l", (0.12, -0.12, dz), (0.035, h, 0.07), "red" if k % 4 < 2 else "linen")]
    return s + [ball("elbow_l", (0.14, -0.12, 0), (0.1, 0.17, 0.17), "iron"), box("elbow_l", (0.142, -0.12, 0), (0.012, 0.56, 0.03), "iron"), box("elbow_l", (0.142, -0.12, 0), (0.012, 0.03, 0.56), "iron")]


def greataxe():
    return [box("hand_r", (0.25, -0.06, 0), (1.35, 0.05, 0.05), "wood"), box("hand_r", (0.2, -0.06, 0), (0.12, 0.06, 0.06), "metal"), box("hand_r", (0.8, -0.16, 0), (0.12, 0.2, 0.035), "iron"), box("hand_r", (0.8, -0.28, 0), (0.34, 0.08, 0.03), "iron"), box("hand_r", (0.8, -0.325, 0), (0.4, 0.03, 0.02), "glow"), box("hand_r", (0.8, 0.02, 0), (0.1, 0.1, 0.035), "iron"), box("hand_r", (0.94, -0.06, 0), (0.08, 0.04, 0.03), "metal"), box("hand_r", (0.8, -0.2, 0.02), (0.05, 0.12, 0.01), "metal")]


def back_quiver():
    return [box("chest", (-0.23, 0.05, 0.08), (0.09, 0.46, 0.13), "leather", -14), box("chest", (-0.3, 0.32, 0.08), (0.05, 0.1, 0.11), "linen", -14)]


NORSE = dict(skin=near("#7f98a6"), wool=near("#3f5a6e"), trousers=near("#4a4440"), leather=near("#5a3c26"), fur="lib_fur_grey", fur_dark=near("#55514c"), trim=near("#c9a24a"), strap=near("#b9a886"), hair=near("#a8895a"), beard=near("#b08c50"), iron=near("#8d959c"), bronze=near("#b5803a"),
             mail=near("#6d757c"), metal="sun_gold", blue="woad", red=near("#a02a20"), linen=near("#e0d6bd"), bear=near("#4a3426"), black=near("#1c1a1a"), wood=near("#6a4a2c"), edge=near("#d8dde0"), glow="fx_storm_b", gore=near("#5a2a2c"), bone=near("#ddd3b4"))

INCA = dict(skin=near("#8f8468"), red="qompi_red", gold="qompi_gold", white=near("#e8e0c8"), black=near("#26221f"), blue="woad", dark=near("#5a3c26"), sandal=near("#8a6a40"), hair=near("#1f1a18"), metal="sun_gold", bronze=near("#b5803a"),
            wood=near("#6a4a2c"), rope="hemp_rope", stone=near("#8a8a86"), glow=near("#ffcf5a", True), fire=near("#ffb030", True), gore=near("#6d2424"), bone=near("#ddd3b4"))

FIGURES = {
    "dead_clansman": lambda n: rig(n, "a dead warrior of the forest, painted blue, leaves on his back", celt() + axe(), CELT, usual(kneel=KNEEL)),
    "dead_hunter": lambda n: rig(n, "a dead hunter of the forest under a hood of leaves", celt(hood=True), CELT, usual(kneel=KNEEL)),
    "dead_druid": lambda n: rig(n, "a dead druid behind a stag's skull", robed(), CELT, usual(kneel=KNEEL, pray=PRAY)),
    "dead_archdruid": lambda n: rig(n, "the first of the druids: gold, leaves, antlers as wide as his arms", robed(True), CELT, usual(kneel=KNEEL, pray=PRAY)),
    "dead_wicker": lambda n: rig(n, "a man of woven willow with fire inside", wicker(), CELT, usual()),
    "dead_slinger": lambda n: rig(n, "a dead slinger of the mountains in a tunic of small squares", inca("feather") + sling(), INCA, usual(whirl=WHIRL)),
    "dead_spearman": lambda n: rig(n, "a dead spear thrower of the mountains, more spears on the back", inca() + spears(), INCA, usual(hurl=HURL)),
    "dead_clubman": lambda n: rig(n, "a dead warrior of the mountains with a star of bronze on a stick", inca("helmet") + starclub(), INCA, usual(guard=GUARD)),
    "dead_sunpriest": lambda n: rig(n, "a dead priest of the sun with a sun on a staff", inca("feather") + sunstaff(), INCA, usual(pray=PRAY)),
    "dead_sapa": lambda n: rig(n, "the lord of the mountains, the sun behind his head", inca("sun") + sunstaff(), INCA, usual(pray=PRAY, hurl=HURL)),
    "dead_mummy": lambda n: rig(n, "a dead one of the desert, wrapped in linen", wrapped(), EGYPT, usual()),
    "dead_tombguard": lambda n: rig(n, "a dead guard of a tomb: a sickle of bronze, a shield of hide", kilt("cloth") + khopesh(), EGYPT, usual(guard=GUARD)),
    "dead_bowman": lambda n: rig(n, "a dead archer of the desert", kilt("cloth") + quiver(), EGYPT, usual()),
    "dead_embalmer": lambda n: rig(n, "a dead priest behind a jackal's face, a jar in his hand that glows", jackalhead(), EGYPT, usual(**{"raise": RAISE})),
    "dead_pharaoh": lambda n: rig(n, "the king of the desert: gold and blue, crook and flail, the double crown", kilt("king") + crook(), EGYPT, usual(**{"raise": RAISE})),
    "dead_draugr": lambda n: rig(n, "a dead one of the snowfields: a helmet with eyes of iron, an axe", norse() + handaxe(), NORSE, usual(howl=HOWL)),
    "dead_shieldman": lambda n: rig(n, "a dead one of the snowfields behind a round shield", norse(mail=True) + handaxe() + roundshield(), NORSE, usual(howl=HOWL, guard=GUARD)),
    "dead_berserker": lambda n: rig(n, "a dead one of the snowfields under a bear's skin, an axe in each hand", norse("bear", bare=True) + handaxe() + handaxe("hand_l"), NORSE, usual(howl=HOWL)),
    "dead_huntsman": lambda n: rig(n, "a dead archer of the snowfields", norse("none") + back_quiver(), NORSE, usual(howl=HOWL)),
    "dead_jarl": lambda n: rig(n, "the jarl of the drowned ship: gold wings, a red cloak, an axe as long as he is tall", norse("gold", mail=True) + greataxe(), NORSE, usual(howl=HOWL)),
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
