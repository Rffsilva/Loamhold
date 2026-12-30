#!/usr/bin/env python3
"""The people one can make in the character creator, and the clothes they wear (scripts/people.luau).

Run it from the repository's top folder: python3 sources/people/build.py [names, * for any letters]
whole(...) below is the text of one whole person, to look at with the tool model_look.

A person is put together from pieces that are all made here:
  pe_<outfit>_<m|f><build>       a body in its clothes (a rig: hips, belly, torso, arms, legs ...); one named void for each
  pe_under, pe_under_void        slim plain clothes, worn under the armour that shows, so that nothing pokes through it
  pe_skin_<skin>_<build>         forearms, hands, calves and feet of bare skin (a rig); the clothes say which of them show
  pe_head_<skin><m|f>--<m|f><face>  a head with its face      }  models of one piece, carried on the parts
  pe_hair_<colour>h--h<n> (from 9 on: i--h<n>)        hair (a helmet hides it)  }  `face`, `hair`, `locks` and `beard` of the
  pe_hair_<colour>l--l<n>        what hangs down of it     }  rigs player and shade_wayfarer
  pe_hair_<colour>b--b<n>        a beard                   }
  pe_arm_<skin>--<outfit>        the arm its player sees in first person
Skin, hair and clothes called `void` are what an after-image is made of (scripts/shade.luau).
All share one palette: each new colour here is a material, of which the project has few left.
The places of the carried pieces go into scripts/people_fit.luau."""
import glob, json, os, re, subprocess, sys

GAME = os.environ.get("GAME", "game")
STYLE = "style painted round=0 shade=0 light=0 edges=0 grain=0 patina=0 warm=0"

SKIN = ["#f0cdb0", "#e2b18c", "#d09a70", "#b87e54", "#9a6440", "#7a4a2e", "#5a3420", "#40251a"]
BLUSH = ["#dfa48c", "#cb8c70", "#b5785a", "#9a6040", "#7e4a32", "#613624", "#452418", "#2d1810"]
HAIR = ["#1c1a1e", "#3a2618", "#66422a", "#6e3020", "#8e4a28", "#a07c48", "#c8b080", "#8c8c90", "#e8e6e0"]

# The colours of clothes, shared by all of them.
CLOTH = dict(
    linen="#e6dcc4", cream="#f4eee0", leather="#6a4428", dark="#3a261a", sole="#1e1612", gold="#dca83c", iron="#8a929a",
    vest="#7a5a3c", trouser="#5a5648", scarf="#a85238", red="#a8301e", crimson="#7a1c1c", green="#4c7044", moss="#2e4a34",
    wool="#4a6888", navy="#2c3a56", fur="#a89a88", fur_d="#6a5c50", turquoise="#3aa098", blue="#2c5ca8", black="#26242a", orange="#d07a2c",
)
FACE = dict(white="#f4efe6", e_brown="#4a2c18", e_blue="#3a78b0", e_grey="#5a6a74", e_green="#4a7a48", e_dark="#1a1412", brow="#2e221c", lip="#a8544c")
VOID = dict(v0="#0e0b16", v1="#1b1529", v2="#2c2340", v3="#443660", stare="#f0c8ff glow=1.6", rift="#b45cff glow=1.2", bone="#8d7fa8")

OUTFITS = ["traveler", "roman", "celtic", "inca", "egyptian", "norse", "chinese"]
# The parts of bare skin with each of them: for men and women.
# Bare arms, legs and feet lie inside the clothes that leave them open, as parts of their own.
ALL_BARE = ("elbow", "hand", "knee", "barearm", "bareleg", "barefoot")
BARE = {
    "traveler": (("elbow", "hand"), ("elbow", "hand")), "roman": (ALL_BARE, ("elbow", "hand", "barearm", "barefoot")),
    "celtic": (("hand",), ("hand",)), "inca": (ALL_BARE, ALL_BARE),
    "egyptian": (ALL_BARE, ("elbow", "hand", "barearm", "barefoot")), "norse": (("hand",), ("hand",)), "chinese": (("hand",), ("hand",)),
}
HAIRS = 13  # 0: none
BEARDS = 6  # 0: none
FACES = 8

JOINTS = {
    "hips": "part hips at=0,0.82,0", "belly": "part belly on hips at=0,0.16,0", "torso": "part torso on belly at=0,0.17,0",
    "arm": "part arm on torso at=0,0.22,0.28 pair", "elbow": "part elbow on arm at=0,-0.25,0", "hand": "part hand on elbow at=0,-0.202,0",
    "leg": "part leg on hips at=0,0,0.1 pair", "knee": "part knee on leg at=0,-0.394,0", "foot": "part foot on knee at=0,-0.326,0",
    "barearm": "part barearm on arm at=0,0,0", "bareleg": "part bareleg on leg at=0,0,0", "barefoot": "part barefoot on foot at=0,0,0",
    "face": "part face on torso at=0,0.258,0", "hair": "part hair on face at=0,0,0", "locks": "part locks on face at=0,0,0", "beard": "part beard on face at=0,0,0",
}
ORDER = list(JOINTS)


class Shape:
    """The measures of a body: sex 'm' or 'f', build 1 slim, 2 usual, 3 broad."""

    def __init__(s, sex, build):
        i, f = build - 1, sex == "f"
        s.f, s.b = f, build
        s.chest = (0.36, 0.4, 0.445)[i] if f else (0.38, 0.425, 0.48)[i]
        s.waist = (0.28, 0.325, 0.4)[i] if f else (0.33, 0.38, 0.46)[i]
        s.hip = (0.34, 0.385, 0.445)[i] if f else (0.33, 0.375, 0.445)[i]
        s.deep = (0.2, 0.225, 0.27)[i] if f else (0.215, 0.245, 0.29)[i]
        s.arm = (0.056, 0.064, 0.077)[i] if f else (0.062, 0.074, 0.09)[i]
        s.leg = (0.076, 0.086, 0.1)[i] if f else (0.078, 0.088, 0.104)[i]
        s.off = min(0.0, s.chest / 2 + s.arm - 0.3)  # narrow shoulders: the arm begins further in


def limb(r):  # forearm and calf by build
    return r


def body(s, c, under=None):
    """The plain clothed body: colour c above, `under` the hips."""
    p = {k: [] for k in JOINTS}
    under = under or c
    d = s.deep
    p["hips"] = [f"box at=0,0.06,0 size={d*0.98:.3f},0.21,{s.hip} round=0.06 color={under}"]
    p["belly"] = [f"box at=0,0.09,0 size={d*0.95:.3f},0.25,{s.waist} round=0.07 color={c}"]
    p["torso"] = [f"box at=0,0.12,0 size={d},0.3,{s.chest} round=0.08 color={c}"]
    if s.f:
        p["torso"].append(f"box at={d/2-0.012:.3f},0.1,0 size=0.09,0.17,{s.chest*0.78:.3f} round=0.045 color={c}")
        p["belly"].append(f"box at=0,0.0,0 size={d*0.97:.3f},0.09,{(s.hip+s.waist)/2:.3f} round=0.04 color={c}")
    return p


def sleeve(s, c, to=-0.24, wide=0.0):
    a = s.arm
    return [f"tube 0,0.02,{s.off:.3f} 0,-0.12,{s.off*0.45:.3f} 0,{to},0 r={a+0.006:.3f},{a+0.004:.3f},{a-0.006+wide:.3f} color={c}",
            f"ball at=0,0.012,{s.off:.3f} size={a*2.25:.3f},{a*2:.3f},{a*2.25:.3f} color={c}"]


