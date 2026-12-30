#!/usr/bin/env python3
"""Makes the pictures of the volcano land: its boss, the Monkey King, the fire demon, the guardian lions, suits,
trophy, blocks and goods. Run it from the repository's top folder: python3 sources/volcano/build.py [names]
It goes through the engine's own tools (tools/cubiq tool ...), and may be run again after a change here."""
import json, os, re, subprocess, sys

GAME = "game"
only = set(sys.argv[1:])
FLAT = "style painted round=%s shade=0 light=0 edges=0 grain=0 patina=0 warm=0"


def tool(name, args):
    r = subprocess.run([os.environ.get("CUBIQ", "tools/cubiq"), "tool", name, json.dumps(args), "--project", GAME, "--no-render"], capture_output=True, text=True)
    if r.returncode:
        sys.exit(f"{name} {args.get('name')}: {(r.stdout + r.stderr)[-1500:]}")
    return r.stdout


def want(name):
    return not only or name in only


MATERIALS = [
    dict(name="red_lacquer", color="#a3271d", roughness=0.35, variation=0.06),
    dict(name="jade_tile", color="#2f7f66", roughness=0.35, variation=0.12),
    dict(name="paper_lamp", color="#ff6a2a", roughness=0.7, emission=0.85, variation=0.06),
    dict(name="cinnabar", color="#d8301f", roughness=0.3, variation=0.2),
    dict(name="sulfur", color="#dfe02c", roughness=0.6, variation=0.25),
]

box = lambda m, a, b: {"shape": {"kind": "box", "min": a, "max": b}, "material": m}
cube = lambda m: [box(m, [0, 0, 0], [1, 1, 1])]


def planks(m, seam):
    return cube(m) + [box(seam, [0, y, 0], [1, y + 0.0625, 1]) for y in (0, 0.25, 0.5, 0.75)]


def tea(size, leaves, bloom=()):
    """A clipped tea bush: two or three cushions of dark leaves, light tips where it is ready to pick."""
    w, h = size
    a, b = 0.5 - w / 2, 0.5 + w / 2
    out = [box("lib_bark", [0.44, 0, 0.44], [0.56, h * 0.4, 0.56]), box("lib_leaf_dark", [a, h * 0.25, a], [b, h * 0.8, b])]
    if w > 0.3:
        out.append(box("lib_leaf_dark", [a + 0.1, h * 0.8, a + 0.1], [b - 0.1, h, b - 0.1]))
    out += [box(leaves, [x, y, z], [x + 0.125, y + 0.125, z + 0.125]) for x, y, z in bloom]
    return out


TIPS = [(0.15, 0.7, 0.2), (0.45, 0.8, 0.3), (0.7, 0.7, 0.15), (0.25, 0.8, 0.6), (0.6, 0.8, 0.65), (0.8, 0.55, 0.5), (0.05, 0.5, 0.55), (0.45, 0.6, 0.85), (0.4, 0.55, 0.02)]

PREFABS = {
    # sulfur: a yellow crust with needles on black rock
    "b_sulfur": [box("basalt", [0.05, 0, 0.05], [0.95, 0.35, 0.95]), box("sulfur", [0.12, 0.3, 0.15], [0.88, 0.45, 0.85])] + [
        box("sulfur", [x, 0.4, z], [x + w, 0.4 + h, z + w]) for x, z, w, h in
        ((0.4, 0.35, 0.2, 0.45), (0.18, 0.55, 0.16, 0.25), (0.68, 0.22, 0.14, 0.3), (0.62, 0.62, 0.18, 0.2), (0.22, 0.2, 0.12, 0.15))]
        + [box("sulfur", [0.02, 0.05, 0.4], [0.1, 0.25, 0.7]), box("sulfur", [0.5, 0.1, 0.9], [0.8, 0.3, 0.98])],
    # the wild tea bush (white flowers), and how it grows at home
    "b_tea": tea((0.9, 0.85), "cloth_white", TIPS[:4]) + [box("lib_leaf_light", [x, y, z], [x + 0.125, y + 0.125, z + 0.125]) for x, y, z in TIPS[4:]],
    "b_tea1": tea((0.25, 0.3), "lib_leaf_light"),
    "b_tea2": tea((0.5, 0.5), "lib_leaf_light"),
    "b_tea3": tea((0.8, 0.75), "lib_leaf_light", TIPS[5:7]),
    "b_tea4": tea((0.85, 0.85), "lib_leaf_light", TIPS),
    # the cloth in a shrine: it hangs from a gold rail, white, with a hem like fire
    "b_hung_cloth": [box("city_gold", [0, 0.88, 0.44], [1, 0.96, 0.56]), box("cloth_white", [0.12, 0.2, 0.46], [0.88, 0.9, 0.54]),
                     box("paper_lamp", [0.12, 0.08, 0.46], [0.88, 0.2, 0.54]), box("red_lacquer", [0.12, 0.72, 0.45], [0.88, 0.8, 0.55]),
                     box("paper_lamp", [0.4, 0.4, 0.45], [0.6, 0.6, 0.55])],
    "i_red_planks": planks("red_lacquer", "su_wine"),
    # splinters of cinnabar on dark stone
    "b_cinnabar": [box("basalt", [0.05, 0, 0.1], [0.95, 0.3, 0.9])] + [
        box("cinnabar", [x, 0.2, z], [x + w, 0.2 + h, z + w]) for x, z, w, h in
        ((0.35, 0.35, 0.3, 0.7), (0.12, 0.5, 0.2, 0.4), (0.65, 0.2, 0.2, 0.5), (0.6, 0.62, 0.22, 0.3), (0.2, 0.15, 0.15, 0.25))],
}
# pieces that fall when the dead city breaks: the size of the others'
for i, m in enumerate(("city_plaster", "red_lacquer", "city_blocks", "jade_tile", "glass"), 1):
    PREFABS[f"chunk_lanternfall_{i}"] = [box(m, [0, 0, 0], [0.75, 0.625, 0.75]), box(m, [0.125, 0.5, 0.125], [0.625, 0.875, 0.5])]

