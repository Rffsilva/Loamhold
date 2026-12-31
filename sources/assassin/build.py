#!/usr/bin/env python3
"""Makes the assassin's knives and what it throws (Clay), and the pictures of the knives and skills (drawn here, dot by dot).
Run it from the repository's top folder: python3 sources/assassin/build.py [names]
How pictures become prefabs is shared with the wizard's build.py."""
import importlib.util, math, os, re, sys

spec = importlib.util.spec_from_file_location("wizard_build", os.path.join(os.path.dirname(os.path.abspath(__file__)), "../wizard/build.py"))
wizard = importlib.util.module_from_spec(spec)
spec.loader.exec_module(wizard)
Picture, GAME, only = wizard.Picture, wizard.GAME, wizard.only

COLORS = dict(wizard.COLORS, blade="#8b97a4", edge="#c8d0d8", bone="#d6a064")
GRIP = "cyl 0,-0.1,0 0,0.07,0 r=0.022 color={grip}\nbox at=0,-0.125,0 size=0.05,0.04,0.04 color={knob}\nbox at=0,0.085,0 size=0.17,0.032,0.05 color={guard}\n"
# (x is the way the edge looks, y the length of the blade)
BLADE = "hull 0.045,0.1,0 -0.045,0.1,0 0,0.1,0.018 0,0.1,-0.018 0.058,0.3,0 -0.034,0.34,0 0.022,{tip},0 0,0.3,0.015 0,0.3,-0.015 color={blade}\n"


def knife(about, extra="", grip="wrap", knob="iron", guard="iron", blade="edge", tip=0.5):
    body = (GRIP + BLADE).format(grip=grip, knob=knob, guard=guard, blade=blade, tip=tip) + extra
    used = [c for c in COLORS if re.search(rf"color={c}\b", body)]
    return about, "".join(f"color {c} {COLORS[c]}\n" for c in used) + body


CLAY = {
    "wp_wood_knives": knife("a wooden knife, carved from one piece", grip="wood", knob="wood", guard="wrap", blade="head", tip=0.44),
    "wp_stone_knives": knife("a knife of chipped stone, bound to a stick", "box at=0.04,0.2,0 size=0.03,0.05,0.03 color=dark\nbox at=-0.03,0.27,0 size=0.03,0.04,0.03 color=dark\n", knob="wood", guard="wrap", blade="grey", tip=0.46),
    "wp_iron_knives": knife("an iron knife with a groove along the blade", "box at=0.004,0.23,0 size=0.014,0.2,0.04 color=dark\n"),
    "wp_glow_knives": knife("an iron knife with a glowshard let into the blade", "box at=0.004,0.23,0 size=0.02,0.24,0.04 color=gem\nbox at=0,0.085,0 size=0.05,0.05,0.06 color=gem\n"),
    "wp_star_knives": knife("a starstone knife in a golden guard", "hull 0.02,0.6,0 0.05,0.32,0.01 -0.02,0.36,0.01 0.05,0.32,-0.01 -0.02,0.36,-0.01 color=star\nbox at=0.085,0.115,0 size=0.03,0.06,0.04 color=gold\nbox at=-0.085,0.115,0 size=0.03,0.06,0.04 color=gold\n",
                            grip="dark", knob="gold", guard="gold", blade="star", tip=0.55),
    "wp_heart_knives": knife("a heart knife: a splinter of the Loam Heart's core burns in the guard", "box at=0,0.09,0 size=0.07,0.07,0.07 color=core\nbox at=0.004,0.26,0 size=0.016,0.24,0.04 color=core\nbox at=0.09,0.125,0 size=0.03,0.08,0.04 color=gold\nbox at=-0.09,0.125,0 size=0.03,0.08,0.04 color=gold\n",
                             grip="dark", knob="core", guard="gold", blade="dark", tip=0.58),
    # what flies: forward is the way it goes
    "p_as_knife": ("a throwing knife", "color a #c8d0d8\ncolor b #643a22\nhull 0.28,0.05,0 0,0.09,0 0,0.01,0 0,0.05,0.016 0,0.05,-0.016 color=a\nbox at=-0.09,0.05,0 size=0.17,0.035,0.035 color=b\n"),
    "p_as_kunai": ("a kunai", "color a #8b97a4\ncolor b #643a22\nhull 0.26,0.06,0 0.06,0.12,0 0.06,0,0 -0.04,0.06,0 0.06,0.06,0.025 0.06,0.06,-0.025 color=a\nbox at=-0.1,0.06,0 size=0.14,0.035,0.035 color=b\nbox at=-0.19,0.06,0 size=0.05,0.07,0.03 color=a\n"),
    "p_as_boomerang": ("a boomerang with iron edges, lying flat", "color a #b07846\ncolor b #c8d0d8\nhull 0.05,0.05,0.05 -0.09,0.05,0.05 -0.3,0.05,0.5 -0.4,0.05,0.44 0,0.09,0.05 -0.35,0.08,0.47 color=a\nhull 0.05,0.05,-0.05 -0.09,0.05,-0.05 -0.3,0.05,-0.5 -0.4,0.05,-0.44 0,0.09,-0.05 -0.35,0.08,-0.47 color=a\nbox at=0,0.06,0 size=0.12,0.07,0.16 color=a\nbox at=-0.35,0.06,0.47 size=0.12,0.05,0.08 color=b\nbox at=-0.35,0.06,-0.47 size=0.12,0.05,0.08 color=b\n"),
    "p_as_bola": ("a bola: three weights on ropes", "color a #5c6876\ncolor b #d6a064\n" + "".join(
        f"ball at={0.28 * math.cos(math.radians(a)):.3f},0.12,{0.28 * math.sin(math.radians(a)):.3f} size=0.15 color=a\ncyl 0,0.12,0 {0.28 * math.cos(math.radians(a)):.3f},0.12,{0.28 * math.sin(math.radians(a)):.3f} r=0.02 color=b\n" for a in (0, 120, 240))),
    "p_as_bomb": ("a smoke bomb: a dark ball with a burning fuse", "color a #5c6876\ncolor b #9cff6a glow=0.7\ncolor c #ff8a30 glow=1\nball at=0,0.13,0 size=0.24 color=a\nring r=0.12 thick=0.03 at=0,0.13,0 color=b\nbox at=0.02,0.27,0 size=0.04,0.07,0.04 color=c\n"),
}

