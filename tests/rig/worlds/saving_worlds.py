#!/usr/bin/env python3
"""Runs saving_worlds.luau: profiles that go from a server of this build to one of an older build and back.

    python3 -I tests/rig/worlds/saving_worlds.py [--rig FOLDER] [name=FOLDER ...]

The older builds are taken out of git, into a folder of their own that is gone afterwards. Where there is no git,
give them as name=FOLDER, each a folder with src/ and default.project.json in it; one of them has to be z79.
Exit 0 when everything is right, with events that run their handlers at once and with ones that defer them.
"""
import pathlib
import subprocess
import sys
import tarfile
import io
import tempfile

HERE = pathlib.Path(__file__).resolve()
TREE = HERE.parents[3]
# The last build without any of it, two from the days of the bench, and the last before there was one.
BUILDS = {"z79": "4ee6729", "b76": "f62474b", "a75": "e9c43e9", "c74": "bfd96b5"}


def main() -> int:
    args = sys.argv[1:]
    rig = HERE.parents[1]
    if "--rig" in args:
        at = args.index("--rig")
        rig = pathlib.Path(args[at + 1])
        del args[at : at + 2]
    with tempfile.TemporaryDirectory() as folder:
        builds = list(args)
        if not builds:
            for name, commit in BUILDS.items():
                made = subprocess.run(
                    ["git", "-C", str(TREE), "archive", commit, "src", "default.project.json"],
                    capture_output=True,
                    check=True,
                )
                into = pathlib.Path(folder) / name
                tarfile.open(fileobj=io.BytesIO(made.stdout)).extractall(into, filter="data")
                builds.append(f"{name}={into}")
        worst = 0
        for events in ("immediate", "deferred"):
            print(f"── events {events} ──", flush=True)
            done = subprocess.run(
                ["luaurun", str(HERE.with_suffix(".luau")), str(rig), str(TREE), events, *builds]
            )
            worst = max(worst, abs(done.returncode))
        return min(worst, 1)


if __name__ == "__main__":
    sys.exit(main())
