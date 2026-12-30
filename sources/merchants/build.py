#!/usr/bin/env python3
"""Makes the wandering merchant, the piece of gold and the picture of the iron mine.
Run it from the repository's top folder: python3 sources/merchants/build.py [names]
Every colour is one that the task pictures (sources/task-art) already use, so none of it costs a new material."""
import json, os, re, subprocess, sys

GAME = "game"
only = set(sys.argv[1:])
FLAT = "style painted round=%s shade=0 light=0 edges=0 grain=0 patina=0 warm=0"

COLOURS = dict(bark="#6a4526", barkd="#4a2e18", barkl="#87592f", gold="#e8bc48", goldd="#c0902c", goldl="#f8dc7c", sack="#cdb184", cream="#f2e2bc", red="#c8283a",
               redd="#8e1c2a", teal="#356580", teall="#4f86a8", skin="#c99a5c", black="#14161a", iron="#4c535b", irond="#2e3338", ironl="#6e7680", steel="#c4ccd4", rust="#c67050", rustd="#a8583c", soil="#432c17", rock="#8d959b")

MERCHANT = """
part hips at=0,0.84,0
  box at=0,0.05,0 size=0.255,0.24,0.42 round=0.03 color=barkd
  box at=0,0.135,0 size=0.28,0.07,0.445 round=0.015 color=red
  box at=0.145,0.135,0 size=0.02,0.06,0.08 color=gold
  hull 0.14,0.1,0.2 0.14,0.1,0.03 0.19,-0.42,0.24 0.19,-0.42,0.06 -0.14,0.1,0.2 -0.14,0.1,0.03 -0.19,-0.42,0.24 -0.19,-0.42,0.03 pair color=teal
  box at=0,-0.4,0.15 size=0.39,0.035,0.19 pair color=goldd
  box at=0.03,0.02,0.255 size=0.14,0.16,0.08 round=0.02 color=barkl
  box at=0.105,0.03,0.255 size=0.02,0.04,0.03 color=gold
part spine on hips at=0,0.16,0
  box at=0,0.09,0 size=0.25,0.24,0.415 round=0.03 color=teal
  box at=0.115,0.08,0 size=0.03,0.24,0.13 color=cream
part chest on spine at=0,0.17,0
  box at=0,0.13,0 size=0.275,0.3,0.455 round=0.04 color=teal
  box at=0.125,0.1,0 size=0.03,0.24,0.13 color=cream
  box at=0.142,0.11,0.085 size=0.015,0.28,0.03 pair color=goldd
  ring r=0.17,0.19 thick=0.09,0.09 at=0,0.27,0 color=redd
  hull 0.13,0.27,0.1 0.17,0.27,0.1 0.13,0.27,0.02 0.17,0.27,0.02 0.15,-0.02,0.13 0.17,-0.02,0.13 0.15,-0.02,0.05 0.17,-0.02,0.05 color=redd
  box at=-0.27,0.1,0 size=0.26,0.52,0.42 round=0.03 color=bark
  box at=-0.41,0.02,0 size=0.05,0.24,0.28 round=0.02 color=barkl
  box at=-0.27,0.1,0.12 size=0.275,0.535,0.045 pair color=barkd
  cyl -0.27,0.44,-0.28 -0.27,0.44,0.28 r=0.095 color=red
  cyl -0.27,0.44,-0.29 -0.27,0.44,0.29 r=0.055 color=cream
  cyl -0.27,-0.21,-0.25 -0.27,-0.21,0.25 r=0.07 color=sack
  ball at=-0.3,0.08,0.26 size=0.16,0.2,0.12 color=gold
  box at=-0.27,0.02,-0.25 size=0.16,0.2,0.09 color=sack
part neck on chest at=0,0.25,0
  cyl at=0,0.02,0 r=0.075 height=0.08 color=skin
part head on neck at=0,0.02,0
  box at=0,0.15,0 size=0.3,0.31,0.3 round=0.045 color=skin
  box at=0.153,0.18,0.07 size=0.02,0.05,0.045 pair color=black
  box at=0.155,0.225,0.07 size=0.025,0.02,0.07 pair color=barkd
  box at=0.17,0.135,0 size=0.05,0.07,0.05 round=0.015 color=skin
  box at=-0.05,0.16,0 size=0.22,0.28,0.315 round=0.04 color=barkd
  box at=0.13,0.04,0 size=0.09,0.1,0.27 round=0.03 color=barkd
  hull 0.1,0.02,-0.1 0.1,0.02,0.1 0.18,0.02,-0.07 0.18,0.02,0.07 0.15,-0.13,0 color=barkd
  box at=0.165,0.09,0 size=0.04,0.03,0.18 color=barkd
  lathe 0,0.3 0.3,0.27 0.34,0.25 0.34,0.235 0,0.265 color=goldd
  lathe 0,0.5 0.13,0.48 0.17,0.29 0,0.29 color=goldd
  ring r=0.178 thick=0.025,0.055 at=0,0.315,0 color=red
  tube -0.05,0.32,0.17 -0.14,0.5,0.22 -0.28,0.62,0.24 r=0.02,0.035,0.006 color=teall
part arm on chest at=0,0.22,0.285 pair
  box at=0,-0.1,0 size=0.155,0.31,0.145 round=0.03 color=teal
part elbow on arm at=0,-0.25,0
  box at=0,-0.09,0 size=0.14,0.25,0.135 round=0.025 color=teal
  box at=0,-0.19,0 size=0.16,0.06,0.155 round=0.01 color=goldd
part hand on elbow at=0,-0.202,0
  box at=0.005,-0.055,0 size=0.13,0.13,0.12 round=0.03 color=skin
part leg on hips at=0,-0.01,0.105 pair
  box at=0,-0.19,0 size=0.19,0.43,0.185 round=0.03 color=barkd
part knee on leg at=0,-0.394,0
  box at=0,-0.14,0 size=0.175,0.35,0.175 round=0.025 color=barkd
  box at=0,-0.2,0 size=0.2,0.22,0.195 round=0.02 color=bark
part foot on knee at=0,-0.336,0
  box at=0.04,-0.035,0 size=0.28,0.13,0.19 round=0.03 color=bark
"""

