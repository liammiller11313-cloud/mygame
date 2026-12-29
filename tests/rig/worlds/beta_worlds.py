#!/usr/bin/env python3
"""Runs beta_worlds.luau: the day Beta goes out, for everybody who has ever been here and everybody who has not.

    python3 -I tests/rig/worlds/beta_worlds.py [--rig FOLDER] [name=FOLDER ...]

The store and the servers are saving_worlds' own: everything in that file down to its first scene is put in front of
this one. The server of Beta is this tree with one word of Config/BetaConfig changed, in a copy that is gone afterwards.
The older builds are taken out of git, or given as name=FOLDER: z79, b76, a75 and c74 know no badge, and a80, b80 and
c80 give ALPHA SURVIVOR to everybody. Exit 0 when everything is right, with events that run their handlers at once and
with ones that defer them.
"""
import io
import pathlib
import shutil
import subprocess
import sys
import tarfile
import tempfile

HERE = pathlib.Path(__file__).resolve()
TREE = HERE.parents[3]
BUILDS = {
    "z79": "4ee6729",
    "b76": "f62474b",
    "a75": "e9c43e9",
    "c74": "bfd96b5",
    "a80": "a743840",
    "b80": "60fec32",
    "c80": "6735d64",
}
FIRST_SCENE = "-- ── 1. an old profile"
OFF, ON = "\nBetaConfig.Out = false\n", "\nBetaConfig.Out = true\n"


def with_out(into: pathlib.Path, said: str) -> str:
    """A copy of this tree with the switch as `said`."""
    shutil.copytree(TREE / "src", into / "src")
    shutil.copy(TREE / "default.project.json", into)
    config = into / "src/shared/Config/BetaConfig.lua"
    text = config.read_text()
    assert OFF in text or ON in text, "BetaConfig has no line for the switch any more"
    config.write_text(text.replace(ON, said).replace(OFF, said))
    return str(into)


def main() -> int:
    args = sys.argv[1:]
    rig = HERE.parents[1]
    if "--rig" in args:
        at = args.index("--rig")
        rig = pathlib.Path(args[at + 1])
        del args[at : at + 2]
    with tempfile.TemporaryDirectory() as folder:
        root = pathlib.Path(folder)
        builds = list(args)
        for name, commit in ({} if builds else BUILDS).items():
            made = subprocess.run(
                ["git", "-C", str(TREE), "archive", commit, "src", "default.project.json"],
                capture_output=True,
                check=True,
            )
            tarfile.open(fileobj=io.BytesIO(made.stdout)).extractall(root / name, filter="data")
            builds.append(f"{name}={root / name}")
        builds.append("beta=" + with_out(root / "beta", ON))
        # And this one with it off, whatever it is set to by the time this is run.
        before = with_out(root / "before", OFF)
        head, found, _ = (HERE.parent / "saving_worlds.luau").read_text().partition(FIRST_SCENE)
        assert found, "saving_worlds has no first scene any more"
        both = root / "beta_worlds.luau"
        both.write_text(head + HERE.with_suffix(".luau").read_text())
        worst = 0
        for events in ("immediate", "deferred"):
            print(f"── events {events} ──", flush=True)
            done = subprocess.run(["luaurun", str(both), str(rig), before, events, *builds])
            worst = max(worst, abs(done.returncode))
        return min(worst, 1)


if __name__ == "__main__":
    sys.exit(main())