def short(s, c, hem, to=-0.13):
    """A bare arm in a short, wide sleeve."""
    s = Shape("m", s.b)  # as wide as a bare arm, which is the same for all
    z = s.off * (1 + to * 4)
    return [f"ball at=0,0.016,{s.off:.3f} size={s.arm*2.25+0.03:.3f},{s.arm*2+0.03:.3f},{s.arm*2.25+0.03:.3f} color={c}",
                                f"tube 0,0.02,{s.off:.3f} 0,{to},{z:.3f} r={s.arm+0.016:.3f},{s.arm+0.024:.3f} flat color={c}", f"cyl at=0,{to+0.008},{z:.3f} r={s.arm+0.028:.3f} height=0.022 color={hem}"]


def forearm(s, c, wide=0.0):
    return [f"tube 0,0.01,0 0,-0.18,0 r={s.arm-0.006:.3f},{s.arm-0.014+wide:.3f} color={c}"]


def thigh(s, c, wide=0.0):
    return [f"tube 0,0.02,0 0,-0.4,0 r={s.leg:.3f},{s.leg-0.018+wide:.3f} color={c}"]


def calf(s, c, to=-0.32):
    return [f"tube 0,0.01,0 0,{to},0 r={s.leg-0.016:.3f},{s.leg-0.028:.3f} color={c}"]


def boot(s, c, top=-0.08):
    r = s.leg - 0.012
    return [f"tube 0,{top},0 0,-0.33,0 r={r:.3f},{r-0.01:.3f} color={c}", f"cyl at=0,{top},0 r={r+0.008:.3f} height=0.035 color=dark"]


def shoe(c, sole="sole", size=1.0):
    return [f"ball at=0.045,-0.03,0 size={0.28*size:.3f},{0.145*size:.3f},{0.16*size:.3f} color={c}", f"box at=0.04,-0.083,0 size={0.275*size:.3f},0.026,{0.158*size:.3f} color={sole}"]


def sandal(c):
    """Bare feet in straps."""
    return ["box at=0.04,-0.083,0 size=0.275,0.028,0.158 color=sole",
            f"tube 0.09,-0.07,-0.08 0.075,0.028,0 0.09,-0.07,0.08 r=0.016 color={c}", f"tube 0.0,-0.07,-0.078 0.0,0.035,0 0.0,-0.07,0.078 r=0.016 color={c}"]


def belt(s, c, buckle="gold", y=0.13, high=0.055):
    out = [f"box at=0,{y},0 size={s.deep*0.98+0.028:.3f},{high},{max(s.hip, s.waist)+0.026:.3f} round=0.02 color={c}"]
    if buckle:
        out.append(f"box at={s.deep*0.49+0.012:.3f},{y},0 size=0.025,{high+0.012},0.06 color={buckle}")
    return out


def skirt(s, c, low=-0.2, flare=1.12, top=0.13):
    """Cloth round the hips; the thighs under it are of the same cloth."""
    high = top - low
    return [f"box at=0,{(top+low)/2:.3f},0 size={(s.deep+0.03)*flare:.3f},{high:.3f},{(s.hip+0.03)*flare:.3f} top={1/flare+0.02:.2f} round=0.03 color={c}"]


def robe(s, c, hems):
    """A robe to the ankles: each leg carries its half of it, and standing they meet in the middle."""
    w, d = s.leg * 2 + 0.03, s.deep + 0.02
    z = w / 2 - 0.1 - 0.004  # from the leg's joint, 0.1 beside the middle
    leg = [f"box at=0,-0.185,{z:.3f} size={d:.3f},0.45,{w:.3f} round=0.03 color={c}"]
    knee = [f"box at=0,-0.12,{z+0.004:.3f} size={d+0.02:.3f},0.33,{w+0.012:.3f} top=0.94 round=0.02 color={c}"]
    return leg, knee + [f"box at=0,{-0.262+0.03*k:.3f},{z+0.004:.3f} size={d+0.028-0.004*k:.3f},0.03,{w+0.02:.3f} round=0.01 color={h}" for k, h in enumerate(hems)]


# ------------------------------------------------------------------ the clothes

def traveler(s):
    p = body(s, "linen", "trouser")
    d, w = s.deep, s.chest
    p["hips"] += skirt(s, "linen", -0.07, 1.06) + belt(s, "leather", "iron") + [f"box at=0.02,0.05,{-(s.hip/2+0.035):.3f} size=0.13,0.14,0.075 round=0.02 color=leather", f"box at=0.02,0.095,{-(s.hip/2+0.04):.3f} size=0.14,0.05,0.08 round=0.01 color=dark"]
    p["belly"] += [f"box at=-0.012,0.09,{z*(s.waist/2-0.055):.3f} size={d+0.0:.3f},0.25,0.13 round=0.04 color=vest" for z in (1, -1)]
    p["torso"] += [f"box at={0.008 if s.f else -0.012},0.115,{z*(w/2-(0.055 if s.f else 0.075)):.3f} size={d+(0.07 if s.f else 0.03):.3f},0.3,{0.135 if s.f else 0.165} round=0.05 color=vest" for z in (1, -1)]
    p["torso"] += [f"box at={-d/2+0.02:.3f},0.11,0 size=0.07,0.3,{w-0.1:.3f} round=0.02 color=vest"]
    p["belly"] += [f"box at={-d/2+0.025:.3f},0.09,0 size=0.06,0.25,{s.waist-0.1:.3f} round=0.02 color=vest"]
    p["torso"] += ["tube 0.07,0.265,-0.09 0.115,0.235,0 0.07,0.265,0.09 -0.04,0.285,0.1 -0.09,0.285,0 -0.04,0.285,-0.1 r=0.036 closed color=scarf", f"box at={d/2+0.022:.3f},0.17,0.035 size=0.035,0.13,0.07 round=0.01 turn=0,-6,0 color=scarf"]
    p["arm"] = sleeve(s, "linen") + [f"cyl at=0,-0.225,0 r={s.arm+0.01:.3f} height=0.045 color=cream"]
    p["leg"] = thigh(s, "trouser")
    p["knee"] = calf(s, "trouser") + boot(s, "leather", -0.1)
    p["foot"] = shoe("leather")
    return p


def roman(s):
    p = body(s, "cream")
    d, w = s.deep, s.chest
    x = d / 2
    for z in (-1, 1):  # the two red stripes
        p["belly"].append(f"box at={x-0.012:.3f},0.09,{z*0.075} size=0.03,0.26,0.03 color=red")
        p["torso"].append(f"box at={x+(0.038 if s.f else -0.008):.3f},0.12,{z*0.075} size=0.025,0.22,0.03 color=red" if not s.f else f"box at={x+0.03:.3f},0.115,{z*0.075} size=0.025,0.13,0.03 color=red")
    p["hips"] += skirt(s, "cream", -0.17) + belt(s, "leather") + [f"box at={x*1.1+0.01:.3f},-0.02,{z*0.08} size=0.03,0.25,0.03 color=red" for z in (-1, 1)]
    # the cloak: over the left shoulder, held by a brooch on the right one, and down the back
    p["torso"] += [f"tube 0.09,0.235,{w*0.34:.3f} {x+0.045:.3f},0.13,0 {x+0.03:.3f},0.03,{-w*0.36:.3f} r=0.05,0.055,0.045 color=red",
                   f"tube 0.09,0.235,{w*0.34:.3f} -0.05,0.265,0.1 -0.08,0.255,-0.1 0.05,0.225,{-w*0.42:.3f} r=0.05 color=red",
                   f"ball at={x-0.005:.3f},0.225,{w*0.34:.3f} size=0.05,0.07,0.07 color=gold",
                   f"box at={-x-0.03:.3f},0.06,0 size=0.055,0.4,{w-0.03:.3f} top=1,0.86 round=0.02 color=red",
                   f"box at={x-0.09:.3f},0.13,{-w/2-0.005:.3f} size=0.24,0.27,0.05 round=0.02 color=red"]
    p["belly"] += [f"box at={-x-0.03:.3f},-0.02,0 size=0.05,0.3,{w:.3f} round=0.02 color=red"]
    p["arm"] = short(s, "cream", "red")
    if s.f:
        p["leg"], p["knee"] = robe(s, "cream", ("red",))
    else:
        p["leg"] = [f"tube 0,0.02,0 0,-0.27,0 r={s.leg+0.006:.3f},{s.leg+0.02:.3f} flat color=cream", f"cyl at=0,-0.262,0 r={s.leg+0.023:.3f} height=0.022 color=red"]
    p["foot"] = sandal("leather") + ["cyl at=0,0.05,0 r=0.068 height=0.022 color=leather"]
    return p


