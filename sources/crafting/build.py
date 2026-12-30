#!/usr/bin/env python3
"""Makes the pictures of the crafting loop: ores, land materials, stations, blocks and copper tools.
Run it from the repository's top folder: python3 sources/crafting/build.py [names]
It goes through the engine's own tools (tools/cubiq tool ...), and may be run again after a change here."""
import json, os, re, subprocess, sys

GAME = "game"
only = set(sys.argv[1:])
FLAT = "style painted round=0 shade=0 light=0 edges=0 grain=0 patina=0 warm=0"


def tool(name, args):
    r = subprocess.run(["tools/cubiq", "tool", name, json.dumps(args), "--project", GAME, "--no-render"], capture_output=True, text=True)
    if r.returncode:
        sys.exit(f"{name} {args.get('name')}: {(r.stdout + r.stderr)[-900:]}")
    return r.stdout


def want(name):
    return not only or name in only


# ---------------------------------------------------------------- what the ground and the new blocks are made of
MATERIALS = [
    dict(name="copper_ore", color="#4f9a76", roughness=0.6, variation=0.4),
    dict(name="obsidian", color="#241a35", roughness=0.12, variation=0.12),
    dict(name="tar", color="#17130f", roughness=0.18, variation=0.1),
    dict(name="amber", color="#e8962a", roughness=0.15, emission=0.25, variation=0.12),
    dict(name="amber_light", color="#ffb347", roughness=0.3, emission=0.95, variation=0.08),
    dict(name="ice_crystal", color="#a9e6ff", roughness=0.06, emission=0.15, variation=0.08),
    dict(name="ice_brick", color="#bfe6f5", roughness=0.08, variation=0.06),
    dict(name="ice_seam", color="#8cc3dc", roughness=0.2, variation=0.05),
    dict(name="obsidian_seam", color="#4a3a68", roughness=0.35, variation=0.08),
    dict(name="thatch", color="#c9a24e", roughness=0.95, variation=0.28),
    dict(name="tar_wood", color="#2e2620", roughness=0.55, variation=0.18),
    dict(name="flax_bloom", color="#6f8fe0", roughness=0.9, variation=0.1),
    dict(name="flax_stem", color="#8a9a4a", roughness=0.9, variation=0.15),
    dict(name="ember_bed", color="#ff7a2a", roughness=0.8, emission=0.9, variation=0.35),
]

box = lambda m, a, b: {"shape": {"kind": "box", "min": a, "max": b}, "material": m}
ball = lambda m, c, r: {"shape": {"kind": "sphere", "center": c, "radius": r}, "material": m}


def cube(m):
    return [box(m, [0, 0, 0], [1, 1, 1])]


def bricks(m, seam):
    """Cut blocks with thin lines between them, on all sides."""
    e, out = 0.0625, cube(m)
    for y in (0, 0.5):
        out.append(box(seam, [0, y, 0], [1, y + e, 1]))
    for lo, at in ((e, 0), (0.5 + e, 0.5)):
        hi = lo + 0.5 - e
        out += [box(seam, [at, lo, 0], [at + e, hi, 1]), box(seam, [0, lo, at], [1, hi, at + e])]
    return out


def planks(m, seam):
    out = cube(m)
    for y in (0, 0.25, 0.5, 0.75):
        out.append(box(seam, [0, y, 0], [1, y + 0.0625, 1]))
    return out


def lamp(m, frame):
    e, out = 0.125, cube(m)
    for a in (0, 1 - e):
        for b in (0, 1 - e):
            out += [box(frame, [a, 0, b], [a + e, 1, b + e]), box(frame, [0, a, b], [1, a + e, b + e]), box(frame, [a, b, 0], [a + e, b + e, 1])]
    return out


def flax():
    out = []
    for x, z, h in ((0.2, 0.3, 0.75), (0.5, 0.15, 0.6), (0.75, 0.4, 0.85), (0.35, 0.6, 0.9), (0.65, 0.75, 0.7), (0.15, 0.8, 0.6), (0.85, 0.85, 0.75)):
        out += [box("flax_stem", [x, 0, z], [x + 0.0625, h, z + 0.0625]), box("flax_bloom", [x - 0.0625, h, z - 0.0625], [x + 0.125, h + 0.125, z + 0.125])]
    return out


