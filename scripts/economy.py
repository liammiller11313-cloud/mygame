#!/usr/bin/env python3
"""
Models Fading Light's economy from the real config, and reports how long the
roster actually takes to unlock.

EconomyConfig's header claims "roughly 30-40 rounds". This is what makes that
claim true rather than asserted: it reads the real catalogue and the real wave
table, and fails when the pacing drifts out of the band.

    ./scripts/economy.py            report
    ./scripts/economy.py --check    report, and exit 1 on drift

── THE ONE THING THIS CANNOT DERIVE ──────────────────────────────────────────
How many infected a player kills in a round. The Director is a feedback loop:
it holds a target population and replaces what you kill, so the kill count is a
function of how fast the team shoots rather than of anything written down. So
that number is an ASSUMPTION, stated below and printed in the report. Everything
else — wave durations, pacing targets, prices, payouts — is read from the config.

If the live game turns out to play faster or slower than TEAM_KILLS_PER_SECOND,
change it here and re-run; the prices follow from it.
"""

import re
import sys
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


ECON = read("src/shared/Config/EconomyConfig.lua")
PROG = read("src/shared/Config/ProgressionConfig.lua")
MODE = read("src/shared/Config/GameModeConfig.lua")
DIRECTOR = read("src/shared/Config/DirectorConfig.lua")
SMITH = read("src/shared/Config/GunsmithConfig.lua")
LOOKS = read("src/shared/Config/LookConfig.lua")
HARD = read("src/shared/Config/HardnessConfig.lua")
SEASON = read("src/shared/Config/SeasonConfig.lua")

# What one weapon is worth, in won rounds. Change this only with the header.
#
# This was an absolute "the roster unlocks in 30-40 won rounds", and it held
# while the roster was twenty weapons. It is not the invariant it looked like.
# What the number was actually protecting is that EACH weapon costs about two
# won rounds — near enough that the next one is always in sight, far enough that
# buying it meant something. 39 rounds across 20 weapons WAS 1.95 each; the 39
# was the consequence, not the rule.
#
# Holding the absolute while the roster grows forces one of two bad answers:
# halve every price, so no purchase is a decision any more, or raise income,
# which drags kill share below the 45% EconomyConfig documents. Both break
# something real to protect a number that was only ever a proxy.
#
# So the target is per weapon, and the absolute is a sanity ceiling underneath
# it — because "two rounds each" across two hundred weapons is still nonsense,
# and a rule with no upper bound is not a rule.
PER_WEAPON_MIN, PER_WEAPON_MAX = 1.6, 2.4
ABSOLUTE_CEILING = 90

# The per-kill band the design promises, read from the config that enforces it.
BAND_MIN = int(re.search(r"EconomyConfig\.MinKillReward = (\d+)", read("src/shared/Config/EconomyConfig.lua")).group(1))
BAND_MAX = int(re.search(r"EconomyConfig\.MaxKillReward = (\d+)", read("src/shared/Config/EconomyConfig.lua")).group(1))

# ── the assumptions, all in one place ───────────────────────────────────────
# A four-survivor team fighting a horde held near its target population. At the
# Director's SustainPeak target of 46 alive this is conservative; during Relax it
# is generous. It is the average across a whole round that matters. It was 1.2 while
# one round to any head was a body; three quarters of that horde comes now, for guns
# that need more (GameModeConfig's SHARE).
TEAM_KILLS_PER_SECOND = 0.9
PLAYERS = 4
# One player's share of the team's kills. Above an even 25% because the model is
# for a DECENT player — the one the pacing target is written for.
KILL_SHARE = 0.35
HEADSHOT_RATE = 0.25
# And how many are made in a slide, or in the half second after one. This is somebody who
# likes them. There is wind for 22 of them a minute at the very most, which is 0.4 of the
# time, and a weapon still costs 1.9 won rounds then.
SLIDE_RATE = 0.08


def scalar(name):
    m = re.search(rf"^EconomyConfig\.{name} = ([0-9_]+)$", ECON, re.M)
    assert m, f"EconomyConfig.{name} not found"
    return int(m.group(1).replace("_", ""))


def kill_rewards():
    block = ECON.split("EconomyConfig.KillReward")[1].split("})")[0]
    return {k: int(v) for k, v in re.findall(r"\[Enums\.Infected\.(\w+)\] = (\d+)", block)}


def catalogue():
    block = ECON.split("EconomyConfig.Catalogue")[1].split("\n} :: { ShopEntry })")[0]
    out = []
    for m in re.finditer(
        r"id = (Enums\.Weapon\.\w+|\"\w+\"),\s*\n?\s*category = \"(\w+)\",\s*\n?\s*price = (\d+),?"
        r"(\s*\n?\s*soon = true)?(\s*,?\s*prestige = true)?",
        block,
    ):
        out.append(
            {
                "id": m.group(1).replace("Enums.Weapon.", "").strip('"'),
                "category": m.group(2),
                "price": int(m.group(3)),
                "soon": bool(m.group(4)),
                # Priced far above the ladder and deliberately outside the
                # pacing target. See the field's own note in EconomyConfig.
                "prestige": bool(m.group(5)),
            }
        )
    return out


def abilities():
    """The other Dollars sink, which this model could not see until now.

    Abilities are permanent unlocks bought with the same currency as the weapon
    roster, and nothing here knew they existed — so "the roster costs N rounds"
    was answering a smaller question than it looked like it was answering. They
    are reported SEPARATELY rather than folded into the roster sum, for the same
    reason the RPG-7 is: the per-weapon pacing target is about the weapon ladder,
    and averaging a five-item set into a thirty-two-item one describes neither.
    """
    src = read("src/shared/Config/AbilityConfig.lua")
    out = []
    for m in re.finditer(
        r"id = Enums\.Ability\.(\w+),\s*\n\s*displayName = \"([^\"]+)\","
        r"(?:.*?\n)*?\s*price = ([\d_]+),",
        src,
    ):
        out.append({"id": m.group(1), "name": m.group(2), "price": int(m.group(3).replace("_", ""))})
    return out


def waves():
    """Every wave's duration and how hard it leans on the horde."""
    block = MODE.split("GameModeConfig.Waves = {")[1]
    out = []
    for chunk in re.split(r"\n\t\{", block):
        d = re.search(r"duration = (\d+)", chunk)
        p = re.search(r"populationScale = ([\d.]+)", chunk)
        s = re.search(r"specialInterval = (\d+)", chunk)
        b = re.findall(r"Enums\.Infected\.(\w+)", chunk)
        if d and p:
            out.append(
                {
                    "duration": int(d.group(1)),
                    "population": float(p.group(1)),
                    "specialInterval": int(s.group(1)) if s else 0,
                    "bosses": b,
                }
            )
    return out


