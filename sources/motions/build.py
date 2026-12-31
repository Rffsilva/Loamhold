#!/usr/bin/env python3
"""How everybody walks, runs and stands: recordings of real people that come with the engine, one way for each kind.

python3 sources/motions/build.py [rig ...]     (needs the engine: $CUBIQ or tools/cubiq finds it)

WAYS says who moves how: rig: (walk, run, idle), each the name of a recording ("proud" is 100style/proud_walk, _run or
_stand, a name with "/" is taken as it is) or None to leave that clip alone. The engine fits a recording to a body
(motion_write, in a scratch copy of the game); this puts the finished clip into the rig's file, and nothing else in it changes.
The recordings are the 100STYLE dataset (CC BY 4.0, Ian Mason): named in game/CREDITS.md and on the credits page.
"""
import json, os, re, shutil, subprocess, sys, tempfile, tomllib

from seams import joined

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."))
GAME = os.path.join(ROOT, "game")

same = lambda s: (s, None, s)
# Everybody runs with the clips they had: those come from recordings already.
WAYS = {
    "player": ("neutral", None, "neutral"), "person_dark": ("neutral", None, "neutral"), "person_bolt": ("neutral", None, "neutral"),
    # suits: upright ones only, or the head comes into a first person's view
    "suit_anvilgale": ("heavyset", None, "heavyset"), "suit_cinderwing": ("proud", None, "proud"), "suit_cloudstride": ("strutting", None, "akimbo"),
    "suit_emberpaw": ("swingshoulders", None, "proud"), "suit_harebell": ("tiptoe", None, "neutral"), "suit_jackspring": ("strutting", None, "akimbo"),
    "suit_kitewright": ("neutral", None, "neutral"), "suit_lamplighter": ("proud", None, "armsbehindback"), "suit_linesman": ("neutral", None, "akimbo"),
    "suit_marshleap": ("legsapart", None, "neutral"), "suit_moldwarp": ("pigeontoed", None, "neutral"), "suit_morel": ("neutral", None, "neutral"),
    "suit_morel_giant": ("heavyset", None, "heavyset"), "suit_morel_small": ("tiptoe", None, "neutral"), "suit_rimewalker": ("bigsteps", None, "proud"),
    "suit_threadneedle": ("gracefularms", None, "neutral"),
    # the town
    "town_villager": ("neutral", None, "neutral"), "merchant": ("strutting", None, "akimbo"), "town_militia": ("swingshoulders", None, "neutral"),
    "town_warrior": ("proud", None, "proud"), "town_knight": ("march", None, "proud"), "town_archer": ("neutral", None, "neutral"),
    "town_crossbow": ("swat", None, "neutral"), "town_slinger": ("swingshoulders", None, "akimbo"),
    # the dead
    "zombie_farmer": same("zombie"), "zombie_dust": same("dragleftleg"), "zombie_ember": same("angry"), "zombie_frost": same("stiff"),
    "zombie_horned": same("heavyset"), "zombie_monk": same("monk"), "zombie_moss": same("depressed"), "zombie_smith": same("limpright"),
    "zombie_spitter": same("bentforward"), "zombie_brute": same("heavyset"), "skeleton": ("pigeontoed", None, "leanleft"),
    # Rome
    "dead_legionary": ("march", None, None), "dead_centurion": ("proud", None, None), "dead_archer": ("neutral", None, "neutral"),
    # the clans
    "dead_clansman": ("swingshoulders", None, None), "dead_hunter": ("ontoescrouched", None, None), "dead_druid": ("walkingstickright", None, None),
    "dead_archdruid": ("walkingstickright", None, None), "dead_wicker": same("stiff"),
    # the people of the sun
    "dead_clubman": ("swingshoulders", None, None), "dead_slinger": ("neutral", None, None), "dead_spearman": ("swat", None, None),
    "dead_sunpriest": ("walkingstickright", None, None), "dead_sapa": ("proud", None, None),
    # Egypt
    "dead_mummy": same("dragrightleg"), "dead_bowman": ("neutral", None, "neutral"), "dead_tombguard": ("march", None, None),
    "dead_embalmer": ("gracefularms", None, None), "dead_pharaoh": ("proud", None, "proud"),
    # the crews of the snow
    "dead_berserker": ("angry", None, None), "dead_draugr": ("legsapart", None, None), "dead_shieldman": ("shieldedleft", None, None),
    "dead_huntsman": ("swat", None, None), "dead_jarl": ("proud", None, None),
    # the void, and what is left of who fell
    "void_thief": ("tiptoe", None, "ontoescrouched"), "void_fighter": ("angry", None, "angry"), "void_breaker": ("heavyset", None, "heavyset"),
    "void_shooter": ("stiff", None, "stiff"), "shade_villager": ("depressed", None, "depressed"), "shade_archer": ("neutral", None, "neutral"),
    "shade_warrior": ("legsapart", None, "legsapart"), "shade_wayfarer": ("depressed", None, "depressed"),
    # bosses and their like
    "warden": ("heavyset", None, None), "knight": ("march", None, "proud"), "imp": ("bentknees", None, "bentknees"), "treant": ("stiff", None, None),
    "boss_harrow": ("proud", None, None), "boss_bramble": ("gracefularms", None, None), "boss_crag": ("heavyset", None, None),
    "boss_rime": ("bigsteps", None, None), "boss_dune": ("proud", None, None), "boss_bull": ("swingshoulders", None, None),
    "boss_heart": ("legsapart", None, None), "wukong": ("strutting", None, "akimbo"),
}
KIND = ("walk", "run", "stand")
CLIP = ("walk", "run", "idle")


