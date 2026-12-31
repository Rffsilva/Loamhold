#!/usr/bin/env python3
"""Makes the wizard's wands, bolts and wall (Clay) and the pictures of the wands and skills (drawn here, dot by dot).
Run it from the repository's top folder: python3 sources/wizard/build.py [names]
Colours are those other models and pictures of the game have already, so that this adds next to no materials."""
import json, math, os, random, re, struct, subprocess, sys

GAME = "game"
only = set(sys.argv[1:])
FLAT = "style painted round=0 shade=0 light=0 edges=0 grain=0 patina=0 warm=0\n"

COLORS = dict(wood="#8a5230", wrap="#643a22", head="#b07846", iron="#c8d0d8", grey="#8b97a4", dark="#5c6876", gold="#ffcc40",
              gem="#8fe8ff glow=1", star="#b278ff glow=0.35", core="#ff8a30 glow=1", ice="#4aa8ff glow=0.7", wind="#b8fff4 glow=0.7")
HANDLE = "cyl 0,-0.13,0 0,{top},0 r=0.017 color={wood}\ncyl 0,-0.06,0 0,0.09,0 r=0.027 color=wrap\nbox at=0,-0.14,0 size=0.05,0.05,0.05 color={knob}\n"
CLAW = "\n".join(f"box at={x},0.33,{z} size=0.035,0.13,0.035 color={{c}}\nbox at={x*0.9:.3f},0.4,{z*0.9:.3f} size=0.03,0.05,0.03 color={{c}}" for x, z in [(0.055, 0), (-0.055, 0), (0, 0.055), (0, -0.055)]) + "\n"


LONGER, SLIM = 0.2, 0.62  # the ends below are drawn for a short, thick wand


def wand(about, body, wood="wood", knob="wrap", top=0.3 + LONGER):
    def slimmer(line):
        def triple(m):
            x, y, z = (float(v) for v in m[2].split(","))
            if m[1] == "size=":
                return f"size={x * SLIM:.3f},{y * 0.85:.3f},{z * SLIM:.3f}"
            return m[0] if m[1] == "turn=" else f"{m[1] or ''}{x * SLIM:.3f},{y + LONGER:.3f},{z * SLIM:.3f}"
        line = re.sub(r"(at=|size=|turn=)?(-?[\d.]+,-?[\d.]+,-?[\d.]+)", triple, line)
        return re.sub(r"\b(r|thick)=([\d.]+)", lambda m: f"{m[1]}={float(m[2]) * SLIM:.3f}", line)

    body = "\n".join(slimmer(line) for line in body.split("\n"))
    used = [c for c in COLORS if re.search(rf"color={c}\b", HANDLE.format(top=top, wood=wood, knob=knob) + body)]
    return about, "".join(f"color {c} {COLORS[c]}\n" for c in used) + HANDLE.format(top=top, wood=wood, knob=knob) + body