# ---------------------------------------------------------------- the boss: 5 m tall, in armour of scales
BULL = """
color hide #4a1c18 rough=0.8
color dark #1d1516 rough=0.7
color iron #3a3a44 rough=0.45
color gold #e0a63a rough=0.35
color red #b0261c rough=0.7
color fire #ff7a1f glow=1
color bone #efe2c0 rough=0.5
meant head=1 arm=2 leg=2
part hips at=0,1.95,0
  ball at=0,0.02,0 size=0.95,0.75,1.1 color=hide
  box at=0,0.2,0 size=1.02,0.26,1.2 round=0.08 color=gold
  ball at=0.5,0.18,0 size=0.22,0.4,0.42 color=gold
  ball at=0.58,0.18,0 size=0.14,0.22,0.24 color=fire
  hull 0.42,0.1,-0.24 0.42,0.1,0.24 0.5,-0.85,-0.2 0.5,-0.85,0.2 0.34,0.1,0 0.42,-0.95,0 color=red
  hull 0.36,0.1,0.3 -0.36,0.1,0.3 0.42,-0.6,0.74 -0.42,-0.6,0.74 0.3,0.1,0.56 -0.3,0.1,0.56 pair color=iron
  box at=0,-0.12-0.2*i,0.6+0.07*i size=0.84,0.05,0.14 turn=0,18,0 copies=3 pair color=gold
  hull -0.4,0.1,-0.3 -0.4,0.1,0.3 -0.5,-0.7,-0.26 -0.5,-0.7,0.26 -0.3,0.1,0 color=red
part spine on hips at=0,0.3,0
  ball at=0,0.25,0 size=0.85,0.85,1.0 color=hide
  box at=0.04,0.1+0.2*i,0 size=0.9,0.15,1.02 round=0.07 copies=3 color=iron
part chest on spine at=0,0.5,0
  ball at=0,0.5,0 size=1.25,1.3,1.8 color=hide
  hull 0.55,0.0,-0.5 0.55,0.0,0.5 0.72,0.5,-0.55 0.72,0.5,0.55 0.4,0.95,-0.6 0.4,0.95,0.6 0.2,0.2,-0.7 0.2,0.2,0.7 round=0.05 color=iron
  hull 0.62,0.86,-0.5 0.62,0.86,0.5 0.72,0.78,-0.5 0.72,0.78,0.5 0.78,0.3,0 0.7,0.22,0 0.6,0.5,0 color=gold
  ball at=0.76,0.6,0 size=0.12,0.26,0.26 color=fire
  hull -0.45,0.95,-0.6 -0.45,0.95,0.6 -0.72,0.5,-0.4 -0.72,0.5,0.4 -0.6,0,-0.4 -0.6,0,0.4 -0.2,0.4,0 color=iron
  ball at=0,0.92,0.95 size=0.95,0.6,0.75 pair color=gold
  ball at=0.05,0.86,1.02 size=0.8,0.5,0.74 pair color=iron
  hull 0,1.05,1.0 0.16,0.95,1.05 -0.16,0.95,1.05 0,1.5,1.38 pair color=bone
  hull -0.55,0.98,-0.42 -0.55,0.98,0.42 -0.85,-0.4,-0.6 -0.85,-0.4,0.6 -0.95,-1.5,-0.7 -0.95,-1.5,0.7 -0.66,0.9,0 -1.02,-1.7,0 color=red
part neck on chest at=0.12,0.95,0
  ball at=0,0.08,0 size=0.75,0.6,0.8 color=hide
  hull -0.2+0.0*i,0.1,-0.2 -0.2,0.1,0.2 -0.55,0.55-0.35*i,0 -0.15,0.5-0.3*i,0 copies=3 color=fire
part head on neck at=0.12,0.2,0
  ball at=0.05,0.3,0 size=0.8,0.72,0.78 color=hide
  hull 0.2,0.42,-0.26 0.2,0.42,0.26 0.72,0.18,-0.2 0.72,0.18,0.2 0.72,-0.08,-0.2 0.72,-0.08,0.2 0.1,-0.05,-0.26 0.1,-0.05,0.26 round=0.05 color=hide
  box at=0.72,0.06,0 size=0.14,0.24,0.42 round=0.05 color=dark
  ring at=0.8,-0.08,0 r=0.11 thick=0.045 turn=90,0,0 color=gold
  ball at=0.4,0.36,0.24 size=0.1,0.1,0.12 pair color=fire
  hull 0.46,0.5,0.1 0.46,0.42,0.12 0.3,0.56,0.36 0.3,0.46,0.38 0.2,0.5,0.2 pair color=dark
  hull 0,0.4,0.34 0,0.28,0.36 -0.08,0.42,0.78 -0.1,0.3,0.74 0.1,0.34,0.5 pair color=hide
  tube 0,0.55,0.26 0.02,0.68,0.66 0.12,1.0,0.92 0.3,1.42,0.8 r=0.15,0.14,0.09,0.015 pair color=bone
  ball at=0.02,0.62,0.46 size=0.34,0.32,0.12 pair color=gold
  box at=0.04,0.62,0 size=0.62,0.12,0.6 round=0.04 color=gold
  hull 0.3-0.24*i,0.6,-0.12 0.3-0.24*i,0.6,0.12 0.1-0.24*i,0.6,0 0.12-0.34*i,1.18-0.14*i,0 copies=3 color=fire
  hull 0.55,-0.06,-0.12 0.55,-0.06,0.12 0.35,-0.06,0 0.5,-0.42,0 color=fire
part arm on chest at=0.02,0.72,0.98 pair
  tube 0,0,0 0,-0.62,0 r=0.27,0.23 color=hide
part elbow on arm at=0,-0.66,0
  tube 0,0,0 0,-0.62,0 r=0.23,0.2 color=hide
  cyl 0,-0.14,0 0,-0.56,0 r=0.27 color=iron
  cyl 0,-0.5,0 0,-0.6,0 r=0.29 color=gold
part hand on elbow at=0,-0.68,0
  ball at=0,-0.14,0 size=0.46,0.42,0.4 color=dark
part staff_r on hand_r at=0,-0.14,0
  cyl -1.3,0,0 1.5,0,0 r=0.085 color=iron
  cyl 1.3,0,0 1.75,0,0 r=0.15 color=gold
  cyl -1.4,0,0 -1.05,0,0 r=0.13 color=gold
  tube 1.7,0,0 1.85,0.28*i-0.28,0.0 2.4,0.34*i-0.34,0 r=0.08,0.07,0.012 copies=3 color=bone
part leg on hips at=0,-0.05,0.36 pair
  tube 0,0,0 0,-0.85,0 r=0.32,0.24 color=hide
part knee on leg at=0,-0.9,0
  ball at=0.06,0.02,0 size=0.5,0.46,0.5 color=gold
  tube 0,0,0 0,-0.75,0 r=0.22,0.17 color=hide
  cyl 0,-0.2,0 0,-0.6,0 r=0.24 color=iron
part foot on knee at=0,-0.88,0
  hull 0.36,-0.12,-0.2 0.36,-0.12,0.2 -0.22,-0.12,-0.2 -0.22,-0.12,0.2 0.2,0.16,-0.15 0.2,0.16,0.15 -0.16,0.18,-0.14 -0.16,0.18,0.14 color=dark
"""

