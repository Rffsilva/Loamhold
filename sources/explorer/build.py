#!/usr/bin/env python3
"""Makes the models of the explorer's tools.
Run it from the repository's top folder: python3 sources/explorer/build.py"""
import json, math, subprocess, sys

FLAT = "style painted round=0 shade=0 light=0 edges=0 grain=0 patina=0 warm=0"


def ring(x, y, r, n=14):
    return " ".join(f"{x + r * math.cos(2 * math.pi * k / n):.3f},{y + r * math.sin(2 * math.pi * k / n):.3f},0" for k in range(n + 1))


MODELS = {
    "i_detector": ("a staff with a brass hoop, and a green crystal hung in it", f"""
color shaft #7b4f2e
color grip #3f7f86
color band #3a2a22
color brass #d9a441
color gem #8fe06a
tube 0.070,0.070,0 0.371,0.371,0 0.640,0.640,0 r=0.036 color=shaft
cyl 0.108,0.108,0 0.310,0.310,0 r=0.047 color=grip
ball at=0.070,0.070,0 size=0.11 color=band
ball at=0.625,0.625,0 size=0.14 color=brass
tube {ring(0.86, 0.86, 0.25)} r=0.042 color=brass
cyl 0.86,1.09,0 0.86,0.95,0 r=0.018 color=band
plate 0.86,0.98 0.94,0.86 0.86,0.72 0.78,0.86 plane=side thick=0.11 at=0,0,0 color=gem"""),
    "i_field_map": ("an unrolled map with a route drawn on it", """
color paper #ead8ab
color roll #c9ab73
color ink #5a4632
color land #8fae62
color mark #d2452f
plate 0.12,0.20 0.98,0.20 0.98,0.92 0.12,0.92 plane=side thick=0.05 at=0,0,0 color=paper
cyl 0.12,0.12,0 0.12,1.00,0 r=0.062 color=roll
cyl 0.98,0.12,0 0.98,1.00,0 r=0.062 color=roll
plate 0.24,0.58 0.44,0.82 0.62,0.76 0.56,0.60 0.40,0.52 plane=side thick=0.08 at=0,0,0 color=land
plate 0.58,0.28 0.86,0.30 0.86,0.46 0.70,0.48 plane=side thick=0.08 at=0,0,0 color=land
cyl 0.30,0.32,0 0.38,0.36,0 r=0.036 color=ink
cyl 0.46,0.40,0 0.54,0.46,0 r=0.036 color=ink
cyl 0.60,0.53,0 0.67,0.60,0 r=0.036 color=ink
cyl 0.70,0.64,0 0.84,0.80,0 r=0.030 color=mark
cyl 0.84,0.64,0 0.70,0.80,0 r=0.030 color=mark"""),
}

for name, (about, text) in MODELS.items():
    args = dict(name=name, source=f'model {name} "{about}"\n{FLAT}{text}', overwrite=True, colours=6)
    r = subprocess.run(["tools/cubiq", "tool", "model_write", json.dumps(args), "--project", "game", "--no-render"], capture_output=True, text=True)
    if r.returncode:
        sys.exit(f"{name}: {(r.stdout + r.stderr)[-900:]}")
    print("made", name)
