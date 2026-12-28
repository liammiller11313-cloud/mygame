# Menu part of alpha 80b: what belongs in the documents

## docs/ARCHITECTURE.md

**The menu's pages (new, near `UI/WayBack`)**
- `UI/Later.lua` (a helper, not registered): a page is built when somebody reaches for it. `Later.on(name, build)`
  gives back `furnish`, which builds once; the screen calls it first thing in `open` (and `come`, `ask`, `spot`), so
  everything is there in the frame it is opened in. `Later.ready(name)` builds it a little sooner: the menu's row
  calls it when a mouse, a thumb or a controller reaches the word.
- Used by CareerController, InventoryController, SeasonController, GunsmithController and DifficultyPage. Each still makes
  its ScreenGui in `init`, because which screen is in front, and what WayBack closes first, goes by that order.
  DifficultyPage builds itself 1.5 s after the vote for the map starts, long before it can come up.
- Switch: `Enabled` in Later.lua. The menu alone: iPhone 14 9,094 -> 5,518 instances, computer 9,151 -> 5,567.
- `Gunsmith/Glass`: `Glass.screen(trove)` makes the ScreenGui, `Glass.new(gui, trove, on)` what is in it.

**PassController**
- Asks Roblox once, as the game starts, what each pass costs and whether it is for sale, and keeps it.
  `priceText(id)`, `isOffered(id)` (for sale, or theirs). Nothing waits for it. A call that fails is made again after
  5 and after 30 seconds, then no more. Until there is an answer the price is `PassConfig`'s and the pass is for sale.
- A pass that is off sale is not on the shop's wall and its guns are not in the loadout's list, except for whoever owns it.
  With no pass to show there is no PASSES tab. When that is heard while the shop is open, whoever is at the guns keeps
  the gun they are looking at; only the tab goes (tests/rig/scenes/fix_menu_offsale.luau). Switch: `PassController.AskRoblox`.
- So `robux` in PassConfig is only what is shown when Roblox does not answer. A new pass can go in while it is off sale.

**Matchmaking**
- FIND SERVERS reads up to `MM.ListPages` pages of 100 (5; 0 is one page of 24, as before), sorts all of it with
  `QuickSearch.sooner` and shows the best `MM.ListShown` (24). The code of a listed row is looked for in the same pages.
- The lobby's mode: who has said nothing is no vote (`MM.SilenceCounts = false`; true is as before, a vote for Classic).
  If nobody has decided, or what they picked cannot start with these people, it is Classic as before.

## docs/LOOK.md, "The flicker"
- Nothing in the menu changes brightness more than three times in any second: the bulb, the word LIGHT and the photograph
  on the sheet counted together (tests/rig/scenes/fix_menu_light.luau). A change is one way, on or off.
- The stutter is one drop of 0.06 to 0.16 s now, half of the time with a second one a good second later. It was up to
  nine changes in 0.4 s. THE STREET, INVENTORY and the shop have the same bulb and have it from there too.
- LIGHT's own dip is one drop without the buzz in it (`TitleFlicker.new(true)`). LIGHT, a stutter, a brown-out and the footfalls
  overhead are kept a second apart (`BulbFlicker.wait`, `MenuBackdrop:wait`), so the bulb no longer stutters in a brown-out.
- Lights on: a flick at 0.12, the bulb and LIGHT together at 0.55, LIGHT out at 1.21, LIGHT and the photograph on at 1.31.
- Lights out at zero: one dip and down, and no dip when something in the menu has flickered in the second before
  (`MenuBackdrop:powerDown`; tests/rig/scenes/fix_menu_lightsout.luau). The footfalls overhead: the two dips are a second apart.

## docs/UI_MOTION.md
- Line 61: "the title powers up with two flicks" is one flick now.

## tests/rig/README.md
- `shop=slow` and `shop=off` are in it already. New scenes: fix_menu_later (boot=0), fix_menu_light (hz=60, for=300),
  fix_menu_passes (alone, shop=fail, shop=slow, shop=off), fix_menu_offsale (boot=0, at=gun or at=pass),
  fix_menu_lightsout (hz=60; for= is how many countdowns). New scenarios: fix_menu_servers, fix_menu_silence, fix_menu_rpg.
- The rig's MemoryStore range now honors the sortKey of an exclusive bound, as Roblox does.

## Words
- RPG-7: "Four rockets. Kills a horde, and you. Hurts a Tank."

## scripts/campaign_postround.py
- It holds the line of the vote that counts silence word for word; the new line is in it.
