# LAMPLIGHTER and FOURTH OF JULY: two weapons out of a game pass each

`$N` = /tmp/claude-0/s/685061719814/scratchpad. Read only, never change: /home/user/mygame, `$N/c80/base`, `$N/b80`, `$N/a80/rel80a`.

The owner of the game sells two weapons as game passes and has picked how they look (28 December): "i like lamplight A and use the old fourth of july".
Both are special in how they LOOK and how they SHOOT, and no stronger than the guns everybody can have for in-game money. That is a promise to the players: nothing in this game is pay to win.

| id | on screen | pass | in short |
|---|---|---|---|
| `Lamplighter` | LAMPLIGHTER | 2133763900 | Primary. The old lamplighter's brass pole, cut down to a gun, with a street lantern hanging on its end. Tosses little flames that stick to walls and zombies and keep burning. New copper gas bottle = reload |
| `FourthOfJuly` | FOURTH OF JULY | 2134233526 (named FOURTH OF JULY ROCKET) | Secondary. A steel firework tube with one red rocket in it. It whistles away and bursts in a big firework, every shot in another color |

## The look (binding)

Pictures of what the owner picked, look at them first:
- LAMPLIGHTER: `$N/c80/look/lamplighter_hero.png` (the best one), `lamplighter_front.png`, `lamplighter_hands.png` (first person). The draft's sources are `a_pole.py` and `common.py` there: for the shapes and proportions, NOT to be used as they are (far too many triangles, another set of tools).
  Walnut stock with tally marks, a square block of old brass with a gauge, a wheel valve on top, a plate NORTH 4; the copper gas bottle with FULL on it under the block, in front of the trigger; forearm wound with cream cord, a small brass tag on a chain;
  the brass pole; a goose neck of black iron that rises from the pole and holds a real street lantern: green painted roof in two steps, brass corner knobs, glass on four sides in a green frame, a burner with a flame inside, a round brass mouth in the front pane where the flames come out.
- FOURTH OF JULY: the only picture that is left is the icon of its pass, `$N/c80/look/july_pass_icon_big.png` (and `july_pass_icon.png`, 150 x 150). It must be recognized as the same thing at once:
  a fat tube of bare steel with rolled rings, the mouth blued by heat; a red, white and blue band round the middle; the big red cone of ONE rocket standing out of the mouth; a brass star on a thin stem as front sight; an orange wooden front grip wound with red cord;
  a string of red firecrackers hanging from it; at the back a collar with leather strap, a bundle of small spare rockets and sticks strapped on, three painted balls (white, red, blue), ribbons. Home made on a porch with love, not an army's launcher.
  The icon stays the pass's icon, so the model follows the icon and not the other way round.
Realistic, used, full of small detail, as good as the best guns of this game (`models/source/guns`; pictures of the newest five: `$N/b80/guns/for_owner/`). Recognized at a glance at the size of a thumbnail.
No real maker's marks, names or logos: invented ones as on the other guns (NORTH 4, lot numbers). Teen rating. No flags as such, no red cross, no white cross on red.
At most 10,000 triangles each, the flying rocket and the flame counted; one set of 1024 pictures a gun. The kit's `check` without a fault.

## Pieces (the game moves them by these names)

- `Lamplighter`: `Body` (stock, block, gauge, cord, tag), `Barrel` (pole and goose neck), `Lantern` (roof, frame, burner; pivot = the ring it hangs on, it swings there), `Glass` (the four panes, a thing of its own because it is see-through), `Flame` (the drop of fire inside, round its own foot; the same drop flies and sticks), `Mag` (the copper bottle: comes off downward after two turns), `Valve` (the wheel on top, turns), `Trigger`.
- `FourthOfJuly`: `Body` (tube, band, collar, spare bundle, balls), `Mag` (the red rocket with its body and stick, pushed in from the FRONT; the same rocket flies), `Crackers` (the string of firecrackers, swings from its knot), `Trigger`.
Points as `fi.main` wants them: `Grip` = (0, 0, 0), `Muzzle` (Lamplighter: the brass mouth in the front pane; FourthOfJuly: the mouth of the tube), `Sight` (Lamplighter: one looks over the roof of the lantern, its top ring is the front sight; FourthOfJuly: over the tube at the star), `Support` (the left hand: the cord; the orange grip). Barrel to +Y in Blender, up +Z. In first person at the hip and aiming the crosshair and what is under it must stay free: neither lantern nor rocket may cover it.
Size: the Lamplighter about 4.3 studs long, the tube about 3.2; compare with a finished gun side by side.

## How they shoot (the numbers are where you start; the measuring decides)