def plasma():
    """The body of who is plasma: one glowing shape with the joints of "player", bright threads running over it."""
    dice = random.Random(4)
    ball = lambda size, y=0, x=0: f"ball at={x},{y},0 size={size} color=gas"
    tube = lambda points, r: f"tube {points} r={r} color=gas"
    round_ = lambda c, h, w: lambda y: w * math.sqrt(max(0.05, 1 - ((y - c) / h) ** 2))  # how far out a ball's skin is at y
    slim = lambda a, b, y1: lambda y: a + (b - a) * y / y1 + 0.001  # and a limb's

    def threads(first, step, n, y0, y1, bits, ahead, aside, middle=lambda y: 0):
        for k in range(n):
            turn, points = first + step * k, []
            for i in range(bits + 1):
                y = y0 + (y1 - y0) * i / bits
                points.append(f"{ahead(y) * math.cos(turn):.3f},{y:.3f},{middle(y) + aside(y) * math.sin(turn):.3f}")
                turn += dice.uniform(-0.7, 0.7)
            yield "tube " + " ".join(points) + " r=0.007 color=hot"

    limb = lambda first, y1, a, b, end, middle=lambda y: 0: threads(first, 3.1, 2, 0, y1, 5, slim(a, b, end), slim(a, b, end), middle)
    parts = {
        "hips at=0,0.82,0": [ball("0.27,0.3,0.36", 0.05), *threads(0, 1.57, 4, 0.16, -0.06, 4, round_(0.05, 0.15, 0.136), round_(0.05, 0.15, 0.181))],
        "belly on hips at=0,0.16,0": [ball("0.25,0.34,0.32", 0.08), *threads(0.8, 1.57, 4, 0.2, -0.06, 4, round_(0.08, 0.17, 0.126), round_(0.08, 0.17, 0.161))],
        "torso on belly at=0,0.17,0": [ball("0.29,0.42,0.46", 0.1), *threads(0.3, 1.05, 6, 0.28, -0.08, 6, round_(0.1, 0.21, 0.146), round_(0.1, 0.21, 0.231))],
        "head on torso at=0,0.258,0": [ball("0.25,0.3,0.24", 0.14), tube("0,-0.04,0 0,0.06,0", 0.06), *threads(0.4, 1.57, 4, 0.27, 0.02, 5, round_(0.14, 0.15, 0.126), round_(0.14, 0.15, 0.121))],
        "arm on torso at=0,0.22,0.28 pair": [tube("0,0.02,-0.03 0,-0.12,-0.01 0,-0.25,0", "0.075,0.066,0.055"), *limb(0, -0.24, 0.073, 0.056, -0.25, lambda y: -0.027 - 0.11 * y)],
        "elbow on arm at=0,-0.25,0": [tube("0,0.01,0 0,-0.2,0", "0.056,0.044"), *limb(0.5, -0.19, 0.056, 0.044, -0.2)],
        "hand on elbow at=0,-0.202,0": [ball("0.1,0.15,0.09", -0.05)],
        "leg on hips at=0,0,0.1 pair": [tube("0,0.02,0 0,-0.4,0", "0.092,0.07"), *limb(0.2, -0.39, 0.09, 0.07, -0.4)],
        "knee on leg at=0,-0.394,0": [tube("0,0.01,0 0,-0.33,0", "0.071,0.05"), *limb(0.9, -0.32, 0.071, 0.05, -0.33)],
        "foot on knee at=0,-0.326,0": [ball("0.25,0.12,0.12", -0.03, 0.045)],
    }
    return "a body made of plasma: bright threads run over glowing gas", "color gas #7a28d8 glow=0.4\ncolor hot #ffd0f0 glow=1\n" + "".join(
        f"part {part}\n" + "".join(f"  {line}\n" for line in lines) for part, lines in parts.items())