def celtic(s):
    p = body(s, "green", "moss")
    d, w = s.deep, s.chest
    x = d / 2
    p["hips"] += skirt(s, "green", -0.13) + [f"box at=0,-0.115,0 size={(d+0.03)*1.13+0.008:.3f},0.03,{(s.hip+0.03)*1.13+0.008:.3f} round=0.02 color=orange"] + belt(s, "dark") + [f"box at={x:.3f},0.03,0.05 size=0.045,0.16,0.035 color=dark"]
    bust = 0.036 if s.f else 0.0
    p["torso"] += [f"box at={x-0.006+bust:.3f},0.16,0 size=0.025,0.05,0.05 color=orange", f"box at={x-0.006:.3f},0.215,0 size=0.03,0.07,0.11 color=orange"]
    # a checked cloak, pinned at the left shoulder
    stripes = [f"paint box at=0,{y},0 size=1,0.018,1 color=orange only=moss" for y in (-0.12, -0.02, 0.08, 0.18, 0.28)] + [f"paint box at=0,0,{z} size=1,2,0.018 color=orange only=moss" for z in (-0.24, -0.16, -0.08, 0, 0.08, 0.16, 0.24)]
    p["torso"] += [f"box at={-x-0.03:.3f},0.07,0 size=0.055,0.4,{w+0.01:.3f} top=1,0.9 round=0.02 color=moss",
                   f"tube -0.09,0.25,{-w*0.36:.3f} 0.07,0.24,{-w*0.36:.3f} {x+0.03:.3f},0.17,-0.05 0.09,0.225,{w*0.3:.3f} -0.08,0.255,{w*0.34:.3f} r=0.05 color=moss"] + stripes
    p["belly"] += [f"box at={-x-0.03:.3f},-0.02,0 size=0.05,0.3,{w+0.02:.3f} round=0.02 color=moss"] + stripes
    p["torso"] += [f"ring r=0.082 thick=0.026 at=0.01,0.272,0 arc=310 color=gold", f"ball at={x+0.05:.3f},0.185,-0.075 size=0.04,0.065,0.065 color=gold"]
    p["arm"] = sleeve(s, "green")
    p["elbow"] = forearm(s, "green") + [f"cyl at=0,-0.165,0 r={s.arm-0.004:.3f} height=0.04 color=orange", f"cyl at=0,-0.12,0 r={s.arm+0.002:.3f} height=0.018 color=gold"]
    check = [f"paint box at=0,{y},0 size=1,0.02,1 color=orange only=wool" for y in (-0.05, -0.15, -0.25, -0.35)] + [f"paint box at=0,0,{z} size=1,2,0.016 color=orange only=wool" for z in (-0.045, 0.045)] + [f"paint box at={z},0,0 size=0.016,2,1 color=orange only=wool" for z in (-0.045, 0.045)]
    p["leg"] = thigh(s, "wool", 0.004) + check
    p["knee"] = calf(s, "wool") + check + boot(s, "leather", -0.17)
    p["foot"] = shoe("leather")
    return p


def inca(s):
    p = body(s, "red")
    d, w = s.deep, s.chest
    x = d / 2
    def squares(y, half, gap=0.05, m=("gold", "black")):  # a band of woven squares all round
        out = [f"paint box at=0,{y},0 size=1,0.11,1 color=black only=red"]
        n = int(half / gap) + 1
        for k in range(-n, n + 1):
            out.append(f"paint box at=0,{y+(0.024 if k%2 else -0.024)},{k*gap:.3f} size=1,0.04,0.034 color={('gold','cream')[k%2]} only=black")
        return out
    p["belly"] += squares(0.07, s.waist / 2)
    p["hips"] += skirt(s, "red", -0.19, 1.1, 0.16) + ["paint box at=0,-0.165,0 size=1,0.05,1 color=gold only=red", "paint box at=0,-0.12,0 size=1,0.025,1 color=black only=red"]
    # a wide collar of squares, and a mantle tied on the chest
    p["torso"] += [f"box at=0.0,0.225,0 size={d+0.03:.3f},0.09,{w*0.86:.3f} round=0.04 color=gold", "paint box at=0,0.2,0 size=1,0.022,1 color=turquoise only=gold",
                   f"box at={-x-0.028:.3f},0.03,0 size=0.05,0.44,{w-0.02:.3f} round=0.02 color=turquoise", "paint box at=-0.2,-0.11,0 size=0.2,0.03,1 color=gold only=turquoise", "paint box at=-0.2,0.0,0 size=0.2,0.02,1 color=red only=turquoise",
                   f"ball at={x+0.02+(0.02 if s.f else 0):.3f},0.19,0 size=0.04,0.075,0.075 color=gold"]
    p["arm"] = short(s, "red", "gold", -0.1) + [f"cyl at=0,-0.21,0 r={s.arm+0.004:.3f} height=0.03 color=gold"]
    p["leg"] = [f"tube 0,0.02,0 0,-0.27,0 r={s.leg+0.004:.3f},{s.leg+0.016:.3f} flat color=red", f"cyl at=0,-0.26,0 r={s.leg+0.02:.3f} height=0.03 color=gold", f"cyl at=0,-0.365,0 r={s.leg-0.005:.3f} height=0.03 color=red"]
    p["foot"] = sandal("gold") + ["cyl at=0,0.05,0 r=0.068 height=0.03 color=red"]
    return p


def egyptian(s):
    p = body(s, "cream")
    d, w = s.deep, s.chest
    x = d / 2
    # the wide collar in rings of colour
    p["torso"] += [f"box at=0,0.205,0 size={d+0.03:.3f},0.135,{w*0.9:.3f} top=0.8,0.62 round=0.03 color=gold", "paint box at=0,0.225,0 size=1,0.028,1 color=turquoise only=gold", "paint box at=0,0.175,0 size=1,0.024,1 color=blue only=gold"]
    if s.f:
        p["torso"] += [f"box at={x+0.026:.3f},0.13,0 size=0.03,0.03,{w*0.5:.3f} round=0.01 color=gold"]
    p["hips"] += skirt(s, "cream", -0.19, 1.08) + belt(s, "gold", "turquoise", 0.13, 0.065)
    p["hips"] += [f"box at={x*1.08+0.015:.3f},-0.045,0 size=0.03,0.29,0.1 color=blue", f"box at={x*1.08+0.02:.3f},-0.175,0 size=0.03,0.03,0.11 color=gold", f"box at={x*1.08+0.022:.3f},0.0,0 size=0.025,0.03,0.1 color=gold", f"box at={x*1.08+0.022:.3f},-0.085,0 size=0.025,0.03,0.1 color=gold"]
    p["arm"] = [f"cyl at=0,-0.12,{s.off*0.45:.3f} r={s.arm+0.012:.3f} height=0.04 color=gold", f"cyl at=0,-0.12,{s.off*0.45:.3f} r={s.arm+0.015:.3f} height=0.014 color=turquoise"]
    if s.f:
        p["arm"] = short(s, "cream", "gold", -0.06) + p["arm"]
        p["leg"], p["knee"] = robe(s, "cream", ("turquoise", "gold"))
    else:
        p["leg"] = [f"tube 0,0.02,0 0,-0.28,0 r={s.leg+0.004:.3f},{s.leg+0.018:.3f} flat color=cream", f"cyl at=0,-0.272,0 r={s.leg+0.021:.3f} height=0.022 color=gold"]
    p["foot"] = sandal("gold")
    return p