# ---------------------------------------------------------------- people, on the body everyone has
def body(main, dark, belt, sleeve, palm, boot, **more):
    x = dict(hips="", spine="", chest="", head="", arm="", elbow="", hand="", leg="", knee="", foot="", neck="")
    x.update(more)
    return f"""
part hips at=0,0.84,0
  box at=0,0.05,0 size=0.255,0.24,0.42 round=0.03 color={dark}
  box at=0,0.135,0 size=0.27,0.06,0.435 round=0.015 color={belt}
{x['hips']}
part spine on hips at=0,0.16,0
  box at=0,0.09,0 size=0.245,0.24,0.41 round=0.03 color={main}
{x['spine']}
part chest on spine at=0,0.17,0
  box at=0,0.13,0 size=0.27,0.3,0.45 round=0.04 color={main}
{x['chest']}
part neck on chest at=0,0.25,0
  cyl at=0,0.02,0 r=0.075 height=0.08 color={main}
part head on neck at=0,0.02,0
{x['head']}
part arm on chest at=0,0.22,0.285 pair
  box at=0,-0.1,0 size=0.145,0.31,0.135 round=0.03 color={sleeve}
{x['arm']}
part elbow on arm at=0,-0.25,0
  box at=0,-0.09,0 size=0.13,0.25,0.125 round=0.025 color={sleeve}
{x['elbow']}
part hand on elbow at=0,-0.202,0
  box at=0.005,-0.055,0 size=0.13,0.13,0.12 round=0.03 color={palm}
{x['hand']}
part leg on hips at=0,-0.01,0.105 pair
  box at=0,-0.19,0 size=0.19,0.43,0.185 round=0.03 color={dark}
{x['leg']}
part knee on leg at=0,-0.394,0
  box at=0,-0.14,0 size=0.175,0.35,0.175 round=0.025 color={dark}
  box at=0,-0.24,0 size=0.195,0.17,0.19 round=0.02 color={boot}
{x['knee']}
part foot on knee at=0,-0.336,0
  box at=0.04,-0.035,0 size=0.28,0.13,0.19 round=0.03 color={boot}
{x['foot']}
"""