def crystals():
    out = []
    for x, z, w, h in ((0.35, 0.35, 0.3, 0.95), (0.1, 0.55, 0.2, 0.55), (0.65, 0.15, 0.2, 0.65), (0.6, 0.65, 0.25, 0.45), (0.15, 0.1, 0.15, 0.35)):
        out += [box("ice_crystal", [x, 0, z], [x + w, h * 0.75, z + w]), box("ice_crystal", [x + w / 4, h * 0.75, z + w / 4], [x + w * 0.75, h, z + w * 0.75])]
    return out


PREFABS = {
    # blocks, and the picture of each in the bag
    "i_obsidian": cube("obsidian"),
    "i_obsidian_brick": bricks("obsidian", "obsidian_seam"),
    "i_ice_brick": bricks("ice_brick", "ice_seam"),
    "i_thatch": planks("thatch", "lib_wood_dark")[:1] + [box("lib_wood_dark", [0, 0.44, 0], [1, 0.5, 1])],
    "i_tar_planks": planks("tar_wood", "tar"),
    "i_amber_lamp": lamp("amber_light", "lib_wood_dark"),
    # what stands on the land
    "b_flax": flax(),
    "b_ice": crystals(),
    "b_amber": [box("lib_bark", [0.1, 0, 0.1], [0.9, 0.35, 0.9]), box("lib_bark", [0.2, 0.35, 0.2], [0.75, 0.6, 0.7]),
                ball("amber", [0.75, 0.45, 0.3], 0.2), ball("amber", [0.3, 0.55, 0.75], 0.22), ball("amber", [0.45, 0.68, 0.4], 0.16)],
    # the stations, one block each; the front is where z is small, as with the kiln
    "i_forge": [
        box("rock", [0, 0, 0], [1, 0.5, 1]), box("city_steel", [0, 0.44, 0], [1, 0.5, 1]),
        box("ember_bed", [0.1, 0.5, 0.55], [0.9, 0.56, 0.9]), box("rock", [0, 0.5, 0.5], [0.1, 0.7, 1]), box("rock", [0.9, 0.5, 0.5], [1, 0.7, 1]),
        box("rock", [0, 0.5, 0.9], [1, 1, 1]), box("city_beam", [0.3, 0.5, 0.12], [0.7, 0.62, 0.4]),
        box("city_steel", [0.4, 0.62, 0.18], [0.62, 0.75, 0.34]), box("city_steel", [0.15, 0.75, 0.12], [0.85, 0.88, 0.4]),
        box("ember_bed", [0.35, 0.12, 0], [0.65, 0.32, 0.06]),
    ],
    "i_loom": [
        box("city_beam", [0, 0, 0.05], [0.12, 1, 0.2]), box("city_beam", [0.88, 0, 0.05], [1, 1, 0.2]),
        box("city_beam", [0, 0, 0.2], [0.12, 0.12, 1]), box("city_beam", [0.88, 0, 0.2], [1, 0.12, 1]),
        box("city_beam", [0, 0.12, 0.85], [0.12, 0.5, 1]), box("city_beam", [0.88, 0.12, 0.85], [1, 0.5, 1]),
        box("city_planks", [0, 0.88, 0], [1, 1, 0.25]), box("city_planks", [0, 0.44, 0.8], [1, 0.56, 1]), box("city_planks", [0, 0.12, 0.05], [1, 0.25, 0.2]),
        box("city_beam", [0.12, 0.25, 0.1], [0.88, 0.88, 0.14]), # (no gaps: a click must not go through)
    ] + [box("city_rope", [x / 16, 0.25, 0.06], [(x + 1) / 16, 0.88, 0.18]) for x in range(3, 13, 2)]
      + [box("cloth_white", [0.18, 0.25, 0.06], [0.82, 0.56, 0.18]), box("flax_bloom", [0.18, 0.37, 0.05], [0.82, 0.44, 0.19])],
}