REWARDS = kill_rewards()
CATALOGUE = catalogue()
ABILITIES = abilities()
WAVES = waves()

START = scalar("StartingDollars")
HEADSHOT = scalar("HeadshotBonus")
SLIDE = scalar("SlideKillBonus")
VICTORY = scalar("VictoryBonus")
DEFEAT = scalar("DefeatBonus")
WAVE_BONUS = scalar("WaveBonus")
CAP = scalar("MaxPerRound")
CLEAN_FUSE = scalar("CleanFuseBonus")

# The most a Campaign round's extra may add to a won round. It is on top of the
# income modeled here, which never counts it, so it stays a thank you.
EXTRA_MAX = 0.03

# RESCUES, on top of the income modeled here as well. How many of each a player has in a
# won round is an ASSUMPTION, off whole rounds played by four bots.
RESCUE = scalar("RescueReward")
RESCUES_PAID = scalar("RescuesPaid")
RESCUE_AGAIN = scalar("RescueAgain")
TEAM_BONUS = scalar("TeamBonus")
REVIVES_A_ROUND = 3
FREES_A_ROUND = 1
COVERS_A_ROUND = 11
HEALTH_A_ROUND = 60
# What a round's rescues may come to, and the most they and the team's bonus ever can, as
# shares of a won round.
RESCUE_SHARE = 0.05
TEAM_SHARE = 0.15


# THE WORKBENCH. Parts cost Dollars, on top of the roster: a third sink, which never adds to what a
# weapon costs. All of them, the dearest one and the first ones one reaches, in won rounds.
PARTS_CEILING = 30
PART_DEAREST = 1.2
PART_FIRST = 0.5
# Paint and charms cost Scrip, and how much there is to buy is held against the pass, which costs the
# same money: about as much, or one of the two is out of reach, and enough to be a choice.
LOOKS_MIN, LOOKS_MAX = 0.6, 1.1
# What a gun is known by on its way up (GunsmithConfig.Marks): so many, never further apart than this, and
# none dearer than what its gun has paid by the time it opens, and this much.
MARKS, MARKS_APART, MARK_OVER = 6, 5, 20
# THE DIFFICULTIES. What a team that is at home on each of them wins there, and which wave its lost rounds end on: an
# ASSUMPTION, and a generous one for HARD and DEVIL, because it is the good teams who go there. (Bots of middling
# skill do much worse: docs/DIFFICULTY.md.)
EVENING_MINUTES = 120
BETWEEN_MINUTES = 1.5  # results, votes and the countdown, between two rounds
AT_HOME = {"Easy": (0.9, 11), "Medium": (0.7, 11), "Hard": (0.45, 10), "Devil": (0.25, 9)}
# What an evening on each may earn against one on MEDIUM, in Dollars and in what Scrip there is beside levels. DEVIL
# is worth going to, and is no way round the shop's prices: a won round of it is never two of MEDIUM.
EVENING_MIN = {"Easy": 0.6, "Hard": 0.95, "Devil": 0.95}
EVENING_MAX = {"Easy": 1.0, "Hard": 1.35, "Devil": 1.5}
WON_MOST = 2.0
# An evening's Scrip from the difficulty alone, as a share of the pass.
NIGHT_SCRIP_MOST = 0.08
# How much of a round one gun does. The rest is a pistol's, a blade's, a fire's: an ASSUMPTION.
GUN_SHARE = 0.6

# NAME CARDS AND NAME COLORS (LookConfig) cost Scrip as well, beside the pass and the bench. Held against somebody who
# plays an hour a day, which is an ASSUMPTION in all its parts: so many rounds, one of them won and the others lost
# this many waves before the end; two of the three orders of the day, and the week's by its last day; one gun all the
# while; and a third of the Scrip for this, or all of it, for whoever wants nothing else.
HOUR_ROUNDS, HOUR_WON, HOUR_SHORT = 3, 1, 3
HOUR_ORDERS = 2
LOOK_SHARE = 1 / 3
# The first card is there by this evening. After a week there is still something to come, even for whoever spends
# all of it here: at most this share of the money's worth. And with a third it is not a matter of months.
CARD_BY = 2
WEEK_SHARE = 0.75
ALL_BY = 45

# THE LONG NIGHT (SeasonConfig). Who plays how much of it, all on MEDIUM: an ASSUMPTION in every column, to be put right
# once there are real players. Evenings a week, rounds in each, the wave a round ends on, how many of them are won, the
# orders of the day finished in an evening, those of the week and the stamps in a week.
HABITS = {
    "three evenings, 2 rounds": (3, 2, 10, 0.42, 1.0, 1, 1),
    "three evenings, 3 rounds": (3, 3, 10, 0.42, 1.5, 2.5, 1),
    "every evening, 3 rounds": (7, 3, 11, 0.50, 1.8, 3, 1.5),
}
# The one the street is made for, and how many weeks it is for them.
WALKER, WALK_MIN, WALK_MAX = "three evenings, 3 rounds", 5.0, 6.5
# What the lamps after the first three take together, how many of them a first round lights that is lost in this wave,
# and how much of the pass the second row may cost.
LAMPS_MIN, LAMPS_MAX = 3500, 4100
FIRST_LAMPS, FIRST_WAVE = 3, 5
ROW_TWO_MOST = 0.55


def round_income(waves_reached: int, won: bool) -> dict:
    """What ONE player banks for a round that got this far."""
    commons = specials = bosses = 0.0
    seconds = 0
    for wave in WAVES[:waves_reached]:
        seconds += wave["duration"]
        # Commons scale with how hard the wave leans on the horde.
        commons += TEAM_KILLS_PER_SECOND * wave["duration"] * wave["population"]
        if wave["specialInterval"] > 0:
            specials += wave["duration"] / wave["specialInterval"]
        bosses += len(wave["bosses"])

    mine = lambda n: n * KILL_SHARE  # noqa: E731

    extra = HEADSHOT * HEADSHOT_RATE + SLIDE * SLIDE_RATE
    common_pay = mine(commons) * (REWARDS.get("Common", 2) + extra)
    special_pay = mine(specials) * (REWARDS.get("Hunter", 5) + extra)
    boss_pay = mine(bosses) * REWARDS.get("Tank", 8)
    bonus = (VICTORY if won else DEFEAT) + WAVE_BONUS * waves_reached

    kills = common_pay + special_pay + boss_pay
    return {
        "kills": kills,
        "bonus": bonus,
        "total": min(kills + bonus, CAP),
        "seconds": seconds,
        "commons": mine(commons),
        "specials": mine(specials),
        "bosses": mine(bosses),
    }


