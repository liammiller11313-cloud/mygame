# What is held, shot and seen in a round

Changed: src/client/Effects/WorkedGuns.lua. New: tests/rig/scenes/last_hands_friend.luau, last_hands_busy.luau, last_hands_end.luau; three rows in tests/rig/README.md.

## Mended (both in WorkedGuns.lua)
1. A friend's lever and bolt were held by two WeldConstraints each: one in the piece (PlaceholderFactory.weldTo), one in the root (CarryVisualService.consolidate). Only the second was switched off, so a rigid weld stayed beside our own Weld. The test engine lets our Weld move, whatever else holds the piece; Roblox does not promise that.
2. The gun was looked over once, the first moment it was seen. Pieces or welds that arrive later were never found, for as long as it was held: no lever, no shot crossbow. Now it is looked over 0.4 s after it has appeared.

On the untouched file last_hands_friend fails four checks; with the change none.

## Left
- A crossbow taken up while its medkit is being wrapped may show through (the heal hides, WorkedGuns shows). Rare; read, not shown.
- A friend who takes up an empty crossbow is seen with it drawn for up to 0.5 s (was 0.1 s).
- Habits, not faults: the hand leaves the lever in one frame when R is pressed in a stroke; a crossbow whose reload is broken off is loose again.
- newguns_hands is for a computer; on iphone14 nine checks fail because its shots are clicks in the middle of the screen, which do not shoot on a touch screen. Same for last_hands_busy.

## Cost (pc1080, 8 players, 30 to 32 infected, all seven friends shooting once a second)
WorkedGuns.step 0.14 % of the samples. All poses of the infected 6.1 and 5.9 % on 80a, 6.7 and 6.3 % now. Samples of the test engine, not frame times of a tablet.