CLAY = {
    "wp_wood_wand": wand("a wooden wand: a twig with a knot at its end", """box at=0.006,0.33,0.004 size=0.045,0.12,0.045 color=head
box at=0,0.41,0 size=0.03,0.08,0.03 color=head
box at=0.012,0.2,0 size=0.07,0.05,0.07 color=head
box at=-0.04,0.05,0.01 size=0.05,0.03,0.04 color=wood
"""),
    "wp_stone_wand": wand("a stone wand: a pointed stone bound to a stick", """box at=0,0.3,0 size=0.075,0.05,0.075 color=wrap
hull 0,0.5,0 0.05,0.32,0.05 -0.05,0.32,0.05 0.05,0.32,-0.05 -0.05,0.32,-0.05 0.06,0.39,0 -0.06,0.39,0 color=grey
box at=0.03,0.37,0 size=0.05,0.04,0.05 color=dark
"""),
    "wp_iron_wand": wand("an iron wand: four prongs round an iron ball", CLAW.format(c="grey") + """box at=0,0.27,0 size=0.1,0.04,0.1 color=iron
box at=0,0.36,0 size=0.07,0.07,0.07 color=iron
""", knob="iron"),
    "wp_glow_wand": wand("a glowshard wand: a shard held by iron prongs", CLAW.format(c="iron") + """box at=0,0.27,0 size=0.1,0.04,0.1 color=grey
hull 0,0.52,0 0,0.29,0 0.045,0.4,0.03 -0.045,0.4,0.03 0.045,0.4,-0.03 -0.045,0.4,-0.03 color=gem
""", knob="gem"),
    "wp_star_wand": wand("a starstone wand: the stone floats in a golden claw", CLAW.format(c="gold") + """box at=0,0.27,0 size=0.1,0.04,0.1 color=gold
box at=0,0.42,0 size=0.09,0.11,0.09 color=star
box at=0,0.42,0 size=0.05,0.16,0.05 color=star
""", wood="dark", knob="gold"),
    "wp_heart_wand": wand("the heart wand: the Loam Heart's core, circled by what it held together", CLAW.format(c="gold") + """box at=0,0.27,0 size=0.1,0.04,0.1 color=gold
box at=0,0.42,0 size=0.1,0.1,0.1 color=core
ring r=0.1 thick=0.022 at=0,0.42,0 turn=20,0,0 color=gold
box at=0.1,0.455,0 size=0.04,0.04,0.04 color=ice
box at=-0.1,0.385,0 size=0.04,0.04,0.04 color=wind
box at=0,0.42,0.1 size=0.04,0.04,0.04 color=star
box at=0,0.42,-0.1 size=0.04,0.04,0.04 color=star
""", wood="dark", knob="core"),
    "wz_plasma_body": plasma(),
    # what flies: forward is the way it goes
    "p_wz_bolt": ("a small bolt of a wand", "color a #b8fff4 glow=0.7\nball at=0,0.1,0 size=0.26,0.14,0.14 color=a\n"),
    "p_wz_gravity": ("a gravity lance: a heavy ball that drags a ring along", "color a #b278ff glow=0.35\ncolor b #2c2340\nball at=0,0.25,0 size=0.36 color=b\nring r=0.24 thick=0.05 at=0,0.25,0 aim=front color=a\nhull 0.42,0.25,0 0.12,0.33,0 0.12,0.17,0 0.12,0.25,0.08 0.12,0.25,-0.08 color=a\n"),
    "p_wz_time": ("a time lance: thin and quick", "color a #ffd45a glow=0.7\nhull 0.4,0.1,0 -0.4,0.1,0 0.1,0.15,0 0.1,0.05,0 0.1,0.1,0.05 0.1,0.1,-0.05 color=a\n"),
    "p_wz_matter": ("a matter lance: plasma with splinters in it", "color a #ff6aa8 glow=0.8\ncolor b #5c6876\nball at=0,0.25,0 size=0.42,0.32,0.32 color=a\nhull 0.45,0.25,0 0.05,0.33,0.02 0.05,0.18,0.02 0.05,0.25,-0.1 color=b\nbox at=-0.08,0.38,0.08 size=0.16,0.08,0.08 turn=20,0,30 color=b\nbox at=-0.05,0.14,-0.08 size=0.16,0.08,0.08 turn=-20,20,0 color=b\n"),
    # 6.4 m across the way it faces
    "wz_wall": ("a wall of spikes out of the ground, a glow of plasma at their feet", "color b #5c6876\ncolor c #8b97a4\ncolor a #ff6aa8 glow=0.8\n" + "".join(
        f"hull {x + lean:.2f},{tall:.2f},{z + tip:.2f} {x - 0.24:.2f},0,{z - 0.22:.2f} {x - 0.24:.2f},0,{z + 0.22:.2f} {x + 0.24:.2f},0,{z - 0.22:.2f} {x + 0.24:.2f},0,{z + 0.22:.2f} color={'b' if i % 2 else 'c'}\n"
        for i, (x, z, tall, lean, tip) in enumerate(
            [(0.0, -2.95 + k * 0.45, 1.75 + 0.55 * math.sin(k * 2.3), 0.12 * math.sin(k * 1.7), 0.1 * math.sin(k * 3.1)) for k in range(14)]
            + [(0.32 * (-1) ** k, -2.7 + k * 0.6, 0.95 + 0.25 * math.sin(k * 1.9), 0.35 * (-1) ** k, 0.05) for k in range(10)]))
        + "".join(f"box at={0.3 * (-1) ** k:.2f},0.05,{-2.6 + k * 0.58:.2f} size=0.2,0.1,0.34 color=a\n" for k in range(10))),
}

# ---------------------------------------------------------------- pictures, 16 x 16

