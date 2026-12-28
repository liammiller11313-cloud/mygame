# Alpha 80b, the patch before Beta: what is to be mended and polished

`$N` = /tmp/claude-0/s/685061719814/scratchpad. Read only, never change: /home/user/mygame, $N/a80/z79 (the version before 80a), $N/a80/rel80a (80a as it was released: your base).
80a is out. 80b mends what its testers left open and what a player would stumble over. **No new features here** (five new guns are built by others at the same time, in $N/a80/att/guns/tree: leave weapons alone).

## The four parts
Each is one builder with a tree of their own, `$N/a80/fix/<name>/tree` (a copy of the base). A file that belongs to another part is not touched; if it has to be, say so in the result and give the lines.

### near: specials that stand too near, and rules on the server
1. A special inside its shortest leaping distance of somebody who stands still only claws and never leaps (Jockey 8 studs, Charger 10, Hunter 16, the one with the tongue 22). The owner has complained twice that specials "barely ever attack" and that the Charger "does nothing". So: too near, it goes back or to the side until it has its distance (a short, visible retreat, never into a wall, never for ever: after about two seconds it attacks from where it is with a shorter leap), then attacks. It must not become unfair for somebody alone (`GameModeConfig.Alone` keeps counting) and the telegraph before each attack stays as long as it is.
2. The golden gun is gone for the round when its holder dies or leaves. It drops where they were and can be picked up by anybody, with the rounds that were left in it and the same time limit; into a pit or out of the map it goes back to where it was found.
3. A changed game could leave the pause of somebody alone on by leaving the match without ending it. Leaving ends it, on the server.
4. What is killed while the results are up is paid but not on the card ($6): either both or neither.
5. Backrooms with eight on DEVIL warns "spawn(s) had nowhere to go" often: look why, and give those a place or let the wave wait instead of losing them.
6. The Spitter backs off and stares at whoever is nearest while she has no acid (Specials/Spitter.lua: stepRetreat, stare). When her acid is ready, `endRetreat` gives her body back to the brain, which has no target: if nobody makes a noise and something low stands between them she turns idle and wanders off, although she looked straight at them for five seconds. In `tests/rig/scenarios/specials.luau` she does nobody harm within 30 s in about 3 of 28 rounds (seeds 1 and 4, in 79z as well). When she stops staring because the acid is ready, whoever she stared at becomes her target (`brain:setTarget`), if they still stand and are the nearest. Not after a shove, and not when they are far away.
### results: the screens after a round
1. VERSUS: somebody who won as the zombies reads WIPED OUT / THE LIGHT WENT OUT ON WAVE n in red. They have won: say so (short, in the voice of the others, not in red), and the losers' side keeps its words. Also between the halves.
2. EVERY MAN: somebody who came second of four reads BEAT 4 PLAYERS, because it counts lives taken. Say what it is, everywhere it stands (RivalsPoster, RivalsController).
3. A dead player reads YOU ARE BACK AT THE NEXT BREATHER twice, on the death card and on the watching card. Once.
4. PLAY AGAIN asks for Classic even when EVERY MAN is what comes next here. It asks for the mode that was just played, as its words say, and if that cannot start, it says what comes instead.
5. A cleared wave worth over $1,000 for one person makes a line too long for a phone.
6. With the phone upright and in half a window: the lobby's clock sits under Roblox's own button, EXTRACTED and HELD THE LINE run off the edge, windows of about 640 have small overlaps. Everything on the screens after a round fits.
### thumbs: what a finger has to hit
1. On phones and tablets nothing that is pressed is smaller than 42 x 42 points, by the scene `touch` with `strict=1` (26 left on iPhone 14: CLOSE of the shop, abilities, career, ranks, codes, settings; tabs 33 high; titles of the loadout 16; steps of the settings 39 wide, Reset 30; the field and REDEEM of the codes; Choose at the gunsmith). `Widgets.thumbClose(close, touch)` is there already. The look stays: grow the part that can be pressed, not the drawing, where the drawing is right.
2. The pause button is 30 points on a phone, and Roblox's top bar is read in two ways in the code: one way, and 44 points.
3. The list of PAUSE lets the item slots shimmer through behind LEAVE MATCH on a phone.
4. On a phone a party invitation covers < BACK on THE STREET and in INVENTORY until it is answered: it comes where nothing has to be pressed.
5. The orange note IN YOUR INVENTORY lies over part of the menu's top for about six seconds: shorter, or where nothing is.
6. The first press on a name field at the gunsmith brings up the keyboard on every phone and tablet, and a second tap does not close the board.
### menu: lighter, truer, calmer
1. The menu alone is about 9,100 instances, more than any page it opens. Build what is not seen when it is first needed (pages, cards of modes, backdrop pieces), measure before and after, on iphone14 and pc1080, at least a third less at the start, and nothing may come up later than before when it is opened.
2. The price of a game pass is asked from Roblox (`MarketplaceService:GetProductInfo`, once, kept, with a way out when it fails) instead of a fixed R$ 100 in the shop. A pass that is off sale is not offered; somebody who owns it still sees it as theirs.
3. The menu's light, when it comes on, flickers more often than three times a second. Slower: at most three changes in any second, the look the owner likes (their light, scratches, flicker) stays.
4. The list of servers reads the first 24 only: the best ones of all, sorted by what is best to join.
5. Somebody who has not decided yet counts as a vote for CLASSIC. They count for nothing; if nobody decides, it is as before.
6. The words of the RPG-7 say "Four rockets. Kills the Tank". It does not. Say what is true.

## Rules
- The owner's words stand: they like the main menu and the vote as they are; nothing of theirs is replaced; Teen rating; no red cross on light, no white cross on red; the word "beacon" never in Campaign; American spelling; no pronoun guesses for people.
- Every change has a switch or is so small that it needs none, and a test: a scenario or a scene in the tree's tests/rig with the prefix `fix_`. A fault is shown first (the test fails on the base), then gone.
- Your files only through your own tools; no git writes; format with /root/.cargo/bin/stylua (your own files, never src/client/UI/DialBoard.lua); selene from the tree's root; Python with -I; at most 185 top-level locals in a file (scripts/audit.py says so).
- The engine lives in your tree now (`tests/rig`, read its README.md first) and is run from the tree's root: `python3 -I tests/rig/server.py . <scenario|file.luau|all> [-q|-v] [seed=] [season=3]`, `python3 -I tests/rig/screens.py . <scene> <devices> [draw=1] [out=<folder>] [season=3]`. **A scene of the tree is given by its path** (`tests/rig/scenes/<name>.luau`); by name only the engine's own (boot, hud, menu, touch, vote, engine, replay). The engine's clock starts on 1 January 2026, so the season (28 Dec 2026 to 22 Feb 2027) is "not begun" unless `season=3` is given (it began three days ago then): what players see from today on is the game WITH the season, so look at your screens with it. Scenes whose header asks for it need `boot=0`. A whole sweep of one kind: `python3 -I $N/rigall.py <tree> <out folder> <jobs> [s|c] [filter,...] [devices=...] [season=3]` (jobs: 1 or 2, not more; `bots` and `checks` are helper files and always say BAD).
- The machine has four cores and others work on it: at most one heavy run at a time each, with `nice -n 10`.
- What has to go into the documents: `$N/a80/fix/<name>/NOTES.md`.