def norse(s):
    p = body(s, "wool", "trouser")
    d, w = s.deep, s.chest
    x = d / 2
    p["hips"] += skirt(s, "wool", -0.16) + ["paint box at=0,-0.14,0 size=1,0.035,1 color=red only=wool", "paint box at=0,-0.14,0 size=1,0.01,1 color=gold only=red"] + belt(s, "leather", "iron") + [f"box at=0.03,0.04,{s.hip/2+0.04:.3f} size=0.04,0.2,0.05 round=0.01 color=dark", f"box at=0.03,0.15,{s.hip/2+0.04:.3f} size=0.035,0.08,0.035 color=iron"]
    # a mantle of fur over the shoulders, and the cloak below it
    p["torso"] += [f"box at=-0.02,0.215,0 size={d+0.075:.3f},0.12,{w+0.05:.3f} top=0.8,0.7 round=0.045 color=fur",
                   *[f"ball at={px:.3f},{0.16+0.012*((k*7)%3)},{pz:.3f} size=0.075,0.09,0.085 color={('fur','fur_d')[k%2]}" for k, (px, pz) in enumerate([(x+0.02, z*w*0.5) for z in (-0.72, -0.36, 0, 0.36, 0.72)] + [(-x-0.045, z*w*0.5) for z in (-0.8, -0.4, 0, 0.4, 0.8)])],
                   f"box at={-x-0.03:.3f},0.03,0 size=0.05,0.36,{w+0.0:.3f} round=0.02 color=navy"]
    p["belly"] += [f"box at={-x-0.03:.3f},-0.03,0 size=0.045,0.32,{w+0.02:.3f} round=0.02 color=navy"]
    if s.f:  # the two brooches, a string of beads and the apron
        p["torso"] += [f"ball at={x+0.055:.3f},0.125,{z*0.1} size=0.035,0.06,0.05 color=gold" for z in (-1, 1)] + [f"ball at={x+0.047:.3f},{0.105-0.02*(1-abs(z)):.3f},{z*0.055:.3f} size=0.03 color={c}" for z, c in ((-1, "turquoise"), (0, "red"), (1, "turquoise"))]
        p["hips"] += [f"box at={x*1.1+0.015:.3f},-0.03,0 size=0.03,0.26,0.17 color=red", f"box at={x*1.1+0.018:.3f},-0.15,0 size=0.03,0.03,0.18 color=gold"]
    p["arm"] = sleeve(s, "wool")
    p["elbow"] = forearm(s, "wool") + [f"tube 0,-0.05,0 0,-0.18,0 r={s.arm+0.004:.3f},{s.arm-0.002:.3f} flat color=leather", f"cyl at=0,-0.07,0 r={s.arm+0.008:.3f} height=0.016 color=iron", f"cyl at=0,-0.155,0 r={s.arm+0.005:.3f} height=0.016 color=iron"]
    p["leg"] = thigh(s, "trouser")
    p["knee"] = calf(s, "trouser") + [f"cyl at=0,{y},0 r={s.leg-0.012:.3f} height=0.022 color=linen" for y in (-0.05, -0.095, -0.14)] + [f"tube 0,-0.2,0 0,-0.33,0 r={s.leg-0.008:.3f},{s.leg-0.018:.3f} color=leather", f"cyl at=0,-0.195,0 r={s.leg+0.002:.3f} height=0.045 color=fur"]
    p["foot"] = shoe("leather")
    return p


def chinese(s):
    p = body(s, "crimson")
    d, w = s.deep, s.chest
    x, b = d / 2, (0.036 if s.f else 0)
    # collar crossed from the left shoulder to the right side, white cloth showing under it
    p["torso"] += [f"box at={x-0.03:.3f},0.235,0 size=0.05,0.06,0.11 color=cream",
                   f"tube 0.0,0.268,-0.085 {x-0.01:.3f},0.225,-0.075 {x+b+0.004:.3f},0.13,0.0 {x-0.005+b*0.4:.3f},0.0,0.085 r=0.022 color=gold",
                   f"tube 0.0,0.268,0.085 {x-0.01:.3f},0.225,0.075 {x+b:.3f},0.15,0.018 r=0.022 color=gold", "tube 0.0,0.272,-0.085 -0.09,0.275,0 0.0,0.272,0.085 r=0.022 color=gold"]
    y, high = (0.165, 0.14) if s.f else (0.12, 0.1)
    p["hips"] += [f"box at=0,{y},0 size={d*0.98+0.03:.3f},{high},{max(s.hip, s.waist)+0.028:.3f} round=0.02 color=black", f"box at=0,{y},0 size={d*0.98+0.04:.3f},0.02,{max(s.hip, s.waist)+0.038:.3f} round=0.01 color=gold"]
    p["hips"] += skirt(s, "crimson", -0.2, 1.12) + [f"box at={x*1.12+0.012:.3f},-0.05,0.0 size=0.03,0.3,0.075 color=black", f"box at={x*1.12+0.016:.3f},-0.18,0 size=0.03,0.03,0.085 color=gold", f"ball at={x+0.035:.3f},{y},0 size=0.03,0.06,0.06 color=turquoise"]
    p["arm"] = sleeve(s, "crimson", wide=0.016)
    p["elbow"] = [f"tube 0,0.02,0 0,-0.17,0 r={s.arm+0.01:.3f},{s.arm+0.034:.3f} flat color=crimson", f"cyl at=0,-0.165,0 r={s.arm+0.038:.3f} height=0.035 color=gold"]
    p["leg"], p["knee"] = robe(s, "crimson", ("black", "gold"))
    p["foot"] = shoe("black", "cream")
    return p


def skin(build):
    p = {}
    a, l = (0.054, 0.063, 0.077)[build - 1], (0.062, 0.071, 0.086)[build - 1]
    p["elbow"] = [f"tube 0,0.01,0 0,-0.09,0 0,-0.185,0 r={a},{a-0.001},{a-0.014} color=skin"]
    p["hand"] = [f"ball at=0.005,-0.055,0 size={a+0.052:.3f},0.14,{a+0.03:.3f} color=skin", "tube 0.03,-0.02,-0.02 0.055,-0.07,-0.03 r=0.02 color=skin"]
    p["knee"] = [f"tube 0,0.01,0 -0.008,-0.1,0 0,-0.33,0 r={l},{l+0.002},{l-0.022} color=skin"]
    s = Shape("m", build)
    p["barearm"] = [f"tube 0,0.02,{s.off:.3f} 0,-0.12,{s.off*0.45:.3f} 0,-0.24,0 r={s.arm},{s.arm-0.002:.3f},{a} color=skin", f"ball at=0,0.012,{s.off:.3f} size={s.arm*2.2:.3f},{s.arm*2:.3f},{s.arm*2.2:.3f} color=skin"]
    p["bareleg"] = [f"tube 0,0.0,0 0,-0.4,0 r={s.leg-0.004:.3f},{l} color=skin"]
    p["barefoot"] = ["ball at=0.045,-0.035,0 size=0.26,0.12,0.145 color=skin"]
    return p


# ------------------------------------------------------------------ head, hair, beards