MONKEY_HEAD = """  box at=0,0.15,0 size=0.31,0.31,0.31 round=0.06 color=fur
  box at=0.13,0.13,0 size=0.1,0.22,0.24 round=0.04 color=face
  box at=0.18,0.07,0 size=0.08,0.1,0.16 round=0.03 color=face
  box at=0.185,0.17,0.06 size=0.02,0.05,0.05 pair color=red
  ball at=0,0.15,0.18 size=0.1,0.16,0.08 pair color=face
  box at=0,0.27,0 size=0.34,0.06,0.34 round=0.02 color=gold
  ball at=0.17,0.29,0 size=0.05,0.09,0.09 color=red
  tube 0.08,0.3,0.06 0.02,0.52,0.12 -0.2,0.74,0.2 -0.48,0.72,0.28 r=0.022,0.02,0.018,0.008 pair color=red"""

SKIRT = """  hull 0.14,0.1,-0.21 0.14,0.1,0.21 0.18,-0.26,-0.25 0.18,-0.26,0.25 -0.14,0.1,-0.21 -0.14,0.1,0.21 -0.18,-0.26,-0.25 -0.18,-0.26,0.25 color=gold
  box at=0.17,-0.02,-0.14+0.14*i size=0.03,0.16,0.035 copies=3 color=dark
  box at=-0.17,-0.05,-0.14+0.14*i size=0.03,0.16,0.035 copies=3 color=dark
  box at=0,-0.04,0.22 size=0.05,0.16,0.04 pair color=dark"""

WUKONG = """
color fur #b9772e
color face #f0c79a
color gold #f0b63c
color red #c22a20
color dark #2b2126
""" + body("gold", "red", "red", "fur", "face", "dark", hips=SKIRT,
           chest="""  hull 0.15,0.28,-0.2 0.15,0.28,0.2 0.16,0.16,0 -0.15,0.28,-0.2 -0.15,0.28,0.2 -0.16,0.14,0 0,0.3,0.26 0,0.3,-0.26 color=red
  hull -0.13,0.26,-0.16 -0.13,0.26,0.16 -0.24,-0.35,-0.2 -0.24,-0.35,0.2 -0.17,0.2,0 -0.3,-0.4,0 color=red""",
           head=MONKEY_HEAD, elbow="  box at=0,-0.15,0 size=0.15,0.1,0.145 round=0.02 color=gold") + """
part cudgel_r on hand_r at=0,-0.07,0
  cyl -0.75,0,0 0.75,0,0 r=0.03 color=red
  cyl 0.55,0,0 0.8,0,0 r=0.042 color=gold
  cyl -0.8,0,0 -0.55,0,0 r=0.042 color=gold
part tail on hips at=-0.13,0.02,0
  tube 0,0,0 -0.2,-0.1,0 -0.42,0.05,0 -0.5,0.34,0 -0.38,0.48,0 r=0.035,0.035,0.03,0.03,0.02 color=fur
"""

EMBER = """
color skin #5a211b rough=0.9
color coal #231a1c rough=0.9
color fire #ff7a1f glow=1
color gold #c8902e
color bone #e6d8b0
""" + body("skin", "coal", "gold", "skin", "coal", "coal",
           hips="  hull 0.14,0.12,-0.12 0.14,0.12,0.12 0.17,-0.3,-0.1 0.17,-0.3,0.1 0.12,0.12,0 0.13,-0.34,0 color=gold",
           chest="""  box at=0.135,0.16,0 size=0.02,0.2,0.035 color=fire
  box at=0.135,0.2,0.09 size=0.02,0.035,0.16 color=fire
  box at=0.135,0.09,-0.08 size=0.02,0.035,0.18 color=fire
  hull 0.1,0.26,0.24 -0.1,0.26,0.24 0,0.2,0.38 0,0.46,0.4 pair color=coal""",
           spine="  box at=0.125,0.07,0.04 size=0.02,0.1,0.03 color=fire",
           head="""  box at=0,0.15,0 size=0.31,0.31,0.31 round=0.045 color=skin
  box at=0.16,0.18,0.075 size=0.02,0.05,0.075 pair color=fire
  box at=0.165,0.06,0 size=0.03,0.055,0.2 color=coal
  hull 0.17,0.03,0.09 0.19,0.03,0.07 0.17,0.03,0.05 0.18,0.13,0.07 pair color=bone
  hull 0.1,0.26,0.1 0.02,0.26,0.13 0.1,0.26,0.16 0.16,0.5,0.17 pair color=bone
  hull 0.1-0.1*i,0.28,-0.07 0.1-0.1*i,0.28,0.07 0-0.1*i,0.28,0 0.02-0.13*i,0.58-0.06*i,0 copies=3 color=fire""",
           elbow="  box at=0.05,-0.08,0 size=0.05,0.16,0.03 color=fire\n  box at=0,-0.16,0 size=0.145,0.05,0.14 color=gold",
           hand="  hull 0.05,-0.1,-0.05+0.05*i 0.02,-0.1,-0.03+0.05*i 0.03,-0.1,-0.06+0.05*i 0.06,-0.19,-0.05+0.05*i copies=3 color=bone",
           knee="  box at=0.09,-0.05,0 size=0.02,0.14,0.03 color=fire")

