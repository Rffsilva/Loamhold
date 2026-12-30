#!/usr/bin/env python3
"""Puts the first-person clips (own_*, see game/scripts/own.luau) on every body that uses them.

Change game/assets/motions/player/own_*.kata, write them with the engine's motion_write on three
rigs (player, suit_cinderwing, suit_anvilgale), then run this. The other bodies have the same
joints as one of those three and get the same clips; nothing else in their files changes.
Writing on a suit's rig also rewrites its other clips: give --clean to take those from git's HEAD.
"""
import glob, os, re, subprocess, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
RIGS = os.path.join(ROOT, "game/assets/rigs/")


def split(text):
    at = [m.start() for m in re.finditer(r"^\[clips\.\w+\]$", text, re.M)] + [len(text)]
    return text[: at[0]], [text[a:b] for a, b in zip(at, at[1:])]


def name(block):
    return re.match(r"\[clips\.(\w+)\]", block).group(1)


def read(rig):
    with open(RIGS + rig + ".toml") as f:
        return f.read()


def rigs(pattern, *but):
    found = [os.path.basename(f)[:-5] for f in glob.glob(RIGS + pattern + ".toml")]
    return sorted(r for r in found if r not in but and "morel" not in r)


slim = ["suit_moldwarp", "suit_cinderwing"]
groups = {
    "player": rigs("hero_*") + ["person_dark"],
    "suit_cinderwing": slim,
    "suit_anvilgale": rigs("suit_*", *slim),
}
for source, targets in groups.items():
    own = [b.rstrip("\n") + "\n\n" for b in split(read(source))[1] if name(b).startswith("own_")]
    assert own, source + " has no own_* clips"
    for rig in targets:
        text = read(rig)
        if "--clean" in sys.argv and rig.startswith("suit_"):
            text = subprocess.run(["git", "show", f"HEAD:game/assets/rigs/{rig}.toml"], cwd=ROOT, capture_output=True, text=True, check=True).stdout
        head, blocks = split(text)
        blocks = [b for b in blocks if not name(b).startswith("own_")]
        blocks = sorted(blocks[:-1] + own, key=name) + blocks[-1:]
        with open(RIGS + rig + ".toml", "w") as f:
            f.write(head + "".join(blocks))
        print(rig, len(own), "clips")
