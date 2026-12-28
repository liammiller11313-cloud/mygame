"""season_on.py <tree> [go] : THE LONG NIGHT begins with this version. Sets its first day and puts the papers right."""
import sys, os
T = sys.argv[1]; GO = 'go' in sys.argv
START = 1798416000  # Monday, December 28, 2026, 00:00 UTC; eight weeks end Monday, February 22, 2027
edits = {
'src/shared/Config/SeasonConfig.lua': [
('''-- os.time() of the first second, UTC. 0: no season.
SeasonConfig.StartsAt = 0
''', f'''-- os.time() of the first second, UTC: Monday, December 28, 2026. It ends on Monday, February 22, 2027. 0: no season.
SeasonConfig.StartsAt = {START}
'''),
],
'README.md': [
('and a gift under every one that your rounds light. Off until its start is set.', 'and a gift under every one that your rounds light. The first one runs until February 22, 2027.'),
],
'docs/SEASON.md': [
('''**It is off.** `StartsAt` in `src/shared/Config/SeasonConfig.lua` is 0, and with 0 there is no street: no watts, no page, nothing promised
or sold.

**The mission sheets are on without it** (`SheetConfig.Enabled`): Wally's dare is said, a map's card in the vote says 3 OF 8 STAMPS, and a new
stamp pays its Scrip. Only the page with the sheets is part of THE STREET and cannot be opened before the season. If that is not wanted, switch
the sheets off until it starts. ESCAPED is stamped later all the same, for every map somebody has escaped from by then.
''', f'''**It is on.** `StartsAt` in `src/shared/Config/SeasonConfig.lua` is {START}: Monday, December 28, 2026, 00:00 universal time, which was the evening
of the 27th in America. It ends on **Monday, February 22, 2027**. With 0 there is no street: no watts, no page, nothing promised or sold.

**The mission sheets go on when it is over** (`SheetConfig.Enabled`): Wally's dare is said, a map's card in the vote says 3 OF 8 STAMPS, and a new
stamp pays its Scrip. Only the page with the sheets is part of THE STREET and cannot be opened without a season. If that is not wanted, switch
the sheets off until the next one. ESCAPED is stamped later all the same, for every map somebody has escaped from by then.
'''),
('''1. **Before it**, import `models/Paint-3.glb` (docs/GUNSMITH.md). Without it the six paints of the season wear older patterns. Nothing breaks.
''', '''1. **Before it**, import `models/Paint-3.glb` (docs/GUNSMITH.md). Without it the six paints of the season wear older patterns. Nothing breaks, and it can be
   done later just as well.
'''),
('3. Put that number in the place of the 0, and publish.', '3. Put that number into `StartsAt`, and publish.'),
('''**To look at it first**, in Studio: put yesterday's number in, press Play, and give yourself watts''', '''**To look at it**, in Studio: press Play while a season is on (or put yesterday's number in), and give yourself watts'''),
],
'docs/RANDOM_EVENTS.md': [
('''had. In Studio only, and nothing of it is saved. The page THE STREET is there only when `SeasonConfig.StartsAt` was set to a day
that is past before Play was pressed (docs/SEASON.md).
''', '''had. In Studio only, and nothing of it is saved. The page THE STREET is there only while a season is on, which is settled when Play is
pressed (docs/SEASON.md).
'''),
],
'docs/PLAYTEST_ALPHA_80A.md': [
('(the six paints of THE LONG NIGHT, `docs/GUNSMITH.md`, only needed once that season is started).', '(the six paints of THE LONG NIGHT, `docs/GUNSMITH.md`; without it they wear older patterns).'),
('''| **TELL SPACECASE201** | SETTINGS, PAUSE, the menu |''', '''| **THE LONG NIGHT** | THE STREET in the menu, where CODES was | the battle pass, for no Robux at all: a dark street with thirty lamps. Every round lights a bit of it, and under every lamp lies a gift. MISSIONS is its second page |
| **TELL SPACECASE201** | SETTINGS, PAUSE, the menu |'''),
('''**THE LONG NIGHT is built and is not on.** Nobody sees THE STREET until the owner sets its first day (`docs/SEASON.md`).
''', '''**THE LONG NIGHT is on**, from December 28 to February 22 (`docs/SEASON.md`). Codes are typed in on THE STREET now, at **GOT A CODE?**, and in SETTINGS.
'''),
('''- [ ] INVENTORY, SHOP, GUNSMITH, CAREER, RANKS, SETTINGS: open each, scroll to the end with a finger, close it. Nothing is under the notch.
''', '''- [ ] INVENTORY, SHOP, GUNSMITH, CAREER, RANKS, SETTINGS: open each, scroll to the end with a finger, close it. Nothing is under the notch.
- [ ] **THE STREET**: how long does it take to open the first time on the oldest device? Slide along it to the thirtieth lamp and back. Press a lamp that is lit: **TAKE IT**. Then **MISSIONS**, and back.
'''),
('''- [ ] Back in the menu the card **BADGE EARNED** comes up:''', '''- [ ] The card after the round says how many **WATTS** it was and what the next lamp still needs, also for a round that was lost.
- [ ] **THE STREET** in the menu: the first lamps are lit. Take what lies under one. It is in INVENTORY, with **NEW** on it, and a second press on the same lamp gives nothing more.
- [ ] Back in the menu the card **BADGE EARNED** comes up:'''),
('''## 12. THE LONG NIGHT, before it is started

Only for a copy that is not published. Put yesterday into `SeasonConfig.StartsAt` (`docs/SEASON.md` says how), press Play, and type `Season:900`.
''', '''## 12. All of THE LONG NIGHT

In Studio: press Play and type `Season:900` for nine hundred watts, `Season:4000` for the whole street. Nothing of it is saved, and `Season:off` puts back what you had.
'''),
('''- [ ] `Season:off`, and put the 0 back.
''', '''- [ ] `Season:off`: the street is as lit as it was before.
'''),
('''| the mission sheets | `SheetConfig.Enabled` |
''', '''| THE STREET, or its gifts | `SeasonConfig.Enabled`: no page, no watts, and what somebody has taken stays theirs |
| the mission sheets | `SheetConfig.Enabled` |
'''),
],
}
bad = 0
for f, pairs in edits.items():
    p = os.path.join(T, f); s = open(p, encoding='utf8').read()
    for a, b in pairs:
        n = s.count(a)
        if n != 1:
            bad += 1; print('NOT FOUND' if n == 0 else f'{n} TIMES', f, repr(a[:90]))
        else: s = s.replace(a, b)
    if GO and not bad: open(p, 'w', encoding='utf8').write(s)
print('bad', bad, 'written' if GO and not bad else 'only looked')
sys.exit(1 if bad else 0)