CLAY = {
    "merchant": ("a wandering merchant with a full pack, a broad hat and a red scarf", MERCHANT, 0.012),
    "i_gold_bar": ("a lump of gold", """
ball at=0,0.24,0 size=0.64,0.46,0.5 sides=6 color=gold
ball at=0.17,0.4,0.1 size=0.34,0.3,0.3 sides=5 color=goldl
ball at=-0.2,0.18,0.18 size=0.3,0.28,0.26 sides=5 color=goldd
ball at=0.22,0.14,0.16 size=0.22,0.2,0.2 sides=5 color=goldd""", 0),
    "i_t_ironmine": ("a pick before a rock with rust in it, and bars of iron", """
box at=-0.12,0.32,0 size=0.36,0.64,0.86 color=rock
box at=-0.12,0.7,-0.05 size=0.3,0.14,0.5 color=rock
box at=0.07,0.2,0.14 size=0.06,0.4,0.36 color=black
box at=0.1,0.22,0.35 size=0.08,0.44,0.08 color=bark
box at=0.1,0.22,-0.07 size=0.08,0.44,0.08 color=bark
box at=0.1,0.45,0.14 size=0.08,0.08,0.54 color=bark
box at=0.08,0.6,0.1 size=0.06,0.1,0.2 color=rust
box at=0.08,0.34,-0.3 size=0.06,0.16,0.14 color=rust
box at=0.08,0.56,-0.26 size=0.06,0.08,0.16 color=rustd
box base at=0.26,0,-0.26 size=0.22,0.12,0.34 color=ironl
box base at=0.26,0.12,-0.26 size=0.16,0.1,0.28 color=steel""", 0),
}


def tool(name, args):
    r = subprocess.run(["tools/cubiq", "tool", name, json.dumps(args), "--project", GAME], capture_output=True, text=True)
    if r.returncode:
        sys.exit(f"{name} {args.get('name')}: {(r.stdout + r.stderr)[-1500:]}")
    return r.stdout


def clips(rig, like):
    """The movements of another rig with the same joints."""
    path = f"{GAME}/assets/rigs/{rig}.toml"
    mine = re.split(r"(?m)^\[clips\.", open(path).read())[0]
    other = open(f"{GAME}/assets/rigs/{like}.toml").read()
    first = re.search(r"(?m)^\[clips\.", other)
    open(path, "w").write(mine + other[first.start():])


for name, (about, text, soft) in CLAY.items():
    if not only or name in only:
        used = "".join(f"color {c} {h}\n" for c, h in COLOURS.items() if re.search(rf"color={c}\b", text))
        say = tool("model_write", dict(name=name, source=f'model {name} "{about}"\n{FLAT % soft}\n{used}{text.strip()}\n', overwrite=True, colours=16))
        print(name, say[:int(os.environ.get("SAY", 0))])
        if name == "merchant":
            clips(name, "town_villager")
