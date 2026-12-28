# Playtest: alpha 80c

Two new weapons, a game pass each: the **LAMPLIGHTER** and the **FOURTH OF JULY**. The Flare Gun got something too. **What has no tick yet in
`docs/PLAYTEST_ALPHA_80B.md` is looked at on this build as well.**

Tick a box when it behaves. When one does not, write down what you saw, the map, the device, and the yellow or red lines of the Output.

A line like `God:on` is typed in Studio, in the **server's** command bar (Test tab, **Current: Server**), as
`workspace:SetAttribute("FL_DebugTest", "God:on")`. Nothing typed like that works in the published game.

## 0. Before you start

- [ ] **Both passes are OFF SALE on Roblox.** They stay off sale until chapter 6.
- [ ] `git pull`, `rojo serve`, **Connect**, Play: the client's line says that all controllers are loaded (the two numbers are the same), and no line in the Output is red.
- [ ] **One file has to be imported:** `models/Guns-7.glb`, like the ones before it (not playing, **Import 3D**, change no settings, then drag it out of the Workspace into
      ReplicatedStorage > Assets, and save). Without it neither weapon is in the game.
- [ ] The Output says `the Lamplighter is the one out of Guns-7.glb.` and `the Fourth of July is the one out of Guns-7.glb.`
- [ ] After you publish: restart **all** servers (Creator Dashboard > the game > Configurations > Server management > Restart Servers).

The owner of the game has both without buying. They are in INVENTORY, WEAPONS, on top, under GAME PASSES.

## 1. What is new

| | Where | What it is |
|---|---|---|
| **LAMPLIGHTER** | a primary, a game pass | tosses small flames that stick to walls and zombies and burn on. Its lantern gives light and shows how much is left |
| **FOURTH OF JULY** | a sidearm, a game pass | one firework at a time, and every shot is another one |
| **Flare Gun** | as before | the flare stays where it lands, burns there for 8 seconds and lights the place in red |

What both can do, number by number: `docs/SPECIAL_WEAPONS.md`.

## 2. In your own hands (Studio, 10 minutes, first `God:on` and `Calm:on`)

**LAMPLIGHTER**

- [ ] It points forward and is the right way up. Both hands are on it. The lantern does not stand where you aim.
- [ ] Aim: the small ball on top of the hook is in the middle, and the flame goes there.
- [ ] The glass is clear and warm, and there is a flame behind it. It is not a gray or a white box.
- [ ] Turn, walk, jump: the lantern swings and comes to rest again. It never goes through its hook.
- [ ] Shoot it empty: the flame in the lantern gets smaller, and is a small blue bead at the end. The light round you gets weaker with it.
- [ ] Reload: the bottle is turned out, falls, a new one is turned in, the wheel on top is opened, the lantern comes back on. The hand is where the bottle is.

**FOURTH OF JULY**

- [ ] It points forward, the hands are on both grips, and THIS END TOWARD YOU is toward you.
- [ ] Aim: the little star is in the middle. Is enough to be seen past the tube?
- [ ] The rocket flies out of the mouth of the tube and not out of its side.
- [ ] Reload: the new rocket goes in from the front, and the hand is on it. The arm runs off the lower edge of the screen. Its cut end is never to be seen.
- [ ] The firecrackers swing. Shoot until three are left: from then on one of the small rockets on the tube is gone after every reload.

## 3. What they do (Studio, 10 minutes, `Calm:off`, `God:on`)

- [ ] A flame sticks to a wall, to the ground and to a car. It burns for about 8 seconds and leaves a dark mark.
- [ ] A zombie that walks past one catches fire. After three of them the flame is used up.
- [ ] A flame on a zombie goes along with it. Others beside it do not catch fire from that one.
- [ ] A flame on a wall, a zombie on the other side of that wall: it does not catch fire. The same with a shut door.
- [ ] Toss one at a window or a fence and break that: the flame falls and burns on where it lands.
- [ ] Toss one into water, on a map that has some: it goes out.
- [ ] `Tank`, and a flame on it: it does not catch fire.
- [ ] Five shots with the FOURTH OF JULY, five fireworks: a red flower, a golden willow, a blue ring with a star, a golden one that crackles, three rings in red, white and blue.
- [ ] One at the sky: it bursts by itself.
- [ ] **Is a burst close to you too bright?** It lights the place once and must never fill the screen with white.
- [ ] The Flare Gun at a wall: the flare stays there and lights it in red.
- [ ] How do they sound? All ten sounds are stand-ins. Write down which one is wrong first.

## 4. With somebody else (two players, 10 minutes)

- [ ] In the other player's hands: the lantern hangs under its hook and is lit, the tube lies on both hands, nothing floats.
- [ ] Their flames and fireworks are where you see them hit. They are not in another place than for them.
- [ ] Neither hurts the other one: walk through a friend's flame, and shoot a rocket at their feet.
- [ ] A rocket at your own feet does hurt you (`God:off`).
- [ ] Four players with the LAMPLIGHTER, or as many as you have, all shooting at one wall: does it still run well?
- [ ] EVERY MAN: a flame hurts a rival a little. One rocket does not finish a rival who is at full health.
- [ ] Leave the game while your flames burn: they are gone.

## 5. On phones and tablets (iPad 9, iPad 10, an iPhone, 10 minutes)

- [ ] The lantern and the tube leave the middle of the screen free, also on the small one.
- [ ] Many flames and three fireworks one after another: does the picture stay smooth? Write down the device when it does not.
- [ ] SHOP, PASSES, and INVENTORY, WEAPONS: the words fit, every button takes the first press.

## 6. The passes (the published game, 10 minutes, with a second account that is not the owner)

- [ ] With both passes still off sale: the second account finds neither of them, in the SHOP or in INVENTORY.
- [ ] Chapters 0 to 3 are ticked, `Guns-7` is in the published game, and all servers are new. **Now** turn the sale on and set the price (Creator Dashboard > the game > Monetization > Passes > the pass > Sales).
- [ ] The second account joins again. The SHOP shows both under PASSES, with the price you set.
- [ ] Press the price. Roblox's own window comes, with the right picture and the right price. The LAMPLIGHTER has a round picture of the lantern.
- [ ] Close that window without buying: nothing has changed.
- [ ] Buy one: it is in INVENTORY at once. CARRY THIS puts it into the loadout.
- [ ] Buy the other in the middle of a round: it is there as well.
- [ ] Join again: both are still there.
- [ ] Neither ever lies on a floor or in a crate, and neither can be put on the workbench.

## 7. If something is wrong

| What is wrong | What to do |
|---|---|
| one of the two is wrong in some way | turn its sale off, and take `Guns-7` out of Assets: both are gone, and nobody loses anything |
| a pass is not in the SHOP | is it on sale on Roblox, and is `Guns-7` in Assets? Then join again: the game asks for it when somebody joins |
| too many flames for a phone | `most` under `flame` of the Lamplighter in `src/shared/Config/WeaponConfig.lua`: 14 a player, fewer is easier |
| a sound is wrong | `docs/SPECIAL_WEAPONS.md`, "How a better sound goes in" |

It has only been played in a stand-in for Roblox so far, which draws no guns. What nobody can judge there: how the two sit in the hand, how the clear glass and the light look, how bright a
firework is at night, how they sound, and whether an old phone keeps up.