def head(sex, face):
    f = sex == "f"
    w = 0.196 if f else 0.212
    o = ["box at=0,0.13,0 size=0.21,0.24,%.3f round=0.05 color=skin" % w,
         f"box at=0.03,0.14,0 size=0.205,0.175,{w} round=0.035 color=skin",
         f"box at=0.03,0.06,0 size=0.205,0.095,{w-0.03 if f else w-0.014:.3f} round=0.03 color=skin",
         f"ball at=0.0,0.12,{w/2+0.005:.3f} size=0.05,0.06,0.03 pair color=skin",
         f"cyl at=0.005,0.0,0 r={0.05 if f else 0.058} height=0.09 color=skin"]
    x = 0.1325  # the front of the face
    def eyes(c, z=0.05, y=0.138, wide=0.05, high=0.036, iris=0.028, look=-0.004):
        o.append(f"box at={x-0.012},{y},{z} size=0.032,{high},{wide} pair color=white")
        o.append(f"box at={x-0.011},{y},{z+look:.3f} size=0.034,{high},{iris} pair color={c}")
        if f:
            o.append(f"box at={x-0.011},{y+high/2+0.004:.3f},{z+0.004:.3f} size=0.036,0.01,{wide+0.012:.3f} pair color=e_dark")
    def brows(y=0.18, high=0.016, wide=0.054, lean=0, z=0.05, c="brow"):
        o.append(f"box at={x-0.012},{y},{z} size=0.036,{high*(0.75 if f else 1.1):.3f},{wide} turn=0,{lean},0 pair color={c}")
    def nose(high=0.05, out=0.022, wide=0.032, y=0.108, c="blush"):
        o.append(f"box at={x+out/2-0.008:.3f},{y},0 size={out+0.016:.3f},{high},{wide} top=0.55,0.8 color={c}")
    def mouth(wide=0.06, y=0.062, high=None, smile=0, c=None):
        c = c or ("lip" if f else "blush")
        high = high or (0.02 if f else 0.016)
        o.append(f"box at={x-0.012},{y},0 size=0.034,{high},{wide} color={c}")
        if smile:
            o.append(f"box at={x-0.012},{y+0.012*smile},{wide/2+0.004:.3f} size=0.032,0.014,0.014 pair color={c}")
    def cheeks(y=0.095, z=0.07):
        o.append(f"box at={x-0.013},{y},{z} size=0.032,0.024,0.036 pair color=blush")
    if face == 1:  # open and calm
        eyes("e_brown"); brows(); nose(); mouth()
    elif face == 2:  # round eyes, rosy
        eyes("e_blue", 0.052, 0.138, 0.052, 0.046, 0.028); brows(0.188, 0.012, 0.044, -8); nose(0.034, 0.018, 0.03, 0.1); mouth(0.044, 0.058, smile=1); cheeks()
    elif face == 3:  # stern
        eyes("e_grey", 0.05, 0.136, 0.05, 0.024, 0.026); brows(0.165, 0.024, 0.062, 14); nose(0.062, 0.026, 0.04, 0.11); mouth(0.07, 0.056)
        o.append(f"box at={x-0.012},0.215,0 size=0.032,0.008,0.075 color=blush")
    elif face == 4:  # a long nose and a half smile
        eyes("e_green", 0.047, 0.142, 0.044, 0.032, 0.026); brows(0.182, 0.014, 0.05, -4); nose(0.076, 0.034, 0.028, 0.105); mouth(0.05, 0.05)
        o.append(f"box at={x-0.012},0.061,0.03 size=0.032,0.014,0.014 color={'lip' if f else 'blush'}")
    elif face == 5:  # freckles and a wide grin
        eyes("e_green", 0.052, 0.14, 0.05, 0.038, 0.03); brows(0.183, 0.013, 0.048, -6); nose(0.036, 0.018, 0.034, 0.103)
        mouth(0.066, 0.058, 0.022, 1, "lip"); o.append(f"box at={x-0.01},0.062,0 size=0.034,0.01,0.05 color=white")
        for y, z in ((0.108, 0.045), (0.098, 0.062), (0.11, 0.075), (0.092, 0.08), (0.09, 0.046)):
            o.append(f"box at={x-0.013},{y},{z} size=0.032,0.009,0.009 pair color=blush")
    elif face == 6:  # many winters
        eyes("e_blue", 0.05, 0.135, 0.044, 0.026, 0.024); brows(0.172, 0.02, 0.056, -10); nose(0.06, 0.03, 0.042, 0.106); mouth(0.058, 0.054)
        for y, z, wide in ((0.112, 0.058, 0.04), (0.205, 0, 0.1), (0.222, 0, 0.07)):
            o.append(f"box at={x-0.012},{y},{z} size=0.032,0.008,{wide}{' pair' if z else ''} color=blush")
        o.append(f"tube {x},0.095,0.032 {x},0.07,0.048 r=0.006 pair color=blush")
    elif face == 7:  # a scar over the eye
        eyes("e_brown", 0.05, 0.137, 0.048, 0.03, 0.026); brows(0.174, 0.019, 0.056, 8); nose(0.05, 0.026, 0.038, 0.107); mouth(0.056, 0.058)
        o.append(f"box at={x-0.01},0.15,0.068 size=0.036,0.12,0.011 turn=0,-8,0 color=blush")
    elif face == 8:  # narrow dark eyes, high cheekbones
        eyes("e_dark", 0.05, 0.138, 0.056, 0.022, 0.03); brows(0.172, 0.012, 0.056, -12); nose(0.044, 0.018, 0.03, 0.104); mouth(0.048, 0.056)
        o.append(f"box at={x-0.012},0.105,0.082 size=0.032,0.012,0.03 turn=0,14,0 pair color=blush")
    return o


def void_head(sex):
    w = 0.196 if sex == "f" else 0.212
    return ["box at=0,0.13,0 size=0.21,0.24,%.3f round=0.05 color=v1" % w, f"box at=0.03,0.125,0 size=0.205,0.205,{w-0.01:.3f} round=0.035 color=bone",
            "cyl at=0.005,0.0,0 r=0.055 height=0.09 color=v1", "box at=0.1285,0.137,0.05 size=0.034,0.045,0.036 pair color=stare",
            "tube 0.135,0.06,0.08 0.135,0.1,0.07 0.135,0.115,0.055 r=0.009 color=rift"]


CAP = "box at=-0.02,0.2,0 size=0.225,0.14,0.236 round=0.055 color=hair"
BACK = "box at=-0.075,0.135,0 size=0.1,0.2,0.232 round=0.045 color=hair"