def prog_scalar(name):
    """A plain number off ProgressionConfig, the way scalar() reads EconomyConfig."""
    m = re.search(rf"^ProgressionConfig\.{name} = ([0-9_]+)$", PROG, re.M)
    assert m, f"ProgressionConfig.{name} not found"
    return int(m.group(1).replace("_", ""))


def xp_table():
    block = PROG.split("ProgressionConfig.Xp = table.freeze({")[1].split("})")[0]
    return {k: int(v) for k, v in re.findall(r"^\t(\w+) = (\d+),", block, re.M)}


def pass_costs():
    """Every tier's price, from the track's length and the same linear rule the
    config uses. Counted rather than assumed: the track is a list somebody adds
    to, and a hard-coded 20 here would go stale the first time they do."""
    block = PROG.split("local PASS_TRACK: { PassTier } = table.freeze({")[1].split("\n})")[0]
    tiers = len(re.findall(r"kind = \"", block))
    base, step = prog_scalar("PassCostBase"), prog_scalar("PassCostStep")
    return [base + step * (t - 1) for t in range(1, tiers + 1)]


def round_xp(r: dict, won: bool, waves_reached: int, revives: float = 1.0) -> float:
    """What ONE player's round is worth in experience.

    Commons are the remainder, exactly as ProgressionService computes them:
    StatsService's `kills` is the total, so paying the flat Common rate on it
    would pay a Tank at the Common rate on top of the Boss rate it already got.
    """
    xp = xp_table()
    kills = r["commons"] + r["specials"] + r["bosses"]
    return (
        r["commons"] * xp["Common"]
        + r["specials"] * xp["Special"]
        + r["bosses"] * xp["Boss"]
        + kills * HEADSHOT_RATE * xp["Headshot"]
        + revives * xp["Revive"]
        + waves_reached * xp["WaveReached"]
        + (xp["Victory"] if won else 0)
    )


def rescue_xp(revives: float, frees: float, covers: float, health: float) -> float:
    """The part of ProgressionConfig.fieldXp that is about the others."""
    xp = xp_table()
    return (
        revives * xp["Revive"]
        + frees * xp["Free"]
        + min(covers, xp["CoversPaid"]) * xp["Cover"]
        + min(health, xp["HealthPaid"]) // xp["HealthPerXp"]
    )


def rescues(won: dict) -> list:
    """What getting each other up is worth, beside killing. Prints it, returns what is wrong."""
    xp = xp_table()
    per_round = round_xp(won, True, len(WAVES))
    minutes = won["seconds"] / 60
    dollars = min(REVIVES_A_ROUND + FREES_A_ROUND, RESCUES_PAID) * RESCUE
    earned = rescue_xp(REVIVES_A_ROUND, FREES_A_ROUND, COVERS_A_ROUND, HEALTH_A_ROUND)
    most = RESCUES_PAID * RESCUE + TEAM_BONUS
    # Two who fall over for each other: one friend is paid for once in RESCUE_AGAIN seconds.
    farm, kills = RESCUE * 60 / RESCUE_AGAIN, won["kills"] / minutes
    print(f"  ASSUMED: {REVIVES_A_ROUND} revives, {FREES_A_ROUND} special off a friend, {COVERS_A_ROUND} covers and "
          f"{HEALTH_A_ROUND} health given in a won round")
    print(f"  rescues add ${dollars}, {dollars / won['total']:.1%} of a won round, and {earned:,.0f} XP, "
          f"{earned / per_round:.1%} of one")
    print(f"  the most they can pay with NOBODY LEFT BEHIND is ${most}, {most / won['total']:.1%}, and that adds "
          f"{xp['Together']} XP")
    print(f"  two friends falling over for each other: ${farm:.0f} a minute, for {RESCUES_PAID * RESCUE_AGAIN / 60:.1f} "
          f"minutes at the most; shooting is ${kills:.0f} a minute\n")
    wrong = []
    if not 0 < dollars <= won["total"] * RESCUE_SHARE:
        wrong.append(f"a round's rescues pay ${dollars}: more than nothing, and at most {RESCUE_SHARE:.0%} of a won round")
    if most > won["total"] * TEAM_SHARE:
        wrong.append(f"rescues and the team's bonus can pay ${most}, over {TEAM_SHARE:.0%} of a won round")
    if farm >= kills:
        wrong.append(f"falling over for a friend pays ${farm:.0f} a minute, and shooting ${kills:.0f}")
    return wrong


def level_cost(level: int) -> int:
    base, step = prog_scalar("XpBase"), prog_scalar("XpStep")
    return 0 if level >= prog_scalar("MaxLevel") else base + step * (level - 1)


def scrip_through(level: int) -> int:
    per, milestone, every = (
        prog_scalar("ScripPerLevel"),
        prog_scalar("ScripMilestone"),
        prog_scalar("MilestoneEvery"),
    )
    return sum(per + (milestone if k % every == 0 else 0) for k in range(1, level))


def progression(won: dict) -> None:
    """The second axis, printed against the same round as the first.

    Informational, not a gate. The Dollars checks below fail the build because
    an unaffordable roster is a broken game; a progression curve that has
    drifted is a design call somebody should SEE, and failing on it would only
    teach whoever is tuning it to edit the threshold.
    """
    per_round = round_xp(won, True, len(WAVES))
    print(f"  a won round is worth {per_round:,.0f} XP\n")

    print(f"  {'':<12}{'total XP':>11}{'won rounds':>12}{'that level':>12}{'scrip':>9}")
    for level in (5, 10, 20, 50):
        total = sum(level_cost(k) for k in range(1, level))
        print(
            f"  level {level:<6}{total:>11,}{total / per_round:>12.1f}"
            f"{level_cost(level) / per_round:>12.2f}{scrip_through(level):>9,}"
        )

    costs = pass_costs()
    track = sum(costs)
    on_levels = next(
        (lv for lv in range(1, prog_scalar("MaxLevel")) if scrip_through(lv) >= track), None
    )
    daily = prog_scalar("DailyQuests")
    # The day's pool alone: the week's rows below it are written the same way and
    # pay more, and an average over both would say the pass is quicker than it is.
    pool = re.search(r"^local QUEST_POOL\b.*?^\}\)", PROG, re.M | re.S)
    quest_scrip = [int(m) for m in re.findall(r"^\t\tscrip = (\d+),", pool.group(0), re.M)] if pool else []
    if not quest_scrip:
        raise SystemExit("economy.py cannot find ProgressionConfig's QUEST_POOL: the pass is not being modelled")
    per_day = daily * (sum(quest_scrip) / len(quest_scrip))
    print(f"\n  the pass is {len(costs)} tiers, {track:,} scrip in total")
    print(f"  levelling alone pays for it by level {on_levels}")
    print(f"  {daily} dailies a day pays for it in {track / per_day:.0f} days\n")