# ---------------------------------------------------------------- pictures, 16 x 16

LIGHT = {  # skill -> light and middle tone; white is the third
    "kunai": ("#d6e4f0", "#8b97a4"), "boomerang": ("#ffcc70", "#c07a30"), "bola": ("#e8c090", "#8b97a4"), "bomb": ("#b8ff70", "#5a9a3a"),
    "vanish": ("#d6c8ff", "#8a80b8"), "decoy": ("#d0b0ff", "#8a5ad0"), "twin": ("#c890ff", "#5a2a88"), "nightfall": ("#a8b8ff", "#4a58b8"),
    "cuts": ("#ffb0c0", "#e05070"), "line": ("#ffa090", "#d84838"), "step": ("#d0b0ff", "#8a5ad0"), "hook": ("#ffe0a0", "#b08a40"),
    "death": ("#d8a0ff", "#8a40c8"), "blood": ("#ff9080", "#d83030"), "leech": ("#a0ffb8", "#38a860"), "slow": ("#b0e8ff", "#4a98d0"),
    "proliferation": ("#f0a8ff", "#b040c8"), "storms": ("#c8f0ff", "#60a8d0"), "shadows": ("#c0a0ff", "#5a38a0"), "lightning": ("#fff0a0", "#e8b820"),
}
KINDS = [["kunai", "boomerang", "bola", "bomb"], ["vanish", "decoy", "twin", "nightfall"], ["cuts", "line", "step", "hook"], ["death", "blood", "leech", "slow"], ["proliferation", "storms", "shadows", "lightning"]]


def dagger(p, x0, y0, x1, y1, blade="w", grip="m"):  # its point at x1, y1
    p.line(x0, y0, x1, y1, blade, 2)
    dx, dy = (x1 > x0) - (x1 < x0), (y1 > y0) - (y1 < y0)
    p.line(x0, y0, x0 + dx * 2, y0 + dy * 2, grip, 2)
    p.line(x0 + dx * 3 - dy * 2, y0 + dy * 3 + dx * 2, x0 + dx * 3 + dy * 2, y0 + dy * 3 - dx * 2, "l")


def person(p, x, y, c, face=None):  # head and shoulders, x and y from the middle
    p.disc(2.3, c, x, y + 3)
    p.area(lambda a, b: -5.5 <= b - y <= 0.2 and abs(a - x) <= min(3.6, 1.6 + (0.2 - (b - y)) * 0.9), c)
    if face:
        p.dot(7.5 + x - 1.5, 7.5 + y + 3, face), p.dot(7.5 + x + 0.6, 7.5 + y + 3, face)


def drop(p, x, y, r, c):
    p.disc(r, c, x, y), p.area(lambda a, b: y <= b <= y + r * 2.4 and abs(a - x) <= (y + r * 2.4 - b) * 0.45, c)