DOT = {"o": "#1c1512", "w": "#ffffff"}
FORCE = {"gravity": ("#d6c8ff", "#a884ff"), "space": ("#d6fff6", "#7fe0e0"), "time": ("#fff0b0", "#ffd23a"), "matter": ("#ffd0e4", "#ff8ab8")}


class Picture:
    def __init__(s):
        s.d = {}

    def dot(s, x, y, c="w"):
        if 0 <= round(x) < 16 and 0 <= round(y) < 16:
            s.d[round(x), round(y)] = c

    def area(s, inside, c):
        for x in range(16):
            for y in range(16):
                if inside(x - 7.5, y - 7.5):
                    s.d[x, y] = c

    def disc(s, r, c, x=0, y=0):
        s.area(lambda a, b: (a - x) ** 2 + (b - y) ** 2 <= r * r, c)

    def ring(s, r, w, c, start=0, end=360, x=0, y=0, flat=1):
        s.area(lambda a, b: abs(math.hypot(a - x, (b - y) / flat) - r) <= w / 2 and (math.degrees(math.atan2(b - y, a - x)) - start) % 360 <= end - start, c)

    def line(s, x0, y0, x1, y1, c="w", w=1):
        n = 40
        for k in range(n + 1):
            x, y = x0 + (x1 - x0) * k / n, y0 + (y1 - y0) * k / n
            for a in range(w):
                s.dot(x + a, y, c)
                s.dot(x, y + a, c)

    def text(s, rows, x=0, top=15):
        for i, row in enumerate(rows):
            for k, c in enumerate(row):
                if c not in ". ":
                    s.dot(x + k, top - i, c)

    def edged(s):
        for (x, y) in list(s.d):
            if s.d[x, y] != "o":
                for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if 0 <= x + a < 16 and 0 <= y + b < 16:
                        s.d.setdefault((x + a, y + b), "o")
        return s


def head(p, x, y, dx, dy, c="w", n=3):  # an arrow's head at x, y, pointing dx, dy
    for k in range(n):
        for a in range(-k, k + 1):
            p.dot(x - dx * k + (a if dx == 0 else 0), y - dy * k + (a if dy == 0 else 0), c)


def hole(p):
    p.ring(6, 1.6, "m"), p.ring(5, 1.2, "l", 20, 200), p.disc(4, "o"), p.ring(4.4, 1, "w", 60, 150)