def bench() -> tuple:
    """What lies on the workbench: parts, paint and charms, as (id, price, level)."""
    parts = [
        (m.group(1), int(m.group(2)), int(m.group(3)))
        for m in re.finditer(r"^\t(\w+) = part\(\{.*?price = (\d+),.*?level = (\d+),", SMITH, re.M | re.S)
    ]
    looks = [
        (name, int(price), int(level), pattern or "Charm")
        for name, price, level, pattern in re.findall(
            r'^\t\w+ = (?:paint|charm)\("(\w+)", "[^"]+", (\d+), (\d+)(?:, "(\w+)")?', SMITH, re.M
        )
    ]
    if len(parts) < 20 or len(looks) < 26:
        raise SystemExit(f"economy.py read {len(parts)} parts and {len(looks)} paints and charms out of GunsmithConfig")
    return parts, looks


def smith_scalar(name):
    m = re.search(rf"^GunsmithConfig\.{name} = (\d+)$", SMITH, re.M)
    assert m, f"GunsmithConfig.{name} not found"
    return int(m.group(1))


def gun_xp(r: dict) -> float:
    """What one gun learns in a round that does GUN_SHARE of the killing, as GunsmithService counts it."""
    xp = {k: int(v) for k, v in re.findall(r"^\t(\w+) = (\d+),", SMITH.split("GunsmithConfig.Xp = ")[1].split("})")[0], re.M)}
    kills = r["commons"] + r["specials"] + r["bosses"]
    did = r["commons"] * xp["Common"] + r["specials"] * xp["Special"] + r["bosses"] * xp["Boss"]
    return GUN_SHARE * (did + kills * HEADSHOT_RATE * xp["Head"]) + len(WAVES) * xp["Wave"] + REVIVES_A_ROUND * xp["Saved"]


def gun_need(level: int) -> int:
    first, step = map(int, re.search(r"return (\d+) \+ (\d+) \* math\.max\(level - 2, 0\)", SMITH).groups())
    return first + step * max(level - 2, 0)


def gun_level(xp: float) -> int:
    level = 1
    while level < smith_scalar("MaxLevel") and xp >= gun_need(level + 1):
        xp -= gun_need(level + 1)
        level += 1
    return level


def gun_scrip(level: int) -> int:
    per, fifth = smith_scalar("ScripPerLevel"), smith_scalar("ScripEveryFifth")
    return sum(fifth if at % 5 == 0 else per for at in range(2, level + 1))


def workbench(won: dict) -> list:
    """What the bench costs, in both kinds of money, and what a gun gives back. Prints it, returns what is wrong."""
    parts, looks = bench()
    wrong = []

    dollars = sum(price for _, price, _ in parts)
    dearest = max(parts, key=lambda part: part[1])
    first = min(level for _, _, level in parts)
    early = [part for part in parts if part[2] == first]
    print(f"  {len(parts)} parts for ${dollars:,}: {dollars / won['total']:.1f} won rounds (ceiling {PARTS_CEILING})")
    print(f"  the dearest is {dearest[0]} at ${dearest[1]:,}, {dearest[1] / won['total']:.2f} of one (most {PART_DEAREST})")
    row = ", ".join(f"{name} ${price:,}, {price / won['total']:.2f}" for name, price, _ in early)
    print(f"  the first ones: {row}")
    for name, price, _ in parts:
        if price <= 0:
            wrong.append(f"{name} has no price: a part is bought, and what is free is only to be looked at")
    if dollars > won["total"] * PARTS_CEILING:
        wrong.append(f"the parts cost {dollars / won['total']:.0f} won rounds together, past {PARTS_CEILING}")
    if dearest[1] > won["total"] * PART_DEAREST:
        wrong.append(f"{dearest[0]} costs {dearest[1] / won['total']:.2f} won rounds, over {PART_DEAREST}")
    for name, price, _ in early:
        if price > won["total"] * PART_FIRST:
            wrong.append(f"{name} is one of the first and costs {price / won['total']:.2f} won rounds, over {PART_FIRST}")

    scrip = sum(price for _, price, _, _ in looks)
    track = sum(pass_costs())
    marks = re.search(r"^GunsmithConfig\.Marks = table\.freeze\(\{(.*?)\}\)$", SMITH, re.M | re.S)
    marks = re.findall(r'"(\w+)"', marks.group(1)) if marks else []
    known = [(level, name, price) for mark in marks for name, price, level, _ in looks if name == mark]
    print(f"\n  {len(looks)} paints and charms for {scrip:,} scrip, {scrip / track:.0%} of the pass "
          f"({LOOKS_MIN:.0%} to {LOOKS_MAX:.0%}), each of them after its level")
    row = ", ".join(f"{name} {level} for {price} (paid {gun_scrip(level)})" for level, name, price in known)
    print(f"  what a gun is known by, and what it has paid by then: {row}")
    if not LOOKS_MIN <= scrip / track <= LOOKS_MAX:
        wrong.append(f"paint and charms cost {scrip:,} scrip, {scrip / track:.0%} of the pass and not {LOOKS_MIN:.0%} to {LOOKS_MAX:.0%}")
    for name, price, level, _ in looks:
        if price <= 0:
            wrong.append(f"{name} costs nothing at level {level}: a level opens a look, and it is paid for as well")
    if len(known) != len(marks) or len(known) < MARKS:
        wrong.append(f"{len(known)} of {len(marks)} marks are paints or charms, and there should be {MARKS}")
    for (before, _, _), (after, name, price) in zip([(0, "", 0)] + known, known):
        if not before < after <= before + MARKS_APART:
            wrong.append(f"{name} opens at level {after}, after one at {before}: they rise, by {MARKS_APART} at the most")
        if price > gun_scrip(after) + MARK_OVER:
            wrong.append(f"{name} costs {price} scrip at level {after}, where its gun has paid {gun_scrip(after)}: "
                         f"at most {MARK_OVER} over that")

    learned = gun_xp(won)
    level, last = gun_level(learned), smith_scalar("MaxLevel")
    whole = sum(gun_need(at) for at in range(2, last + 1))
    own = 1
    left = round_xp(won, True, len(WAVES))
    while left >= level_cost(own) > 0:
        left -= level_cost(own)
        own += 1
    paid = scrip_through(own) + gun_scrip(level)
    camo = min(price for _, price, _, pattern in looks if price > 0 and pattern not in ("Solid", "Charm"))
    print(f"\n  ASSUMED: one gun does {GUN_SHARE:.0%} of what a player kills")
    print(f"  the first won round takes it to level {level} and the player to {own}: {gun_scrip(level)} + {scrip_through(own)} "
          f"= {paid} scrip; the cheapest camo is {camo}")
    print(f"  a gun is at its last level after {whole / learned:.1f} won rounds with it, and has paid {gun_scrip(last)} by then\n")
    if paid < camo:
        wrong.append(f"a first won round pays {paid} scrip, and the cheapest camo costs {camo}")
    if paid >= scrip:
        wrong.append(f"a first won round pays {paid} scrip, which buys the whole shelf")
    return wrong