def draw(el):
    p = Picture()
    if el == "kunai":
        for x0, y0, dx, dy in ((5, 3, -0.45, 1), (7.5, 3, 0, 1), (10, 3, 0.45, 1)):  # three blades from one hand
            n = math.hypot(dx, dy)
            for k in range(0, 24):
                s = k / 2
                wide = 0 if s < 5 else (min(s - 4.5, (11.8 - s) * 0.55) if s < 11.8 else 0)
                for w in range(-3, 4):
                    if abs(w / 2) <= wide * 0.75:
                        p.dot(x0 + dx / n * s + dy / n * w / 2, y0 + dy / n * s - dx / n * w / 2, "m" if s < 5 else ("w" if w <= 0 else "l"))
    elif el == "boomerang":
        p.line(2, 12, 11, 12, "l", 2), p.line(11, 12, 11, 3, "l", 2), p.line(2, 11, 9, 11, "m"), p.line(10, 10, 10, 3, "m")
        p.line(2, 6, 4, 3, "w"), p.line(4, 3, 7, 2, "w"), p.line(4, 8, 6, 6, "w")
    elif el == "bola":
        for x, y in ((-4.5, -4), (4.5, -4), (0, 5)):
            p.line(7.5, 7.5, 7.5 + x, 7.5 + y, "l"), p.disc(2.3, "m", x, y), p.dot(7 + x, 8.5 + y, "w")
    elif el == "bomb":
        p.disc(4.6, "m", -1, -1.5), p.disc(1.2, "l", -2.5, 0.5), p.line(9, 10, 11, 12, "l"), p.dot(12, 13, "w"), p.dot(13, 14, "w"), p.dot(13, 12, "w"), p.dot(11, 14, "w")
        p.line(3, 5, 10, 5, "l")
    elif el == "vanish":
        p.area(lambda a, b: abs(a) <= 6.6 and abs(b) <= 3.4 - (a / 6.6) ** 2 * 3.4 + 0.4, "l"), p.disc(2, "m"), p.dot(7, 8, "w"), p.line(2, 1, 13, 14, "w", 2)
    elif el == "decoy":
        person(p, -2.5, -0.5, "m"), person(p, 2.5, -0.5, "l", "o")
    elif el == "twin":
        person(p, 3, 0.5, "m", "w"), person(p, -2.5, -1, "w", "o")
    elif el == "nightfall":
        p.disc(6.2, "l"), p.area(lambda a, b: (a - 3) ** 2 + (b - 2) ** 2 <= 27, "n"), p.dot(11, 11, "w"), p.dot(9, 7, "w"), p.dot(13, 6, "w")
        p.d = {k: v for k, v in p.d.items() if v != "n"}
        for x, y in ((11, 11), (10, 6), (13, 8)):
            p.dot(x, y, "w")
    elif el == "cuts":
        p.line(1, 3, 12, 14, "l", 2), p.line(1, 13, 12, 2, "w", 2), p.line(5, 1, 14, 10, "m")
    elif el == "line":
        p.line(1, 7, 13, 7, "w", 2), wizard.head(p, 15, 7, 1, 0, "w", 4), p.line(1, 11, 7, 11, "l"), p.line(1, 3, 7, 3, "l"), p.line(1, 13, 4, 13, "m"), p.line(1, 1, 4, 1, "m")
    elif el == "step":
        person(p, 2.5, 0, "m"), p.line(1, 2, 5, 2, "l"), p.line(1, 2, 1, 9, "l"), p.line(1, 13, 5, 13, "w"), wizard.head(p, 1, 11, 0, 1, "w", 3)
    elif el == "hook":
        p.line(1, 1, 8, 8, "m", 2), p.ring(4.2, 1.8, "l", 270, 480, 2.5, 2.5), p.dot(13, 14, "w"), p.line(7, 12, 9, 14, "w"), p.line(12, 7, 14, 9, "w")
    elif el == "death":
        p.disc(4.8, "w", 0, 1.8), p.area(lambda a, b: -5.5 <= b <= -1 and abs(a) <= 2.7, "l")
        for x in (-2.2, 2.2):
            p.disc(1.4, "o", x, 1.4)
        p.line(6, 2, 6, 4, "o"), p.line(9, 2, 9, 4, "o"), p.dot(7, 6, "o"), p.dot(8, 6, "o")
    elif el == "blood":
        drop(p, -1, -2, 4.2, "l"), p.disc(1.3, "w", -2.5, -2), drop(p, 5, 3, 1.7, "m")
    elif el == "leech":
        p.ring(5.4, 1.6, "l", 20, 160), p.ring(5.4, 1.6, "l", 200, 340), wizard.head(p, 14, 6, 0, -1, "w", 3), wizard.head(p, 1, 9, 0, 1, "w", 3), drop(p, 0, -1, 1.8, "m")
    elif el == "slow":
        p.line(3, 14, 12, 14, "l"), p.line(3, 1, 12, 1, "l"), p.area(lambda a, b: abs(a) <= abs(b) * 0.7 + 0.6 and abs(b) < 6, "m"), p.area(lambda a, b: abs(a) <= abs(b) * 0.5 and -6 < b < -2.5, "w")
        p.line(7, 5, 7, 8, "w")
    elif el == "proliferation":
        for a in range(0, 360, 60):
            x, y = 5.6 * math.cos(math.radians(a)), 5.6 * math.sin(math.radians(a))
            p.line(7.5, 7.5, 7.5 + x, 7.5 + y, "m"), p.disc(1.5, "l", x, y)
        p.disc(2.6, "w")
    elif el == "storms":
        for x, y, c in ((-4.5, 3.5, "m"), (0, 0, "l"), (4.5, -3.5, "w")):  # the same blade three times
            p.line(7.5 + x - 3, 7.5 + y - 3, 7.5 + x + 3, 7.5 + y + 3, c), p.disc(1.3, c, x + 1.6, y + 1.6), p.dot(7.5 + x - 2.6, 7.5 + y - 1, c), p.dot(7.5 + x - 0.6, 7.5 + y - 3, c)
    elif el == "shadows":
        person(p, -4.5, 1, "m", "w"), person(p, 4.5, 1, "m", "w"), person(p, 0, -1.5, "l", "o")
    elif el == "lightning":
        for (x0, y0, x1, y1) in ((9, 15, 4, 8), (4, 8, 10, 8), (10, 8, 5, 1)):
            p.line(x0, y0, x1, y1, "w", 2)
        p.line(1, 12, 3, 12, "l"), p.line(1, 4, 3, 4, "l"), p.line(12, 12, 14, 12, "m"), p.line(12, 4, 14, 4, "m")
    return p.edged()


