#!/usr/bin/env python3
"""
What every gun does, worked out from the real config, and the rules they are
held to against each other.

WeaponConfig's header says what each class is for. This is what keeps that true:
it reads the numbers out of WeaponConfig, InfectedConfig, EconomyConfig and
EveryManConfig, prints them side by side, and fails when one gun is best at
everything again, or a dear one is worse than a cheap one of its own class.

    ./scripts/weapon_balance.py            the table, and the rules
    ./scripts/weapon_balance.py --check    the rules only, exit 1 when one is broken

The columns:
    a second     damage a second while the trigger is held
    sustained    the same with the reload counted in, magazine after magazine, at
                 no more than CLICKS trigger pulls a second for a gun you click
    Common ...   body shots each of them takes, inside the falloff
    head         "yes" where one head shot drops a Hunter and a Charger both
    player       seconds good body hits take to beat somebody at full health in
                 EVERY MAN FOR THEMSELVES, where a gun's own damage is not asked

It counts, it does not simulate: spread, a horde and a player who misses are in
docs/WEAPON_BALANCE.md, from a run of the same numbers with all three.
"""

import math
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CONFIG = ROOT / "src/shared/Config"
CLICKS = 8.0  # trigger pulls a second, for a very good finger
HAND = 6.5  # and for a good one


def read(name):
    return (CONFIG / name).read_text(encoding="utf-8")


def bare(text):
    text = re.sub(r"--\[(=*)\[.*?\]\1\]", "", text, flags=re.S)
    return re.sub(r"--[^\n]*", "", text)


def number(body, field):
    found = re.search(r"\b%s = (-?[\d.]+)," % field, body)
    return float(found.group(1)) if found else 0.0


weapons = {}
for match in re.finditer(r"\[Enums\.Weapon\.(\w+)\] = \{\n(.*?)\n\t\},", bare(read("WeaponConfig.lua")), re.S):
    body = match.group(2)
    gun = {
        key: number(body, key)
        for key in (
            "damage pellets rpm magSize reserveMax penetration penetrationFalloff reloadTime reloadPerShell"
        ).split()
    }
    gun["class"] = re.search(r'class = "(\w+)"', body).group(1)
    gun["mode"] = re.search(r'fireMode = "(\w+)"', body).group(1)
    weapons[match.group(1)] = gun

prices = {
    name: int(price)
    for name, price in re.findall(
        r"id = Enums\.Weapon\.(\w+),\s*category = \"\w+\",\s*price = (\d+)", bare(read("EconomyConfig.lua"))
    )
}
health = {
    name: int(value)
    for name, value in re.findall(
        r"\[Enums\.Infected\.(\w+)\] = \{\n.*?\n\t\thealth = (\d+),", bare(read("InfectedConfig.lua")), re.S
    )
}
tiers = {
    name: float(value) * health["Common"]
    for name, value in re.findall(r'id = "(Reinforced|Police)",.*?health = ([\d.]+),', bare(read("InfectedConfig.lua")), re.S)
}
HEAD = float(re.search(r"\[Enums\.HitRegion\.Head\] = ([\d.]+)", bare(read("GameConfig.lua"))).group(1))
rivals = {
    name: float(seconds)
    for name, seconds in re.findall(r"(\w+) = \{ seconds = ([\d.]+)", bare(read("EveryManConfig.lua")))
}


def pace(gun, clicks):
    """Seconds between two shots: the gun's own, or the finger's where it is the slower one."""
    own = 60 / gun["rpm"]
    return own if gun["mode"] in ("Auto", "Melee") else max(own, 1 / clicks)


def sustained(gun):
    shot = gun["damage"] * gun["pellets"]
    if gun["magSize"] <= 0 or gun["reserveMax"] == 0:
        return shot * gun["rpm"] / 60
    reload = gun["reloadTime"] + gun["reloadPerShell"] * gun["magSize"]
    return shot * gun["magSize"] / ((gun["magSize"] - 1) * pace(gun, CLICKS) + max(reload, 60 / gun["rpm"]))


def shots(gun, hp, share=1.0):
    each = gun["damage"] * gun["pellets"] * share
    return math.ceil(hp / each - 1e-9) if each > 0 else 0


def rival_hits(gun):
    """EveryManConfig.hitDamage, line for line."""
    hits = math.floor(1 + rivals.get(gun["class"], rivals["Special"]) * gun["rpm"] / 60 + 0.5)
    if gun["class"] == "Melee":
        return min(max(hits, 2), 5 if gun["rpm"] > 200 else 3)
    magazine = math.floor(gun["magSize"] * 0.75) if gun["magSize"] > 0 else hits
    return max(min(hits, max(magazine, 2)), 3 if gun["magSize"] == 2 else 2)


def in_line(gun):
    """Plain Commons in a row that one round to the first one's chest kills."""
    left, count = gun["damage"], 0
    while left >= health["Common"] - 1e-9 and count <= gun["penetration"]:
        count += 1
        left *= gun["penetrationFalloff"]
    return count