def look_list() -> list:
    """What LookConfig sells, as (kind, id, level, price)."""
    rows = [
        (kind.capitalize(), name, int(level), int(price))
        for kind, name, level, price in re.findall(
            r'^\t(card|color)\("(\w+)", "[^"]+", (\d+), (\d+)', LOOKS, re.M
        )
    ]
    if len(rows) < 15:
        raise SystemExit(f"economy.py read {len(rows)} cards and colors out of LookConfig")
    return rows


def level_at(xp: float) -> int:
    level = 1
    while xp >= level_cost(level) > 0:
        xp -= level_cost(level)
        level += 1
    return level


def scrips(block: str) -> list:
    """The scrip of every row of one of ProgressionConfig's tables."""
    found = re.search(rf"^local {block}\b.*?^\}}\)", PROG, re.M | re.S)
    rows = [int(n) for n in re.findall(r"\bscrip = (\d+)", found.group(0))] if found else []
    if not rows:
        raise SystemExit(f"economy.py cannot find ProgressionConfig's {block}")
    return rows


def hour_a_day(days: int) -> list:
    """An hour every evening: (the level, all the Scrip there has been) at the end of each of them."""
    won = round_income(len(WAVES), True)
    lost_at = len(WAVES) - HOUR_SHORT
    lost = round_income(lost_at, False)
    losses = HOUR_ROUNDS - HOUR_WON
    xp_a_day = HOUR_WON * round_xp(won, True, len(WAVES)) + losses * round_xp(lost, False, lost_at)
    gun_a_day = HOUR_WON * gun_xp(won) + losses * gun_xp(lost)
    pool, weeklies, streak = scrips("QUEST_POOL"), scrips("WEEK_POOL"), scrips("LOGIN_STREAK")
    orders = HOUR_ORDERS * sum(pool) / len(pool)
    out, side = [], 0.0
    for day in range(1, days + 1):
        side += orders + streak[(day - 1) % len(streak)]
        if day % 7 == 0:
            side += 3 * sum(weeklies) / len(weeklies)
        level = level_at(xp_a_day * day)
        out.append((level, side + scrip_through(level) + gun_scrip(gun_level(gun_a_day * day))))
    return out


def looks_bought(evenings: list, rows: list, share: float) -> list:
    """What they have after each evening, buying whatever is open and paid for, the cheapest first."""
    have, spent, out = [], 0, []
    for level, scrip in evenings:
        for row in sorted(rows, key=lambda r: r[3]):
            if row not in have and level >= row[2] and scrip * share - spent >= row[3]:
                have.append(row)
                spent += row[3]
        out.append(list(have))
    return out


def looks_shelf() -> list:
    """Name cards and colors, against an hour a day. Prints it, returns what is wrong."""
    rows = look_list()
    total = sum(price for _, _, _, price in rows)
    evenings = hour_a_day(120)
    wrong = []
    print(f"  {sum(1 for r in rows if r[0] == 'Card')} cards and {sum(1 for r in rows if r[0] == 'Color')} colors for "
          f"{total:,} scrip, {total / sum(pass_costs()):.0%} of the pass, each of them after its level")
    print(f"  ASSUMED: an hour a day is {HOUR_ROUNDS} rounds, {HOUR_WON} of them won, and {HOUR_ORDERS} orders")
    print("  evening " + "".join(f"{d:>7}" for d in (1, 2, 3, 5, 7, 14, 28)))
    print("  level   " + "".join(f"{evenings[d - 1][0]:>7}" for d in (1, 2, 3, 5, 7, 14, 28)))
    print("  scrip   " + "".join(f"{evenings[d - 1][1]:>7,.0f}" for d in (1, 2, 3, 5, 7, 14, 28)))
    for share, name in ((LOOK_SHARE, "a third of it"), (1, "all of it")):
        bought = looks_bought(evenings, rows, share)
        card = next((d for d, have in enumerate(bought, 1) if any(r[0] == "Card" for r in have)), 999)
        week = bought[6]
        last = next((d for d, have in enumerate(bought, 1) if len(have) == len(rows)), 999)
        worth = sum(r[3] for r in week) / total
        print(f"  {name + ' on looks:':<24}first card on evening {card}, {len(week)} of {len(rows)} after a week "
              f"({worth:.0%} of the money), the last on evening {last}")
        if card > CARD_BY:
            wrong.append(f"the first card comes on evening {card} with {name} spent on looks, and should by {CARD_BY}")
        if worth > WEEK_SHARE:
            wrong.append(f"{worth:.0%} of the cards and colors are bought in a week with {name}, over {WEEK_SHARE:.0%}")
        if last > ALL_BY:
            wrong.append(f"the last card or color comes on evening {last} with {name}, past {ALL_BY}")
    for _, name, level, price in rows:
        if price <= 0 or level < 2:
            wrong.append(f"{name} opens at level {level} for {price}: a level opens it, and it is paid for as well")
    print()
    return wrong


def difficulties() -> list:
    """HardnessConfig's rows, as far as they are about money."""
    out = []
    for block in re.findall(r"^\t\{\n(.*?)^\t\},", HARD.split("local ROWS")[1], re.M | re.S):
        row = {"id": re.search(r'id = "(\w+)"', block).group(1)}
        for key in ("populationScale", "specialInterval", "win", "scrip"):
            row[key] = float(re.search(rf"\b{key} = ([\d.]+)", block).group(1))
        out.append(row)
    if [row["id"] for row in out] != list(AT_HOME):
        raise SystemExit(f"economy.py read {[row['id'] for row in out]} out of HardnessConfig, and knows {list(AT_HOME)}")
    return out