MONK = """
color robe #d9822b
color skin #5a211b rough=0.9
color coal #231a1c rough=0.9
color fire #ff7a1f glow=1
color red #c22a20
color bone #e6d8b0
""" + body("robe", "coal", "red", "robe", "skin", "coal",
           hips="  hull 0.14,0.12,-0.21 0.14,0.12,0.21 0.2,-0.4,-0.22 0.2,-0.4,0.22 -0.14,0.12,-0.21 -0.14,0.12,0.21 -0.2,-0.4,-0.22 -0.2,-0.4,0.22 color=robe",
           chest="""  hull 0.145,0.28,0.2 0.145,0.28,0.05 0.145,-0.06,-0.2 0.145,-0.06,-0.08 0.12,0.28,0.2 0.12,-0.06,-0.2 color=red
  ball at=0.15,0.24-0.035*i*i+0.035*i,-0.15+0.075*i size=0.06 copies=5 color=bone
  box at=0.15,0.13,0.1 size=0.02,0.13,0.03 color=fire""",
           head="""  box at=0,0.15,0 size=0.29,0.31,0.29 round=0.08 color=skin
  box at=0.15,0.17,0.07 size=0.02,0.035,0.075 pair color=fire
  ball at=0.13,0.27,-0.04+0.08*i size=0.05 copies=2 color=fire
  hull 0.14,0.05,0.07 0.16,0.05,0 0.14,0.05,-0.07 0.15,-0.12,0 0.1,0.0,0 color=bone""",
           elbow="  box at=0,-0.13,0 size=0.145,0.16,0.14 color=red",
           hand="  ball at=0.02,-0.06,0 size=0.16,0.15,0.14 color=fire")

HORNED = EMBER.replace("""  hull 0.1,0.26,0.1 0.02,0.26,0.13 0.1,0.26,0.16 0.16,0.5,0.17 pair color=bone
""", """  tube 0.03,0.24,0.14 0.04,0.3,0.32 0.12,0.42,0.42 0.3,0.56,0.42 r=0.07,0.06,0.045,0.01 pair color=bone
  box at=0.17,0.07,0 size=0.14,0.13,0.2 round=0.03 color=coal
  tube 0.25,0.06,0.04 0.29,0,0.03 0.28,-0.04,0 0.29,0,-0.03 0.25,0.06,-0.04 r=0.014 color=gold
""").replace('0,0.2,0.38 0,0.46,0.4 pair color=coal', '0,0.12,0.42 0,0.52,0.44 pair color=gold')

CLOUD_SUIT = """
color main #f0b63c
color dark #b3261e
color white #f6f1e6
color blue #6fa8d8
color fur #a8662a
""" + body("main", "dark", "blue", "main", "fur", "white", hips=SKIRT.replace("gold", "main").replace("dark", "fur"),
           chest="""  ball at=0.06,0.27,0.14 size=0.24,0.12,0.26 pair color=white
  ball at=-0.08,0.27,0.12 size=0.22,0.12,0.24 pair color=white
  hull -0.13,0.24,-0.18 -0.13,0.24,0.18 -0.22,-0.3,-0.24 -0.22,-0.3,0.24 -0.17,0.2,0 -0.3,-0.36,0 color=dark""",
           head="""  box at=0,0.15,0 size=0.31,0.31,0.31 round=0.05 color=fur
  box at=0.14,0.13,0 size=0.07,0.2,0.23 round=0.03 color=white
  box at=0.18,0.16,0.06 size=0.02,0.05,0.05 pair color=dark
  box at=0,0.27,0 size=0.34,0.06,0.34 round=0.02 color=main
  tube 0.08,0.3,0.06 0.02,0.5,0.12 -0.2,0.68,0.2 -0.42,0.64,0.28 r=0.024,0.022,0.02,0.01 pair color=dark""",
           elbow="  box at=0,-0.15,0 size=0.155,0.08,0.15 round=0.02 color=blue",
           foot="  ball at=0,-0.05,0.09 size=0.22,0.13,0.12 color=white\n  ball at=-0.1,-0.05,0 size=0.14,0.13,0.22 color=white")

