"""The materials of the lands, written straight into game/materials.toml.
Numbers are permanent; ours are 2300 to 2599, and 1281 to 1629 for the pictures of things. Run: python3 sources/lands/materials.py"""
import json, os, re

TOP = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FILE = os.path.join(TOP, "game/materials.toml")

T = lambda t, size=None: dict(texture=t, relief=1.0, round=0.0, **({"size": size} if size else {}))
G = lambda length, density, tip: dict(kind="grass", length=length, density=density, tip_color=tip)

# `liquid` plants: the engine lets everybody walk through a liquid. Someone wades in it only when 0.45 m of
# it stands in the middle of the body, so no column of a plant holds more than 0.375 m (plants.py).
NEW = {
    # the plains: Rome (its dark stone is the volcano's "basalt")
    "meadow": dict(color="#7d9440", variation=0.16, surface=T("turf"), strands=G(0.2, 0.8, "#aeb45c")),
    "wheat_stem": dict(color="#dba83a", variation=0.18, liquid=True),
    "wheat_ear": dict(color="#ffd055", variation=0.16, liquid=True),
    "tall_blade": dict(color="#b4c25c", variation=0.2, liquid=True),
    "tall_tip": dict(color="#e6dc96", variation=0.16, liquid=True),
    "wheat_ground": dict(color="#b79a4c", variation=0.16, surface=T("turf"), strands=dict(kind="grass", length=0.75, width=0.012, density=0.9, bend=0.35, tip_color="#f0d680")),
    "grass_ground": dict(color="#7f9440", variation=0.16, surface=T("turf"), strands=dict(kind="grass", length=0.75, width=0.012, density=0.9, bend=0.6, tip_color="#d8cc84")),
    "poppy": dict(color="#d9361f", variation=0.12, liquid=True),
    "travertine": dict(color="#e4d8bd", roughness=0.8, variation=0.07, surface=T("stone_blocks", 2.0)),
    "marble": dict(color="#ece5d6", roughness=0.5, variation=0.1, surface=T("concrete", 2.0)),
    "stucco": dict(color="#e9dcc0", variation=0.05, surface=T("concrete", 2.0)),
    "roman_red": dict(color="#94321f", variation=0.07, surface=T("concrete", 2.0)),
    "roman_ochre": dict(color="#d59a3a", variation=0.06, surface=T("concrete", 2.0)),
    "terracotta": dict(color="#bf6338", variation=0.1, surface=T("roof_tiles")),
    "tufa": dict(color="#8c7a5e", variation=0.12, surface=T("concrete", 2.0)),
    "tufa_dark": dict(color="#5f5343", variation=0.14, surface=T("stone_blocks", 2.0)),
    "bronze": dict(color="#b5803a", roughness=0.4, variation=0.08),
    "cypress": dict(color="#2f5a30", variation=0.15, surface=T("foliage")),
    "olive_leaf": dict(color="#8a9a6a", variation=0.15, surface=T("foliage")),
    "roman_concrete": dict(color="#a89f92", roughness=0.95, variation=0.14, surface=T("concrete", 1.0)),
    "olive_fruit": dict(color="#4a2f52", roughness=0.35, variation=0.12),
    # the forest: the Celts
    "moss_ground": dict(color="#4f6e33", variation=0.2, surface=T("turf"), strands=G(0.1, 0.9, "#7f9a4a")),
    "fern": dict(color="#6f9a2a", variation=0.2, liquid=True),
    "fern_tip": dict(color="#b2cc4a", variation=0.16, liquid=True),
    "bone_wood": dict(color="#d9d2bf", roughness=0.85, variation=0.1, surface=T("concrete", 1.0)),
    "bone_wood_dark": dict(color="#a79f8a", roughness=0.9, variation=0.12, surface=T("concrete", 1.0)),
    "oak_moss": dict(color="#6a7a3c", variation=0.2, surface=T("foliage")),
    "menhir": dict(color="#868b86", roughness=0.95, variation=0.14, surface=T("concrete", 2.0)),
    "menhir_dark": dict(color="#6e7571", roughness=0.95, variation=0.14, surface=T("concrete", 2.0)),
    "woad": dict(color="#2f5596", variation=0.1),
    "spiral_glow": dict(color="#9ff2c4", emission=0.9, variation=0.05),
    "barrow_earth": dict(color="#7d6248", variation=0.18, surface=T("concrete", 2.0)),
    "hemp_rope": dict(color="#c2a26a", variation=0.16),
    "vervain_bloom": dict(color="#a384ea", variation=0.14),
    # the mountains: the Inca (their gold is "sun_gold", their cloth the qompi)
    "inca_stone": dict(color="#9b9484", roughness=0.9, variation=0.1, surface=T("stone_blocks", 1.0)),
    "inca_dark": dict(color="#6f6a60", roughness=0.92, variation=0.12, surface=T("concrete", 2.0)),
    "sun_gold": dict(color="#f0b93a", roughness=0.3, emission=0.12, variation=0.06),
    "qompi_red": dict(color="#b5282c", variation=0.08),
    "qompi_gold": dict(color="#e8a92c", variation=0.08),
    "silver": dict(color="#d3dae0", roughness=0.25, variation=0.08),
    # the desert: Egypt (gold is "sun_gold", blue is "woad", linen "cloth_white" and "bone_wood")
    "egypt_stone": dict(color="#dcbd84", roughness=0.9, variation=0.08, surface=T("stone_blocks", 2.0)),
    "egypt_dark": dict(color="#a57f4e", roughness=0.92, variation=0.1, surface=T("concrete", 2.0)),
    "salt": dict(color="#f2eee8", roughness=0.7, variation=0.06),
    "papyrus": dict(color="#e2cf9a", variation=0.1),
    # the snowfields: the Norse (ice that shines is "su_ice", light timber "city_planks", roofs under "snow")
    "norse_wood": dict(color="#543a27", roughness=0.85, variation=0.12, surface=T("planks", 1.0)),
    "glacier": dict(color="#a3d3ea", roughness=0.3, variation=0.09),
    "sailcloth": dict(color="#e4d8ba", variation=0.08),
    "peat": dict(color="#3d2b20", roughness=0.98, variation=0.22),
}
FIRST, LAST = 2300, 2599