def hard_round(row: dict, waves_reached: int, won: bool) -> dict:
    """round_income on one difficulty: as many more bodies and specials as it sends, and the win times what it is worth."""
    r = round_income(waves_reached, won)
    extra = HEADSHOT * HEADSHOT_RATE + SLIDE * SLIDE_RATE
    commons = r["commons"] * row["populationScale"]
    specials = r["specials"] / row["specialInterval"]
    kills = (
        commons * (REWARDS["Common"] + extra)
        + specials * (REWARDS["Hunter"] + extra)
        + r["bosses"] * REWARDS["Tank"]
    )
    night = round(VICTORY * row["win"]) - VICTORY if won else 0
    return {
        "total": min(kills + r["bonus"] + night, CAP),
        "night": night,
        "scrip": row["scrip"] if won else 0,
        "minutes": BETWEEN_MINUTES + (r["seconds"] + 10 * waves_reached) / 60,
    }


def nights(won: dict) -> list:
    """What an evening on each difficulty earns against one on MEDIUM. Prints it, returns what is wrong."""
    rows = difficulties()
    wrong = []
    print(f"  ASSUMED: an evening is {EVENING_MINUTES} minutes, on the difficulty a team is at home on\n")
    print(f"  {'':<8}{'a won round':>13}{'of it night':>13}{'won':>6}{'rounds':>8}{'an evening':>12}{'of MEDIUM':>11}{'night scrip':>13}")
    evenings = {}
    for row in rows:
        chance, wave = AT_HOME[row["id"]]
        win = hard_round(row, len(WAVES), True)
        loss = hard_round(row, wave, False)
        rounds = EVENING_MINUTES / (chance * win["minutes"] + (1 - chance) * loss["minutes"])
        evenings[row["id"]] = {
            "row": row,
            "win": win,
            "chance": chance,
            "rounds": rounds,
            "dollars": rounds * (chance * win["total"] + (1 - chance) * loss["total"]),
            "scrip": rounds * chance * win["scrip"],
        }
    medium = evenings["Medium"]
    track = sum(pass_costs())
    for name, e in evenings.items():
        share = e["dollars"] / medium["dollars"]
        paid, night, evening = (f"${n:,.0f}" for n in (e["win"]["total"], e["win"]["night"], e["dollars"]))
        print(f"  {name.upper():<8}{paid:>13}{night:>13}{e['chance']:>6.0%}{e['rounds']:>8.1f}{evening:>12}"
              f"{share:>11.0%}{e['scrip']:>13,.0f}")
        if name == "Medium":
            if round(e["win"]["total"]) != round(won["total"]) or e["win"]["night"] or e["win"]["scrip"]:
                wrong.append("MEDIUM is not the round every price here was made for")
            continue
        if not EVENING_MIN[name] <= share <= EVENING_MAX[name]:
            wrong.append(f"an evening on {name.upper()} earns {share:.0%} of one on MEDIUM, and not "
                         f"{EVENING_MIN[name]:.0%} to {EVENING_MAX[name]:.0%}")
        if e["win"]["total"] > medium["win"]["total"] * WON_MOST:
            wrong.append(f"a won round on {name.upper()} pays {e['win']['total'] / medium['win']['total']:.1f} of MEDIUM's")
        if e["scrip"] > track * NIGHT_SCRIP_MOST:
            wrong.append(f"an evening on {name.upper()} pays {e['scrip']:.0f} scrip for the difficulty, over "
                         f"{NIGHT_SCRIP_MOST:.0%} of the pass")
    # What a won round is worth has to rise with every step, and more than the chance of it alone would eat.
    wins = [evenings[row["id"]]["win"]["total"] for row in rows]
    if wins != sorted(wins):
        wrong.append("a won round on a harder one pays less than on an easier one")
    scrips = [row["scrip"] for row in rows]
    if scrips != sorted(scrips):
        wrong.append("a harder one pays less Scrip than an easier one")
    even = {
        name: next((c / 100 for c in range(1, 101)
                    if c / 100 * e["win"]["total"] + (1 - c / 100) * hard_round(e["row"], AT_HOME[name][1], False)["total"]
                    >= medium["dollars"] / medium["rounds"]), None)
        for name, e in evenings.items() if name in ("Hard", "Devil")
    }
    print("\n  a team that wins 70% on MEDIUM earns as much a round "
          + " and ".join(f"on {name.upper()} from {'never' if at is None else f'{at:.0%}'} won" for name, at in even.items()))
    cheapest_weapon = PER_WEAPON_MIN * medium["win"]["total"]
    print(f"  a weapon of {PER_WEAPON_MIN} won MEDIUM rounds is {cheapest_weapon / evenings['Devil']['win']['total']:.2f} won DEVIL ones\n")
    return wrong


def season_watts() -> dict:
    block = re.search(r"^SeasonConfig\.Watts = table\.freeze\(\{(.*?)^\}\)", SEASON, re.M | re.S)
    watts = {k: int(v) for k, v in re.findall(r"^\t(\w+) = (\d+),", block.group(1), re.M)} if block else {}
    if not {"Wave", "Win", "FirstRound", "Order", "Week", "Stamp"} <= set(watts):
        raise SystemExit("economy.py cannot find SeasonConfig.Watts")
    return watts


def season_rows() -> tuple:
    """How many lamps there are and what lies there: the first row as (kind, id, amount), the second as (id, lamp, price)."""
    block = SEASON.split("local ROWS")[1].split("\n}\n")[0]
    # One lamp is a line, or a few of them between "\t{" and "\t},".
    lamps = re.findall(r"^\t\{ (.*?) \},$|^\t\{\n(.*?)^\t\},$", block, re.M | re.S)
    first, second = [], []
    for at, text in enumerate((one or many for one, many in lamps), 1):
        for name, kind, thing, price in re.findall(r'(gift|also|more) = thing\("(\w+)", "(\w+)"(?:, (\d+))?\)', text):
            if name == "more":
                second.append((thing, at, int(price or 0)))
            else:
                first.append((kind, thing, 0))
        first += [("Scrip", "", int(n)) for n in re.findall(r"gift = scrip\((\d+)\)", text)]
    return len(lamps), first, second


def lamp_costs(count: int) -> list:
    """costOf, read rather than copied: three lamps by hand, and a line from there."""
    found = re.search(
        r"if index == 1 then (\d+) elseif index == 2 then (\d+) elseif index == 3 then (\d+) "
        r"else (\d+) \+ (\d+) \* \(index - 4\)",
        SEASON,
    )
    if not found:
        raise SystemExit("economy.py does not know SeasonConfig's costOf any more")
    one, two, three, base, step = map(int, found.groups())
    return [one, two, three] + [base + step * at for at in range(count - 3)]