LION_SUIT = """
color main #c22a20
color dark #6e1717
color gold #f0b63c
color white #f6f1e6
color jade #2f8f72
color fire #ffa22a glow=1
""" + body("main", "dark", "jade", "main", "gold", "gold",
           chest="""  ball at=0,0.24,0.2 size=0.36,0.2,0.24 pair color=gold
  ball at=0.1,0.2,0 size=0.2,0.18,0.34 color=gold
  ball at=0.17,0.1,0 size=0.08,0.1,0.1 color=jade""",
           head="""  box at=0,0.15,0 size=0.32,0.31,0.32 round=0.05 color=main
  ball at=-0.06,0.15+0.12*i,0.17 size=0.24,0.14,0.14 copies=2 pair color=gold
  ball at=-0.14,0.1+0.14*i,0 size=0.16,0.17,0.34 copies=2 color=gold
  box at=0.17,0.08,0 size=0.1,0.12,0.26 round=0.03 color=white
  box at=0.2,0.06,0 size=0.07,0.04,0.2 color=dark
  ball at=0.2,0.15,0 size=0.08,0.07,0.1 color=jade
  ball at=0.16,0.22,0.08 size=0.07,0.09,0.09 pair color=fire
  box at=0.17,0.285,0.08 size=0.06,0.035,0.11 pair color=white
  ball at=0.05,0.34,0.13 size=0.09,0.12,0.09 pair color=main
  ball at=0.08,0.35,0 size=0.12,0.1,0.1 color=jade""",
           elbow="  ball at=0,-0.16,0 size=0.17,0.1,0.17 color=white",
           hand="  hull 0.05,-0.1,-0.05+0.05*i 0.02,-0.1,-0.03+0.05*i 0.03,-0.1,-0.06+0.05*i 0.07,-0.17,-0.05+0.05*i copies=3 color=white",
           knee="  ball at=0,-0.16,0 size=0.22,0.09,0.22 color=white",
           hips="  tube -0.13,0.05,0 -0.3,0.02,0 -0.42,0.16,0 r=0.03,0.03,0.04 color=main\n  ball at=-0.46,0.24,0 size=0.16,0.2,0.16 color=gold")

LION = """
color stone %s
color shade %s
color eye %s
box base at=0,0,0 size=1.5,0.5,1.0 round=0.03 color=shade
box base at=0,0.5,0 size=1.35,0.12,0.88 round=0.02 color=stone
ball at=-0.3,0.98,0 size=0.75,0.8,0.7 color=stone
ball at=0.05,1.25,0 size=0.6,0.95,0.62 color=stone
tube -0.45,0.75,0.3 -0.1,0.72,0.36 0.1,0.68,0.34 r=0.17,0.14,0.12 pair color=stone
tube 0.2,1.35,0.22 0.3,1.0,0.24 0.34,0.7,0.24 r=0.13,0.11,0.12 pair color=stone
ball at=0.42,0.74,-0.24 size=0.3,0.26,0.3 color=shade
ball at=0.16,1.78,0 size=0.72,0.68,0.7 color=stone
ball at=0.3*cos(40+i*40)*0.7-0.02,1.72,0.36*sin(40+i*40) size=0.2 copies=8 color=shade
ball at=0.24*cos(45*i)-0.06,1.98,0.3*sin(45*i) size=0.18 copies=8 color=shade
ball at=-0.2,1.4+0.16*i,0.2 size=0.22 copies=3 pair color=shade
box at=0.52,1.66,0 size=0.26,0.26,0.4 round=0.05 color=stone
box at=0.6,1.58,0 size=0.14,0.16,0.42 color=eye
box at=0.62,1.68,0.09*(i-1.5) size=0.12,0.07,0.05 copies=4 color=stone
box at=0.62,1.49,0 size=0.16,0.06,0.44 round=0.02 color=stone
ball at=0.64,1.78,0 size=0.14,0.13,0.24 color=shade
ball at=0.49,1.86,0.15 size=0.1,0.1,0.12 pair color=eye
hull 0.56,1.9,0.06 0.56,1.95,0.06 0.42,2.0,0.3 0.42,1.94,0.32 0.4,1.92,0.1 pair color=shade
tube -0.6,0.85,0 -0.8,1.15,0 -0.7,1.45,0 -0.55,1.55,0 r=0.1,0.13,0.14,0.05 color=shade
"""

ARM = """
color sleeve %s
color cuff %s
color trim %s
color hand %s
box at=0,0.125,-0.1875 size=0.25,0.25,0.375 round=0 color=sleeve
box at=0,0.125,0.0625 size=0.25,0.25,0.125 round=0 color=cuff
box at=0,0.125,0.15625 size=0.25,0.25,0.0625 round=0 color=trim
box at=0,0.125,0.28125 size=0.25,0.25,0.1875 round=0 color=hand
"""

FAN = """
color leaf #3f9a4a
color rib #c8e06a
color grip #b3261e
color gold #f0b63c
plate 0,0.12 0.2,0.24 0.34,0.5 0.3,0.82 0.14,1.02 0,1.1 -0.14,1.02 -0.3,0.82 -0.34,0.5 -0.2,0.24 smooth plane=side thick=0.05 color=leaf
plate 0,0.1 0.03,0.6 0,1.08 -0.03,0.6 plane=side thick=0.08 color=rib
cyl 0,0.24+0.18*i,0 0.22-0.02*i,0.4+0.18*i,0 r=0.035 copies=4 color=rib
cyl 0,0.24+0.18*i,0 -0.22+0.02*i,0.4+0.18*i,0 r=0.035 copies=4 color=rib
cyl 0,-0.2,0 0,0.16,0 r=0.03 color=grip
ball at=0,-0.22,0 size=0.09 color=gold
ball at=0,0.15,0 size=0.1,0.07,0.1 color=gold
"""