def knives_picture(kind):
    a, b, tip, glow = {"wood": ("#b07846", "#d6a064", "#d6a064", "#8a5230"), "stone": ("#8b97a4", "#c8d0d8", "#c8d0d8", "#8a5230"), "iron": ("#c8d0d8", "#ffffff", "#ffffff", "#643a22"),
                       "glow": ("#c8d0d8", "#aadeff", "#ffffff", "#643a22"), "star": ("#b278ff", "#d6c8ff", "#ffffff", "#ffd23a"), "heart": ("#5c6876", "#ff8a30", "#ffd23a", "#ffd23a")}[kind]
    p = Picture()
    for flip in (1, -1):
        X = lambda x: x if flip == 1 else 15 - x
        for k in range(10):
            c = "g" if k < 3 else "a"
            p.dot(X(2 + k), 2 + k, c), p.dot(X(3 + k), 2 + k, "b" if k >= 3 else c)
        p.dot(X(13), 12, "t"), p.dot(X(12), 12, "t"), p.dot(X(3), 6, "g"), p.dot(X(4), 5, "g"), p.dot(X(6), 4, "g"), p.dot(X(7), 3, "g")
    return p.edged(), {"a": a, "b": b, "t": tip, "g": glow}


if __name__ == "__main__":
    for name, (about, text) in CLAY.items():
        if not only or name in only or "models" in only:
            print(name, wizard.tool("model_write", dict(name=name, source=f'model {name} "{about}"\n{wizard.FLAT}{text}', overwrite=True, colours=8))[:160])
    folder, have = f"{GAME}/assets/import/assassin", wizard.known()
    os.makedirs(folder, exist_ok=True)
    pictures = {f"i_{k}_knives": knives_picture(k) for k in ("wood", "stone", "iron", "glow", "star", "heart")}
    for k, kinds in enumerate(KINDS):
        for el in kinds:
            pictures[f"i_as_{k + 1}_{el}"] = draw(el), dict(zip("lm", LIGHT[el]))
    for name, (picture, colours) in pictures.items():
        if not only or name in only or "pictures" in only:
            wizard.vox(f"{folder}/{name}.vox", picture, colours, have)
            print(name, wizard.tool("prefab_import_vox", dict(path=f"assets/import/assassin/{name}.vox", name=name, overwrite=True))[:120])
    if "sheet" in only:  # all pictures side by side, to look at: needs Pillow
        from PIL import Image
        im = Image.new("RGB", (6 * 170, 5 * 170), "#4a4a50")
        for i, (name, (picture, colours)) in enumerate(pictures.items()):
            for (x, y), c in picture.d.items():
                h = wizard.nearest(colours.get(c, wizard.DOT.get(c)), have)
                im.paste(h, (i % 6 * 170 + 5 + x * 10, i // 6 * 170 + 5 + (15 - y) * 10, i % 6 * 170 + 15 + x * 10, i // 6 * 170 + 15 + (15 - y) * 10))
        im.save("/tmp/sheet.png")