def the_long_night() -> list:
    """How far up THE STREET a week goes, and what its second row costs. Prints it, returns what is wrong."""
    wrong = []
    W = season_watts()
    count, first, second = season_rows()
    costs = lamp_costs(count)
    whole, rest = sum(costs), sum(costs[3:])
    medium = next(row for row in difficulties() if row["id"] == "Medium")["win"]

    def lit(watts: float) -> int:
        at = 0
        while at < count and watts >= costs[at]:
            watts -= costs[at]
            at += 1
        return at

    print(f"  {count} lamps for {whole:,} watts, {rest:,} of them from the fourth on ({LAMPS_MIN:,} to {LAMPS_MAX:,})")
    if count != 30:
        wrong.append(f"THE STREET has {count} lamps, and not 30")
    if not LAMPS_MIN <= rest <= LAMPS_MAX:
        wrong.append(f"the lamps from the fourth on take {rest:,} watts, outside {LAMPS_MIN:,} to {LAMPS_MAX:,}")
    if costs[3:] != sorted(costs[3:]):
        wrong.append("a lamp takes less than the one before it")

    print("  ASSUMED: everything on MEDIUM, and what somebody does in a week (HABITS)")
    print(f"  {'':<27}{'a week':>8}   {'lamps after week 1, 2, 3, 4, 6':<32}{'the last one':>12}")
    for name, (evenings, rounds, wave, chance, orders, weekly, stamps) in HABITS.items():
        a_round = wave * W["Wave"] + chance * W["Win"] * medium
        week = (
            evenings * (rounds * a_round + W["FirstRound"] + orders * W["Order"])
            + weekly * W["Week"]
            + stamps * W["Stamp"]
        )
        after = ", ".join(str(lit(week * n)) for n in (1, 2, 3, 4, 6))
        weeks = whole / week
        print(f"  {name:<27}{week:>8,.0f}   {after:<32}{weeks:>6.1f} weeks")
        if name == WALKER and not WALK_MIN <= weeks <= WALK_MAX:
            wrong.append(f"{name} light the street in {weeks:.1f} weeks, and it should be {WALK_MIN} to {WALK_MAX}")
    weeks = int(re.search(r"^SeasonConfig\.Weeks = (\d+)$", SEASON, re.M).group(1))
    print(f"  the season has {weeks} weeks at least")
    if weeks < WALK_MAX:
        wrong.append(f"the season has {weeks} weeks, and whoever plays three evenings may need {WALK_MAX}")

    start = FIRST_WAVE * W["Wave"] + W["FirstRound"]
    print(f"\n  a first round that is lost in wave {FIRST_WAVE} is {start} watts, and lights {lit(start)} lamps")
    if lit(start) < FIRST_LAMPS:
        wrong.append(f"a first round lost in wave {FIRST_WAVE} lights {lit(start)} lamps, and should light {FIRST_LAMPS}")

    track = sum(pass_costs())
    given = sum(amount for kind, _, amount in first if kind == "Scrip")
    dear = sum(price for _, _, price in second)
    print(f"  the first row gives {sum(1 for row in first if row[0] != 'Scrip')} things and {given} scrip")
    print(f"  the second row is {len(second)} things for {dear:,} scrip, {dear / track:.0%} of the pass (most {ROW_TWO_MOST:.0%})")
    if dear > track * ROW_TWO_MOST:
        wrong.append(f"the second row costs {dear:,} scrip, {dear / track:.0%} of the pass, over {ROW_TWO_MOST:.0%}")
    for name, _, price in second:
        if price <= 0:
            wrong.append(f"{name} lies in the second row and costs nothing")

    # What the shelves have of it. No level opens these and nobody can buy them there, so they are in neither shelf's
    # sum above: they are told by their own names in the configs, and here it is seen that all of them lie on the street.
    paints = re.findall(r'^\t\w+ = seasonPaint\(\s*"(\w+)"', SMITH, re.M)
    charms = re.findall(r'^\t\w+ = seasonCharm\("(\w+)"', SMITH, re.M)
    looks = re.findall(r'^\tseason\("\w+", "(\w+)"', LOOKS, re.M)
    print(f"  made for it: {len(paints)} paints and {len(charms)} charms at the bench, {len(looks)} looks\n")
    under = [thing for kind, thing, _ in first if kind != "Scrip"] + [thing for thing, _, _ in second]
    made = paints + charms + looks
    for thing in sorted(set(made) - set(under)):
        wrong.append(f"{thing} is made for THE LONG NIGHT and lies under no lamp, so nobody can ever have it")
    for thing in sorted(set(under) - set(made)):
        wrong.append(f"{thing} lies under a lamp and is for sale elsewhere, or is nowhere")
    if len(under) != len(set(under)):
        wrong.append("something lies under two lamps")
    return wrong


