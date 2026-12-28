# The gunsmith

A workbench where you change your guns: other sights, muzzles, grips, magazines, stocks and insides, paint, a charm, and a
name of your own. It opens from the main menu, from the shop and from INVENTORY, and there is one in every map for the quiet
breaks of Classic and Campaign. What you put on a gun is on it everywhere: in your hands, in your friends' eyes, on the floor.

## For the owner: bringing the files in

The gunsmith works without them: the bench, the parts and the charms are then built out of simple blocks, and a painted gun
is one plain color. The files make it what the pictures show. **Six files, each once:**

| file in `models/` | what is in it |
|---|---|
| `Gunsmith-1.glb` | the workbench with everything on it, the 20 parts, the 8 charms, a painted sample of every paint: 76 pieces |
| `Paint-1.glb` | the paint for 16 guns. It looks like a wall of small colored squares |
| `Paint-2.glb` | the paint for the other 15 |
| `Gold-1.glb` | the gold for all 31. Whoever has the other three already needs only this one |
| `Paint-3.glb` | the six paints of THE LONG NIGHT for all 31: RAIN, STATIC, CRACKED, LATE EDITION, CANDLE WAX and STREET LAMPS. Whoever has the other four already needs only this one |
| `Paint-4.glb` | the paint, the gold and the six paints of THE LONG NIGHT for the five guns of `Guns-6.glb` ([where the guns come from](WEAPON_MODELS.md#the-guns-out-of-blender)). Not needed without that file |

1. In Studio, with the place open and not playing: **Import 3D** (on the Home tab, or under File), and pick the file out of
   `~/Documents/mygame/models`.
2. Leave every setting as it is, and press **Import**. The first two paint files hold about 110 pictures each and `Paint-3.glb`
   more than twice as many, so give them a few minutes. Roblox looks at every picture before others can see it, so some paint may
   be missing for a while in a published game.
3. A model with the file's name stands in the **Workspace** now. Drag it into **ReplicatedStorage → Assets** (beside your guns
   in **Weapons** is fine too), and save the place.

Then press Play and look at the server's Output. It says one line for each: `the gunsmith's workbench ...`,
`the coats of paint are in: 160 coats for 31 guns. The gold is in, for 31 guns.`,
`the 6 paints of THE LONG NIGHT are in, for 31 guns.` and, with `Guns-6.glb` and `Paint-4.glb` in,
`the paint and the gold of the new guns are in, for 5 of them.` Do not rename or join the pieces. If a line says that something came without
its pictures, delete it and import the file again. If it says that some guns are painted plain, one of the first two paint files is
missing. If it says that the gold is not in, golden guns are plain metal until `Gold-1.glb` is there. If it says that the paints of
THE LONG NIGHT wear older patterns, `Paint-3.glb` is not there: RAIN is a gray-blue tiger then, for example. Nothing is broken, and
whoever owns one of the six has the real pattern as soon as the file is in. If it says that some guns are painted in one plain color
until `Paint-4.glb` is imported, it is that one. A file that lies beside **Assets** and not in it is used
all the same. (Only for the workbench does the Output then say to move it.)

**One look nobody can take for you:** at the workbench, put the paint **WALLY NIGHT** on a gun. The Wallys on it have to be
**light** on a dark ground. If they are dark, the import has lost the clear places of the pictures; say so, and nothing else is broken.

And with `Paint-3.glb` in, put **LATE EDITION** on the M4A1: it has to be **dark print on light paper**. The rest of the six are then right as well.

**The bench in the maps needs nothing from you.** The game finds a place against a wall near the start by itself. To choose it
yourself, put one Part named exactly `Gunsmith Bench` into that map's own model (more under
[The bench inside a round](#the-bench-inside-a-round)).

**After you publish: restart all servers** (Creator Dashboard > the game > Configurations > Server management > Restart Servers).
A server that still runs an older version has no workbench, and what is killed there teaches no gun. Nobody loses what they bought: the
game keeps a second copy of it. The same goes for a way back to an older version: the bench is gone while that one runs, and
everything on it is there again with the next.

## What there is, and what it costs

Parts cost **Dollars** and are bought once for every gun that takes them. Paint and charms cost **Scrip** (◈), and are bought once
as well. **Everything takes both, first the level and then the price**: a level opens a thing and does not hand it over. Guns get levels
by being used, 1 to 20, and each gun needs the level for itself.

| place | part | Dollars | gun level | what it is good for |
|---|---|---|---|---|
| sight | RED DOT | $900 | 2 | A dot you find at once. |
| sight | HOLO SIGHT | $1,500 | 5 | A wide window and a steady ring. |
| sight | 3X PRISM | $2,200 | 8 | Brings them closer. |
| sight | LONG SCOPE | $2,800 | 12 | For the ones at the end of the street. |
| muzzle | FLASH HIDER | $500 | 2 | You still see after the shot. |
| muzzle | COMPENSATOR | $1,200 | 4 | Holds the muzzle down. |
| muzzle | SUPPRESSOR | $2,400 | 7 | The horde hears less of you. |
| muzzle | TIGHT CHOKE | $900 | 3 | Keeps the shot together. |
| grip | FRONT GRIP | $700 | 3 | Something to hold on to. |
| grip | ANGLED GRIP | $1,000 | 5 | Up to your eye faster. |
| grip | LASER | $1,400 | 6 | Shoot from the hip and hit. |
| grip | GUN LIGHT | $1,600 | 9 | Your flashlight reaches further. |
| magazine | LONG MAGAZINE | $1,800 | 6 | A quarter more rounds. |
| magazine | PULL LOOP | $1,300 | 4 | Out and in, fast. |
| magazine | SHELL HOLDER | $1,100 | 4 | Shells right at your hand. |
| stock | RUBBER PAD | $500 | 3 | It kicks softer. |
| stock | CHEEK REST | $900 | 6 | A still eye behind the sight. |
| action | LIGHT TRIGGER | $1,500 | 8 | Lighter to pull, steadier to hold. |
| action | HEAVY SPRING | $1,200 | 7 | Slower, and straighter. |
| action | LIGHT BOLT | $2,000 | 10 | Faster, and it shakes. |

| paint | Scrip | gun level | |
|---|---|---|---|
| BONE | ◈ 20 | 1 | one color |
| SAND | ◈ 40 | 1 | one color |
| MOSS | ◈ 40 | 1 | one color |
| RUST | ◈ 60 | 2 | one color |
| NIGHT | ◈ 60 | 2 | one color |
| BRICK | ◈ 60 | 3 | one color |
| ICE | ◈ 80 | 4 | one color |
| AMBER | ◈ 100 | 5 | one color |
| WOODLAND | ◈ 120 | 4 | camouflage |
| DESERT | ◈ 120 | 4 | camouflage |
| SNOWFALL | ◈ 140 | 6 | camouflage |
| WALLY PRINT | ◈ 200 | 7 | Wallys all over |
| NIGHT SHIFT | ◈ 160 | 8 | camouflage |
| GHOST | ◈ 180 | 9 | stripes |
| TIGER | ◈ 160 | 10 | stripes |
| WALLY NIGHT | ◈ 240 | 11 | Wallys all over |
| TOXIC | ◈ 220 | 12 | stripes |
| GOLD | ◈ 350 | 20 | polished gold, with what it mirrors in the picture (`Gold-1.glb`): Roblox's own metal had nothing to mirror and came out flat |

| charm | Scrip | gun level |
|---|---|---|
| LUCKY ROUND | ◈ 60 | 2 |
| DOG TAGS | ◈ 40 | 3 |
| DICE | ◈ 80 | 3 |
| RUBBER DUCK | ◈ 100 | 4 |
| LITTLE WALLY | ◈ 80 | 5 |
| LIGHT BULB | ◈ 140 | 6 |
| ROCKET WALLY | ◈ 200 | 10 |
| GOLD WALLY | ◈ 250 | 15 |

**Eight more belong to THE LONG NIGHT** and lie under its lamps (docs/SEASON.md): MATCHBOX, CANDLE, CASSETTE, LITTLE FLASHLIGHT,
OLD KEY, LITTLE TV, STREET LAMP and SLEEPY WALLY. They are built out of blocks (`Util/PartBlocks`), so no file has to be imported
for them. CANDLE, LITTLE FLASHLIGHT, LITTLE TV and STREET LAMP glow. They do not hang on the board of the bench, which has nails
for those that are sold there. While the season runs PAINT has four pages and CHARMS one more; what lies on the street says
LAMP and its number there, and the big button is THE STREET. In a round it only says the lamp. Nothing of it is ever "opened at
level 20": `GunsmithConfig.openedAt` and `nextFor` leave the rows with `season` out.

A new charm out of blocks stays within 0.14 to either side, 0.125 to the front and back and 0.42 down, with its largest block at
the cord: the seats on the guns were measured for that.

A name can be given from level 1 on, so a brand new gun can have one, 14 letters at most. It is Roblox's filter that decides what
others see.

The prices, levels and numbers are all in `src/shared/Config/GunsmithConfig.lua`. After a change, `python3 -I scripts/economy.py --check`
and `python3 -I scripts/weapon_balance.py --check` say whether the game still adds up. `python3 -I scripts/imports.py` says whether the
files in `models/` are the ones the game knows: the same pieces in the same places, and a coat of paint for every gun. All three are
part of `scripts/check.sh`.

---

## The bench on the screen

**What it is.** You sit down at a workbench. Your gun lies on the mat in pieces, strips of tape name its places, a drawer slides out with the real parts in it, and one big button always says the next thing. It is a real 3D bench seen by the game's own camera, with the words lying on the glass in front of it.

**Ways in.** GUNSMITH in the main menu (after INVENTORY), the GUNSMITH button on a gun you own in the shop, the same button in INVENTORY for the gun in the window of LOADOUT and for paint and charms in COSMETICS, and the bench inside a round (the server says when: `SmithBench`). Getting up goes back to where you came from. Except for the bench in a round, it opens only from the menu: not while a round runs with you in it, and not while a map vote waits.

**What you can do there**
| tape | what happens |
|---|---|
| SIGHT, MUZZLE, GRIP, MAGAZINE, STOCK, ACTION | the drawer with the parts for that place. Tap one and it flies onto the gun to look at: trying is free, for any part. The clipboard shows what gets better (orange, arrow up) and worse (dark, arrow down). BUY pays with Dollars and screws it on in the same press. The button then says IT IS YOURS for half a second before it says TAKE IT OFF, so a double press does not take off what it paid for. Whoever is got up by the wave, or has gone on to another gun or drawer before the answer comes, has the part on the gun it was bought for all the same |
| PAINT | six cans a page. The can sprays the gun from the muzzle to the butt. Scrip |
| CHARMS | four a page. Scrip |
| NAME | a strip of red tape to type on. From level 1 on. Roblox filters it. On a phone or tablet the same tap brings up the keys, and the big button TYPE A NAME brings them back. A strip that cannot be typed on says why |
| LOOK AT IT | the gun whole, held up; drag or push the right stick to turn it |
| the gun's name at the top | the board: a canvas comes down over the tools, and in front of it hangs every gun you own. One you do not own is painted on the canvas in its own shape, flat and dark |

**So that it pays as well as costs.** For paint and charms the clipboard turns into REACH IT, THEN BUY IT: the six looks a gun is known by on its way up (`GunsmithConfig.Marks`), how near the level of the next one is, and once that is there how much of its price is in the purse (`◈ 60 OF 160`, then `BUY ◈ 160`, then `YOURS`). A tag in the drawer says both as long as the level is missing (`LEVEL 10 · ◈ 160`; the tag of a can on a phone may have room for the level only), and so does the line under the big button. What was bought for one gun and is still too early for this one says `YOURS · LEVEL 10`. A thing that is not paid for yet has a pencil bar on its tag as full as the purse is (`82 OF 120`). Every level a gun has is a cartridge in the block; the new ones drop in when the gun lies there again, and what they opened has a NEW flag until its drawer was open. The menu's GUNSMITH has the same flag.

**Keys.** 1 to 6 the places, arrows and ENTER along what can be pressed, Q and E another gun (or page), R look at it, BACKSPACE back. In NAME the tape is in that list too: ENTER, or A on a controller, types. Under a finger the first press on NAME brings the keys, and pressing it twice does not take them away. Controller: A, B back, LB and RB another gun (or page), X the big button, Y look at it, right stick turns. While a friend's invitation hangs over the bench X and Y are its JOIN and NOT NOW, and nothing else.

**What closes it.** A round that starts for you, a map vote, a teleport, a film. In a round also: going down, being carried 8 studs away, or the server saying so. What was only tried is gone, what was fitted is sent first.

### For the next programmer
| file | what |
|---|---|
| `UI/GunsmithController` | where one is (`state.at`), what a press means, what is offered (`offer`: every sentence about money and levels), and the one way out (`finish`) |
| `UI/Gunsmith/Scene` | the 3D: `OnMat` the gun, `Drawer`, `Light`, `View` the camera, `Pieces` copies of the models |
| `UI/Gunsmith/Glass` | the 2D: `Paper` tape and tags, `Clipboard`, `Sheet` numbers to rows, `Target` the holes, `Board` which guns |
| `UI/Gunsmith/Hold` | what is taken from the rest of the client and given back in reverse |
| `UI/Gunsmith/Keys` | keyboard ring, order for a controller |
| `UI/Gunsmith/Ahead` | fetches the pictures of the bench while the menu is up, and the coats of the gun while the paint drawer is open. PreloadAsync does nothing for a SurfaceAppearance, so small pieces that wear them are drawn where nobody sees them |
| `Shared/Util/BenchBlocks` | every piece of the bench out of Parts, for a place without the file |

- **The lamp is the sun.** Only the sun draws a sharp shadow in this place, so its hour and latitude are set so that it stands where the lamp hangs (`Light`). It asks `Lighting:GetSunDirection()` which way the engine leans the sun. The board and a gun held up are lit from the front.
- **The camera is worked out**, not tuned: a station in `View` says what has to be seen, `Glass.free` which part of the glass is free. A new screen size needs no numbers.
- **Tapes push one another apart** (`Glass.follow`). To move one, change `LIKES`.
- **Nothing of the shelf, nothing of the block.** A gun is as large as its length says, but never deeper than the mat has room for (`OnMat`, DEEP). A pair lies one behind the other.
- **The search for players** (QUICK MATCH) shrinks to the clock's place while the bench is open. On a phone it is out of sight while the lobby's clock itself runs there; the search goes on.
- **The cards beside the cans** are `GS_Card_<paint id>` when they were imported, else built out of parts (`Drawer`, sample).
- Out of blocks (no Gunsmith-1.glb) a phone or tablet leaves out what is too thin to see (614 parts become 405 on an iPad), and thin parts throw no shadow anywhere.
- Under 620 reference pixels of height it is a phone: smaller sheet, the target behind it, one tape on the gun while a drawer is open.
- Everything is destroyed when one gets up. Nothing is created per frame.

**The bench has music of its own** (`AudioConfig.Music.Gunsmith`, the owner's; `Audio/MusicController`, `atTheBench`). From the menu it is all there is, whatever round runs meanwhile. At the workbench inside a round it takes the place of the quiet bed only: the pulse before a wave, the drums and a boss go first. MUSIC in the settings turns it, and at nothing the bed stays. If Roblox does not give the recording out, the bench has the bed.

**Recordings that would do it good** (until then sounds the game has stand in): a spray can's ball rattling, a brass cartridge into a wooden hole, a gun part set down on rubber. The can, the wrench, the drawers and the keys of the label maker are recordings of the owner's.

---

## Two kinds of money, and how a gun gets on

- **Parts cost Dollars.** 20 of them, $27,400 in all, about ten and a half won rounds. A part is bought once and fits
  every gun that takes it.
- **Paint and charms cost Scrip, all of them.** 26, 3,300 in all, about what the pass costs. Until alpha 76 six of them came with
  a level for nothing; whoever had one of those on a gun when that changed keeps it (`migrateSmith`, `terms`).
- **How long that takes.** Somebody who plays one or two rounds a day, wins half of them and does two of the three dailies has about
  500 Scrip after the first day, enough for the whole shelf or the whole pass after ten, and for both after about three weeks.
- **Each gun has a level of its own, 1 to 20**, and needs the level for whatever goes on it. It learns by being used:
  10 for a zombie (5 more for the head), 40 for a special, 150 for a boss, 40 for a rival in EVERY MAN FOR THEMSELVES,
  60 for a wave lived through (to the gun that killed most in it), 25 for getting a friend out of trouble (to the first
  gun one carries, once in 45 seconds for the same friend). A gun off the floor learns as well.
- **Every level pays at once**, in the fight it was reached in: 10 Scrip, and 50 at 5, 10, 15 and 20. Six looks are what a gun
  is known by: BONE 1, DOG TAGS 3, LITTLE WALLY 5, TIGER 10, GOLD WALLY 15, GOLD 20. By the time a gun opens one of those it has
  paid about what that costs, so whoever saves for it has it on the spot.
- A gun that was used before there was a bench starts with 10 for every kill it has in the save, and gets the Scrip of
  those levels, once.
- A first won round takes the gun one plays with to about level 8 and pays about 335 Scrip, the player's own levels
  counted in. The cheapest camo is 120. (`python3 -I scripts/economy.py` works it out and fails when it drifts.)

A level is said in the card at the top left, the same way an order or a mark is: `M4A1 · LEVEL 5 · +50 ◈`, then
`LITTLE WALLY OPENS · ◈ 80`, then `HOLO SIGHT AND 2 MORE OPEN`, three seconds each, one after the other, never over a wave's
card and never over an open panel. Whoever has the card switched off sees it at the bench.

## For the next programmer

| file | what it does |
|---|---|
| `src/shared/Config/GunsmithConfig.lua` | everything there is, with prices, levels and numbers |
| `src/shared/Util/GunBuild.lua` | a build as one line (`"M4A1\|Sight=Holo;Paint=Rust"`), and what it makes of the gun's numbers, for both sides |
| `src/shared/Util/GunName.lua` | which letters a name may have |
| `src/server/Economy/GunsmithService.lua` | buying, putting on, naming, levels |
| `src/server/Economy/ProfileService.lua` | the save: the field `smith`. The only file that writes it |
| `src/server/Survivors/InventoryService.lua` | the gun in the hands: each slot holds its build, its name and the finished numbers |
| `src/client/UI/SmithStore.lua` | this client's copy of all of it |

**One table for one gun.** A slot holds the finished definition (`entry.definition`), made when the gun is given or its build
changes. Ask `InventoryService:getActiveWeapon` or `getDefinition`, on the client `WeaponController:getDefinition()`, and never
`WeaponConfig.get(id)` for a gun somebody holds: that is the factory's. For another player's gun:
`GunBuild.definition(id, GunBuild.of(player, id))`.

**The build is written before the id** (`FL_PrimaryBuild`, `FL_PrimaryTag`, then `FL_PrimaryId`). A plain gun has the line `"M4A1|"`,
an empty slot `""`. A line that begins with another gun's name is not this gun's: wait for the next change.

**Where a change goes.** Into the profile at once. Into the hands outside a running round (the kit is handed out again), or
in a round while they stand at the bench. Sitting down there puts what the profile has onto the guns in the hands, so that the mat and the
hands never differ: a plain gun off the floor, of a kind they own, becomes theirs. In the middle of a wave it waits for the next body. No change ever makes a round of
ammunition: a longer magazine holds what was in the short one, and what a shorter one cannot hold goes back to the spare ones.

**In EVERY MAN FOR THEMSELVES** a hit is worth what the plain gun's is; only rate, reach and handling come from the build.
See `docs/WEAPON_BALANCE.md`, "With parts on them".

**The save** (`smith = { owned = { [id] = true }, guns = { [weaponId] = { xp, parts, paint, charm, name } }, terms }`) is read for shape only.
Whether something is owned and the gun far enough is asked every time a gun is handed out, so a changed price list takes nothing
away for good. The level is never saved: it comes out of `xp`. The name is saved as typed and shown only as Roblox's filter gives it
back, asked again after every load; when the filter does not answer, once a minute until it does (ten times at most).

**A server on an older build deletes `smith` when it saves somebody.** So there is a second copy, in the same store under the key
`smith_<userId>`: `{ at, smith }`, written after every save that changed something. A profile that comes back without `smith` is given
that one, and nothing is paid again. What is lost by going to an old server is only what was done at the bench since the last save, and
the levels of what was killed there. Restart the servers after the publish all the same. Whoever deletes a player's data on request has
to delete both keys.

**What a build does not know at the bench it carries along**: a part, paint or charm in `owned` that is not in GunsmithConfig, and a gun
that is not on the bench (`profile.smithLater`), are saved as they came. So a server that still runs alpha 75 does not throw away what a
later version sold. A part of a later version that is on a known gun comes off it there and has to be put on again.

**Alpha 76 takes six things out of `owned`**: BONE, DOG TAGS, LITTLE WALLY, TIGER, GOLD WALLY and GOLD had no price there, so nobody
could own them. So each of them that is owned is saved twice, once as `Tiger` and once as `BoughtTiger` (`ONCE_FREE` in
ProfileService). Alpha 76 does not know the second name and carries it along, and a load here takes either, so what was paid for is
still there after a visit to an old server. The second names are only in the save. No screen and no gun ever sees them.

**`terms`** says that a save has been asked once what was on its guns when the six got a price. Alpha 76 leaves it out, so after a
visit there it is asked again, and what somebody put on a gun there for nothing becomes theirs as well. That ends when no server of
alpha 76 is left: one more reason to restart them all.

**One new name a minute from each player**, on the server (`NAME_EVERY` in GunsmithService). That is Roblox's rule for any text others
can read, not ours: with less, players chat with their guns, and Roblox switches the text of the whole game off for a day. Do not shorten
it. Whoever is too early is told A NEW NAME IN 42 SECONDS; taking a name off is free.

**Trying it out** (Studio, Test tab, Current: Server, command bar): `workspace:SetAttribute("FL_DebugTest", "Smith")` puts every gun at level 20
and gives $60,000 and 5,000 Scrip; `"Smith:off"` puts back what was there. The whole profile is put aside meanwhile, so nothing is saved:
not the bench, not the shop, not the pass, no login, no code and no round played with it on. The owner of the game has
every part at the bench without buying it, and with the switch on they have to buy those as well. Paint and charms the owner always buys, like
everybody else.

**Checks.** `scripts/weapon_balance.py` holds all 34,081 piles of parts to the rules of the guns, and refuses a part that costs nothing.
`scripts/economy.py` holds what the bench costs against a won round and against the pass.

---

## Parts on the guns

**For the owner.** Every part of the workbench sits on every gun that takes it, in the hands, on your friends, on the floor and on the bench. If `Gunsmith-1.glb` is not imported yet, the parts are built out of simple blocks: same places, same sizes, only plainer. If a part looks wrong on one gun, say which gun and which part: it is one number to change.

Three files do it:

- `src/shared/Config/GunSeats.lua`: where each part sits on each gun. It is written by a script (`models/source/seats/make_seats.py`), which measures the guns' meshes: how high a rail is, where a magazine ends, where the stock is flat. What a script cannot know (how far forward a sight stands, what the laser hangs on) is in its table `HAND` and was judged by looking at every gun with every part. Change it there and run it again; a small change can be made in the Lua file by hand as well.
- `src/shared/Util/GunParts.lua`: `fit(model, weaponId, line, name)` puts a build on a gun. It is called right after a gun was cloned, before anything measures it.
- `src/shared/Util/PartBlocks.lua`: every part and charm out of 3 to 16 blocks, for a place without the file.

**What `fit` does, in this order**

1. What is in the way becomes invisible: the old sight, the old muzzle, a front grip. It is never destroyed, because the reloads and the hands look for a gun's pieces by name. The small lights that sit in a hidden sight go dark with it.
2. The part goes to its place. Where a gun has no rail, a piece of rail goes under it (AK, UMP, shotguns), and round fore-ends (M4A1, M16A4) get a ring. A sleeve on a magazine, a pad on a stock are stretched to fit. What sits on a slide, a lid or a magazine moves along with it.
3. Three points of the gun move: `Sight` to the line through the glass, `Muzzle` to the new front (flash and tracer come from there), `Support` to a front grip (the left hand goes there). A fitted magazine puts a point `Foot` where its new end is: the hand that brings a new one holds it there.
4. The charm is hung up (it takes the place of one the gun came with), the name goes on as a strip of red tape, and at last the paint.

**Rules for whoever changes something**

- Every added part has the attribute `FL_Smith` with its place in it. Whoever measures a gun leaves those out, or a pistol gets smaller by its suppressor.
- No added part gets `FL_Piece` but the charm: that attribute decides how a gun reloads.
- A plain gun is not touched at all: the test compares it with a gun that never saw the bench, to the last number.
- The dot in a sight stands 0.28 studs over the rail. That is what clears the front posts that cannot come off (M16A4, M249, M60E4); on the M4A1, whose post is the highest, a piece of rail lifts the sight a little more. A lower sight would hide its dot behind the post.
- A red dot on a pistol rides on the slide and runs back with every shot, as a real one does.
- On pistols the suppressor and the compensator are smaller (0.7 on the M9, 0.85 on the Glock and the M1911A1), or they would hide the gun's own sights.
- Charms look back at the player. They hang high and well forward, on a hook: lower down a charm is in the player's own left sleeve, farther back in the right hand. On the machine guns, the UMP-45 and the DAO-12 they hang at the rear, because a box, a hand or a drum is in the way farther forward. How large each is: table `HUNG`. The Sawn-Off has only a small place, so its charm is small.
- No charm hangs before the name (on the Sawn-Off it touches a corner of it), neither at the hip nor on the bench. Whoever moves one looks at that gun in first person with every charm: none may be in an arm or over the name.
- On the M16 family, the HK rifles, the MK11, the Mk 18s and the Vector the cheek rest is lower, shorter and a little narrower than on the others (`LOW` in make_seats.py): there the eye is right over it, and the full one hid the ground in front of the target. Aimed, a cheek rest may hide at most half a hundredth more of the lower half of the picture than the plain stock does.
- The laser and the light of the UMP-45 sit on the bare barrel in front of the left hand, with a ring.

**Writing it again:** `models/source/seats/make_seats.py` (its README says how). Look at every gun you touched, at the hip and aimed: numbers do not see a sight that floats.

**On the floor** what a part took off is really gone, and not only invisible: an M249 with a front grip was held up by legs nobody saw. The two of a pair lie beside each other.

---

## A gun with parts on it, wherever it is seen or heard

What somebody made at the workbench is on their gun everywhere: in their own hands, in the hands they see it in, on the floor when it was put down, on the hotbar and in the loadout. The shop shows the gun as it is sold.

**One function puts it all on.** `Util/GunParts.fit(model, weaponId, line, name)` gets a fresh copy of the gun before anything of it is measured. Everything after that takes the gun as it is: a sight moves the point that is held to the eye, a suppressor the point the shot leaves from, a front grip the point the left hand goes to. So no file knows what a single part does.

| where | file | what is special |
|---|---|---|
| own hands | `Weapon/ViewmodelController`, `Guns/Fitted` | built again only when the line changes; another name alone changes the plate and nothing else |
| on others | `Survivors/CarryVisualService` | reads the attributes `PrimaryBuild`, `PrimaryTag` ... of the player; the draw animation is not played for a changed part |
| on the floor | `PlaceholderFactory:buildPickup` | built for that one time, never kept; lies with its name and its charm up; the two of a pair lie side by side |
| hotbar | `UI/ItemIcon` | one finished copy as sold and one as built for each gun |
| loadout | `UI/WeaponPreview` | goes on turning when a part changes |

**A gun is measured without what was put on it** (`ModelFacing.ownBox`, `ModelFacing.isOwn`). A pistol is drawn as long as its class is; with a suppressor counted in, it came out a third smaller for having one.

### Aiming
- With a red dot, a holo sight or a prism the four lines of the crosshair go away on the way up, and the sight's own mark is drawn in their place (`UI/SightMark`): a dot, a ring with a dot, a dot with three lines. It stands where the next shot goes. The dot modeled in the glass would not: a kick moves the picture further than it moves the shot. That one is dark while you aim and glows for everybody else.
- The mark is red. Somebody who has chosen a crosshair color in SETTINGS has it in the sight too.
- A sight is seen larger the more it zooms, and the gun is never nearer to the eye than without one: nearer, the edge of the picture would cut its stock open (`Held.toTheGlass`).
- The long scope opens the picture the M24 has.

### The laser
A thin faint line and a small dot, on your own screen where the next shot goes. It is off while you load, run, turn the gun over or look through a sight, and it is not there when you are down. Other players see it from the gun of whoever has it, five studs of line and the dot. It is never drawn when it points at your own eyes. Nothing is sent for it.

### The gun light
The flashlight is up to 30 % brighter and reaches 30 % farther (75 studs and not 58) where there is room for it. It is one light and not two. In front of a wall, and on anything white, it is the light everybody has. Friends see the light come out of the lamp under the barrel, just as far.

### While somebody heals
Their gun is out of sight for the others, and with it the name on it and its laser.

### The suppressor
The same recording, shorter, much softer, a little deeper and with everything sharp filtered out (`Util/ShotSound`, `Audio/Dull`). No flash for you or for others. FLASH HIDER and COMPENSATOR make the flash others see smaller and larger as well. The numbers are at the top of `ShotSound`.

### When something is missing
Without the model files the parts are built out of blocks. A gun that is not one of this game's own models takes no parts and shows none. If a part cannot be put on, the gun comes up without it and Studio's Output says which.

### For whoever adds something
- A part that is put on a gun carries the attribute `FL_Smith` (its place). Do not measure a gun with it, do not let a ray hit it.
- What sits on a piece that moves says so with `FL_On`, and goes, comes and hides with that piece (`Rig.show`).
- `ViewmodelController` has no room for another local at the top of the file. New things go into `Guns/`.

---

## The bench inside a round

**For the owner.** In Classic and Campaign one workbench stands on every map. It is open while it is quiet: before
wave 1 and in the breathers. Its lamp says so: lit and warm, it can be used; out, a wave is running, and the prompt says
WAIT FOR A QUIET MOMENT. Walk up to it, press the use key once, and the bench is on your screen. Everybody can use it at
the same time, each with a screen of their own. Six seconds before the wave you are told, three seconds before it you are
back on your feet with the gun in your hands. A hit, a grab, or being pushed away gets you up as well. In Versus and
EVERY MAN FOR THEMSELVES there is none.

**You do not have to place anything.** The game finds the place itself: against a wall, near the start, where the team
can see it, never in a doorway, never on a spawn, an item, a crate or a puzzle. On a field with no wall it stands free,
with its own tool wall at its back. The same map gets the same place every time. The Output says where:
`[GunBench] Zombieville: in Classic and Campaign the workbench stands against a wall at (25, 1, -101), 29 studs on foot
from the start.`

**To choose the place yourself:** put ONE Part named exactly `Gunsmith Bench` into that map's own model (in
`ServerStorage.Maps`, for example `ServerStorage.Maps.Zombieville.Gunsmith Bench`; a folder inside the map is fine too).

- The bench stands on the floor under the part.
- You work at it from the side the part's **front face** looks to. A Decal on the Front face shows you which side it is.
- Leave it about 12 studs of width and 10 of depth (the bench and the person in front of it). Pushed against a wall, or a
  little into it, is fine: the bench comes out of the wall by itself.
- One a map. If there are several, the one nearest to the start is used.
- The part is taken out when the round's copy of the map is made, so it may look any way you like.

The Output also says so when a part does not count (a folder with that name, or `Gunsmith Bench1`: it has to be ONE part with
exactly that name), when the ceiling is lower than the bench's tool wall (8 studs), and when nobody can walk there from the
start. In the last two cases the bench stands there all the same: it is your place.

If the bench cannot stand there (no floor under the part within 24 studs, or it is inside something solid), the Output
says so in one line and the game looks for a place itself.

**For the next programmer**

| file | what it does |
|---|---|
| `src/server/Round/GunBench.lua` | the service: when there is a bench, open and shut, who is at it, getting everybody up |
| `src/server/Level/BenchSpot.lua` | where it goes: the author's part, or the search. Its header has the rules |
| `src/server/Assets/GunBenchModel.lua` | how it looks: the same `GS_` pieces as the bench on the screen, at 0.72 of their size, the legs stretched so that the top is at three studs |
| `src/shared/Util/BenchRoom.lua` | how near something is to it, for the prompt, the turret's preview and the bullet holes |
| `MapConfig.GunBench` | the part's name, the distances, from how far off it can be used |

- **Two lives.** The place belongs to the map: found once when it is loaded, 2 ms a frame, and kept for every round on it.
  The bench belongs to the round: built in `LevelService:placeSurvivors`, before Wally, the light towers and the items
  are put down, and gone at `roundEnded`. It is not in the map's model, so nothing that counts, breaks, paints or bleeds on
  a map's parts ever meets it.
- **No visible piece of it is solid.** One unseen part named `Wall` is the body, up to the top. A second one, in the
  collision group `Shattered`, is a little higher and only the horde's rays meet it: a zombie asks from three studs up
  whether it can walk straight at somebody, and would press against the bench.
- **The meshes have no back and no underside**, because on the screen nobody gets there. In the world somebody walks round
  a bench that stands free, looks at one through a window, or lies on the floor before it, so `reverse` in `GunBenchModel`
  puts plain planks where faces are missing. A piece added to `PIECES` that can be seen from behind needs one too. With the
  meshes the bench is 20 parts (23 when it stands free), out of blocks about a hundred.
- **Whoever puts something on a floor asks `GunBench:isNear(point, clear)`** first. Those who do: `Campaign/Sites` (light
  towers, and the open ground for flares and drops), `Campaign/TowerPuzzleSpots`, `Events/OpenGround`, `WallyService`,
  `ItemPlacer`, `Abilities/Turret`. Supply drops see it by its tag (`Events/Support`). A question that comes while the
  search is still running brings it to its end at once.
- **`GunBench:isAt(player)`** is true while they sit there, it is quiet, they stand on their feet and are no more than 8
  studs away, and for a second and a half after the clock got them up, for the last part they had chosen.
- **Never through a wall.** The bench is as near to somebody behind its wall as to somebody before it. `BenchRoom.isOpenTo` asks
  for a free line, for the prompt and in `GunBench:use`.
- **What the search asks since the checks of alpha 75:** no doorway in the wall round the corner that its body would close
  (`shutsADoor`); in the open, floor to walk on past one end (`testFree`) and nothing cut off by it (`cutsOff`, a second walk with the
  bench in the way); a plate swept through its box for thin tall trunks and posts (`emptyBox`). A wall of loose or breakable
  things gets the posts of a free bench from the start. On a few narrow maps there is now no bench where there was a bad one; the
  Output says why, and the author's part always wins.
- A prompt with `state.verb` in `ONLY_WORDS` (`PromptController`) has no key and is no target: WAIT FOR A QUIET MOMENT.
- The search leaves nothing to chance. To see why a place was not taken, look at the numbers under "what each thing costs"
  and `REFUSED` in `BenchSpot`; the Output line counts them when no wall would do.
