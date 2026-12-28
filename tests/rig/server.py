#!/usr/bin/env python3
"""The server test engine: runs the real src/server of a tree in virtual time.

    python3 -I tests/rig/server.py <tree> <scenario | file.luau | all> [name=value ...] [-q | -v]

What the names mean is in tests/rig/README.md. The exit code is 0 only when nothing failed and nothing threw.
"""
import concurrent.futures
import os
import re
import shutil
import subprocess
import sys

RIG = os.path.dirname(os.path.abspath(__file__))
RUNNER = os.environ.get("LUAURUN", "/usr/local/bin/luaurun")
# With the addresses of a process at the same place every time, tables that have instances for keys are walked in the
# same order every time: the same seed then plays the same round.
SAME = ["setarch", os.uname().machine, "-R"] if shutil.which("setarch") else []


def scenarios():
    """The names of all scenarios. A file that returns a function is a library for them (bots), and none itself."""
    names = []
    for f in sorted(os.listdir(os.path.join(RIG, "scenarios"))):
        if f.endswith(".luau"):
            with open(os.path.join(RIG, "scenarios", f), encoding="utf-8") as text:
                if not re.search(r"^return function", text.read(), re.M):
                    names.append(f[:-5])
    return names


def runs():
    """What `all` starts: every scenario, and once more with the options its line `-- all also runs it with: …` has."""
    out = []
    for name in scenarios():
        out.append((name, []))
        with open(os.path.join(RIG, "scenarios", name + ".luau"), encoding="utf-8") as text:
            for more in re.findall(r"^-- all also runs it with: (.+)$", text.read(), re.M):
                out.append((name, more.split()))
    return out


def command(tree, scenario, rest):
    path = scenario if scenario.endswith(".luau") else os.path.join(RIG, "scenarios", scenario + ".luau")
    if not os.path.exists(path):
        sys.exit(f"no scenario {scenario}; there are: {', '.join(scenarios())}")
    return [*SAME, RUNNER, os.path.join(RIG, "server", "main.luau"), RIG, os.path.abspath(tree), os.path.abspath(path), *rest]


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    tree, what, rest = sys.argv[1], sys.argv[2], sys.argv[3:]
    if not os.path.exists(os.path.join(tree, "default.project.json")):
        sys.exit(f"{tree} is no copy of the project (no default.project.json)")
    if what != "all":
        sys.exit(subprocess.run(command(tree, what, rest)).returncode)

    # Every scenario, three at a time (or `at_once=`), one line each; the text of a bad one is printed whole at the end.
    at_once = 3
    for option in [o for o in rest if o.startswith("at_once=")]:
        at_once = int(option[8:])
        rest.remove(option)
    bad, known = {}, []

    def one(what):
        name, more = what
        r = subprocess.run(command(tree, name, [*rest, *more, "-q"]), capture_output=True, text=True, errors="replace")
        lines = (r.stdout + r.stderr).strip().split("\n")
        summary = next((l for l in reversed(lines) if l.startswith("SUMMARY")), f"SUMMARY scenario={name} CRASHED")
        summary = " ".join([summary, *more])
        name = " ".join([name, *more])
        return name, r.returncode, summary, r.stdout + r.stderr

    with concurrent.futures.ThreadPoolExecutor(at_once) as pool:
        for name, code, summary, text in pool.map(one, runs()):
            print(("ok   " if code == 0 else "BAD  ") + re.sub(r"^SUMMARY ", "", summary), flush=True)
            known += [f"{name}: {line[6:]}" for line in text.split("\n") if line.startswith("KNOWN ")]
            if code != 0:
                bad[name] = text
    for name, text in bad.items():
        print(f"\n== {name}\n{text[:6000]}")
    for line in known:
        print(f"known fault of the game, not mended yet: {line}")
    sys.exit(1 if bad else 0)


main()