def main() -> int:
    buyable = [e for e in CATALOGUE if not e["soon"] and e["price"] > 0 and not e["prestige"]]
    free = [e for e in CATALOGUE if not e["soon"] and e["price"] == 0]
    soon = [e for e in CATALOGUE if e["soon"]]
    prestige = [e for e in CATALOGUE if e["prestige"] and not e["soon"]]
    roster = sum(e["price"] for e in buyable)

    bar = "─" * 68
    print(f"{bar}\n  FADING LIGHT — economy model\n{bar}\n")

    print(f"  {len(WAVES)} waves, {sum(w['duration'] for w in WAVES) / 60:.0f} minutes of combat")
    print(f"  ASSUMED: the team kills {TEAM_KILLS_PER_SECOND}/s, one player takes "
          f"{KILL_SHARE:.0%} of it, {HEADSHOT_RATE:.0%} headshots, {SLIDE_RATE:.0%} from a slide")
    print("  (everything else below is read from the config)\n")

    won = round_income(len(WAVES), True)
    deep = round_income(len(WAVES) - 2, False)
    early = round_income(2, False)

    print(f"  {'':<18}{'kills':>9}{'bonus':>9}{'total':>10}   what you killed")
    for label, r in (("won round", won), (f"wiped wave {len(WAVES) - 2}", deep), ("wiped wave 2", early)):
        print(f"  {label:<18}${r['kills']:>8,.0f}${r['bonus']:>8,.0f}${r['total']:>9,.0f}   "
              f"{r['commons']:.0f} commons, {r['specials']:.0f} specials, {r['bosses']:.1f} bosses")
    print(f"\n  a deep loss is worth {deep['total'] / early['total']:.1f}x a shallow one")
    print(f"  kills are {won['kills'] / won['total']:.0%} of a won round — the rest is finishing it")
    print(f"  a clean fuse (Campaign) adds ${CLEAN_FUSE}, {CLEAN_FUSE / won['total']:.1%} of a won round\n")

    print(f"{bar}\n  PROGRESSION — the axis that does not reset\n{bar}\n")
    progression(won)
    print(f"{bar}\n  RESCUES: what the team does for each other\n{bar}\n")
    unkind = rescues(won)
    print(f"{bar}\n  THE WORKBENCH: parts for Dollars, looks for Scrip\n{bar}\n")
    unkind += workbench(won)
    print(f"{bar}\n  NAME CARDS AND COLORS: the same Scrip\n{bar}\n")
    unkind += looks_shelf()
    print(f"{bar}\n  THE DIFFICULTIES: what living through a harder one is worth\n{bar}\n")
    unkind += nights(won)
    print(f"{bar}\n  THE LONG NIGHT: what a week lights\n{bar}\n")
    unkind += the_long_night()
    print(f"{bar}\n")

    print(f"  free at the start  {len(free)}: {', '.join(e['id'] for e in free)}")
    print(f"  purchasable        {len(buyable)}, ${roster:,} in total")
    print(f"  coming soon        {len(soon)}: {', '.join(e['id'] for e in soon)}")
    if prestige:
        print(f"  outside the roster {len(prestige)}: "
              f"{', '.join(e['id'] for e in prestige)}")
    print()

    cheapest = min(buyable, key=lambda e: e["price"])
    rounds = (roster - START) / won["total"]
    per_weapon = rounds / max(len(buyable), 1)
    print(f"  starting balance   ${START:,}")
    print(f"  first purchase     {cheapest['id']} at ${cheapest['price']:,}"
          f"{' — affordable on the first visit' if START >= cheapest['price'] else ''}")
    print(f"  ROSTER UNLOCKED IN {rounds:.0f} won rounds   "
          f"(ceiling {ABSOLUTE_CEILING})")
    print(f"  a weapon costs     {per_weapon:.2f} won rounds   "
          f"(target {PER_WEAPON_MIN}-{PER_WEAPON_MAX})")
    # Reported, never folded in. A prestige item is a goal a player reaches for
    # AFTER the roster, so averaging it into "how long is the roster" would
    # describe neither honestly. Printing it is not optional though: an item left
    # out of the model entirely is how one ends up costing a hundred rounds with
    # nobody noticing.
    for entry in prestige:
        print(f"  then {entry['id']} at ${entry['price']:,} — "
              f"{entry['price'] / won['total']:.0f} more won rounds on top")
    print()

    if ABILITIES:
        total = sum(a["price"] for a in ABILITIES)
        cheap = min(ABILITIES, key=lambda a: a["price"])
        dear = max(ABILITIES, key=lambda a: a["price"])
        print(f"  abilities          {len(ABILITIES)}, ${total:,} in total — "
              f"{cheap['name']} ${cheap['price']:,} to {dear['name']} ${dear['price']:,}")
        print(f"                     the whole set is {total / won['total']:.1f} won rounds, "
              f"or {total / roster:.0%} of the weapon roster\n")

    print(f"  {'price':>8}  {'category':<9} id")
    for entry in sorted(CATALOGUE, key=lambda e: (e["category"], e["soon"], e["price"], e["id"])):
        price = "soon" if entry["soon"] else ("free" if entry["price"] == 0 else f"${entry['price']:,}")
        print(f"  {price:>8}  {entry['category']:<9} {entry['id']}")

    problems = list(unkind)
    if not PER_WEAPON_MIN <= per_weapon <= PER_WEAPON_MAX:
        problems.append(
            f"a weapon costs {per_weapon:.2f} won rounds, outside the "
            f"{PER_WEAPON_MIN}-{PER_WEAPON_MAX} "
            f"EconomyConfig's header promises"
        )
    if rounds > ABSOLUTE_CEILING:
        problems.append(
            f"the whole roster takes {rounds:.0f} won rounds — past the {ABSOLUTE_CEILING} "
            f"ceiling, whatever the per-weapon pace says"
        )
    # The band is enforced by EconomyConfig.rewardForKill's clamp, so what is
    # checked here is that the clamp is still there and still says 2-8 — a table
    # entry outside the band would otherwise be silently corrected rather than
    # noticed.
    for kind, pay in REWARDS.items():
        if not BAND_MIN <= pay <= BAND_MAX:
            problems.append(f"{kind} pays {pay}, outside the {BAND_MIN}-{BAND_MAX} band")
    if "math.clamp(total" not in ECON:
        problems.append("rewardForKill no longer clamps into the band")
    if deep["total"] <= early["total"]:
        problems.append("a deep loss pays no more than a shallow one")
    if START < cheapest["price"]:
        problems.append(
            f"a new player cannot afford anything: ${START:,} against a cheapest of "
            f"${cheapest['price']:,}"
        )
    # The two CHEAPEST things, not twice the cheapest one.
    #
    # The old test was `START >= cheapest * 2`, which asks whether a player could
    # buy the cheapest item twice — something no shop in this game allows, since
    # everything is a one-time unlock. With a $900 pistol and a $1,400 bat it
    # fired on a starting balance that in fact buys exactly one of them, which is
    # precisely the state it exists to protect.
    two_cheapest = sorted(e["price"] for e in buyable)[:2]
    if len(two_cheapest) == 2 and START >= sum(two_cheapest):
        problems.append(
            f"the starting balance buys the two cheapest items at once "
            f"(${sum(two_cheapest):,} against ${START:,}); the first visit should be one choice"
        )
    if not 0 < CLEAN_FUSE <= won["total"] * EXTRA_MAX:
        problems.append(
            f"a clean fuse pays ${CLEAN_FUSE}: it must pay something, and no more than {EXTRA_MAX:.0%} of a won "
            f"round (${won['total'] * EXTRA_MAX:,.0f}), or it is an income the prices here do not know of"
        )
    if won["total"] > CAP * 0.8:
        problems.append(f"a normal won round (${won['total']:,.0f}) is close to MaxPerRound (${CAP:,})")

    if problems:
        print(f"\n{bar}")
        for p in problems:
            print(f"  DRIFT: {p}")
        print(bar)
        return 1 if "--check" in sys.argv else 0

    print(f"\n  ── the pacing matches what EconomyConfig claims ──\n{bar}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
