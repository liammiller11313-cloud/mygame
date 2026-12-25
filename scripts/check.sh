#!/usr/bin/env bash
# Syntax-check + format every Luau source file in the project.
#   ./scripts/check.sh          format in place, report parse errors
#   ./scripts/check.sh --check  verify only, do not write
set -uo pipefail
export PATH="$HOME/.cargo/bin:$PATH"
cd "$(dirname "$0")/.."

if ! command -v stylua >/dev/null 2>&1; then
  echo "stylua not found. Install it with: rokit install   (or: cargo install stylua --features luau)" >&2
  exit 127
fi

MODE="${1:-format}"
# studio-scripts/ is included deliberately. Those are paste-into-the-command-bar
# scripts, so a syntax error in one is not caught by anything else and only shows
# up as a wall of red in Studio at exactly the moment someone is trying to get
# unblocked. audit.py still only looks at src/ — the cross-references it checks
# are game modules, and a command-bar script has none of them.
# packs/ used to be listed here too. It held rewritten copies of the Brickbattle
# Ultimate tool scripts, and it is gone on purpose — the author now has the real
# Tools in Assets.Weapons, and a folder of edited copies whose own instructions
# said "replaces RocketScript" is a hazard aimed at the originals rather than a
# reference. See docs/BRICKBATTLE_WEAPONS.md. Do not add it back.
FILES=$(find src studio-scripts -name '*.lua' -type f 2>/dev/null | sort)
[ -z "$FILES" ] && { echo "no .lua files under src/ or studio-scripts/"; exit 0; }

TOTAL=$(echo "$FILES" | wc -l | tr -d ' ')
FAILED=0
ERRLOG=$(mktemp)

for f in $FILES; do
  if [ "$MODE" = "--check" ]; then
    OUT=$(stylua --check "$f" 2>&1); RC=$?
  else
    OUT=$(stylua "$f" 2>&1); RC=$?
  fi
  # stylua exits 2 (and prints "error") on a genuine parse failure;
  # a --check formatting difference is exit 1 with a diff, which is not a syntax error.
  if echo "$OUT" | grep -qi 'error'; then
    FAILED=$((FAILED + 1))
    { echo "=== PARSE ERROR: $f"; echo "$OUT"; echo; } >> "$ERRLOG"
  fi
done

echo "checked $TOTAL Luau file(s)"
if [ "$FAILED" -gt 0 ]; then
  echo "$FAILED file(s) failed to parse:" >&2
  cat "$ERRLOG" >&2
  rm -f "$ERRLOG"
  exit 1
fi
rm -f "$ERRLOG"
echo "all files parse cleanly"

# ── selene ──────────────────────────────────────────────────────────────────
# Parsing proves the file is Luau. It does NOT prove that every name in it
# resolves, and Lua's answer to an unresolved name is `nil` rather than an
# error — so a local used above its own declaration, or a service never fetched,
# compiles, loads, and throws the first time that one line runs.
#
# Four of those shipped in a single session before this was wired in: a damage
# number's RNG deleted with the function it sat next to, a stat height declared
# 120 lines below its only use, and a weapon-track table read by two functions
# several hundred lines above it. Every one of them passed stylua and audit.py.
#
# roblox.yml is hand-written rather than generated, because
# `selene generate-roblox-std` needs the network. It declares which GLOBALS
# exist and lets anything through underneath them, which is exactly enough for
# the undefined_variable lint and never enough for a false positive about an
# instance property.
if command -v selene >/dev/null 2>&1 && [ -f selene.toml ]; then
  echo
  selene --config selene.toml --display-style quiet src studio-scripts packs > /tmp/fl_selene.$$ 2>&1
  # Warnings are informational and printed; only a denied lint fails the build.
  if grep -qE "error\[" /tmp/fl_selene.$$; then
    grep -E "error\[" /tmp/fl_selene.$$ >&2
    rm -f /tmp/fl_selene.$$
    exit 1
  fi
  WARNED=$(grep -cE "warning\[" /tmp/fl_selene.$$ || true)
  rm -f /tmp/fl_selene.$$
  if [ "${WARNED:-0}" -gt 0 ]; then
    echo "selene: no undefined names ($WARNED unused-name warning(s))"
  else
    echo "selene: no undefined names"
  fi