# ---------------------------------------------------------------- things, in Clay
def lump(a, b):
    return f"""color a {a}
color b {b}
ball at=0,0.24,0 size=0.62,0.46,0.5 sides=6 color=a
ball at=0.16,0.42,0.1 size=0.34,0.3,0.3 sides=5 color=b
ball at=-0.2,0.18,0.18 size=0.3,0.28,0.26 sides=5 color=b"""


def bar(a, b):
    return f"""color a {a}
color b {b}
box base at=0,0,0 size=0.34,0.22,0.8 top=0.75 color=a
box base at=0,0,0 size=0.38,0.05,0.84 color=b"""


CLAY = {
    "i_raw_copper": ("a lump of copper ore, green on orange", lump("#c8743a", "#4f9a76")),
    "i_copper": ("a stamped bar of copper", bar("#e08a4a", "#a8562a")),
    "i_steel": ("a stamped bar of steel", bar("#6f86a6", "#3f4e66")),
    "i_amber": ("a drop of amber", "color a #e8962a glow=0.2\ncolor b #ffd078 glow=0.3\nball at=0,0.3,0 size=0.5,0.6,0.42 sides=7 color=a\nball at=0.08,0.42,0.14 size=0.22,0.26,0.2 sides=5 color=b"),
    "i_tar": ("a pot of tar", "color a #7b4f2e\ncolor b #17130f\ncyl at=0,0.21,0 r=0.27 height=0.42 color=a\ncyl at=0,0.42,0 r=0.22 height=0.07 color=b\nball at=0.26,0.3,0 size=0.12,0.3,0.14 color=b"),
    "i_ice_crystal": ("three splinters of ice", "color a #a9e6ff glow=0.15\ncolor b #6db8e0\nbox at=0,0.42,0 size=0.2,0.84,0.2 top=0.2 color=a\nbox at=0.2,0.26,0.05 size=0.16,0.52,0.16 top=0.2 color=b\nbox at=-0.2,0.2,0.06 size=0.16,0.4,0.16 top=0.2 color=b"),
    "i_flax": ("a bundle of flax", "color a #8a9a4a\ncolor b #6f8fe0\ncolor c #7b4f2e\ncyl at=0,0.32,0 r=0.1 height=0.64 color=a\ncyl at=0,0.24,0 r=0.13 height=0.08 color=c\nball at=0,0.7,0 size=0.3,0.2,0.3 color=b\nball at=0.16,0.6,0 size=0.16,0.14,0.16 color=b\nball at=-0.16,0.6,0.02 size=0.16,0.14,0.16 color=b"),
    "i_carbon": ("a pressed block of carbon", "color a #2b2b32\ncolor b #55566a\nbox base at=0,0,0 size=0.6,0.34,0.6 color=a\nbox base at=0,0.34,0 size=0.42,0.06,0.42 color=b"),
    "i_crystal": ("a cut crystal", "color a #e6d8ff glow=0.2\ncolor b #a58ae0\ncyl at=0,0.15,0 r=0.18 height=0.3 sides=6 color=b\ncyl at=0,0.4,0 r=0.28 height=0.22 sides=6 color=a\ncyl at=0,0.56,0 r=0.16 height=0.1 sides=6 color=b"),
    # the goods of the lands
    "i_olives": ("three olives on a twig", "color a #6a4a78\ncolor b #55733a\ncolor c #8a9a6a\ncyl at=0,0.5,0 r=0.03 height=0.5 color=b\nball at=-0.16,0.24,0.04 size=0.28,0.36,0.28 color=a\nball at=0.18,0.2,0.02 size=0.28,0.36,0.28 color=b\nball at=0.02,0.42,0.12 size=0.26,0.34,0.26 color=a\nball at=0.22,0.7,0 size=0.42,0.1,0.16 color=c\nball at=-0.22,0.66,0 size=0.4,0.1,0.16 color=c"),
    "i_olive_sapling": ("a young olive tree in a clod of earth", "color a #7b4f2e\ncolor b #8a9a6a\ncolor c #5c6b3e\nball at=0,0.14,0 size=0.44,0.28,0.4 sides=6 color=a\ncyl at=0,0.42,0 r=0.035 height=0.5 color=a\nball at=0.12,0.66,0 size=0.36,0.2,0.24 sides=6 color=b\nball at=-0.14,0.56,0.02 size=0.32,0.18,0.24 sides=6 color=c\nball at=0,0.82,0 size=0.26,0.24,0.22 sides=6 color=b"),
    "i_olive_oil": ("a jar of olive oil", "color a #bf6338\ncolor b #8a3f22\ncolor c #c9b13a\ncyl at=0,0.12,0 r=0.12 height=0.24 color=b\nball at=0,0.42,0 size=0.5,0.56,0.5 color=a\ncyl at=0,0.74,0 r=0.1 height=0.2 color=a\ncyl at=0,0.86,0 r=0.14 height=0.06 color=b\nball at=0,0.44,0.2 size=0.24,0.26,0.16 color=c\nbox at=0.24,0.68,0 size=0.05,0.28,0.07 color=b\nbox at=-0.24,0.68,0 size=0.05,0.28,0.07 color=b"),
    "i_vervain": ("a bunch of vervain, tied", "color a #4f7a3f\ncolor b #8a7ad0\ncolor c #b8955a\ncyl at=0,0,0 r=0.03 height=0.6 color=a\ncyl at=-0.12,0.02,0 r=0.025 height=0.52 color=a\ncyl at=0.12,0.02,0.02 r=0.025 height=0.5 color=a\nbox base at=0,0.2,0 size=0.34,0.07,0.1 color=c\nball at=0,0.72,0 size=0.12,0.34,0.12 color=b\nball at=-0.13,0.62,0 size=0.11,0.3,0.11 color=b\nball at=0.13,0.6,0.02 size=0.11,0.3,0.11 color=b\nball at=-0.22,0.4,0 size=0.22,0.08,0.12 color=a\nball at=0.22,0.38,0 size=0.22,0.08,0.12 color=a"),
    "i_vervain_seeds": ("a little heap of vervain seeds", "color a #6a5230\ncolor b #8a7ad0\nball at=-0.16,0.08,0.04 size=0.16,0.14,0.14 color=a\nball at=0.06,0.08,0.12 size=0.16,0.14,0.14 color=a\nball at=0.2,0.08,-0.06 size=0.16,0.14,0.14 color=a\nball at=0,0.18,0 size=0.16,0.14,0.14 color=a\nball at=0.02,0.08,-0.14 size=0.16,0.14,0.14 color=b"),
    "i_silver": ("a lump of silver", "color a #d3dae0\ncolor b #9aa6b2\nball at=0,0.2,0 size=0.5,0.36,0.42 color=a\nball at=0.16,0.16,0.12 size=0.3,0.26,0.28 color=b\nball at=-0.18,0.14,0.08 size=0.28,0.24,0.26 color=a\nball at=0.02,0.36,-0.04 size=0.26,0.2,0.24 color=a"),
    "i_nuts": ("three nuts in their shells", "color a #c9a468\ncolor b #a37f48\nball at=-0.14,0.12,0.06 size=0.22,0.22,0.2 color=a\nball at=0.02,0.13,0.06 size=0.24,0.24,0.22 color=a\nball at=0.14,0.12,-0.16 size=0.2,0.2,0.2 color=b\nball at=-0.02,0.12,-0.18 size=0.22,0.22,0.2 color=b\nball at=0.02,0.3,-0.04 size=0.2,0.2,0.2 color=a\nball at=0.17,0.3,-0.02 size=0.22,0.22,0.2 color=a"),
    "i_papyrus_map": ("a map on papyrus", "color a #dcc48c\ncolor b #a8793a\ncolor c #7a4a22\ncolor d #3f73a0\nbox base at=0,0.02,0 size=0.7,0.03,0.5 color=a\ncyl at=-0.36,0.02,0 r=0.06 height=0.1 color=b\nbox base at=-0.36,0,0 size=0.1,0.1,0.56 color=b\nbox base at=0.36,0,0 size=0.1,0.1,0.56 color=b\nbox base at=-0.08,0.05,0.05 size=0.06,0.02,0.34 color=d\nbox base at=0.02,0.05,-0.1 size=0.2,0.02,0.05 color=d\nbox base at=0.16,0.05,0.1 size=0.1,0.02,0.1 color=c"),
    "i_sugar_cane": ("three stalks of sugar cane, tied", "color a #9cbf4a\ncolor b #6f8f35\ncolor c #e0cf8a\ncolor d #b8955a\ncyl at=-0.12,0,0 r=0.055 height=0.8 color=a\ncyl at=0,0,0.05 r=0.055 height=0.9 color=a\ncyl at=0.12,0,-0.02 r=0.055 height=0.76 color=a\ncyl at=-0.12,0.26,0 r=0.065 height=0.04 color=c\ncyl at=0,0.3,0.05 r=0.065 height=0.04 color=c\ncyl at=0.12,0.24,-0.02 r=0.065 height=0.04 color=c\ncyl at=-0.12,0.54,0 r=0.065 height=0.04 color=c\ncyl at=0,0.6,0.05 r=0.065 height=0.04 color=c\ncyl at=0.12,0.52,-0.02 r=0.065 height=0.04 color=c\nbox base at=0,0.4,0 size=0.38,0.07,0.2 color=d\nball at=0.1,0.86,0.05 size=0.26,0.08,0.1 color=b\nball at=-0.16,0.8,0.02 size=0.24,0.08,0.1 color=b"),
    "i_barley": ("a sheaf of barley", "color a #d9b45a\ncolor b #a9853f\ncyl at=-0.16,0,0 r=0.022 height=0.62 color=b\nball at=-0.16,0.7,0 size=0.12,0.36,0.12 color=a\ncyl at=0,0,0.05 r=0.022 height=0.7 color=b\nball at=0,0.7799999999999999,0.05 size=0.12,0.36,0.12 color=a\ncyl at=0.16,0,-0.02 r=0.022 height=0.6 color=b\nball at=0.16,0.6799999999999999,-0.02 size=0.12,0.36,0.12 color=a\ncyl at=-0.07,0,-0.1 r=0.022 height=0.66 color=b\nball at=-0.07,0.74,-0.1 size=0.12,0.36,0.12 color=a\ncyl at=0.09,0,-0.1 r=0.022 height=0.64 color=b\nball at=0.09,0.72,-0.1 size=0.12,0.36,0.12 color=a\nbox base at=0,0.24,0 size=0.42,0.07,0.24 color=b"),
    "i_beer": ("a wooden mug of beer", "color a #8a5a34\ncolor b #3c4046\ncolor c #f3e6bf\ncyl at=0,0,0 r=0.24 height=0.6 color=a\ncyl at=0,0.08,0 r=0.255 height=0.06 color=b\ncyl at=0,0.44,0 r=0.255 height=0.06 color=b\nball at=0,0.62,0 size=0.48,0.2,0.48 color=c\nball at=0.12,0.68,0.08 size=0.2,0.16,0.2 color=c\nbox base at=0.33,0.14,0 size=0.07,0.34,0.08 color=a\nbox base at=0.27,0.42,0 size=0.14,0.07,0.08 color=a\nbox base at=0.27,0.13,0 size=0.14,0.07,0.08 color=a"),
    "i_boat": ("a small boat with a striped sail", "color a #8a5a34\ncolor b #efe6d2\ncolor c #b5282c\nball at=0,0.14,0 size=0.96,0.28,0.4 color=a\nbox base at=-0.42,0.14,0 size=0.07,0.3,0.07 color=a\nbox base at=0.42,0.14,0 size=0.07,0.3,0.07 color=a\ncyl at=0,0.2,0 r=0.03 height=0.75 color=a\nbox base at=0.02,0.4,0 size=0.05,0.42,0.6 color=b\nbox base at=0.02,0.4,0.15 size=0.06,0.42,0.12 color=c\nbox base at=0.02,0.4,-0.15 size=0.06,0.42,0.12 color=c"),
    "i_healing_draught": ("a round clay flask with a green drink", "color a #a8643c\ncolor b #6fae4a\ncolor c #d8c49a\nball at=0,0.26,0 size=0.5,0.5,0.5 color=a\nball at=0,0.27,0.05 size=0.44,0.3,0.46 color=b\ncyl at=0,0.46,0 r=0.09 height=0.16 color=a\ncyl at=0,0.6,0 r=0.12 height=0.05 color=c\ncyl at=0,0.64,0 r=0.07 height=0.1 color=c"),
    "i_cloth": ("a folded cloth", "color a #efe6d2\ncolor b #6f8fe0\nbox base at=0,0,0 size=0.7,0.12,0.5 color=a\nbox base at=0,0.12,0 size=0.66,0.05,0.47 color=b\nbox base at=0,0.17,0 size=0.7,0.12,0.5 color=a"),
}


