#!/usr/bin/env python3
"""Runs saves_pages.luau: the day's page of what players say and the list of bans, written by several servers at once.

    python3 -I tests/rig/worlds/saves_pages.py c80=FOLDER [seeds=1-20]

c80 is alpha 80c, which writes the same page and knows neither of its two new fields.
"""
import pathlib
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve()
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE.parent))
from beta_worlds import FIRST_SCENE  # noqa: E402


def main() -> int:
    given = dict(arg.split("=", 1) for arg in sys.argv[1:])
    seeds = given.pop("seeds", "1-20")
    with tempfile.TemporaryDirectory() as folder:
        head, found, _ = (HERE.parent / "saving_worlds.luau").read_text().partition(FIRST_SCENE)
        assert found, "saving_worlds has no first scene any more"
        both = pathlib.Path(folder) / "saves_pages.luau"
        both.write_text(head + f'local SEEDS = "{seeds}"\n' + HERE.with_suffix(".luau").read_text())
        worst = 0
        for kind in ("immediate", "deferred"):
            print(f"── events {kind}, seeds {seeds} ──", flush=True)
            done = subprocess.run(
                ["luaurun", str(both), str(HERE.parents[1]), str(HERE.parents[3]), kind]
                + [f"{name}={where}" for name, where in given.items()]
            )
            worst = max(worst, abs(done.returncode))
        return min(worst, 1)


if __name__ == "__main__":
    sys.exit(main())