def hair(n):
    """Hair, and the locks that also show under a helmet."""
    h, l = [], []
    fringe = "box at=0.07,0.232,0 size=0.12,0.055,0.226 round=0.02 color=hair"
    side = "box at=0.035,0.165,0.111 size=0.07,0.09,0.022 round=0.008 pair color=hair"
    if n == 1:  # cropped
        h = ["box at=-0.012,0.205,0 size=0.236,0.11,0.226 round=0.045 color=hair", "box at=-0.08,0.14,0 size=0.075,0.15,0.222 round=0.03 color=hair", "box at=0.02,0.18,0.107 size=0.06,0.06,0.018 round=0.006 pair color=hair"]
    elif n == 2:  # parted at the side
        h = [CAP, BACK, side, "box at=0.06,0.245,-0.03 size=0.16,0.07,0.17 round=0.03 color=hair", "tube 0.1,0.25,0.06 0.128,0.225,-0.02 0.115,0.19,-0.1 r=0.028,0.032,0.018 color=hair"]
    elif n == 3:  # wild
        h = [CAP, BACK, side, fringe] + [f"hull {a-0.045},0.23,{b-0.04} {a+0.045},0.23,{b-0.04} {a+0.045},0.23,{b+0.04} {a-0.045},0.23,{b+0.04} {a+da},{0.285+0.014*((i*5)%3):.3f},{b+db} color=hair"
                                         for i, (a, b, da, db) in enumerate([(0.09, 0.01, -0.06, 0.03), (0.07, 0.075, -0.05, 0.02), (0.07, -0.07, -0.06, 0.0), (0.0, 0.05, -0.08, 0.03), (0.0, -0.04, -0.09, -0.01), (-0.08, 0.05, -0.09, 0.02), (-0.08, -0.05, -0.1, -0.02)])]
        h += [f"hull 0.135,0.245,{z-0.03} 0.135,0.245,{z+0.03} 0.1,0.25,{z} 0.138,0.185,{z+0.01} 0.12,0.2,{z} color=hair" for z in (-0.07, 0.0, 0.065)]
    elif n == 4:  # a round head of curls
        h = ["ball at=-0.025,0.2,0 size=0.31,0.27,0.33 color=hair", "cut box at=0.11,0.09,0 size=0.12,0.215,0.19 color=hair"]
        h += [f"ball at={-0.02+0.135*x:.3f},{0.205+0.12*y:.3f},{0.15*z:.3f} size=0.095 color=hair" for x, y, z in
              ((0.75, 0.5, 0.35), (0.75, 0.5, -0.35), (0.55, 0.85, 0), (0.3, 0.6, 0.75), (0.3, 0.6, -0.75), (-0.3, 0.95, 0.35), (-0.3, 0.95, -0.35), (-0.9, 0.35, 0.3), (-0.9, 0.35, -0.3), (-0.55, 0.1, 0.85), (-0.55, 0.1, -0.85), (-0.9, -0.4, 0.35), (-0.9, -0.4, -0.35), (0.2, -0.05, 0.92), (0.2, -0.05, -0.92))]
    elif n == 5:  # to the chin
        h = [CAP, fringe, "box at=0.095,0.21,0 size=0.075,0.045,0.21 round=0.012 color=hair"]
        l = ["box at=-0.06,0.1,0 size=0.12,0.23,0.25 round=0.045 color=hair", "box at=0.025,0.105,0.115 size=0.12,0.2,0.036 round=0.016 pair color=hair"]
    elif n == 6:  # long and straight
        h = [CAP, "box at=0.06,0.24,0.055 size=0.13,0.05,0.1 round=0.02 turn=0,10,0 pair color=hair"]
        l = ["box at=-0.065,0.09,0 size=0.11,0.27,0.245 round=0.045 color=hair", "box at=-0.125,-0.1,0 size=0.075,0.3,0.23 top=1,1.05 round=0.03 color=hair", "box at=0.02,0.09,0.114 size=0.09,0.24,0.034 round=0.014 pair color=hair"]
    elif n == 7:  # a tail high at the back
        h = [CAP, BACK, "box at=0.06,0.24,0 size=0.13,0.05,0.222 round=0.022 color=hair", "box at=0.03,0.15,0.11 size=0.035,0.12,0.018 round=0.006 pair color=hair"]
        l = ["tube -0.11,0.2,0 -0.19,0.21,0 -0.21,0.1,0 -0.19,-0.06,0 r=0.032,0.05,0.048,0.016 color=hair", "ball at=-0.135,0.205,0 size=0.04,0.08,0.08 color=scarf"]
    elif n == 8:  # a braid over the shoulder
        h = [CAP, BACK, fringe, "box at=0.03,0.15,0.112 size=0.06,0.17,0.024 round=0.01 pair color=hair"]
        l = ["tube -0.1,0.06,0.05 -0.07,-0.01,0.13 0.08,-0.055,0.14 0.155,-0.15,0.11 0.155,-0.25,0.1 r=0.045,0.04,0.036,0.034,0.026 color=hair"] + [f"ball at={x},{y},{z} size=0.075,0.06,0.078 color=hair" for x, y, z in ((0.1, -0.075, 0.138), (0.145, -0.13, 0.118), (0.155, -0.19, 0.106))] + ["cyl at=0.155,-0.238,0.1 r=0.034 height=0.022 color=scarf"]
    elif n == 9:  # a knot on top
        h = ["box at=-0.012,0.205,0 size=0.24,0.12,0.23 round=0.05 color=hair", BACK, "ball at=-0.03,0.305,0 size=0.13,0.11,0.13 color=hair", "cyl at=-0.03,0.267,0 r=0.05 height=0.025 color=scarf", "box at=0.02,0.165,0.11 size=0.05,0.08,0.018 round=0.006 pair color=hair"]
    elif n == 10:  # two braids
        h = [CAP, BACK, "box at=0.06,0.24,0.056 size=0.13,0.05,0.104 round=0.02 turn=0,8,0 pair color=hair"]
        l = ["box at=0.0,0.11,0.114 size=0.11,0.16,0.03 round=0.012 pair color=hair", "tube 0.0,0.05,0.12 0.06,-0.04,0.13 0.14,-0.13,0.115 0.15,-0.25,0.11 r=0.038,0.036,0.033,0.022 pair color=hair", "ball at=0.1,-0.08,0.126 size=0.074,0.055,0.074 pair color=hair", "ball at=0.142,-0.15,0.114 size=0.072,0.055,0.072 pair color=hair", "cyl at=0.15,-0.225,0.11 r=0.031 height=0.022 pair color=gold"]
    elif n == 11:  # shaved at the sides
        h = ["box at=-0.01,0.255,0 size=0.25,0.075,0.085 round=0.025 color=hair", "box at=0.0,0.29,0 size=0.2,0.07,0.055 round=0.02 color=hair", "box at=-0.115,0.17,0 size=0.04,0.2,0.08 round=0.015 color=hair", "box at=0.08,0.275,0 size=0.12,0.07,0.07 round=0.02 turn=12,0,0 color=hair"]
    elif n == 12:  # waves to the shoulders
        h = [CAP, "box at=0.055,0.245,0.05 size=0.15,0.06,0.115 round=0.028 turn=0,12,0 pair color=hair"]
        l = ["box at=-0.07,0.09,0 size=0.12,0.24,0.26 round=0.05 color=hair", "tube 0.03,0.2,0.115 0.045,0.11,0.13 0.01,0.03,0.125 0.03,-0.05,0.14 r=0.03,0.034,0.036,0.022 pair color=hair"] + [f"ball at={-0.095+0.02*(k%2):.3f},{-0.02-0.02*(k%2):.3f},{(k-2)*0.062:.3f} size=0.13,0.14,0.095 color=hair" for k in range(5)]
    return h, l


def beard(n):
    side = "box at=0.03,0.1,0.107 size=0.05,0.1,0.016 pair color=hair"
    lip = "box at=0.128,0.081,0 size=0.034,0.016,0.085 color=hair"
    if n == 1:  # a moustache
        return ["box at=0.13,0.08,0 size=0.036,0.02,0.08 color=hair", "box at=0.128,0.068,0.046 size=0.032,0.026,0.022 pair color=hair"]
    if n == 2:  # chin and lip
        return [lip, "box at=0.126,0.055,0.04 size=0.03,0.05,0.016 pair color=hair", "box at=0.112,0.022,0 size=0.055,0.046,0.09 round=0.012 color=hair"]
    if n == 3:  # short all round
        return [side, lip, "box at=0.05,0.03,0 size=0.17,0.06,0.218 round=0.02 color=hair", "box at=0.118,0.056,0.062 size=0.036,0.06,0.05 pair color=hair", "box at=0.115,0.027,0 size=0.05,0.034,0.17 round=0.012 color=hair"]
    if n == 4:  # full
        return [side, lip, "box at=0.055,0.03,0 size=0.19,0.09,0.232 round=0.035 color=hair", "box at=0.12,0.056,0.066 size=0.042,0.075,0.055 round=0.01 pair color=hair", "box at=0.125,-0.012,0 size=0.075,0.1,0.155 round=0.03 color=hair"]
    if n == 5:  # long, in a braid
        return [side, lip, "box at=0.055,0.03,0 size=0.19,0.09,0.232 round=0.035 color=hair", "box at=0.12,0.056,0.066 size=0.042,0.075,0.055 round=0.01 pair color=hair", "box at=0.125,-0.03,0 size=0.085,0.12,0.16 round=0.035 color=hair",
                "tube 0.14,-0.07,0 0.18,-0.14,0 0.185,-0.235,0 r=0.05,0.042,0.022 color=hair", "cyl at=0.182,-0.17,0 r=0.043 height=0.024 color=gold"]


# ------------------------------------------------------------------ writing them