**LAMPLIGHTER.** Class `Launcher`, slot Primary, held trigger, 150 a minute, 12 flames a bottle, 72 in reserve, 2.6 s for a new bottle.
- Every shot tosses ONE flame: it flies in a gentle arc (about 110 studs a second, half the usual weight), rolls and flickers on its way, lights what it passes.
- On a zombie: a little damage (about 14), it sets the zombie on fire by the same burning everything else uses (`InfectedService:ignite`), and the flame stays ON that limb until the fire is out or the body is gone.
- On a wall, a floor, a ceiling, a prop: it sticks there and burns for 8 seconds, licks, throws light on the place and goes out in the last second. A zombie that comes within 2.5 studs of it catches fire; after three it is used up. Through a broken window it flies on; from water it goes out with a hiss if the game knows water.
- Never hurts a friend and never its own player. In EVERY MAN FOR THEMSELVES the hit counts like another gun's of its strength, and a stuck flame burns a rival who walks into it as weakly as the fire of a molotov there.
- At most 14 burning flames a player and 30 in all; the oldest goes out first. At most 8 of them carry a real light on a player's screen (4 on a weak device): the nearest.
- Its lantern really burns while it is in the hand: a warm soft light round the player (about 14 studs, weaker than the flashlight), for teammates to see too. It dims a little with every flame that leaves, sinks to a blue bead when the bottle is empty and flares up with the new one.
- Not loud: half of a pistol for the horde's ears.

**FOURTH OF JULY.** Class `Launcher`, slot Secondary, one rocket, 10 in reserve, 2.6 s to push in the next.
- The rocket really flies (about 150 studs a second, flat), whistles, spins a little screw of sparks behind it and bursts on what it touches, or by itself in the open air after about 1.3 seconds: shot at the sky it is a real firework.
- The burst: a ball of colored stars, one after another red, white, blue, gold, and red-white-and-blue together, each of another shape (a round flower, a hanging willow, a ring with a star in it, crackling gold, three rings). Its color lights the street for a moment.
- The blast: about 130 in the middle, 15 studs, less toward the edge, by the same way every explosion goes (`ProjectileService:detonate` and `DamageService`), so windows, boards, friends and its own player are treated as with every other blast of this game.
- The spare rockets on its back are the ones that are left: with fewer than four in reserve one sees them go.

**Fair.** Measure both as the five new guns were measured (`$N/a80/att/guns/NOTES.md`, `tests/rig/scenarios/newguns_rules.luau`, docs/WEAPON_BALANCE.md): shots and seconds, reloads counted, for a Common, five Commons standing together, each special, a Tank; alone and with a whole reserve. Each of the two has to land between the middle and the upper third of the guns that are sold for in-game money, and be the best at NOTHING. If a number has to give way, take it from the damage, not from the look.

**The flare gun**, by the way: its own notes in `WeaponConfig` say "AND IT LIGHTS THE ROOM. The flare burns where it lands", and nothing in the game does it. Give its shot the same: a flare that stays and burns for 8 seconds where it lands and lights the place, with the damage and the burning it has now. No other change to it.

## Passes, shop, INVENTORY

- `PassConfig.Passes` gets both, ids as above (NOT swapped), with their weapon in `grantsWeapons`; `passOnly = true`, never on the floor, never in a quest, a tip, a random pick or a requisition, no Dollars price, no shop row outside PASSES.
- **Not imported = not there.** Both weapons come out of one file, `models/Guns-7.glb`. Until the owner has imported it neither the weapons nor their two passes exist for a player (`src/shared/Util/NewGuns.lua` is the one place that decides it for guns; the passes ask it). Nobody can buy a pass whose weapon is not there. Whoever owns the pass has the weapon as soon as it is.
- Both passes are OFF SALE today and the owner puts them on sale when told. 80b hides a pass that Roblox calls off sale, but shows one Roblox has not answered about yet. For these two: shown only once Roblox has said that they ARE for sale (or that the player owns them).
- The price is Roblox's (asked as 80b does it); no number of our own anywhere.
- Bought in the middle of a round or in the lobby: it is in the INVENTORY at once and can be put into a loadout, the same way as the Brickbattler's pack. The owner of the game has both without a pass (`GameConfig.Owners`).
- In the shop's PASSES and in INVENTORY each shows its real model turning, as the other weapons do, and says in one or two plain lines what it does. No promise that the game does not keep.
- `nativeTool` is NOT for these: they are ordinary weapons of this game (first person, carried by teammates, server decides every hit). Until now every pass weapon was a native Tool: look at every place that takes "from a pass" for "a Tool of its own" (`grep -rn "passOnly\|nativeTool\|forWeapon"`).
- Not at the gunsmith's bench (as the flare gun). They count for records, badges, kills and money like any other gun.
- A server of the older version between two visits (80a: `$N/a80/rel80a`; 80b: `$N/c80/base`) must lose nothing: neither the loadout's choice nor anything else in the profile.