def text(name, id, m):
    m = dict(m)
    surface, strands = m.pop("surface", None), m.pop("strands", None)
    row = dict(id=id, name=name, description="", color=m.pop("color"), roughness=m.pop("roughness", 0.9), emission=m.pop("emission", 0.0), variation=m.pop("variation", 0.0), **m)
    out = "[[material]]\n" + "".join(f"{k} = {json.dumps(v)}\n" for k, v in row.items())
    for k, d in (("surface", surface), ("strands", strands)):
        if d:
            out += f"\n[material.{k}]\n" + "".join(f"{a} = {json.dumps(b)}\n" for a, b in d.items())
    return out


def write():
    s = open(FILE).read()
    parts = re.split(r"(?=^\[\[material\]\]\n)", s, flags=re.M)
    head, blocks = parts[0], parts[1:]
    key = lambda b: (int(re.search(r"^id = (\d+)", b, re.M).group(1)), re.search(r'^name = "(.*)"', b, re.M).group(1))
    known = {n: i for i, n in map(key, blocks)}
    taken = set(known.values())
    free = (i for i in range(FIRST, LAST + 1) if i not in taken)
    done = []
    for b in blocks:
        i, n = key(b)
        done.append((i, text(n, i, NEW[n]) if n in NEW else b.rstrip("\n") + "\n"))
    done += [(i, text(n, i, m)) for n, m in NEW.items() if n not in known for i in [next(free)]]
    open(FILE, "w").write(head.rstrip("\n") + "\n\n" + "\n".join(b for _, b in done))
    left = len(list(free))
    print(len(done), "materials,", left, "of our numbers left")


if __name__ == "__main__":
    write()