def head_of(suit):
    """A suit's own head, for its picture in the bag."""
    lines = suit.split("\n")
    i = next(k for k, l in enumerate(lines) if l.startswith("part head"))
    j = next(k for k in range(i + 1, len(lines)) if lines[k].startswith("part "))
    used = " ".join(lines[i + 1:j])
    return "\n".join([l for l in lines if l.startswith("color ") and "color=" + l.split()[1] in used] + lines[i + 1:j])


# name: (what it is, text, options)
CLAY = {
    "boss_bull": ("the Bull Demon King: a horned giant in black iron scales, his mane on fire, a trident in his hand", FLAT % 0.01 + BULL, 8),
    "wukong": ("the Monkey King: golden mail, a tiger skirt, two long feathers and his iron staff", FLAT % 0.012 + WUKONG, 6),
    "zombie_ember": ("a fire demon: a burnt body with embers in its cracks and a head of flame", FLAT % 0.012 + EMBER, 6),
    "zombie_monk": ("a demon monk: a burnt body in an orange robe, embers for fists", FLAT % 0.012 + MONK, 6),
    "zombie_horned": ("a lieutenant of the Bull Demon King: horns, a gold ring in the nose, gold on the shoulders", FLAT % 0.012 + HORNED, 6),
    "suit_cloudstride": ("a golden monkey king's suit with clouds at the shoulders and feet", FLAT % 0.012 + CLOUD_SUIT, 6),
    "suit_emberpaw": ("a festival lion's suit: red cloth, golden curls, ember eyes", FLAT % 0.012 + LION_SUIT, 6),
    "arm_cloudstride": ("cloudstride sleeve", FLAT % 0 + ARM % ("#f0b63c", "#6fa8d8", "#b3261e", "#a8662a"), 4),
    "arm_emberpaw": ("emberpaw sleeve", FLAT % 0 + ARM % ("#c22a20", "#f6f1e6", "#2f8f72", "#f0b63c"), 4),
    "guardian_lion": ("a stone guardian lion on its block, one paw on a ball", FLAT % 0.01 + LION % ("#8d9096", "#5f636b", "#3a3a40"), 3),
    "guardian_lion_lit": ("the same lion awake: eyes and mouth on fire", FLAT % 0.01 + LION.replace("color eye %s", "color eye %s glow=1") % ("#8d9096", "#5f636b", "#ff7a1f"), 3),
    "wp_palm_fan": ("the palm-leaf fan that puts out mountains", FLAT % 0 + FAN, 4),
    "i_palm_fan": ("the palm-leaf fan", FLAT % 0 + FAN, 4),
    "i_su_cloudstride": ("the head of the Cloudstride suit", FLAT % 0.012 + "\n" + head_of(CLOUD_SUIT), 5),
    "i_su_emberpaw": ("the head of the Emberpaw suit", FLAT % 0.012 + "\n" + head_of(LION_SUIT), 6),
    "i_sulfur": ("a lump of sulfur, yellow needles on dark stone", FLAT % 0 + "\ncolor a #dfe02c\ncolor b #b3b01a\ncolor c #34323a\nball at=0,0.14,0 size=0.6,0.28,0.5 sides=6 color=c\nbox at=0,0.4,0 size=0.2,0.5,0.2 top=0.3 color=a\nbox at=0.17,0.3,0.06 size=0.17,0.34,0.17 top=0.3 color=b\nbox at=-0.18,0.3,0.05 size=0.18,0.36,0.18 top=0.3 color=a", 3),
    "i_tea_leaves": ("two leaves and a bud of tea", FLAT % 0 + "\ncolor a #3f8f4a\ncolor b #8fc95a\ncolor c #2c6536\ncyl 0,0,0 0,0.4,0 r=0.03 color=c\nball at=0.2,0.42,0 size=0.42,0.2,0.1 turn=0,0,35 color=a\nball at=-0.2,0.42,0 size=0.42,0.2,0.1 turn=0,0,-35 color=a\nball at=0,0.62,0 size=0.14,0.42,0.1 color=b", 3),
    "i_tea_seeds": ("three round tea seeds", FLAT % 0 + "\ncolor a #7b4a2a\ncolor b #a8703c\nball at=-0.16,0.14,0 size=0.28,0.28,0.28 color=a\nball at=0.16,0.14,0.02 size=0.28,0.28,0.28 color=b\nball at=0,0.36,0 size=0.28,0.28,0.28 color=a", 2),
    "i_rock_tea": ("a bowl of dark tea on its saucer", FLAT % 0 + "\ncolor a #f3efe4\ncolor b #a8431c\ncolor c #2f6fa8\ncyl at=0,0.04,0 r=0.36 height=0.06 color=a\ncyl 0,0.07,0 0,0.42,0 r=0.15,0.3 color=a\ncyl at=0,0.3,0 r=0.27 height=0.06 color=c\ncyl at=0,0.42,0 r=0.25 height=0.04 color=b", 3),
    "i_fire_cloth": ("a folded white cloth with a glowing hem", FLAT % 0 + "\ncolor a #f6f1e6\ncolor b #ff7a2a glow=0.7\ncolor c #a3271d\nbox base at=0,0,0 size=0.72,0.13,0.5 color=a\nbox base at=0,0.13,0 size=0.68,0.05,0.47 color=b\nbox base at=0,0.18,0 size=0.72,0.13,0.5 color=a\nbox base at=0,0.31,0 size=0.16,0.04,0.5 color=c", 3),
    "i_cinnabar": ("three splinters of cinnabar", FLAT % 0 + "\ncolor a #e0402c\ncolor b #8e1a14\nbox at=0,0.42,0 size=0.22,0.84,0.22 top=0.2 color=a\nbox at=0.2,0.26,0.05 size=0.18,0.52,0.18 top=0.2 color=b\nbox at=-0.2,0.2,0.06 size=0.18,0.4,0.18 top=0.2 color=b", 2),
    "i_fireworks": ("a bundle of rockets", FLAT % 0 + "\ncolor a #c22a20\ncolor b #f0b63c\ncolor c #7b4f2e\ncyl at=0,0.42,-0.17+0.17*i r=0.085 height=0.46 copies=3 color=a\ncyl -0,0.65,-0.17+0.17*i 0,0.82,-0.17+0.17*i r=0.1,0 copies=3 color=b\ncyl at=0,0.4,-0.17+0.17*i r=0.09 height=0.08 copies=3 color=b\ncyl at=-0.08,0.2,-0.17+0.17*i r=0.02 height=0.5 copies=3 color=c", 3),
    "p_rocket": ("one rocket", FLAT % 0 + "\ncolor a #c22a20\ncolor b #f0b63c\ncyl -0.18,0,0 0.14,0,0 r=0.06 color=a\ncyl 0.14,0,0 0.3,0,0 r=0.075,0 color=b\ncyl -0.5,0,0 -0.1,0,0 r=0.015 color=b", 2),
    "su_cloud": ("a small golden cloud to stand on", FLAT % 0 + "\ncolor a #fff2cc glow=0.25\ncolor b #f3cf86\nball at=0,0.16,0 size=1.3,0.36,1.0 color=a\nball at=0.35,0.2,0.25 size=0.6,0.4,0.55 pair color=a\nball at=-0.4,0.2,0.2 size=0.6,0.36,0.5 pair color=b\nball at=-0.85,0.16,0 size=0.6,0.24,0.35 color=b", 2),
}