else
  echo
  echo "selene not found — undefined-name checking SKIPPED (rokit install, or cargo install selene)" >&2
fi

# Parsing is not the same as resolving. audit.py cross-checks the names that
# only fail at runtime — remotes, enum keys, attributes, service lookups.
if command -v python3 >/dev/null 2>&1 && [ -f scripts/audit.py ]; then
  echo
  python3 scripts/audit.py || exit 1
fi

# What the owner imports from models/ is known by tables written along with it. One
# without the other is an import that does nothing and says nothing about it.
if command -v python3 >/dev/null 2>&1 && [ -f scripts/imports.py ]; then
  echo
  python3 scripts/imports.py || exit 1
fi

# Every remote has two halves in two different files, and a half is invisible.
# The bug this exists for is in ProjectileService's own header: InputController
# sent ThrowItem and nothing anywhere listened, so every throwable in the game
# was inert — no error, no warning, just a button that did nothing. audit.py
# checks that a remote NAME exists; this checks that both ends were wired.
if command -v python3 >/dev/null 2>&1 && [ -f scripts/remotes.py ]; then
  echo
  python3 scripts/remotes.py || exit 1
fi

# A carried item is a chain of eight links across six files — map folder, spawn
# point, pickup, slot, hand, use, effect, refill — and every one of them has
# broken at least once, always silently. items.py walks the chain itself rather
# than checking style: an item that cannot be picked up looks exactly like a map
# with no items in it, and a throwable with no effect looks like a throw that
# never happened.
if command -v python3 >/dev/null 2>&1 && [ -f scripts/items.py ]; then
  echo
  python3 scripts/items.py || exit 1
fi

# The economy is a set of numbers that only mean something together: change a
# payout without changing prices and the whole progression moves. economy.py
# models a round from the real config and fails when the pacing has drifted out
# of the band EconomyConfig's header promises.
if command -v python3 >/dev/null 2>&1 && [ -f scripts/economy.py ]; then
  if ! python3 scripts/economy.py --check > /tmp/fl_economy.$$ 2>&1; then
    echo
    tail -n 20 /tmp/fl_economy.$$ >&2
    rm -f /tmp/fl_economy.$$
    exit 1
  fi
  rm -f /tmp/fl_economy.$$
  echo
  echo "economy pacing within target"
fi

# Every gun against every other one: weapon_balance.py works out what each does
# from the real config and fails when one is best at everything again, a dear one
# is the worst of its class, or one beats a player before they can turn round.
if command -v python3 >/dev/null 2>&1 && [ -f scripts/weapon_balance.py ]; then
  echo
  python3 -I scripts/weapon_balance.py --check || exit 1
fi

# The escape cutscene is thirty seconds of flight and camera worked out from
# a handful of numbers in CampaignConfig.Cutscene, and any one of them can spoil
# a shot without an error: a hover set too high leaves an empty frame while the
# helicopter is above it, a boarding window too late has somebody still climbing
# in as it lifts off. cutscene_previz.py flies it from the real config and fails
# on a jump, a camera underground, a subject out of frame or a late boarder.
if command -v python3 >/dev/null 2>&1 && [ -f scripts/cutscene_previz.py ]; then
  if ! python3 -I scripts/cutscene_previz.py > /tmp/fl_cutscene.$$ 2>&1; then
    echo
    cat /tmp/fl_cutscene.$$ >&2
    rm -f /tmp/fl_cutscene.$$
    exit 1
  fi
  rm -f /tmp/fl_cutscene.$$
  echo
  echo "cutscene: every shot framed, no jumps, everybody aboard before the dust-off"
