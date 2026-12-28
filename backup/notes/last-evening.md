# The server, as one evening of several people

Sources changed (tree/src/server): Round/MatchmakingService.lua, Round/VersusService.lua, Director/DirectorService.lua,
Survivors/SurvivorService.lua. No other file of the game.

## Mended
1. A second VERSUS match kept the sides of people who had picked another mode: in the menu, with a ghost in the fight.
   Also in 80a. MatchmakingService.leaveSides. Test last_evening_versus (6 fails before, 0 now; also late=1).
2. A second VERSUS match could be 3 against 1 when one whole side had gone home. Also in 80a.
   VersusService.rebalance(true), once, as half 1 begins. Test last_evening_sides (1 fail before, 0 now).
3. A special that is tried for again (up to 6 s, new in 80b) came into a silence and over the wave's own number.
   DirectorService._drainQueue. Test last_evening_late (2 fails before, 0 now).
4. A friend who was got up while the results were up paid $25 and 40 XP that stood on no card. Also in 80a.
   SurvivorService._announceRescue. Test last_evening_saved (2 fails before, 0 now), outcome=win and wipe.

## Tests that guard only (no fault behind them)
last_evening_books (three seeds), last_evening_gold, last_evening_with (runs another scenario with the five guns owned).

## Looked like a fault and is none
- att_rounds_evening can fail at its end with "a round for everybody at the end": if they all pick Classic while a
  Campaign is being set up, they stay in that Campaign, stand still, die in wave 2, and a wipe sends them to the menu.
  The scenario then waits for a round that nobody asked for. Shown with ev_diag3.luau.
- One evening is not the same twice with the same seed (att_rounds_evening), so a fail there cannot be replayed exactly.
- last_evening_books was wrong at first about the map: after a win the vote is held before the lobby is back.

## Not tried
Real Roblox (saving, teleports between servers, network), more than eight people, an evening longer than about 40
minutes, the test place's own switches for the five guns.

out/ALL has a line for every run. basecopy/ is a copy of base, only for runs before the change.
