#!/usr/bin/env python3
"""How hard is it? Whole rounds played by bots (scenarios/bots.luau), and what came of them.

    python3 -I tests/rig/bench.py <tree> [mode=Campaign|Classic] [map=Zombieville] [players=3] [skill=0.5]
                                  [rounds=8] [seed=1] [difficulty=Easy|Medium|Hard|Devil] [played=5] [at_once=3] [out=<file>]

`skill` is 0 for somebody's first evening, 0.5 for the usual player, 1 for a good one. Round n has the seed seed + n - 1,
so two trees that are given the same seeds play the same evenings. Every other name=value goes to the engine (hz=, ...).
`played` is how many rounds each of them has finished before: with 0 they are newcomers, whom the game helps, and who
play on EASY when they are alone, whatever `difficulty` says.
One JSON line per round is written to `out` (a file in the temporary folder unless it is given), with a first line that
says what was asked for.

It says which of two trees is harder, not how many real people will win: see the README, "The bench".
"""
import concurrent.futures
import json
import os
import statistics
import subprocess
import sys
import tempfile
import time

RIG = os.path.dirname(os.path.abspath(__file__))


def main():
    if len(sys.argv) < 2 or not os.path.exists(os.path.join(sys.argv[1], "default.project.json")):
        sys.exit(__doc__)
    tree = os.path.abspath(sys.argv[1])
    want = {"mode": "Campaign", "map": "Zombieville", "players": "3", "skill": "0.5", "rounds": "8", "seed": "1", "at_once": "3"}
    for word in sys.argv[2:]:
        name, _, value = word.partition("=")
        if not _:
            sys.exit(f"{word}: name=value is wanted\n{__doc__}")
        want[name] = value
    rounds, first, at_once = int(want.pop("rounds")), int(want.pop("seed")), int(want.pop("at_once"))
    out = want.pop("out", None) or os.path.join(
        tempfile.gettempdir(),
        "bench-%s-%s-%sp-%s-%s.jsonl"
        % (want["mode"], want["map"], want["players"], want.get("difficulty", "as_is"), time.strftime("%H%M%S")),
    )
    rest = [f"{name}={value}" for name, value in want.items()]
    print(f"{tree}: {' '.join(rest)}, {rounds} rounds from seed {first}")

    def one(seed):
        r = subprocess.run(
            [sys.executable, "-I", os.path.join(RIG, "server.py"), tree, os.path.join(RIG, "bench.luau"), *rest, f"seed={seed}", "-q"],
            capture_output=True,
            text=True,
            errors="replace",
        )
        line = next((l for l in r.stdout.split("\n") if l.startswith("RESULT ")), None)
        return seed, r.returncode, json.loads(line[7:]) if line else None, r.stdout + r.stderr

    rows, faults = [], []
    with open(out, "w") as f, concurrent.futures.ThreadPoolExecutor(at_once) as pool:
        f.write(json.dumps({"tree": tree, "asked": want, "rounds": rounds, "seed": first}) + "\n")
        for seed, code, row, text in pool.map(one, range(first, first + rounds)):
            if code != 0:
                faults.append((seed, text))
            if row is None:
                print(f"  seed {seed}: no result", flush=True)
                continue
            rows.append(row)
            f.write(json.dumps(row) + "\n")
            f.flush()
            team = row["players"]
            far = f"wave {row['wave']}"
            if want["mode"] == "Campaign":
                far += f", {row['towers']} of {row['towersTotal']} towers" + (", finale" if row["powered"] else "")
            total = lambda key: sum(p.get(key) or 0 for p in team)
            print(
                f"  seed {seed}: {'WON ' if row['won'] else 'lost'} {far}, {row['minutes']:.1f} min, {total('kills')} kills, "
                f"{total('downs')} downs, {total('deaths')} deaths",
                flush=True,
            )

    if rows:
        won = [r for r in rows if r["won"]]
        lost = [r for r in rows if not r["won"]]
        print(f"\nWON {len(won)} of {len(rows)}" + (f" on {rows[0]['difficulty']}" if rows[0].get("difficulty") else ""))
        if lost:
            waves = sorted(r["wave"] for r in lost)
            print(f"  the others ended in wave {', '.join(map(str, waves))}")
            if want["mode"] == "Campaign":
                lit = sorted(r["towers"] for r in lost)
                print(f"  with {', '.join(map(str, lit))} towers lit; {sum(r['powered'] for r in lost)} of them in the finale")

        def say(name, values, form="{:.1f}"):
            if values:
                spread = statistics.pstdev(values)
                show = lambda v: form.format(v)
                print(f"  {name:<22}{show(statistics.mean(values)):>8}   +- {show(spread):<7} {show(min(values))} to {show(max(values))}")

        people = [p for r in rows for p in r["players"]]
        say("minutes", [r["minutes"] for r in rows])
        say("most infected at once", [r["most"] for r in rows], "{:.0f}")
        print("  for each player:")
        for key, name in (("kills", "kills"), ("downs", "downs"), ("deaths", "deaths"), ("held", "held"), ("dollars", "Dollars"), ("xp", "XP")):
            say("  " + name, [p[key] for p in people if p.get(key) is not None], "{:.0f}" if key in ("kills", "dollars", "xp") else "{:.1f}")
        shots = sum(p["shots"] for p in people)
        if shots:
            print(f"    hits {100 * sum(p['hits'] for p in people) / shots:.0f}% of {shots} shots, {100 * sum(p['heads'] for p in people) / max(sum(p['hits'] for p in people), 1):.0f}% of those a head")
    print(f"  one line per round: {out}")
    for seed, text in faults:
        print(f"\n== seed {seed} has fails or errors\n{text[-2500:]}")
    sys.exit(1 if faults else 0)


main()