fi

# Campaign's pure modules, ported to Python and run against the real config:
# the ladder and the Classic invariants, tower capture and site choice, and the
# landing zone and the switch fallback. (The cutscene is cutscene_previz.py, above.)
# Each runs isolated (python3 -I), as the cutscene's does: no PYTHON* variables,
# no user site-packages, and not even its own folder on the import path, so a
# campaign_*.py that imports a sibling puts scripts/ on sys.path itself.
if command -v python3 >/dev/null 2>&1; then
  for f in scripts/campaign_*.py; do
    [ -f "$f" ] || continue
    echo
    python3 -I "$f" || exit 1
  done
fi

# The random events' own lamp search (EventConfig.Fallback) and the rules that
# came with it: the authored folder wins, the radio mast and anything tagged stay
# lit, the list is built off the tick, no dark event reaches Classic's final
# wave, POWER ON wakes no nest, drops keep clear of the towers, MapAudit counts
# with the same search, and the bonus pays everybody once and writes nothing of
# the round's. Its own block, because the campaign_*.py loop
# above does not pick up the name; isolated (python3 -I) like the rest.
if command -v python3 >/dev/null 2>&1 && [ -f scripts/events_fallback.py ]; then
  echo
  python3 -I scripts/events_fallback.py || exit 1
fi

# The code-built survivor poses (downed, ledge hang, pinned, corpse) are worked
# out from SurvivorPoseConfig by Shared/Util/PoseRig; pose_previz.py ports that
# maths value for value and checks every pose, blend and wall fold on block R6
# and R15 rigs, so a body through the floor, a hand off the lip or a fold left
# in a wall fails here. Three measures are printed but not gated (the lead's
# call, with the reason in the script). Its own block, isolated (python3 -I).
if command -v python3 >/dev/null 2>&1 && [ -f scripts/pose_previz.py ]; then
  echo
  python3 -I scripts/pose_previz.py || exit 1
fi

# The map vote's fit (UI/VoteBoardLayout), ported to Python and swept over ten
# screens, two to six maps, mouse and touch, with and without Roblox's top
# bar: nothing overlaps, nothing (the buttons included) goes above the top
# line, photos stay 1.4 to 2.2:1, targets and text keep their size, and the
# winner's growth stays clear. Pinned to the Luau's statements.
# Its own block, isolated (python3 -I) like the rest.
if command -v python3 >/dev/null 2>&1 && [ -f scripts/vote_board.py ]; then
  echo
  python3 -I scripts/vote_board.py || exit 1
fi

# Every ScreenGui the client builds is listed as decoration, a backdrop or words
# (scripts/screen_edges.py), and on a phone with a notch what darkens or fills
# the picture reaches the edges of the glass while what is read or pressed stays
# off them (UI/SafeArea). A screen nobody listed, a full-size piece that stops
# at the notch, a word that goes past it, or a cover() that comes too early or is
# undone later fails here. SafeArea's arithmetic is copied, pinned and swept over
# 13 screens, and nothing may move where there is no notch. Its own block,
# isolated (python3 -I) like the rest.
if command -v python3 >/dev/null 2>&1 && [ -f scripts/screen_edges.py ]; then
  echo
  python3 -I scripts/screen_edges.py || exit 1
fi

# The round's screen (UI/TouchLayout and what each controller stands by it),
# copied to Python and laid out on seven phones, four tablets and three
# desktops, under a thumb, with a controller and with a mouse, in every state a
# round has: no two pieces meet but the pairs it lists with a reason, the pad's
# rings stay 4 px apart and the prompt 12 from the pad and the left column, and
# a desktop draws what alpha61 drew. Every function it copies is pinned.
# Its own block, isolated (python3 -I) like the rest.
if command -v python3 >/dev/null 2>&1 && [ -f scripts/touch_hud.py ]; then
  echo
  python3 -I scripts/touch_hud.py || exit 1
fi
