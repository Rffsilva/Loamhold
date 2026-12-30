#!/usr/bin/env python3
"""Makes the pictures of the tasks at workplaces: the clay models kt_* and their sizes for the script.

    sources/task-art/build.py            all of them (about two minutes)
    sources/task-art/build.py kt_axe     only those whose name begins so

Draw in sprites.py, then run this from anywhere. CUBIQ names the engine, else tools/cubiq finds it.
"""
import json, os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")
sys.path.insert(0, HERE)
import sprites

GAME = os.path.join(ROOT, "game")
names = [n for n in sorted(sprites.P) if len(sys.argv) < 2 or any(n.startswith(a) for a in sys.argv[1:])]

out = ["-- How large the pictures of the tasks are, metres from where each one stands: { left, bottom, right, top }.", "-- world: none", "--",
       "-- Written by sources/task-art/build.py together with the clay models kt_*: change them there.", "", "return {"]
for n in sorted(sprites.P):
    size = [("%.3f" % v).rstrip("0").rstrip(".") if abs(v) > 5e-4 else "0" for v in sprites.P[n][0].bbox()]
    out.append(f"    {n[3:]} = {{ {', '.join(size)} }},")
with open(os.path.join(GAME, "scripts", "task_art.luau"), "w") as f:
    f.write("\n".join(out + ["}"]) + "\n")

engine = subprocess.Popen([os.path.join(ROOT, "tools", "cubiq"), "mcp", "--project", GAME], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
count = 0


def ask(method, params):
    global count
    count += 1
    engine.stdin.write(json.dumps({"jsonrpc": "2.0", "id": count, "method": method, "params": params}) + "\n")
    engine.stdin.flush()
    while True:
        answer = json.loads(engine.stdout.readline())
        if answer.get("id") == count:
            return answer


ask("initialize", {"protocolVersion": "2024-11-05", "capabilities": {}, "clientInfo": {"name": "task-art", "version": "1"}})
engine.stdin.write(json.dumps({"jsonrpc": "2.0", "method": "notifications/initialized"}) + "\n")
for n in names:
    drawing, about = sprites.P[n]
    r = ask("tools/call", {"name": "model_write", "arguments": {"name": n, "source": drawing.clay(n, about), "overwrite": True}})
    if "error" in r or r["result"].get("isError"):
        print(n, json.dumps(r)[:400])
print(len(names), "pictures")
engine.stdin.close()
engine.wait(30)