def colours(text, tone, shade):
    known = {**CLOTH, **FACE, **VOID}
    if tone == "void":
        known.update(skin=VOID["v1"], blush=VOID["v0"])
    elif tone:
        known.update(skin=SKIN[tone - 1], blush=BLUSH[tone - 1])
    if shade:
        known["hair"] = VOID["v3"] if shade == "void" else HAIR[shade - 1]
    used = set(re.findall(r"(?:color|only)=(\w+)", text))
    return "".join(f"color {k} {v}{'' if 'glow' in v else ' rough=0.95'}\n" for k, v in known.items() if k in used)


def write(name, about, parts, tone=None, shade=None):
    text = ""
    # a part hangs on the one before it: those between are there without a shape
    last = max((ORDER.index(k) for k in parts if k in JOINTS and k in ORDER[:9]), default=-1)
    if "barearm" in parts:
        last = 8
    parts = {**{k: [] for k in ORDER[:last + 1]}, **parts}
    for k in ORDER + [k for k in parts if k not in JOINTS]:
        if parts.get(k) is not None:
            text += JOINTS.get(k, f"part {k} at=0,1,{list(parts).index(k) * 0.45:.2f}") + "\n" + "".join(f"  {line}\n" for line in parts[k])
    return f'model {name} "{about}"\n{STYLE}\n{colours(text, tone, shade)}{text}'


# What clothes become on an after-image.
VOIDED = dict(linen="v2", cream="v3", leather="v1", dark="v0", sole="v0", gold="rift", iron="v3", vest="v1", trouser="v1", scarf="v3", red="v2", crimson="v2", green="v2", moss="v1",
              wool="v2", navy="v1", fur="v3", fur_d="v1", turquoise="v3", blue="v1", black="v0", orange="v3", skin="v1")


def voided(parts):
    return {k: [re.sub(r"(color|only)=(\w+)", lambda m: f"{m[1]}={VOIDED.get(m[2], m[2])}", line) for line in lines] for k, lines in parts.items()}


def dressed(outfit, sex, build):
    p = globals()[outfit](Shape(sex, build))
    bare = BARE[outfit][sex == "f"]
    return {k: [x for x in v if "=skin" not in x] for k, v in p.items() if v and k not in bare}


def under():
    leg = "tube 0,0.03,0 0,-0.2,0 0,-0.394,0 r=0.076,0.07,0.064 color=trouser"
    return {
        "hips": ["box at=0,0.06,0 size=0.215,0.2,0.345 round=0.06 color=trouser", "box at=0,0.135,0 size=0.222,0.05,0.35 round=0.02 color=leather"],
        "belly": ["box at=0,0.09,0 size=0.2,0.25,0.33 round=0.07 color=trouser"],
        "torso": ["box at=0,0.11,0 size=0.205,0.29,0.36 round=0.08 color=trouser", "cyl at=0,0.255,0 r=0.075 height=0.05 color=leather"],
        "arm": ["ball at=0,0.0,0 size=0.155,0.15,0.155 color=trouser", "tube 0,0,0 0,-0.255,0 r=0.07,0.068 color=trouser"],
        "leg": [leg], "knee": ["tube 0,0.02,0 0,-0.3,0 r=0.064,0.056 color=trouser"],
        "foot": ["box at=0.03,-0.035,0 size=0.22,0.07,0.115 round=0.03 color=leather", "cyl at=0,0.03,0 r=0.06 height=0.12 color=leather"],
    }


def whole(sex, build, tone, face, cut, shade, whiskers, outfit):
    """One whole person in one text."""
    p = {**dressed(outfit, sex, build)}
    for k in BARE[outfit][sex == "f"]:
        p[k] = skin(build)[k]
    h, l = hair(cut)
    p.update(face=head(sex, face), hair=h or None, locks=l or None, beard=beard(whiskers) if whiskers else None)
    return write("person", "a person", {k: v for k, v in p.items() if v}, tone, shade)


def first_arm(outfit):
    """Seen by its player: sleeve, cuff and hand, 16 voxels thick as every arm_ model."""
    sleeve_, cuff, trim = {"traveler": ("linen", "cream", "skin"), "roman": ("skin", "skin", "skin"), "celtic": ("green", "gold", "orange"), "inca": ("skin", "gold", "skin"),
                           "egyptian": ("skin", "skin", "skin"), "norse": ("wool", "leather", "iron"), "chinese": ("crimson", "crimson", "gold")}[outfit]
    return [f"box at=0,0.125,-0.1875 size=0.25,0.25,0.375 color={sleeve_}", f"box at=0,0.125,0.0625 size=0.25,0.25,0.125 color={cuff}",
            f"box at=0,0.125,0.15625 size=0.25,0.25,0.0625 color={trim}", "box at=0,0.125,0.28125 size=0.25,0.25,0.1875 color=skin"]


def tool(name, args):
    r = subprocess.run(["tools/cubiq", "tool", name, json.dumps(args), "--project", GAME, "--no-render"], capture_output=True, text=True)
    if r.returncode:
        sys.exit(f"{name} {args.get('name')}: {(r.stdout + r.stderr)[-900:]}")
    return r.stdout


def offsets(name):
    """Where the middle of each part of a rig lies, from its joint."""
    text = open(f"{GAME}/assets/rigs/{name}.toml").read()
    return {m[1]: [round(float(v), 4) for v in m[2].split(",")] for m in re.finditer(r'name = "(\w+)"\n(?:.+\n)*?offset = \[(.+?)\]', text)}


FIT = f"{GAME}/scripts/people_fit.luau"


def fit(new):
    """Adds the places of carried pieces to the script; they are the same in every colour."""
    old = dict(re.findall(r'^    (\w+) = (\{.+\}),$', open(FIT).read(), re.M)) if os.path.exists(FIT) else {}
    old.update({k: "{ " + ", ".join(f"{v:g}" for v in at) + " }" for k, at in new.items()})
    with open(FIT, "w") as f:
        f.write("-- Made by sources/people/build.py: where the middle of each head, hair and beard lies, from the joint of the head.\n-- world: none\nreturn {\n")
        f.writelines(f"    {k} = {old[k]},\n" for k in sorted(old))
        f.write("}\n")


# The parts that carry them, in the rigs whose moves they use.
def joints():
    for rig in ("player", "shade_wayfarer"):
        path = f"{GAME}/assets/rigs/{rig}.toml"
        text = open(path).read()
        if 'name = "face"' not in text:
            new = "".join(f'[[parts]]\nname = "{n}"\nmodel = ""\nparent = "head"\npivot = [0.0, 0.0, 0.0]\noffset = [0.0, 0.0, 0.0]\n\n' for n in ("face", "hair", "locks", "beard"))
            new += "".join(f'[[parts]]\nname = "{n}_{s}"\nmodel = ""\nparent = "{on}_{s}"\npivot = [0.0, 0.0, 0.0]\noffset = [0.0, 0.0, 0.0]\n\n' for n, on in (("barearm", "arm"), ("bareleg", "leg"), ("barefoot", "foot")) for s in "rl")
            at = re.search(r"^\[+clips", text, re.M).start()
            open(path, "w").write(text[:at] + new + text[at:])


