#!/usr/bin/env python3
"""Makes the models of what is worn in the utility slots (scripts/utility.luau), and the parts of the
heroes' rigs they hang on. Run it from the repository's top folder: python3 sources/utility/build.py [names]
It goes through the engine's own tools (tools/cubiq tool ...), and may be run again after a change here.
The same model is the picture in the bag, the thing on the ground and, smaller, the thing on the body (HANGS in scripts/gear.luau)."""
import glob, json, re, subprocess, sys

GAME = "game"
only = set(sys.argv[1:])
FLAT = "style painted round=0 shade=0 light=0 edges=0 grain=0 patina=0 warm=0"

CLAY = {
    "i_grapple": ("a grappling hook on a coil of rope", """
color r #c9a24e
color s #6d747c
ring r=0.2 thick=0.09,0.16 at=0,0.24,0 aim=right color=r
ring r=0.2 thick=0.11,0.05 at=0,0.24,0 aim=right color=r
cyl 0,0.36,0 0,0.72,0 r=0.035 color=s
tube 0,0.7,0 0.12,0.84,0 0.24,0.74,0 0.25,0.6,0 r=0.035,0.035,0.03,0.012 color=s
tube 0,0.7,0 -0.06,0.84,0.1 -0.12,0.74,0.2 -0.125,0.6,0.21 r=0.035,0.035,0.03,0.012 pair color=s
""", 2),
    "i_belt_lantern": ("a small copper oil lantern", """
color c #b5673a
color g #ffcf6a glow=0.9
cyl at=0,0.05,0 r=0.2 height=0.1 color=c
cyl at=0,0.29,0 r=0.15 height=0.38 color=g
box at=0.15*cos(i*90+45),0.29,0.15*sin(i*90+45) size=0.05,0.4,0.05 copies=4 color=c
cyl 0,0.48,0 0,0.64,0 r=0.21,0.06 color=c
ring r=0.09 thick=0.035 at=0,0.7,0 aim=front color=c
""", 2),
    "i_parachute": ("a bundle of patterned qompi cloth with straps", """
color a #c22a20
color b #f0b63c
color c #5e3a20
box at=0,0.3,0 size=0.3,0.52,0.52 round=0.08 color=a
box at=0,0.42,0 size=0.31,0.07,0.53 round=0.03 color=b
box at=0,0.18,0 size=0.31,0.07,0.53 round=0.03 color=b
box at=0,0.3,0.15 size=0.33,0.55,0.05 pair color=c
""", 3),
    "wu_parachute_open": ("a parachute of qompi cloth, open, with its cords", """
color a #c22a20
color b #f0b63c
color c #c9a24e
ball at=0,1.5,0 size=2.5,1.3,2.5 hollow=0.05 color=a
cut box at=0,0.75,0 size=4,1.5,4 color=a
paint box at=0,1.5,0 size=4,2,0.5 color=b
paint box at=0,1.5,0 size=0.5,2,4 color=b
tube 1.2*cos(i*45+22),1.52,1.2*sin(i*45+22) 0,0,0.14*(1-2*floor(i/4)) r=0.016 straight copies=8 color=c
""", 3),
    "i_silver_necklace": ("a silver chain with a crescent moon", """
color s #dfe8f2 metal=0.6
ring r=0.27 thick=0.04 at=0,0.42,0 aim=front color=s
ball at=0,0.13,0 size=0.06,0.25,0.25 color=s
cut ball at=0,0.2,0 size=0.2,0.2,0.2 color=s
""", 1),
    "i_sand_veil": ("a veil wound for the face, with a blue hem", """
color a #efe6d2
color b #2f6fb0
lathe 0.27,0 0.31,0.14 0.29,0.32 0.25,0.32 0.27,0.14 0.23,0 color=a
paint box at=0,0.05,0 size=1,0.05,1 color=b
paint box at=0,0.28,0 size=1,0.05,1 color=b
box at=-0.3,0.02,0.05 size=0.04,0.5,0.2 color=a
box at=-0.3,-0.2,0.05 size=0.05,0.05,0.21 color=b
""", 2),
    "i_smoke_pot": ("a clay pot with peat smouldering in it", """
color p #7b4f2e
color k #3a3a40
color e #ff7a1f glow=0.8
lathe 0,0 0.17,0 0.26,0.2 0.2,0.4 0.23,0.46 0.16,0.46 0.16,0.3 0,0.3 color=p
cyl at=0,0.36,0 r=0.16 height=0.12 color=k
ball at=0.05,0.42,0.04 size=0.14,0.08,0.12 color=e
ball at=0.24*cos(i*60),0.24,0.24*sin(i*60) size=0.09 copies=6 color=e
ring r=0.225 thick=0.03,0.05 at=0,0.44,0 color=k
""", 3),
    "i_fire_scarf": ("a red scarf with a golden hem, washed in fire", """
color a #e0402c
color b #f0b63c
ring r=0.24 thick=0.13,0.17 at=0,0.5,0 color=a
box at=0.27,0.24,0.1 size=0.07,0.46,0.18 turn=0,0,4 color=a
box at=0.24,0.3,-0.06 size=0.06,0.32,0.16 color=a
box at=0.275,0.05,0.1 size=0.08,0.07,0.19 color=b
box at=0.245,0.17,-0.06 size=0.07,0.06,0.17 color=b
""", 2),
}

# Two places at the neck and two at the belt: one of each for every slot. They have no shape of their own.
HANGERS = [("neck", "torso"), ("belt", "hips")]


def tool(name, args):
    r = subprocess.run(["tools/cubiq", "tool", name, json.dumps(args), "--project", GAME, "--no-render"], capture_output=True, text=True)
    if r.returncode:
        sys.exit(f"{name} {args.get('name')}: {(r.stdout + r.stderr)[-900:]}")
    return r.stdout


def hangers(path):
    text = open(path).read()
    if 'name = "neck_1"' in text:
        return
    new = "".join(f'[[parts]]\nname = "{n}_{i}"\nmodel = ""\nparent = "{on}"\npivot = [0.0, 0.0, 0.0]\noffset = [0.0, 0.0, 0.0]\n\n' for n, on in HANGERS for i in (1, 2))
    at = re.search(r"^\[+clips", text, re.M).start()
    open(path, "w").write(text[:at] + new + text[at:])


if __name__ == "__main__":
    for name, (about, text, colours) in CLAY.items():
        if not only or name in only:
            print(name, tool("model_write", dict(name=name, source=f'model {name} "{about}"\n{FLAT}{text}', overwrite=True, colours=colours))[:300])
    if not only or "rigs" in only:
        for path in [f"{GAME}/assets/rigs/player.toml"] + sorted(glob.glob(f"{GAME}/assets/rigs/hero_*.toml")):
            hangers(path)
