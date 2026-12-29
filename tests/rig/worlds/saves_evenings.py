#!/usr/bin/env python3
"""Runs saves_evenings.luau: evenings that dice have made up, on servers of every build, round the day Beta goes out.

    python3 -I tests/rig/worlds/saves_evenings.py [seeds=1-20] [events=immediate|deferred|both] [day=no] [same=yes] [trace=1] name=FOLDER ...

The names are beta_worlds' (z79, b76, a75, c74, a80, b80, c80); the store and the servers are saving_worlds'. `day=no` is
the same without Beta: only builds up to this one, with the switch off. `same=yes` plays each evening a second time with
80c in the place of this build, and what is left in the store has to be the same to the letter. Exit 0 when every law held after every step.
"""
import pathlib
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve()
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE.parent))
from beta_worlds import FIRST_SCENE, OFF, ON, with_out  # noqa: E402


def main() -> int:
    given = dict(arg.split("=", 1) for arg in sys.argv[1:])
    seeds, events = given.pop("seeds", "1-20"), given.pop("events", "both")
    alike = given.pop("same", "no") == "yes"
    day = given.pop("day", "yes") == "yes" and not alike
    trace = given.pop("trace", "0") == "1"
    if not given:
        sys.exit("saves_evenings needs the older builds: z79=FOLDER ... c80=FOLDER")
    with tempfile.TemporaryDirectory() as folder:
        root = pathlib.Path(folder)
        builds = [f"{name}={where}" for name, where in given.items()]
        builds.append("beta=" + with_out(root / "beta", ON))
        before = with_out(root / "before", OFF)
        head, found, _ = (HERE.parent / "saving_worlds.luau").read_text().partition(FIRST_SCENE)
        assert found, "saving_worlds has no first scene any more"
        both = root / "saves_evenings.luau"
        flags = ", ".join("true" if flag else "false" for flag in (day, trace, alike))
        said = f'local SEEDS = "{seeds}"\nlocal DAY, TRACE, SAME = {flags}\n'
        both.write_text(head + said + HERE.with_suffix(".luau").read_text())
        worst = 0
        for kind in ("immediate", "deferred") if events == "both" else (events,):
            print(f"── events {kind}, seeds {seeds} ──", flush=True)
            rig = str(HERE.parents[1])
            done = subprocess.run(["luaurun", str(both), rig, before, kind, *builds])
            worst = max(worst, abs(done.returncode))
        return min(worst, 1)


if __name__ == "__main__":
    sys.exit(main())
