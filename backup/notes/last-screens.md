# EVERY SCREEN, alpha 80b: what was found, mended and left

Tree: `b80/last/screens/tree` (base: `b80/last/base`). Nothing is switched by a new switch.

## Mended (each fails on base, holds here)
1. **Shop and INVENTORY scroll to the wrong place on a large screen.** `UI/ScaleLayer.lua` (new `ScaleLayer.scroll`), `UI/ShopRack.lua`, `UI/Inventory/Grid.lua`.
   CanvasPosition was given in the list's own pixels under a UIScale of 1.2. Shop opened on CROSSBOW on pc1080: card from 1005 to 1152, list ends at 1080. Same code in 80a; the new guns made the lists longer.
   The number chosen is right by both ways of counting, wherever there is room for that.
2. **"8 of 45. The rest is in the SHOP."** counted the four guns of a pass that is off sale. `UI/Inventory/Own.lua`. Now 41 there; 45 when it is on sale.
3. **CROSSBOW, FIRE RATE 120**, better than the LEVER-ACTION's 105. One bolt, 1.5 s to draw: 40. `Util/GunBuild.lua` (new `GunBuild.rate`), shown by shop, bench, loadout, backpack. Only what is written; no gun shoots differently.
   Other guns with one round (flare gun, rocket launcher) are written honestly as well.
4. **Dead, on a phone or tablet: "TAP THE ARROWS TO CHANGE" and only one arrow.** BACK was drawn and AIM drawn over it in the same breath. `UI/TouchController.lua`, one condition. Same in 80a.
5. **SETTINGS, EFFECT QUALITY**: "How much blood, debris and particle the game draws." is now "... and other effects ...". `Config/SettingsConfig.lua`.

Tests: `last_screens_lists` (1, 2, 3; run with and without `shop=off`), `last_screens_watch` (4), `last_screens_words` (5).

## Left, with the reason
- LIGHT TRIGGER on the Crossbow ($1,500) gives nothing: the draw sets the pace, spread is gone by the next bolt, and it adds recoil. Balance: owner's choice (`GunsmithConfig.Guns.Crossbow`, Action = PULL).
- Shop open at the very moment the five guns are switched on or off: the count changes, the wall only when it is opened again. The server sets the attribute at its start, so nobody should see it.
- Phone upright, eight players: the XP card covers the last three names while it is up. The fallen line of WIPED OUT touches the top of YOU KILLED. Nobody is stuck.
- Bench: tapes SIGHT/ACTION (Desert Eagle, Crossbow) and GRIP/MAGAZINE (P90) touch by a few pixels. Seen with the stand-in model, which has no true seats. Look at it in Roblox.
- Bench note says TAP A TAPE with a mouse and a controller too. INVENTORY says KIT 1 for what the next page calls LOADOUT 1. Old, taste.
- Test engine: `season=3` does nothing in screens.py; THE STREET shows only in scenes built on `street_base`.
- `newguns_hands` fails on iphone14 and ipad9 (9 lines), on base too: the scene presses keyboard key 1 and the middle of the glass. With a finger on FIRE and RELOAD instead (`screens/look/hands_touch.luau`, not in the tree) all 56 checks hold on both. The scene is for a mouse; do not list it for touch devices.
- A line of news still waiting when a round ends is dropped after 5 seconds; not walked through a real round's end.

## Run at the end
stylua on the changed files, selene 0 errors / 7 warnings, server boot 0 fails, screens boot iphone14 and pc1080 0 fails.