def jobs():
    """name, what it is, its parts, skin, hair colour, a set of single pieces?"""
    for outfit in OUTFITS:
        for sex, who in (("m", "a man"), ("f", "a woman")):
            for build in (1, 2, 3):
                yield f"pe_{outfit}_{sex}{build}", f"{who} in {outfit} clothes, build {build}", dressed(outfit, sex, build), None, None, False
        yield f"pe_{outfit}_void", f"{outfit} clothes, gone over to the void", voided(dressed(outfit, "m", 2)), None, None, False
    yield "pe_under", "what is worn under armour", under(), None, None, False
    yield "pe_under_void", "what is worn under armour, gone over to the void", voided(under()), None, None, False
    for tone in (*range(1, len(SKIN) + 1), "void"):
        for build in (1, 2, 3) if tone != "void" else (2,):
            yield f"pe_skin_{tone}_{build}", f"bare forearms, hands and calves, skin {tone}, build {build}", skin(build), tone, None, False
    for tone in range(1, len(SKIN) + 1):
        for s in "mf":
            yield f"pe_head_{tone}{s}", f"heads and faces, skin {tone}", {s + str(k): head(s, k) for k in range(1, FACES + 1)}, tone, None, True
        yield f"pe_arm_{tone}", f"arms in first person, skin {tone}", {o: first_arm(o) for o in OUTFITS}, tone, None, True
    yield "pe_head_void", "the heads of after-images", {s + "1": void_head(s) for s in "mf"}, None, None, True
    for shade in (*range(1, len(HAIR) + 1), "void"):
        sets = {"h": {f"h{n}": hair(n)[0] for n in range(1, 9)}, "i": {f"h{n}": hair(n)[0] for n in range(9, HAIRS)},
                "l": {f"l{n}": hair(n)[1] for n in range(1, HAIRS) if hair(n)[1]}, "b": {f"b{n}": beard(n) for n in range(1, BEARDS)}}
        for letter, p in sets.items():  # (more than 8 at once would be drawn in coarser voxels)
            yield f"pe_hair_{shade}{letter}", f"hair and beards, colour {shade}", voided(p) if shade == "void" else p, None, shade, True


def icon(outfit):
    """The picture of the clothes in the bag: a square of 1 m, seen from the front."""
    main, trim, second = dict(roman=("cream", "gold", "red"), celtic=("green", "gold", "orange"), inca=("red", "gold", "black"), egyptian=("cream", "gold", "turquoise"),
                              norse=("wool", "leather", "fur"), chinese=("crimson", "gold", "black"))[outfit]
    def plate(points, c, thick=0.14):
        return "plate " + " ".join(f"{a:.3f},{b:.3f}" for a, b in points) + f" plane=side thick={thick} at=0,0,0 color={c}"
    def both(points, c, thick=0.14):
        return [plate(points, c, thick), plate([(1 - a, b) for a, b in points], c, thick)]
    long = outfit in ("chinese", "egyptian")
    hem = 0.06 if long else 0.14
    wide = 0.28 if outfit == "chinese" else 0.22
    o = [plate([(0.33, 0.86), (0.42, 0.79), (0.58, 0.79), (0.67, 0.86), (0.7, 0.5), (0.5 + 0.26, hem), (0.5 - 0.26, hem), (0.3, 0.5)], main)]
    reach = {"roman": 0.6, "inca": 0.58, "egyptian": 0.66}.get(outfit, 0.4)  # sleeves: short or long
    o += both([(0.35, 0.86), (0.18, 0.76), (0.18 - (0.7 - reach) * 0.3, reach), (0.18 - (0.7 - reach) * 0.3 + (wide if outfit == "chinese" else 0.15), reach - 0.04), (0.34, 0.66)], main)
    o += [plate([(0.24, hem + 0.05), (0.76, hem + 0.05), (0.77, hem - 0.01), (0.23, hem - 0.01)], trim, 0.16)]
    if outfit != "inca":
        o += [plate([(0.3, 0.5), (0.7, 0.5), (0.71, 0.43), (0.29, 0.43)], {"norse": "leather", "chinese": "gold", "celtic": "leather"}.get(outfit, second), 0.17)]
    if outfit == "roman":
        o += [plate([(0.62, 0.9), (0.78, 0.8), (0.86, 0.2), (0.7, 0.12), (0.66, 0.5), (0.32, 0.8), (0.36, 0.88)], "red", 0.165), "ball at=0.66,0.8,0 size=0.11,0.11,0.18 color=gold"]
    elif outfit == "celtic":
        o += [plate([(0.31 + 0.13 * k, 0.74), (0.34 + 0.13 * k, 0.74), (0.34 + 0.13 * k, 0.2), (0.31 + 0.13 * k, 0.2)], "moss", 0.15) for k in range(4) if k not in ()]
        o += [plate([(0.28, y), (0.72, y), (0.72, y - 0.03), (0.28, y - 0.03)], "moss", 0.155) for y in (0.66, 0.34)] + ["ball at=0.5,0.76,0 size=0.13,0.13,0.18 color=orange"]
    elif outfit == "inca":
        for r, y in enumerate((0.5, 0.42, 0.34)):
            o += [plate([(0.27 + 0.0767 * k, y), (0.27 + 0.0767 * (k + 1), y), (0.27 + 0.0767 * (k + 1), y - 0.08), (0.27 + 0.0767 * k, y - 0.08)], ("black", "gold", "cream")[(k + r) % 3], 0.16) for k in range(6)]
        o += [plate([(0.36, 0.84), (0.42, 0.78), (0.58, 0.78), (0.64, 0.84), (0.6, 0.7), (0.4, 0.7)], "turquoise", 0.17)]
    elif outfit == "egyptian":
        o += [plate([(0.3, 0.87), (0.42, 0.79), (0.58, 0.79), (0.7, 0.87), (0.72, 0.72), (0.5, 0.62), (0.28, 0.72)], "gold", 0.17), plate([(0.35, 0.82), (0.43, 0.76), (0.57, 0.76), (0.65, 0.82), (0.65, 0.76), (0.5, 0.69), (0.35, 0.76)], "turquoise", 0.19),
              plate([(0.45, 0.43), (0.55, 0.43), (0.57, 0.14), (0.43, 0.14)], "blue", 0.18)]
    elif outfit == "norse":
        o += both([(0.44, 0.8), (0.34, 0.9), (0.14, 0.78), (0.16, 0.66), (0.3, 0.68), (0.42, 0.72)], "fur", 0.17) + ["ball at=0.5,0.465,0 size=0.1,0.1,0.18 color=iron"]
    elif outfit == "chinese":
        o += [plate([(0.4, 0.84), (0.46, 0.84), (0.62, 0.5), (0.55, 0.5)], "gold", 0.17), plate([(0.6, 0.84), (0.54, 0.84), (0.4, 0.55), (0.45, 0.5)], "gold", 0.165)]
    return o


def palette():
    """Every colour once, so that the models find their materials there, in whatever order they are made."""
    for k, text in enumerate(("".join(f"color c{i} {c} rough=0.95\n" for i, c in enumerate(SKIN + BLUSH + HAIR)),
                              "".join(f"color {n} {c}{'' if 'glow' in c else ' rough=0.95'}\n" for n, c in {**CLOTH, **FACE, **VOID}.items()))):
        names = re.findall(r"^color (\w+)", text, re.M)
        boxes = "".join(f"box at={i % 8 * 0.1},0.1,{i // 8 * 0.1} size=0.1 color={n}\n" for i, n in enumerate(names))
        tool("model_write", dict(name=f"pe_palette_{k}", source=f'model pe_palette_{k} "the colours of the people"\n{STYLE}\n{text}{boxes}', overwrite=True, colours=64))


if __name__ == "__main__":
    words = sys.argv[1:]
    joints()
    palette()
    for name, about, parts, tone, shade, single in jobs():
        if words and not any(re.fullmatch(w.replace("*", ".*"), name) for w in words):
            continue
        tool("model_write", dict(name=name, source=write(name, about, parts, tone, shade), overwrite=True, colours=32))
        if single:  # only its pieces are used: neither the rig nor all of them together
            if "_arm_" not in name:
                fit(offsets(name))
            tool("rig_delete", dict(name=name))
            tool("prefab_delete", dict(name=name))
        print(name, "made", flush=True)
    for outfit in OUTFITS[1:]:
        name, lines = "i_o_" + outfit, "\n".join(icon(outfit))
        if not words or any(re.fullmatch(w.replace("*", ".*"), name) for w in words):
            tool("model_write", dict(name=name, source=f'model {name} "{outfit} clothes"\n{STYLE}\n{colours(lines, None, None)}{lines}', overwrite=True, colours=32))
            print(name, "made", flush=True)