# Bodies move with the clips of one built alike: { its rig, names of joints that differ, clips (all when none) }
CLIPS = {
    "boss_bull": ("boss_dune", {}, None),
    "zombie_ember": ("zombie_smith", {}, None),
    "zombie_monk": ("zombie_smith", {}, None),
    "zombie_horned": ("zombie_smith", {}, None),
    "suit_cloudstride": ("suit_harebell", {}, None),
    "suit_emberpaw": ("suit_harebell", {}, None),
    "wukong": ("hero_smith", {"belly": "spine", "torso": "chest"}, ["idle", "walk", "run", "sprint", "jump", "fall", "hurt", "cast", "call", "spin", "slam", "slash", "staff", "cheer", "use"]),
}


def clips(name):
    like, other, some = CLIPS[name]
    path = f"{GAME}/assets/rigs/{name}.toml"
    mine = open(path).read()
    mine = re.split(r"^\[+clips", mine, flags=re.M)[0]
    parts = set(re.findall(r'^name = "(.*)"', mine, re.M))
    theirs = open(f"{GAME}/assets/rigs/{like}.toml").read()
    out = []
    for block in re.split(r"^(?=\[)", theirs, flags=re.M):
        head = re.match(r"\[+clips\.([\w-]+)(?:\.tracks\.(\w+))?", block)
        if not head:
            continue
        clip, part = head.group(1), head.group(2)
        if some and clip not in some:
            continue
        if part:
            to = other.get(part, part)
            if to not in parts:
                continue
            block = block.replace(".tracks." + part, ".tracks." + to, 1)
        out.append(block)
    open(path, "w").write(mine + "".join(out))


if __name__ == "__main__":
    for m in MATERIALS:
        if want(m["name"]):
            tool("material_define", m)
    for name, parts in PREFABS.items():
        if want(name):
            tool("prefab_from_shapes", dict(name=name, parts=parts, description="Loamhold's own " + name.split("_", 1)[1].replace("_", " "), overwrite=True))
    for name, (about, text, colours) in CLAY.items():
        if want(name):
            print(name, tool("model_write", dict(name=name, source=f'model {name} "{about}"\n{text}', overwrite=True, colours=colours))[:int(os.environ.get("SAY", 0))])
            if name in CLIPS:
                clips(name)
