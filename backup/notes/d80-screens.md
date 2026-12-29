# screens: every screen of 80d against 80c

## The most important sentence

On no screen that was compared does anything new cover, cut off or steal a press from something that was there before, after three mends: the strip about
Beta came back too early under the last word of QUICK MATCH on a phone, took presses through the head of six pages, and left a controller standing on nothing.
Compared picture by picture: see "How it was compared" for which scenes on which devices, and which not.

## How it was compared

`$N/d80/att/screens/cmp.py <80c> <80d> <scene> <device>` runs a scene on both trees with the same settings and the same engine (80d's), and writes down everything
that is drawn (every piece with its place, color, words) at each SHOT of the scene AND after every stretch of time that passes in it (up to 120 or 250 looks a scene, `auto=`
in a copy of the engine, `rig/`). Two runs of the same tree are the same to the letter, so what differs is the change. `sum.py` prints what differs without the strip,
`over.py` everything that lies over or under the strip while no page covers it, `shine.py` how much of it shines through a page. `all.py` runs them all. Results in `res/`.

9648 looks compared in all.

- `iphone14`: every scene of 80c, 122 of them; not `replay` (needs a tape).
- `pc1080` 33, `ipad9` 32, `pcpad` 32: the scenes of the pages that changed or that lie over them: alone_play_now, att_rounds_words, award_card, award_inventory, badges_menu, boot, cards_list, feedback_card, feedback_page, first_round, fix_cards_aside, fix_long_words, fix_narrow, fix_notices, fix_results_turn, fix_rivals, fix_thumbs, hardpage_play, hud, inventory_arrive, joined_evening, killer_death, last_screens_lists, last_screens_words, leave_ask, little_list, menu, power_words, stages_results, street_look, tear_motion, touch, vote.
- `e17`, `ipad10`, `up17`, `half`, `small`: no comparison, but the builders' scenes and mine on 80d.

Tests of 80c on 80d: the same results as on 80c in every scene but `buttons_every` (finding 6). `cards_off`, `killer_off`, `fix_menu_lightsout`, `last_hands_busy`, `newguns_hands` and
`special_pages` fail the same checks on both, because they want another tree, another device or another start than this run gave them.

What differed, in all of them: the strip (13 pieces of it) on the menu's first page and faintly under the pages that let the menu through, as PLAY and the poster behind them always did. Nothing else.
But for the scenes with a real server behind them (`att_wire_play_now`, `special_hands`, `special_burst`, `special_four`, `last_hands_busy`): there a round has other clocks or another throw of the dice (who says YOU HEAR THAT?), and `att_wire_play_now` the film's large SKIP. Their looks and those of `buttons_every`, which presses two buttons more, do not all meet in time, so for these the checks of the scene and the eye count and not the comparison.

The comparison ran on `first/tree`, before the mends. The mended tree was checked with the scenes under Findings, the builders' scenes and `menu`, `touch`, `buttons_every`, `feedback_page`. After about 120 looks of time a long scene is only compared at its own SHOTs.

## Findings

| | What | Who, how badly | Shown | Mended |
|---|---|---|---|---|
| 1 | The last word of QUICK MATCH (FOUND 4 PLAYERS, NO ANSWER, why nobody can be found; 3.5 s) hung in the top bar of a phone with the strip under it: cream paper over its edge, BETA IS COMING through its words | everybody on a phone who uses QUICK MATCH; ugly and hard to read | `screens_strip`, "Found", "Off"; picture `look/before_…` | `LastCall`: `FL_QuickMatch` among the cards it gives way to |
| 2 | On a touch screen a press on the head of ABILITIES, CAREER, RANKS, SETTINGS, PLAY or LOADOUTS goes through to what is behind it (80c as well, where nothing was there), and unfolded the Beta paper behind the page; a paper that was open stayed open under a page a controller had opened | whoever touches a page's title; confusing, harmless | `screens_strip`, "a press on it unfolds the paper behind it" | `LastCall:unfold` and `step` ask `Covering.anyOpen()` |
| 3 | A controller on a phone, an iPad or a small window that stands on the strip (or its paper) stood on nothing as soon as a card came: the stick and A did nothing any more | a controller with an iPad or iPhone, stuck in the menu until they touch the glass | `screens_strip`, "the ring is on something" | `toPlay`: it stands on PLAY |
| 4 | REMOVE or BAN answered SURE? with a controller, and the answer is no ("NO ANSWER CAME", "TRY AGAIN"): if Roblox takes the ring off a button that goes, nothing is selected | the owner with a controller | `screens_ring`, "nothing came of it" | `BouncerButtons:_go` remembers that it stood there |
| 5 | O over REMOVED AND BANNED opened SETTINGS behind it, unseen, which then was there when the page closed | the owner at a keyboard, after FIND | `screens_owner`, "O over the page" | `SettingsController`, `COVERING_PANELS`: one word |
| 6 | `buttons_every`, a test of 80c, failed on 80d ("Menu has something to press"): the new page was not on its list | the tests | `buttons_every` iphone14 | on the list of `buttons_pages`; `owner=1 boot=0` presses REMOVE, BAN and the page as well |
| 7 | the comment of `MenuNameplate:refresh` had got a function between itself and it | nobody | read | moved |

## Tried, and it held

| What | How | Came of it |
|---|---|---|
| the strip with $999,999,999, level 100, twenty W for a name, a party of four, a countdown and its last seconds | `screens_strip`, nine devices | on nothing |
| everything the menu can bring up by itself, in any order, 60 to 80 things an evening | `screens_crowd`, 6 devices, 12 seeds | on nothing, always back, the credit always there |
| the strip while each of twelve pages is open and closed again; turned from lying to upright and back with the paper unfolded | `screens_strip` | back, folded, on the glass |
| a television's safe edge, Roblox's bar read the other way, Reduce Motion | `beta_menu`, `screens_strip`, `stairs_film`, `words_wheel` with `console=1`, `topbar=safe`, `reduced=1` | 0 fails |
| thirty people, twenty W, nine kinds noticed 999 times each | `screens_owner`, 7 devices | stands in its place; so much at once ends in "…" (the count is what matters, and nobody gets there) |
| the last of thirty opened on a phone | `screens_owner` | all of the row is brought up, the name too |
| W A S D, TAB, O, M and 26 more keys while a name is typed, and after it | `screens_owner` | nothing walks, shoots or opens; after it only P, which opens PAUSED over any page and gives it back, as in 80c |
| the round begins with somebody typing on the page; the owner goes down and dies with it open; the round ends | `screens_owner` | the page and the box go; it stays; it stays over the results and leaves, as WHO IS HERE does |
| a controller alone on both of the owner's pages | `screens_ring`, `walk` to every button | everything can be reached; a question puts it on NO; it goes back where it came from |
| TAB held for a look by the owner, in a round | `bouncer_list round=1` | nothing to press, what came of the last press can be read |
| the film's large SKIP on seven devices from black to title | `stairs_film`, pictures | on nothing, clear of the island and Roblox's buttons, 63 points high |
| the wheel waiting, ready, NOT SENT, ROBLOX DOES NOT ALLOW | `words_wheel`, pictures | readable, nothing new under or over it |
| the fifth invitation | `screens_often` | said on the menu and at the foot of PLAY |
| LOOKED LIKE CHEATING | `watch_page`, pictures | stands under WHERE THEY PLAYED, whole |

## Left alone

- An unfolded paper has its upper left corner under the lower edge of Roblox's buttons on a phone (3 points). It is pressed in its middle, and any press folds it.
- Pages that let the menu through (RANKS, SETTINGS, ABILITIES …) show BETA IS COMING faintly at their upper edge. PLAY and the poster do the same. If the owner finds it untidy: hide the strip while `Covering.anyOpen()`.
- For two frames after HOW WAS THAT ROUND? comes the strip is still there (it looks round ten times a second).
- 80c as well: on a phone held upright the notices of the party are under Roblox's buttons and the foot of PLAY has no room for its longest lines. The game is only played lying down.
- 80c as well: on a phone I NEED HEALING on the wheel lies over a teammate's count of kills.
- 80c as well: a page that was opened in a round (WHO IS HERE, and now the owner's) stays over the results until it is closed.

## For the documents

`tests/rig/README.md`, scenes:

| `screens_strip` | the strip about Beta beside everything else the menu has up: rich, long names, a party, a countdown, QUICK MATCH's last word, a controller on glass, under each page, turned |
| `screens_crowd` | an evening of everything that can come up on the menu by itself, in any order (`seed= steps=`): nothing lies on the strip nor it on anything |
| `screens_owner` | (boot=0) WHO IS HERE with thirty long names, keys typed on REMOVED AND BANNED and after it, the round that begins and ends, the owner who dies |
| `screens_ring` | (pcpad, boot=0) the owner's buttons and page with a controller alone: everything can be reached, the ring is never on nothing |
| `screens_often` | the fifth invitation: why it was not sent can be read |

and behind `buttons_every`: `owner=1 boot=0` the same as the owner of the game.

ARCHITECTURE and BACKLOG: nothing.
