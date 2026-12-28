#!/usr/bin/env python3
"""Runs watts_worlds.luau: THE LONG NIGHT, the sheets and the texts in profiles that go from one server to another.

    python3 -I tests/rig/worlds/watts_worlds.py [--rig FOLDER] [name=FOLDER ...]

The store, the servers and the older builds are saving_worlds' own: everything in that file down to its first scene
is put in front of this one. The builds are taken out of git, or given as name=FOLDER as there. a80=FOLDER is one more
that can be given: a build with badges and name cards and without a season, which was never one of its own in git.
"""
import io
import pathlib
import subprocess
import sys
import tarfile
import tempfile

HERE = pathlib.Path(__file__).resolve()
TREE = HERE.parents[3]
BUILDS = {"z79": "4ee6729", "b76": "f62474b", "a75": "e9c43e9", "c74": "bfd96b5"}
FIRST_SCENE = "-- ── 1. an old profile"


def main() -> int:
    args = sys.argv[1:]
    rig = HERE.parents[1]
    if "--rig" in args:
        at = args.index("--rig")
        rig = pathlib.Path(args[at + 1])
        del args[at : at + 2]
    with tempfile.TemporaryDirectory() as folder:
        builds = list(args)
        for name, commit in ({} if builds else BUILDS).items():
            made = subprocess.run(
                ["git", "-C", str(TREE), "archive", commit, "src", "default.project.json"],
                capture_output=True,
                check=True,
            )
            into = pathlib.Path(folder) / name
            tarfile.open(fileobj=io.BytesIO(made.stdout)).extractall(into, filter="data")
            builds.append(f"{name}={into}")
        head, found, _ = (HERE.parent / "saving_worlds.luau").read_text().partition(FIRST_SCENE)
        assert found, "saving_worlds has no first scene any more"
        both = pathlib.Path(folder) / "watts_worlds.luau"
        both.write_text(head + HERE.with_suffix(".luau").read_text())
        worst = 0
        for events in ("immediate", "deferred"):
            print(f"── events {events} ──", flush=True)
            done = subprocess.run(["luaurun", str(both), str(rig), str(TREE), events, *builds])
            worst = max(worst, abs(done.returncode))
        return min(worst, 1)


if __name__ == "__main__":
    sys.exit(main())