def split(text):
    at = [m.start() for m in re.finditer(r"^\[clips\.\w+\]$", text, re.M)] + [len(text)]
    return text[: at[0]], {re.match(r"\[clips\.(\w+)\]", text[a:b]).group(1): text[a:b].rstrip("\n") + "\n" for a, b in zip(at, at[1:])}


def speed(clip):
    m = re.search(r"^speed = (.*)$", clip, re.M)
    return float(m.group(1)) if m else None


def paced(clip, want):
    """The clip played faster or slower, so that it goes over to the run at about the speed it did before."""
    k = min(1.55, max(0.8, want / speed(clip)))
    clip = re.sub(r"^(t|length) = (.*)$", lambda m: f"{m.group(1)} = {round(float(m.group(2)) / k, 4)}", clip, flags=re.M)
    return re.sub(r"^speed = .*$", f"speed = {round(speed(clip) * k, 3)}", clip, flags=re.M), speed(clip) * k


class Engine:
    def __init__(self, project):
        cubiq = os.environ.get("CUBIQ") or os.path.join(ROOT, "tools/cubiq")
        self.p = subprocess.Popen([cubiq, "mcp", "--project", project, "--no-render"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
        self.n = 0
        self.ask("initialize", {"protocolVersion": "2025-03-26", "capabilities": {}, "clientInfo": {"name": "motions", "version": "1"}})

    def ask(self, method, params):
        self.n += 1
        self.p.stdin.write(json.dumps({"jsonrpc": "2.0", "id": self.n, "method": method, "params": params}) + "\n")
        self.p.stdin.flush()
        while True:
            r = json.loads(self.p.stdout.readline())
            if r.get("id") == self.n:
                return r

    def call(self, tool, **args):
        r = self.ask("tools/call", {"name": tool, "arguments": args})["result"]
        if r.get("isError"):
            raise SystemExit(f"{tool} {args.get('rig')} {args.get('name')}: {r['content'][0]['text'][:600]}")
        return r.get("structuredContent") or json.loads(r["content"][0]["text"])


def main():
    want = sys.argv[1:] or list(WAYS)
    with tempfile.TemporaryDirectory() as scratch:
        copy = os.path.join(scratch, "game")
        shutil.copytree(GAME, copy, ignore=shutil.ignore_patterns("dist", ".voxel", "sounds", "tests"))
        for rig in want:  # places where something is hung have no model, and the engine saves none like that
            at = os.path.join(copy, "assets/rigs", rig + ".toml")
            text = re.sub(r'^model = ""$', 'model = "i_stone"', open(at).read(), flags=re.M)
            open(at, "w").write(text)
        engine, loops = Engine(copy), {}
        for rig in want:
            path = os.path.join("assets/rigs", rig + ".toml")
            head, clips = split(open(os.path.join(GAME, path)).read())
            new, before = {}, speed(clips["walk"])

            def fitted(take):
                if take not in loops:
                    one = {} if take.endswith("_stand") else {"loop_seconds": [0.6, 2.6]}
                    engine.call("motion_design", words=take.split("/")[1].replace("_", " "), take=take, save_as="taken", overwrite=True, **one)
                    loops[take] = open(os.path.join(copy, "assets/motions/human/taken.kata")).read()
                r = engine.call("motion_write", rig=rig, name=clip, source=loops[take] + ("" if "\nloop" in loops[take] else "\nloop\n"), overwrite=True)
                made = split(open(os.path.join(copy, path)).read())[1][clip]
                return made, f"{take}: {r['seen']['scores']['overall']} of 10, more real than {(r['seen'].get('real') or {}).get('score')} of 100"

            for style, kind, clip in zip(WAYS[rig], KIND, CLIP):
                if style:
                    take = style if "/" in style else f"100style/{style}_{kind}"
                    new[clip], says = fitted(take)
                    if clip == "walk" and not speed(new[clip]):
                        raise SystemExit(f"{rig}: {take} does not get anywhere, take another")
                    if clip == "walk" and "/" not in style:
                        new[clip], pace = paced(new[clip], before)
                        if pace < 0.88 * before:  # too slow for how fast it goes in the game: the same person in a hurry
                            quick, more = fitted(f"100style/{style}_run")
                            quick, fast = paced(quick, before)
                            if abs(fast - before) < abs(pace - before):
                                new[clip], says, pace = quick, more, fast
                        says += f", {pace:.2f} m/s, was {before:.2f}"
                    new[clip] = joined(clip, tomllib.loads(new[clip])["clips"][clip])
                    print(rig, clip, says, flush=True)
            clips.update(new)
            with open(os.path.join(GAME, path), "w") as f:
                f.write(head + "\n".join(clips[k] for k in sorted(clips)))


main()
