# The Lamplighter and the Fourth of July

Two weapons that cost Robux, a game pass each. They are something to look at and something to play with, and they are not the
way to win: measured against the 34 other guns they stand in the middle (`docs/WEAPON_BALANCE.md`, "The two that are game passes").

| | LAMPLIGHTER | FOURTH OF JULY |
|---|---|---|
| Pass | 2133763900 | 2134233526 |
| Slot | primary | sidearm |
| File | `models/Guns-7.glb` | `models/Guns-7.glb` |

Neither the weapon nor its pass is in the game before that file has been imported.

## What the Lamplighter does

A gas lantern from a street lamp, on a pole with a stock. It tosses small flames.

- A flame flies in a low arc and sticks to what it meets: a wall, the ground, a car, a zombie. It burns there for 8 seconds.
- Whatever comes within 2.5 studs of it catches fire. After three zombies it is used up. A zombie burns for 3 seconds.
- A flame on a zombie goes along with it, and burns that one only.
- Nobody catches fire through a wall, a floor or a shut door. When a door opens, what hung on it falls.
- When what it hangs on breaks, it falls and burns where it lands. Water puts it out.
- It never hurts friends, nor whoever tossed it. Bosses do not catch fire; the flame itself still takes a little.
- It is quiet: half as loud to the zombies as a pistol.
- **The lantern says how much is left.** It gives light round you, burns lower with every flame, and is a small blue bead when the
  bottle is empty. Then the bottle is unscrewed, dropped, a new one screwed in, and the lantern comes back on.

| | |
|---|---|
| Flames in the bottle, and carried | 12, and 72 |
| A minute | 150 |
| Damage of the flame itself | 14, and the fire's after it |
| A new bottle | 2.6 s |
| Flames that burn at once | 14 a player, 30 in all. With one more, the oldest goes out |

## What the Fourth of July does

A tube made of tin cans, with a firework in it. It goes in the sidearm's place, like the RPG-7.

- One rocket at a time. It flies straight, and bursts where it hits. Shot at the sky, it bursts by itself after 1.3 seconds.
- **Every shot is another firework**, five in turn: a red flower, a golden willow, a blue ring with a white star in it, a golden
  one that crackles, and three rings in red, white and blue.
- The blast is less than half of the RPG-7's, and a third as wide: it clears a doorway, not a street, and a Tank gets a scratch. It hurts you if you stand too near, and never a friend.
- The three small rockets strapped to it are the last three you carry. They go one by one.

| | |
|---|---|
| Rockets in it, and carried | 1, and 7 |
| The blast | 180 in the middle, and it reaches 9 studs. The sparks fly farther than it hurts |
| The rocket | 150 studs a second |
| A new rocket | 1.9 s |

## Where players fight players

EVERY MAN: a flame that hits a rival takes 25, and one that is stuck somewhere takes about what a puddle of fire takes. A rocket takes 70 at
most (the RPG-7's takes 95), so nobody falls to one alone at full health. VERSUS: the special somebody plays is hit by the flame, but does not burn on.

## The Flare Gun

Its flare stays now where it lands, burns there for 8 seconds and lights the place in red. Three at a time.

## How the two passes go on sale

**In this order.** A pass that is for sale before its weapon is in the game takes somebody's Robux for nothing.

1. Pull, and import `models/Guns-7.glb` into the place, like the files before it: not playing, **Import 3D**, change no settings, drag it into
   ReplicatedStorage > Assets, save.
2. Play once in Studio. The Output has to say both of these:
   `the Lamplighter is the one out of Guns-7.glb.` and `the Fourth of July is the one out of Guns-7.glb.`
3. Publish, and restart **all** servers (Creator Dashboard > the game > Configurations > Server management).
4. Join the published game. The owner of the game has both without buying. Put them in a loadout and shoot them once.
5. Creator Dashboard > the game > Monetization > Passes > the pass > Sales: turn the sale on and set the price. The same for the other one.
6. Join again. The SHOP shows them under PASSES, with Roblox's price. The game asks for it when somebody joins, so whoever was in
   the game already sees a pass that was turned on, or a new price, the next time they join.

To stop selling one, turn the sale off there. Nobody who has it loses it, and nobody else sees it the next time they join.

The owner of the game cannot see what a buyer sees. That takes a second account that is not the owner.

**What a buyer gets:** the weapon, at once, also in the middle of a round. It is in INVENTORY, and CARRY THIS in the shop puts it into the loadout. Neither one is ever on a
floor, in a crate, a prize, a request or a random pick. Neither goes on the workbench: no parts, no paint.

If the file is ever missing, both are gone, the passes with them, and whoever has one carries another gun. When it is back, so are they, with their kills.

## How a better sound goes in

All ten sounds are ones the game had already, played higher, lower or shorter. `docs/AUDIO_NEEDED.md` says what recording each one wants.

1. In `src/shared/Config/AudioConfig.lua` find its name in the list of ids near the top (`LampToss`, `LampStick`, `LampBottle`, `LampGas`, `LampLit`,
   `LampOut`, `RocketLaunch`, `RocketWhistle`, `FireworkBurst`, `FireworkCrackle`) and put your id in its place.
2. Look for `ID.` and the name further down. In each row, the second and third number are how high it is played. Set both to 1, or 0.96 and 1.04 for a small
   difference each time. If it was not done, your recording would sound too high or too low.
3. The number before those is how loud it is, and the one after them how far it is heard, in studs.
4. The last two numbers of a `trimmed` row are how many seconds are played, and how long it fades at the end.

## Where it is in the code

| | |
|---|---|
| the numbers | `WeaponConfig`: `Lamplighter`, `FourthOfJuly`, and `flame` of `FlareGun` |
| the passes | `PassConfig`, `PassController` |
| the flames, on the server | `Combat/FlameService` |
| the flames, as they are seen | `Effects/LampFlames` |
| the rocket and the five fireworks | `Effects/Fireworks`, `Effects/FireworkShapes` |
| the lantern that swings and dims | `Weapon/Guns/Lantern` |
| the firecrackers and the three spare rockets | `Weapon/Guns/Porch` |
| the meshes | `docs/WEAPON_MODELS.md`, "The two game passes" |
| how both were made | `models/source/guns/Lamplighter`, `models/source/guns/FourthOfJuly` |

There are never more than eight lights from flames at once (four on a phone or a weak device), and never more than three flashes of fireworks in a second.
