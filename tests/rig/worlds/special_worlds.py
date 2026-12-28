#!/usr/bin/env python3
"""Runs special_worlds.luau: the two weapons out of a game pass, in profiles that go between servers of this build and older ones.

    python3 -I tests/rig/worlds/special_worlds.py [--rig FOLDER] [name=FOLDER ...]

The stores and the servers are those of saving_worlds.luau, up to its first scene. The older build is one
that was published without them, out of git; where there is no git, give one or more as name=FOLDER.
Exit 0 when everything is right, with events that run their handlers at once and with ones that defer them.
"""
import io
import pathlib
import subprocess
import sys
import tarfile
import tempfile

HERE = pathlib.Path(__file__).resolve()
TREE = HERE.parents[3]
# The first of them that knows how to keep a gun it has not got is given by name: it is newer than 80a.
BUILDS = {"a80": "a743840"}
ENDS = "-- ── 1. an old profile"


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
        servers, found, _ = (HERE.parent / "saving_worlds.luau").read_text().partition(ENDS)
        assert found, "saving_worlds.luau has no first scene any more"
        both = pathlib.Path(folder) / "special_worlds.luau"
        both.write_text(servers + "do\n" + HERE.with_suffix(".luau").read_text() + "end\n")
        worst = 0
        for events in ("immediate", "deferred"):
            print(f"── events {events} ──", flush=True)
            done = subprocess.run(["luaurun", str(both), str(rig), str(TREE), events, *builds])
            worst = max(worst, abs(done.returncode))
        return min(worst, 1)


if __name__ == "__main__":
    sys.exit(main())