## The new icon of the LAMPLIGHTER pass

The owner has asked for it by name (28 December): the picture on Roblox still shows an older design, a searchlight. The frame in the style of the two old icons is ready:
`python3 -I $N/c80/icon/icon.py <the weapon, 2048 x 2048, clear ground> <folder> glow=<x,y,r>` puts the weapon into the brass ring on the green ground (x and y from the middle, -0.5 to 0.5: where the flame is) and writes 1024, 512 and 150.
The lantern has to be large in it, so that one knows it at 150 x 150; the pole may run out over the ring, as the rocket does on the other icon.
When `$N/c80/for_owner/Lamplighter_pass_icon.png` is there already it was made from the finished model with this: make it again only if the model looks different since.

## Who writes what (two people work in one tree, `$N/a80/att/special/tree`)

**The server's and the lists' part ("game")**: everything in `src/server`, `src/shared`, `src/client/UI`, `scripts`, and the tests for them. **The eyes' and ears' part ("effects")**: `src/client/Effects`, `src/client/Weapon`, `src/client/init…` for the new modules, and scenes for them. Whoever needs something in the other's half writes it into `$N/a80/att/special/WISHES.md` and says there when a wish is fulfilled.

What passes between them (binding, so that both can begin at once):
- A flame, in the air or stuck, is ONE small server part (no light, no particles on it) with the tag `FL_LampFlame` (CollectionService), attributes `FL_FlameOn` (nil in the air, "wall" or "body" when stuck), `FL_FlameEnds` (`Workspace:GetServerTimeNow()` of its end), `FL_FlameKind` ("lamp" or "flare"). The client dresses it: the drop of fire, sparks, light.
- The rocket in the air is one server part with the tag `FL_FireworkRound`, attribute `FL_FireworkLook` (1 to 5).
- The burst is a new remote `FireworkBurst` `{ position: Vector3, normal: Vector3?, look: number, inAir: boolean }`, sent instead of the ordinary blast's flash (`_blastEffect`); damage, camera push and sound of the blast stay the server's.
- The kit's meshes are found like every imported gun's (`ReplicatedStorage.Assets`, `Assets/ImportedGuns`), `Lamplighter_Flame` and `FourthOfJuly_Mag` too; without them boxes of the right size are used in tests.
- Sounds: only what `AudioConfig` has already (gas hiss, sparks, the flare's shot, the RPG's launch and so on, higher or lower): no new ids. Give the places where a better recording would help their own names (`LampToss`, `LampStick`, `RocketWhistle`, `FireworkBurst`, `FireworkCrackle`), so that the owner can send recordings later and one line changes.
- Settings that calm effects down (flashes, shake, gore, quality) are obeyed; nothing flashes the whole screen, and never more than three bright flashes a second.
- Cost: an iPad 9 and an iPhone 14 have to stay smooth with four players shooting both weapons: pooled effects, at most about 120 particles for a burst (60 on a weak device), nothing created every frame.

## Manners

Blender: `$N/blender/venv311/bin/python` (bpy 5.0.1). Every command that computes for longer than two or three seconds goes through `$N/b80/guns/slot.sh <command ...>`: the machine has four cores, and the last tests of version 80b have the right of way. Look at every picture yourself (Read).
The kit: `$N/c80/models/source/kit` (README.md is the way in). Each weapon is built in `$N/c80/models/source/guns/<id>/` in the same four files as the others (gun.py, paint.py, build.py, gun.json); pictures go to `$N/c80/pics/<id>/`.
No git writes. Python with `-I` where it is not Blender's. Lua is formatted with `/root/.cargo/bin/stylua` from inside the tree (your own files only); `selene src` has 0 errors and 7 old warnings.
Comments, documents and on-screen words: plain, American spelling, no pronoun guesses for people (they/them), no model or tool names, nothing about who wrote it. The word "beacon" never in Campaign. Nothing outside `$N` is written, nothing goes to the internet.
The test engine is in the tree: `tests/rig/README.md`. From the tree's root: `python3 -I tests/rig/server.py . <scenario> [seed= signals=deferred|immediate]`, `python3 -I tests/rig/screens.py . tests/rig/scenes/<scene>.luau <pc1080|ipad9|ipad10|iphone14|e17> [draw=1] [out=<folder>] [boot=0]`. `$N/pcheck.sh <tree> <out folder>` runs all check scripts of `scripts/`. Print little (`| head`).
At most 200 top-level locals in a Luau file (scripts/audit.py stops at 185).
