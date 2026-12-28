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
    ./scripts/weapon_balance.py --crowd    what a gun does to a crowd in the hands of a usual and of a good player

The columns:
    a second     damage a second while the trigger is held
    sustained    the same with the reload counted in, magazine after magazine, at
                 no more than CLICKS trigger pulls a second for a gun you click
    Common ...   body shots each of them takes, inside the falloff
    head         "yes" where one head shot drops a Hunter and a Charger both
    player       seconds good body hits take to beat somebody at full health in
                 EVERY MAN FOR THEMSELVES, where a gun's own damage is not asked

And with what the workbench puts on them (GunsmithConfig): every pile of parts a gun can carry is
worked out as Util/GunBuild does it and held to the same rules, so that no part and no pile of them
is a way round one. The table says for each gun how many piles there are, the most any of them does,
and the soonest one beats a player.

It counts, it does not simulate: spread, a horde and a player who misses are in
docs/WEAPON_BALANCE.md, from a run of the same numbers with all three.
"""

import itertools
import math
import pathlib
import random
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
            "damage pellets rpm magSize reserveMax penetration penetrationFalloff reloadTime reloadPerShell "
            "spreadHip spreadAim falloffStart"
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
MOST = 105  # what a submachine gun, a rifle or a marksman rifle does a second with its reload counted in, at most
floor = min(gun["sustained"] for gun in of("LMG").values())
for name, gun in of("Pistol", "SMG", "Rifle", "Marksman", "Shotgun").items():
    rule(
        gun["sustained"] < floor,
        f"{name} does {gun['sustained']:.0f} a second with its reload counted in, and the weaker machine gun "
        f"{floor:.0f}: more than a gun that is slow to carry, blind from the hip and has nothing else",
    )
    if gun["class"] in ("SMG", "Rifle", "Marksman"):
        rule(
            gun["sustained"] <= MOST,
            f"{name} does {gun['sustained']:.0f} a second with its reload counted in; the class stays under {MOST}",
        )

# What the header says a shot does, in shots for a plain Common (and a Reinforced one).
common = health["Common"]
REGION = {k: float(v) for k, v in re.findall(r"\[Enums\.HitRegion\.(\w+)\] = ([\d.]+)", bare(read("GameConfig.lua")).split("GameConfig.HitRegionMultipliers = ")[1].split("})")[0])}
rule("headshotAlwaysKills = true" not in read("InfectedConfig.lua"), "a head shot kills whatever the gun does: the numbers below mean nothing")
HEADS = {"Rifle": 2, "LMG": 2, "Marksman": 1, "SMG": 2, "Pistol": 2}
# The slow heavy ones of a class do it with one, the ones that spray with three.
OWN_HEADS = {"Magnum357": 1, "DesertEagle": 1, "M16A4": 1, "HK417": 1, "Glock18": 3, "MAC10": 3, "PPSh41": 3, "MP7A1": 3}
CHEST = {"Rifle": (3, 4), "LMG": (3, 4), "Marksman": (1, 2), "SMG": (4, 6), "Pistol": (2, 7)}
for name, gun in of(*CHEST).items():
    if name == "FlareGun":
        continue  # its burn does the killing
    head, chest, arm = shots(gun, common, REGION["Head"]), shots(gun, common), shots(gun, common, REGION["Arm"])
    want = OWN_HEADS.get(name, HEADS[gun["class"]])
    rule(head == want, f"{name} takes {head} head shots for a Common; it should take {want}")
    low, high = CHEST[gun["class"]]
    rule(low <= chest <= high, f"{name} takes {chest} chest shots for a Common; its class takes {low} to {high}")
    rule(arm > chest or name == "M24", f"{name} takes no more shots to the arm than to the chest")
for name in ("M1AEBR", "M24"):
    rule(shots(weapons[name], tiers["Reinforced"], REGION["Head"]) == 1, f"{name} needs two head shots for a Reinforced one")
rule(shots(weapons["M24"], health["Hunter"], REGION["Head"]) == 1, "the M24 needs two head shots for a Hunter, and has nothing left to be bought for")
for name in ("UMP45", "M1911A1"):
    rule(shots(weapons[name], common) == 4, f"{name} is what everybody starts with and must drop a Common in four to the chest")
# A head shot that is only just enough stops being enough where the falloff starts: that has to be far away.
for name, gun in of("Pistol", "SMG", "Rifle", "LMG", "Marksman").items():
    if common <= gun["damage"] * REGION["Head"] < common * 1.02:
        rule(gun["falloffStart"] >= 150, f"{name} does just one Common to the head, and only as far as {gun['falloffStart']:.0f} studs")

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

# What is sold for Robux must not be what wins. The measuring is tests/rig/scenarios/special_fair.luau, with real
# shots; this only holds the numbers that would carry off a horde if somebody raised them.
rockets = re.search(r"\[Enums\.Weapon\.FourthOfJuly\] = \{.*?blastDamage = ([\d.]+)", bare(read("WeaponConfig.lua")), re.S)
theirs = re.search(r"\[Enums\.Weapon\.RPG7\] = \{.*?blastDamage = ([\d.]+)", bare(read("WeaponConfig.lua")), re.S)
lit = re.search(r"\[Enums\.Weapon\.Lamplighter\] = \{.*?flame = \{.*?lights = ([\d.]+)", bare(read("WeaponConfig.lua")), re.S)
rule(rockets and theirs and float(rockets.group(1)) <= float(theirs.group(1)) / 2, "the Fourth of July's blast is over half of the RPG-7's")
wide = re.search(r"\[Enums\.Weapon\.FourthOfJuly\] = \{.*?blastRadius = ([\d.]+).*?reserveMax = (\d+)", bare(read("WeaponConfig.lua")), re.S)
rule(wide and float(wide.group(1)) <= 9 and int(wide.group(2)) <= 7, "the Fourth of July reaches over nine studs, or carries over seven rockets: that is what carries off a horde that walks")
rule(lit and float(lit.group(1)) <= 3, "the Lamplighter's flames burn on a zombie for more than three seconds, or until it falls")

# ── the workbench ─────────────────────────────────────────────────────────────
smith = bare(read("GunsmithConfig.lua"))
build = bare((ROOT / "src/shared/Util/GunBuild.lua").read_text(encoding="utf-8"))


def constant(name):
    found = re.search(r"^local %s = ([\d.]+)$" % name, build, re.M)
    if not found:
        sys.exit(f"weapon_balance.py cannot find {name} in GunBuild.lua: builds are not being checked")
    return float(found.group(1))


LIMIT = {k: float(v) for k, v in re.findall(r"^\t(\w+) = (\d+),", build.split("local LIMIT = ")[1].split("})")[0], re.M)}
LMG_ROOM, FASTEST_FINGER, FASTEST = constant("LMG_ROOM"), constant("FASTEST_FINGER"), constant("FASTEST")
HIP_OVER_AIM = constant("HIP_OVER_AIM")
SHOTS_A_MINUTE = 60 * float(re.search(r"MaxShotsPerSecond = (\d+)", bare(read("GameConfig.lua"))).group(1))

SLOTS = re.findall(r'"(\w+)"', re.search(r"GunsmithConfig\.Slots = table\.freeze\(\{(.*?)\}\)", smith, re.S).group(1))
parts = {}
for match in re.finditer(r"^\t(\w+) = part\(\{\n(.*?)\n\t\}\),", smith, re.S | re.M):
    body = match.group(2)
    parts[match.group(1)] = {
        side: [(field, float(by)) for field, by in re.findall(r'\{ "(\w+)", ([\d.]+) \}', line)]
        for side, line in re.findall(r"^\t\t(gives|costs) = (.*)$", body, re.M)
    }
    parts[match.group(1)]["slot"] = re.search(r'slot = "(\w+)"', body).group(1)
    parts[match.group(1)]["more"] = re.findall(r"^\t\t(zoom|closer|scope|optic|quiet|torch|laser) = ", body, re.M)

lists = {name: re.findall(r'"(\w+)"', row) for name, row in re.findall(r"^local (\w+) = table\.freeze\(\{(.*?)\}\)", smith, re.M)}
bench = {}
for name, row in re.findall(r"^\t(\w+) = \{(.*?)\},", smith.split("GunsmithConfig.Guns = table.freeze({")[1].split("\n})")[0], re.S | re.M):
    bench[name] = {
        slot: re.findall(r'"(\w+)"', own) if own else lists[known]
        for slot, own, known in re.findall(r"(\w+) = (?:table\.freeze\(\{(.*?)\}\)|(\w+))", row)
    }

# What a part may change. Not what a round does to a body: that is nothing for a long while and then everything.
HANDLING = set(
    "aimTime spreadAim spreadHip spreadMoving bloomPerShot bloomRecovery drawTime aimWalkSpeedScale walkSpeedScale "
    "muzzleFlashSize recoilVertical recoilHorizontal kickback falloffStart falloffEnd magSize reloadTime reloadPerShell rpm".split()
)
rule(len(parts) >= 20 and len(bench) >= 36, f"only {len(parts)} parts and {len(bench)} guns were read out of GunsmithConfig")
for name, part in parts.items():
    rule(part["costs"], f"{name} costs nothing but money: whoever has bought it has a better gun, and that is all there is to it")
    rule(part["gives"] or part["more"], f"{name} gives nothing")
    rule(any(name in own.get(part["slot"], []) for own in bench.values()), f"{name} goes on no gun")
    for field, by in part["gives"] + part["costs"]:
        rule(field in HANDLING, f"{name} changes {field}, and no part may")
        rule(by != 1, f"{name} multiplies {field} by one")


def with_parts(base, names):
    """GunBuild.make, for what the rules ask about."""
    gun = dict(base)
    for name in names:
        for field, by in parts[name]["gives"] + parts[name]["costs"]:
            if field == "magSize":
                size = math.floor(gun["magSize"] * by + 0.5)
                gun["magSize"] = max(size, gun["magSize"] + 1) if by > 1 else max(min(size, gun["magSize"] - 1), 1)
            elif field in gun:
                gun[field] *= by
    clicked = gun["mode"] not in ("Auto", "Melee")
    gun["spreadHip"] = max(gun["spreadHip"], gun["spreadAim"] * HIP_OVER_AIM)
    gun["rpm"] = min(gun["rpm"], max(FASTEST_FINGER, base["rpm"]) if clicked else FASTEST)
    does = sustained(gun)
    most = base["sustained"] * LMG_ROOM if gun["class"] == "LMG" else max(LIMIT.get(gun["class"], math.inf), base["sustained"])
    if does > most:
        # Over the limit: it pays with the reload.
        whole = gun["damage"] * gun["pellets"] * gun["magSize"] / most - (gun["magSize"] - 1) * pace(gun, CLICKS)
        gun["reloadTime"] = whole - gun["reloadPerShell"] * gun["magSize"]
        does = sustained(gun)
    gun["sustained"] = does
    # Hits as the plain gun's, whatever is on this one (DamageService.rivalDamage); only the pace is its own.
    hits = rival_hits(base)
    gun["player"] = (hits - 1) * pace(gun, HAND) + (gun["reloadTime"] if 0 < gun["magSize"] < hits else 0)
    return gun


piles = {}
for name, own in bench.items():
    base = weapons[name]
    most = base["sustained"] * LMG_ROOM if base["class"] == "LMG" else floor
    if base["class"] in ("SMG", "Rifle", "Marksman"):
        most = MOST
    count, top, soonest, wrong = 0, 0, math.inf, None
    for names in itertools.product(*[[None] + own.get(slot, []) for slot in SLOTS]):
        gun = with_parts(base, [part for part in names if part])
        count += 1
        top, soonest = max(top, gun["sustained"]), min(soonest, gun["player"])
        if wrong:
            continue
        pile = " + ".join(part for part in names if part) or "nothing on it"
        if base["class"] != "Launcher" and gun["sustained"] > most + 1e-6:
            wrong = f"does {gun['sustained']:.0f} a second with its reload counted in, over {most:.0f}"
        elif gun["mode"] == "Semi" and gun["rpm"] > CLICKS * 60 + 1e-6 or gun["rpm"] > SHOTS_A_MINUTE:
            wrong = f"says {gun['rpm']:.0f} a minute; no finger does, or the server does not take that many"
        elif base["class"] != "Launcher" and gun["player"] < 0.45:
            wrong = f"beats a player at full health in {gun['player']:.2f} s"
        elif gun["spreadHip"] < gun["spreadAim"]:
            wrong = "shoots straighter from the hip than aimed"
        elif gun["magSize"] < 1 or gun["magSize"] % 1:
            wrong = f"holds {gun['magSize']} rounds"
        if wrong:
            rule(False, f"{name} with {pile} {wrong}")
    piles[name] = (count, top, soonest)

if "--check" not in sys.argv and "--crowd" not in sys.argv:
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
    print(f"{'WITH PARTS':23}{'piles':>7}{'sustained':>11}{'the most':>10}{'player':>8}{'soonest':>9}")
    for name, (count, top, soonest) in piles.items():
        print(f"  {name:21}{count:>7,}{weapons[name]['sustained']:>11.0f}{top:>10.0f}{weapons[name]['player']:>8.2f}{soonest:>9.2f}")
    print()

# ── a crowd ───────────────────────────────────────────────────────────────────
# A guess at people, the same for every gun: how many shots in 100 hit, how many of those the head, an arm and
# a leg, how often a finger clicks, and how long they take from one body to the next.
PLAYERS = {"usual": (0.45, 0.125, 0.15, 0.15, 5.5, 0.35), "good": (0.65, 0.33, 0.10, 0.10, 7.0, 0.25)}


def crowd(gun, player, kills=4000):
    """Zombies a minute, bullets for each, and zombies for all that is carried, out of a horde that does not end."""
    hits, head, arm, leg, clicks, aim = PLAYERS[player]
    dice, clock, fired, left = random.Random(7), 0.0, 0, gun["magSize"]
    for _ in range(kills):
        body = dice.choices((common, tiers["Reinforced"], tiers["Police"]), (68, 21, 11))[0]
        while body > 1e-9:
            if left < 1:
                clock, left = clock + gun["reloadTime"] + gun["reloadPerShell"] * gun["magSize"], gun["magSize"]
            left, fired, clock = left - 1, fired + 1, clock + pace(gun, clicks)
            if gun["pellets"] > 1:  # a blast up close: more of them hit, with three pellets in four
                if dice.random() < min(hits * 1.6, 1):
                    body -= gun["damage"] * sum(dice.random() < 0.75 for _ in range(int(gun["pellets"])))
            elif dice.random() < hits:
                where = dice.choices(("Head", "Arm", "Leg", "Torso"), (head, arm, leg, 1 - head - arm - leg))[0]
                body -= gun["damage"] * REGION[where]
        clock += aim
    each = fired / kills
    return kills / clock * 60, each, (gun["magSize"] + gun["reserveMax"]) / each if gun["reserveMax"] > 0 else 0


if "--crowd" in sys.argv:
    print(f"{'':16}{'usual':>8}{'good':>7}{'bullets each':>14}{'with all carried':>18}")
    for name, gun in of("Pistol", "SMG", "Rifle", "LMG", "Marksman", "Shotgun").items():
        if name == "FlareGun":
            continue
        (slow, each, carried), (fast, _, _) = crowd(gun, "usual"), crowd(gun, "good")
        print(f"{name:16}{slow:>8.0f}{fast:>7.0f}{each:>14.1f}{f'{carried:.0f}' if carried else 'any number':>18}")

if problems:
    print("WEAPON BALANCE:")
    for problem in problems:
        print("  " + problem)
    sys.exit(1)
builds = sum(count for count, _, _ in piles.values())
print(f"weapon balance: {len(weapons)} weapons and {builds:,} piles of parts on {len(piles)} of them, every rule holds")
