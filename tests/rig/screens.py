#!/usr/bin/env python3
"""Runs a scene of the game's client on one or more devices, and draws its pictures.

    python3 -I tests/rig/screens.py <tree> <scene name | file.luau> <device[,device...] | all> [key=value ...] [draw=1] [out=<folder>]

See tests/rig/README.md, "Screens". A scene's name is looked for in tests/rig/scenes. Two devices run at a time.
Exit code 0 only when nothing failed and no error came.
"""
import concurrent.futures
import glob
import json
import os
import re
import subprocess
import sys
import tempfile

RIG = os.path.dirname(os.path.abspath(__file__))
DEVICES = ["pc1080", "pcpad", "ipad9", "ipad10", "iphone14", "e17", "up17", "half", "small"]
RUNNER = os.environ.get("LUAURUN", "luaurun")


def scene_file(name):
    for path in (name, os.path.join(RIG, "scenes", name + ".luau")):
        if path.endswith(".luau") and os.path.exists(path):
            return os.path.abspath(path)
    names = sorted(os.path.basename(p)[:-5] for p in glob.glob(os.path.join(RIG, "scenes", "*.luau")))
    sys.exit(f"no scene {name}. There are: {', '.join(names)}")


def run(tree, scene, device, extra, out, limit):
    command = ["nice", "-n", "5", RUNNER, os.path.join(RIG, "client", "main.luau"), tree, scene, device, out, *extra]
    try:
        done = subprocess.run(command, capture_output=True, text=True, timeout=limit, errors="replace")
        text, code = done.stdout + done.stderr, done.returncode
    except subprocess.TimeoutExpired as late:
        text = (late.stdout or b"").decode("utf8", "replace") + f"\nERROR the run took longer than {limit} s and was stopped (limit_s=<seconds> gives it more)"
        code = 1
    if "SUMMARY " not in text:
        # The engine itself fell over: that is an error like any other.
        text += f"\nSUMMARY scene={os.path.basename(scene)[:-5]} device={device} checks=0 fails=0 errors=1 cpu=0.0s"
        code = code or 1
    return device, text, code


def draw(files, pictures):
    environment = dict(os.environ)
    if pictures:
        environment["PICTURES"] = pictures
    done = subprocess.run(["nice", "-n", "5", "node", os.path.join(RIG, "client", "render.js"), *files], capture_output=True, text=True, env=environment, cwd=tempfile.gettempdir())
    print(done.stdout, end="")
    if done.returncode:
        print(done.stderr[-3000:])
    return done.returncode


def main():
    args = [a for a in sys.argv[1:] if "=" not in a or os.path.exists(a)]
    pairs = dict(a.split("=", 1) for a in sys.argv[1:] if a not in args)
    if len(args) != 3:
        sys.exit(__doc__)
    tree, scene = os.path.abspath(args[0]), scene_file(args[1])
    if not os.path.isdir(os.path.join(tree, "src", "client")):
        sys.exit(f"{tree} is no copy of the project: it has no src/client")
    devices = DEVICES if args[2] == "all" else args[2].split(",")
    for device in devices:
        if device not in DEVICES:
            sys.exit(f"no device {device}. There are: {', '.join(DEVICES)}")
    wants, pictures = pairs.pop("draw", "0") != "0", pairs.pop("pictures", "")
    limit = float(pairs.pop("limit_s", "300"))
    out = os.path.abspath(pairs.pop("out", "") or tempfile.mkdtemp(prefix="screens_"))
    os.makedirs(out, exist_ok=True)
    extra = [f"{k}={v}" for k, v in pairs.items()]

    worst, shots = 0, []
    with concurrent.futures.ThreadPoolExecutor(2) as pool:
        for device, text, code in pool.map(lambda d: run(tree, scene, d, extra, out, limit), devices):
            worst = max(worst, 1 if code else 0)
            if len(devices) > 1:
                print(f"== {device}")
            for line in text.splitlines():
                shot = re.match(r"SHOT (.*\.json)$", line)
                if shot:
                    shots.append(shot.group(1))
                    if wants:
                        continue
                print(line)
            sys.stdout.flush()
    if wants and shots:
        worst = max(worst, 1 if draw(shots, pictures) else 0)
        for file in shots:
            os.unlink(file)
    sys.exit(worst)


main()