for gun in weapons.values():
    gun["held"] = gun["damage"] * gun["pellets"] * gun["rpm"] / 60
    gun["sustained"] = sustained(gun)
    hits = rival_hits(gun)
    gun["player"] = (hits - 1) * pace(gun, HAND)
    if 0 < gun["magSize"] < hits:  # the Sawn-Off: both barrels leave a little, and the rest is after the reload
        gun["player"] += gun["reloadTime"]

problems = []
sold = {name: gun for name, gun in weapons.items() if name in prices}


def of(*classes):
    return {name: gun for name, gun in sold.items() if gun["class"] in classes}


def rule(ok, words):
    if not ok:
        problems.append(words)


# One gun, one thing it is best at. The machine guns are best over a long fight.
floor = min(gun["sustained"] for gun in of("LMG").values())
for name, gun in of("Pistol", "SMG", "Rifle", "Marksman", "Shotgun").items():
    rule(
        gun["sustained"] < floor,
        f"{name} does {gun['sustained']:.0f} a second with its reload counted in, and the weaker machine gun "
        f"{floor:.0f}: more than a gun that is slow to carry, blind from the hip and has nothing else",
    )
    if gun["class"] in ("SMG", "Rifle", "Marksman"):
        rule(
            gun["sustained"] <= 200,
            f"{name} does {gun['sustained']:.0f} a second with its reload counted in; the class stays under 200",
        )

# What the header says a body shot does.
common = health["Common"]
for name, gun in of("Marksman").items():
    rule(shots(gun, common) == 1, f"{name} is a marksman rifle and needs {shots(gun, common)} body shots for a Common")
for name, gun in of("Rifle", "LMG").items():
    rule(shots(gun, common) == 2, f"{name} takes {shots(gun, common)} body shots for a Common; an automatic takes two")
for name in ("UMP45", "M1911A1"):
    rule(shots(weapons[name], common) == 2, f"{name} is what everybody starts with and must drop a Common in two")

# The dearest gun of a class is never the worst of it, and none is worth twice another.
for kind in ("SMG", "Rifle", "LMG", "Marksman", "Shotgun"):
    family = {name: gun for name, gun in of(kind).items() if gun["rpm"] > 60 and name != "SawnOff"}
    dearest = max(family, key=lambda name: prices[name])
    worst = min(family, key=lambda name: family[name]["sustained"])
    best = max(family, key=lambda name: family[name]["sustained"])
    rule(dearest != worst, f"{dearest} is the dearest {kind} and does the least of them")
    rule(
        family[best]["sustained"] <= 1.6 * family[worst]["sustained"],
        f"{best} does {family[best]['sustained'] / family[worst]['sustained']:.1f} times what {worst} does, in one class",
    )

# A gun you click fires as fast as somebody can click, or its number is a promise nobody can collect.
for name, gun in weapons.items():
    if gun["mode"] == "Semi":
        rule(gun["rpm"] <= CLICKS * 60, f"{name} is clicked and says {gun['rpm']:.0f} a minute; no finger does")

# EVERY MAN FOR THEMSELVES: long enough to turn round and answer.
for name, gun in weapons.items():
    if gun["class"] != "Launcher":
        rule(gun["player"] >= 0.45, f"{name} beats a player at full health in {gun['player']:.2f} s")

if "--check" not in sys.argv:
    order = ["Pistol", "SMG", "Rifle", "LMG", "Marksman", "Shotgun", "Special", "Launcher", "Melee"]
    print(
        f"{'':23}{'price':>7}{'a second':>10}{'sustained':>11}{'Common':>8}{'Reinf.':>8}{'Riot':>6}"
        f"{'Hunter':>8}{'Charger':>9}{'head':>6}{'in line':>9}{'player':>8}"
    )
    for kind in order:
        print(kind.upper())
        names = [name for name, gun in weapons.items() if gun["class"] == kind]
        for name in sorted(names, key=lambda n: (prices.get(n, 10**6), n)):
            gun = weapons[name]
            head = shots(gun, health["Charger"], HEAD) == 1 if gun["damage"] else False
            line = int(gun["penetration"]) if kind == "Melee" else in_line(gun) if gun["pellets"] == 1 else 0
            print(
                f"  {name:21}{prices.get(name, '-'):>7}{gun['held']:>10.0f}{gun['sustained']:>11.0f}"
                f"{shots(gun, common):>8}{shots(gun, tiers['Reinforced']):>8}{shots(gun, tiers['Police']):>6}"
                f"{shots(gun, health['Hunter']):>8}{shots(gun, health['Charger']):>9}{'yes' if head else '':>6}"
                f"{line or '':>9}{gun['player']:>8.2f}"
            )
    print()

if problems:
    print("WEAPON BALANCE:")
    for problem in problems:
        print("  " + problem)
    sys.exit(1)
print(f"weapon balance: {len(weapons)} weapons, every rule holds")