def draw(k, el):
    p = Picture()
    if k == 1:
        if el == "gravity":
            p.line(1, 1, 8, 8, "m", 2), p.disc(3.4, "l", 2.5, 2.5), p.disc(1.8, "w", 3, 3)
            p.line(9, 14, 14, 14, "w"), p.line(14, 9, 14, 14, "w")
        elif el == "space":
            for r, c in ((4, "w"), (8, "l"), (12, "m")):
                p.ring(r, 1.9, c, 5, 85, -7, -7)
        elif el == "time":
            for a in (0, 5, -5):
                p.line(4 + max(a, 0) , 4 - min(a, 0), 9 + max(a, 0), 9 - min(a, 0), "l" if a else "w", 2)
        else:
            p.line(1, 1, 7, 7, "m", 2), p.disc(2.6, "w", 1, 1)
            for x, y in ((14, 8), (13, 13), (8, 14), (14, 4), (4, 14)):
                p.line(9 + (x - 9) * 0.55, 9 + (y - 9) * 0.55, x, y, "l")
    elif k == 2:
        if el == "gravity":
            p.line(7, 13, 7, 7, "w", 2), p.area(lambda a, b: -4.5 <= b <= 0 and abs(a) <= b + 4.8, "w")
            p.line(2, 1, 13, 1, "m", 2), p.line(3, 12, 3, 7, "l"), p.line(12, 12, 12, 7, "l")
        elif el == "space":
            p.disc(1.8, "w")
            for x, y, dx, dy in ((7, 11, 0, -1), (7, 4, 0, 1), (4, 7, 1, 0), (11, 7, -1, 0)):
                head(p, x, y, dx, dy, "l"), head(p, x - dx * 3 , y - dy * 3, dx, dy, "m", 2)
        elif el == "time":
            p.line(3, 14, 12, 14, "m"), p.line(3, 1, 12, 1, "m")
            p.area(lambda a, b: abs(a) <= abs(b) * 0.7 + 0.6 and abs(b) < 6, "l")
            p.area(lambda a, b: abs(a) <= abs(b) * 0.45 + 0.3 and (0 < b < 3.6 or b < -3) and abs(b) < 6, "w")
        else:
            for x, top, c in ((3.5, 9, "l"), (7.5, 14, "w"), (11.5, 10, "l")):
                p.area(lambda a, b: 1 <= b + 7.5 <= top and abs(a + 7.5 - x) <= (top - (b + 7.5)) / top * 2.6, c)
            p.line(1, 1, 14, 1, "m")
    elif k == 3:
        if el == "gravity":
            for y, c in ((14, "w"), (10, "l"), (6, "m")):
                for a in range(6):
                    p.dot(7 - a, y - a, c), p.dot(8 + a, y - a, c), p.dot(7 - a, y - a - 1, c), p.dot(8 + a, y - a - 1, c)
        elif el == "space":
            p.ring(5.6, 1.8, "l", 0, 360, -3.5, 0, 1.15), p.ring(5.6, 1.8, "m", 0, 360, 3.5, 0, 1.15)
            p.line(5, 7, 10, 7, "w", 2)
        elif el == "time":
            p.ring(5.2, 2, "l", -60, 210), head(p, 1, 3, 0, -1, "w", 4)
            p.line(7, 7, 7, 10, "w"), p.line(7, 7, 9, 7, "w")
        else:
            p.disc(2.2, "w", 0, 4.5), p.area(lambda a, b: -1.5 <= b <= 2 and abs(a) <= 2.6, "l"), p.area(lambda a, b: -6.5 <= b < -1.5 and 0.6 <= abs(a) <= 2.4, "l")
            for x, y in ((2, 10), (13, 11), (2, 5), (13, 6), (1, 7), (14, 9)):
                p.line(x, y, x, y + 2, "m")
    elif k == 4:
        if el == "gravity":
            p.ring(6, 1.2, "m", 0, 360, 0, 0, 1), p.disc(2.2, "l")
            for a in (30, 150, 270):
                p.disc(1.7, "w", 6 * math.cos(math.radians(a)), 6 * math.sin(math.radians(a)))
        elif el == "space":
            p.disc(1.7, "w")
            for x, y, dx, dy in ((7, 15, 0, 1), (7, 0, 0, -1), (0, 7, -1, 0), (15, 7, 1, 0)):
                head(p, x, y, dx, dy, "l", 4)
        elif el == "time":
            p.disc(6.6, "m"), p.disc(5.2, "l"), p.line(7, 7, 7, 11, "o"), p.line(7, 7, 10, 7, "o")
            for x, y in ((7, 12), (12, 7), (7, 3), (3, 7)):
                p.dot(x, y, "w")
        else:
            p.area(lambda a, b: b <= 6 and abs(a) <= (5.6 if b > -1 else 5.6 - (-1 - b) * 0.95), "m")
            p.area(lambda a, b: b <= 4.6 and abs(a) <= (4 if b > -1 else 4 - (-1 - b) * 0.95), "l")
            p.area(lambda a, b: b <= 4.6 and -4 <= a <= 0 and abs(a) <= (4 if b > -1 else 4 - (-1 - b) * 0.95), "w")
    else:
        if el == "matter":
            for a in range(0, 360, 45):
                x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
                p.line(7.5 + x * 5, 7.5 + y * 5, 7.5 + x * 7.5, 7.5 + y * 7.5, "w")
            p.ring(4.6, 1.6, "m"), p.disc(3.6, "o")
        else:
            hole(p)
            if el == "time":
                p.line(7, 7, 7, 10, "w"), p.line(7, 7, 9, 7, "w")
            elif el == "space":
                p.disc(1.1, "w", 0, 2), p.area(lambda a, b: -3 <= b <= 0.6 and abs(a) <= 1.1, "w")
            else:
                for x, y, dx, dy in ((14, 14, -1, -1), (1, 1, 1, 1), (1, 14, 1, -1), (14, 1, -1, 1)):
                    p.line(x, y, x + dx * 2, y + dy * 2, "w")
    return p.edged()


