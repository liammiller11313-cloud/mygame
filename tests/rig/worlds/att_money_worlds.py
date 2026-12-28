#!/usr/bin/env python3
"""Runs att_money_worlds.luau: what is lost, given twice or sold for nothing when servers, builds and failures meet.

    python3 -I tests/rig/worlds/att_money_worlds.py --rig FOLDER z79=FOLDER

FOLDER is the rig that is run, and the source of alpha 79z. The top of saving_worlds.luau, with its store and its
servers, is put in front, as in watts_worlds.
"""
import pathlib
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve()
FIRST_SCENE = "-- ── 1. an old profile"


def main() -> int:
    args = sys.argv[1:]
    rig = str(HERE.parents[1])
    if args[:1] == ["--rig"]:
        rig, args = args[1], args[2:]
    head, found, _ = (HERE.parent / "saving_worlds.luau").read_text().partition(FIRST_SCENE)
    assert found, "saving_worlds has no first scene any more"
    worst = 0
    with tempfile.TemporaryDirectory() as folder:
        both = pathlib.Path(folder) / "att_money_worlds.luau"
        both.write_text(head + HERE.with_suffix(".luau").read_text())
        for events in ("immediate", "deferred"):
            print(f"── events {events} ──", flush=True)
            done = subprocess.run(["luaurun", str(both), rig, str(HERE.parents[3]), events, *args])
            worst = max(worst, abs(done.returncode))
    return min(worst, 1)


if __name__ == "__main__":
    sys.exit(main())