def copper_tools():
    for what in ("pick", "axe", "shovel"):
        text = open(f"{GAME}/assets/clay/i_iron_{what}.clay").read()
        text = re.sub(r"^style .*$", FLAT, text, flags=re.M).replace("i_iron_", "i_copper_").replace("a iron", "a copper")
        for part, colour in {"metal": "#e08a4a", "edge": "#a8562a", "grip": "#3f7a5c", "shaft": "#7b4f2e", "band": "#3a2a22"}.items():
            text = re.sub(rf"^color {part} .*$", f"color {part} {colour}", text, flags=re.M)
        yield f"i_copper_{what}", text


# Armour, in the shapes of the leather one: cloth, and the better cloth and leather.
SETS = {
    "linen": dict(main="#e9dfc8", dark="#b4a586", trim="#5f7fd6", metal="#c8962e"),
    "weave": dict(main="#5b4f9e", dark="#352c68", trim="#bfe6ff", metal="#e6d8ff"),
    "bonehide": dict(main="#6b3f2a", dark="#33201a", trim="#efe6d2", metal="#c9bfa8"),
}


def armour():
    worn = {"a": "main", "d": "dark", "l": "trim", "g": "metal"}
    for name, colours in SETS.items():
        for piece in ("helmet", "plate", "legs", "boots"):
            text = open(f"{GAME}/assets/clay/i_hide_{piece}.clay").read()
            for part in ("main", "dark", "trim"):
                text = re.sub(rf"^color {part} .*$", f"color {part} {colours[part]}", text, flags=re.M)
            yield f"i_{name}_{piece}", re.sub(r"^style .*$", FLAT, text, flags=re.M).replace("i_hide_", f"i_{name}_").replace('"hide', f'"{name}')
        for piece in ("helmet", "chest", "belly", "arm", "thigh", "knee", "boot"):
            text = open(f"{GAME}/assets/clay/a_hide_{piece}.clay").read()
            for part, kind in worn.items():
                text = re.sub(rf"^color {part} .*$", f"color {part} {colours[kind]}", text, flags=re.M)
            text = re.sub(r"^style .*$", "style painted round=0.006 shade=0 light=0 edges=0 grain=0 patina=0 warm=0", text, flags=re.M)
            yield f"a_{name}_{piece}", text.replace("a_hide_", f"a_{name}_").replace('"hide', f'"{name}')


if __name__ == "__main__":
    for m in MATERIALS:
        if want(m["name"]):
            tool("material_define", m)
    for name, parts in PREFABS.items():
        if want(name):
            tool("prefab_from_shapes", dict(name=name, parts=parts, description="Loamhold's own " + name[2:].replace("_", " "), overwrite=True))
    clay = [(n, f'model {n} "{about}"\n{FLAT}\n{text}') for n, (about, text) in CLAY.items()] + list(copper_tools()) + list(armour())
    for name, text in clay:
        if want(name):
            tool("model_write", dict(name=name, source=text, overwrite=True, colours=6))
            print("made", name)