def wand_picture(kind):
    a, b, tip, glow = {"wood": ("#8a5230", "#d6a064", "#d6a064", "#b07846"), "stone": ("#8a5230", "#d6a064", "#c8d0d8", "#8b97a4"), "iron": ("#8a5230", "#d6a064", "#ffffff", "#c8d0d8"),
                       "glow": ("#8a5230", "#c8d0d8", "#ffffff", "#aadeff"), "star": ("#5c6876", "#ffd23a", "#ffffff", "#b278ff"), "heart": ("#5c6876", "#ffd23a", "#ffd23a", "#d9481f")}[kind]
    p = Picture()
    p.line(2, 2, 9, 9, "a", 2), p.line(3, 3, 5, 5, "b")
    p.line(8, 8, 10, 10, "b", 2)
    if kind == "wood":
        p.disc(1.8, "g", 4, 4), p.dot(12, 12, "t"), p.dot(8, 11, "g"), p.dot(7, 11, "g")
    else:
        p.disc(2.6, "g", 4.5, 4.5), p.disc(1.2, "t", 5, 5)
        for x, y in ((9, 12), (12, 9), (9, 13), (13, 9)):
            p.dot(x, y, "b")
    return p.edged(), {"a": a, "b": b, "t": tip, "g": glow}


def known():  # the colours pictures have already
    text = open(f"{GAME}/materials.toml").read()
    return sorted(set(re.findall(r'description = "colour from assets/import/[^"]*"\ncolor = "(#\w+)"', text)))


def nearest(c, have):
    rgb = lambda h: [int(h[i:i + 2], 16) for i in (1, 3, 5)]
    return min(have, key=lambda h: sum((a - b) ** 2 for a, b in zip(rgb(h), rgb(c))))


def vox(path, picture, colours, have):
    names = sorted(set(picture.d.values()))
    pal = [nearest(colours.get(n, DOT.get(n)), have) for n in names]
    chunk = lambda i, c: i + struct.pack("<ii", len(c), 0) + c
    dots = b"".join(bytes((x, 0, y, names.index(c) + 1)) for (x, y), c in sorted(picture.d.items()))
    rgba = b"".join(bytes(int(h[i:i + 2], 16) for i in (1, 3, 5)) + b"\xff" for h in pal) + b"\0\0\0\xff" * (256 - len(pal))
    body = chunk(b"SIZE", struct.pack("<iii", 16, 1, 16)) + chunk(b"XYZI", struct.pack("<i", len(picture.d)) + dots) + chunk(b"RGBA", rgba)
    open(path, "wb").write(b"VOX " + struct.pack("<i", 150) + b"MAIN" + struct.pack("<ii", 0, len(body)) + body)


def tool(name, args):
    r = subprocess.run(["tools/cubiq", "tool", name, json.dumps(args), "--project", GAME, "--no-render"], capture_output=True, text=True)
    if r.returncode:
        sys.exit(f"{name} {args.get('name')}: {(r.stdout + r.stderr)[-900:]}")
    return r.stdout


if __name__ == "__main__":
    for name, (about, text) in CLAY.items():
        if not only or name in only or "models" in only:
            print(name, tool("model_write", dict(name=name, source=f'model {name} "{about}"\n{FLAT}{text}', overwrite=True, colours=8, **({"detail": 2} if name == "wz_wall" else {})))[:200])
    folder, have = f"{GAME}/assets/import/wizard", known()
    os.makedirs(folder, exist_ok=True)
    pictures = {f"i_{k}_wand": wand_picture(k) for k in ("wood", "stone", "iron", "glow", "star", "heart")}
    for k in range(1, 6):
        for el, (light, mid) in FORCE.items():
            pictures[f"i_wz_{k}_{el}"] = draw(k, el), {"l": light, "m": mid}
    for name, (picture, colours) in pictures.items():
        if not only or name in only or "pictures" in only:
            vox(f"{folder}/{name}.vox", picture, colours, have)
            print(name, tool("prefab_import_vox", dict(path=f"assets/import/wizard/{name}.vox", name=name, overwrite=True))[:120])
