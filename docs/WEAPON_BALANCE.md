# The guns against each other

The numbers are in `src/shared/Config/WeaponConfig.lua`, each with its reason beside it. This page
says what a class is for and puts the guns side by side. After changing a number run

    python3 -I scripts/weapon_balance.py

It prints damage a second, the same with the reload counted in, and how many body shots each
zombie takes (and with `--crowd` what each gun does to a horde in the hands of two kinds of player);
and it fails when one gun is best at everything, a dear one is the worst of its
class, a clicked gun promises a rate no finger has, or a gun beats a player before they can turn
round. `scripts/check.sh` runs it.

## What decides a hit

Damage x where it lands (head 2.5, chest 1, leg 0.6, arm 0.5) x the distance x what each body it
went through took off. No hit kills by where it lands alone: the gun has to bring the rest. A round
goes through as many bodies as `penetration` says and stops in the next one. Enchantments multiply
on top (Savage 1.4 is the most); nothing the team buys in a round adds damage. Friends cannot be hurt.

A swing has its own numbers (head 4, chest 1, leg 0.78, arm 0.72, `GameConfig.BladeRegionMultipliers`),
so a blade or a bat that lands still drops a plain Common wherever it lands.

**On a boss the team stands and fights** (the Tank, the Metallic, the Bacteria Monster) both are
different: head 1.25, chest 1, arm and leg 0.8, and a swing does half (`GameConfig.BossRegionMultipliers`,
`BossBladeScale`). There is no missing a head that size. See docs/BOSSES.md.

| | Health | | Health |
|---|---|---|---|
| Common | 50 | Hunter | 300 |
| Reinforced | 100 | Jockey | 325 |
| Riot | 160 | Tongue | 250 |
| Boomer | 125 | Charger | 500 |
| Spitter | 130 | Tank / Metallic | see docs/BOSSES.md |

That is a special infected against somebody alone. In Classic and Campaign he has more the more of you
there are: x 1.05 for two, 1.15 for three, 1.25 for four, up to 1.65 for eight (`GameModeConfig.SpecialHealth`).
And while he holds one of you he takes twice as much from everything (`GameConfig.HolderTakes`): hard to
stop on his way, quickly shot off a friend.

Under ARMORED ZOMBIES a Common has half again as much: 75, 150 and 240.

How many hits a plain Common takes, near enough for the gun to have its full force:

| | Head | Chest | Arm | Leg |
|---|---|---|---|---|
| Pistols | 2 (Glock 18: 3) | 4 to 7 | 8 to 13 | 7 to 11 |
| .357 Magnum | 1 | 2 | 4 | 3 |
| Desert Eagle | 1 | 3 | 5 | 4 |
| SMGs | 2 (PPSh-41, MP7A1, MAC-10: 3) | 4 to 6 | 8 to 12 | 7 to 10 |
| Rifles, machine guns | 2 (M16A4, HK417: 1) | 3 or 4 | 5 to 8 | 4 to 6 |
| Marksman rifles | 1 | 2 (M24: 1) | 3 or 4 (M24: 1) | 2 to 4 (M24: 1) |
| Lever-Action, Crossbow | 1 | 1 | 2 | 2 (Crossbow: 1) |
| Shotguns, a whole blast | 1 | 1 | 1 or 2 | 1 or 2 |

In one line: a marksman rifle, the M16A4, the HK417 and the Magnum put a plain Common down with one to
the head, everything else with two or three; three or four to the chest from a rifle; an arm costs about
twice as many. (Up to alpha 79x every rifle did it with one to the head and most with three to the chest.
The owner found the guns far too strong, so a bullet does about a third less now.)

## What each class is for

- **Pistols**: always there and never empty. Half of what a rifle does.
- **SMGs**: light and quick within 80 studs. Every round does little.
- **Rifles**: good everywhere, best nowhere.
- **Machine guns**: the most over a long fight. Slow to carry, wild from the hip, and six seconds
  of nothing when the belt is out.
- **Marksman rifles**: one to the head for a plain Common, at 300 studs as at ten (the M1A EBR and
  the M24 for a Reinforced one too). A miss costs, and at arm's length they are slow. The M24 is for
  specials: a head shot does 325, a Hunter's or a Jockey's whole health where you are alone and most of
  it in a team; the Charger takes two, the bosses many.
- **Lever-Action**: one round, one body, and through two more behind it; eight of them, and a gate that takes one at a time. A
  shot can come out in the middle of loading. Slower than everything else that is held at the shoulder but the M24.
- **Crossbow**: one bolt through up to three (a Tank or a Witch stops it), heard at 5 percent of the distance, and a second and
  a half to draw it again. The fewest zombies a minute of all guns. It is for whoever does not want to be heard.
- **Shotguns**: one or two bodies a shell within 20 studs, little at 100. The pump guns get the
  most out of a shell, the M1014 empties itself quickest into one big thing, the DAO-12 goes on longest.
- **Melee**: the ladder is in `WeaponConfig`.

Guns of one cartridge hit about alike: 5.56 does 14 or 15, or 21 from the long M16A4; an automatic
with 7.62 x 51 does 19 or 21. The marksman rifles stand above that, at 27 to 43 and the M24 at 130, because
a gun that drops a Reinforced one with one to the head has to do 40.

## Side by side

A calculation, not play: `scripts/weapon_balance.py --crowd`. The horde does not end, a third of it is
Reinforced or Riot, and everybody is guessed at the same way. A *usual* player hits with 45 shots in 100,
one hit in eight of them a head, and clicks 5.5 times a second; a *good* one with 65, a third of them
heads, and clicks 7 times. A shotgun's blast is one up close. Spread, distance and a horde that bites back
are not in it, so read it for one gun against another and not for what a round will bring.

| | Zombies a minute, usual | good | bullets for each, usual | zombies for all that is carried |
|---|---|---|---|---|
| M1911A1 | 11 | 21 | 13.3 | any number |
| M9 | 12 | 24 | 16.4 | any number |
| .357 Magnum | 12 | 21 | 6.6 | any number |
| Desert Eagle | 12 | 22 | 8.4 | any number |
| Dual Pistols | 12 | 25 | 16.4 | any number |
| Glock 18 | 16 | 30 | 20.5 | any number |
| Sawn-Off | 17 | 24 | 2.1 | any number |
| Shotgun | 21 | 29 | 1.9 | 46 |
| Tactical Shotty | 19 | 27 | 2.1 | 32 |
| M1014 | 27 | 38 | 2.5 | 29 |
| DAO-12 | 25 | 35 | 3.3 | 25 |
| PPSh-41 | 26 | 46 | 18.3 | 27 |
| Kriss Vector .45 | 25 | 45 | 16.4 | 26 |
| MP7A1 | 25 | 44 | 18.3 | 28 |
| UMP-45 | 21 | 37 | 13.3 | 26 |
| MAC-10 | 23 | 42 | 18.3 | 21 |
| P90 | 25 | 45 | 16.4 | 27 |
| AKS-74U | 24 | 42 | 13.3 | 27 |
| M4A1 | 27 | 47 | 11.7 | 31 |
| HK416A5 | 27 | 47 | 12.5 | 29 |
| Mk 18 CQBR | 28 | 49 | 11.7 | 31 |
| AK-12 | 28 | 50 | 10.3 | 32 |
| AKM | 26 | 46 | 10.3 | 32 |
| M16A4 | 23 | 47 | 8.7 | 38 |
| HK416D | 26 | 46 | 12.5 | 29 |
| HK417 | 25 | 45 | 8.7 | 28 |
| M249 | 30 | 53 | 12.5 | 40 |
| M60E4 | 30 | 53 | 9.7 | 41 |
| Scoped Mk-18 | 24 | 44 | 7.0 | 37 |
| M1A EBR | 22 | 37 | 5.2 | 38 |
| MK11 Mod 0 | 24 | 41 | 5.8 | 35 |
| M24 Sniper | 12 | 18 | 2.6 | 25 |
| Lever-Action | 15 | 24 | 3.8 | 27 |
| Crossbow | 9 | 14 | 3.2 | 19 |

## The two that are game passes

The LAMPLIGHTER and the FOURTH OF JULY cost Robux and nothing else, so they may not be what wins. What they do is fire and
a blast, which the calculation above knows nothing of. So they are measured, with real shots on the real server, and every gun
that costs Dollars beside them (and the UMP-45, which everybody has), each alone on a server of its own:

    python3 -I tests/rig/server.py . special_fair guns=M4A1 times=12 seed=1 -v      (seeds 1 to 4; player=good for a good one)

The same usual player as above. Everybody stands still, 14 to 24 studs away, with a wall 38 away; reloads count. The numbers are
seconds until it is dead (or all five are, who stand close together), each fight fought twelve times on each of four seeds. Then
what a Tank loses in a second, and last a horde of six at any time, a third of them Reinforced or Riot, that does not end: how many
fall in the first minute, and how many until nothing is left to shoot with. Alone in Classic, and in the order of their mean
place in all eleven columns, every column counting the same:

| | one Common | five | Hunter | Jockey | Tongue | Boomer | Spitter | Charger | a Tank, a second | the first minute | for all that is carried |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Shotgun | 0.5 | 5.1 | 4.5 | 5.1 | 4.6 | 1.6 | 1.4 | 6.8 | 90 | 36 | 64 |
| M60E4 | 0.7 | 4.3 | 4.8 | 5.7 | 4.4 | 2.4 | 2.0 | 6.7 | 92 | 39 | 51 |
| M1014 | 0.5 | 4.5 | 4.7 | 6.7 | 3.6 | 1.0 | 0.9 | 6.8 | 79 | 39 | 39 |
| M249 | 0.7 | 4.3 | 4.9 | 5.9 | 4.4 | 2.5 | 2.0 | 6.8 | 96 | 40 | 50 |
| DAO-12 | 0.7 | 4.0 | 5.8 | 8.5 | 4.3 | 1.3 | 1.7 | 7.6 | 88 | 36 | 36 |
| AK-12 | 0.6 | 5.9 | 7.0 | 8.4 | 6.2 | 2.6 | 1.9 | 9.2 | 72 | 40 | 40 |
| MK11 Mod 0 | 0.5 | 6.0 | 7.0 | 8.4 | 7.2 | 2.5 | 2.1 | 9.2 | 74 | 36 | 45 |
| AKM | 0.6 | 5.7 | 7.0 | 7.8 | 5.7 | 2.5 | 2.3 | 10.8 | 58 | 34 | 42 |
| Mk 18 CQBR | 0.7 | 5.8 | 7.5 | 8.9 | 6.4 | 2.8 | 2.0 | 10.4 | 70 | 39 | 41 |
| M1A EBR | 0.7 | 8.6 | 6.9 | 8.2 | 6.0 | 2.9 | 2.6 | 9.0 | 88 | 31 | 48 |
| M4A1 | 0.7 | 6.3 | 7.7 | 8.7 | 6.8 | 2.5 | 2.1 | 10.5 | 68 | 35 | 39 |
| PPSh-41 | 0.7 | 4.4 | 6.6 | 8.9 | 5.9 | 2.6 | 1.9 | 10.6 | 62 | 34 | 34 |
| Tactical Shotty | 0.9 | 7.2 | 6.8 | 9.5 | 4.7 | 1.7 | 2.0 | 9.6 | 62 | 32 | 44 |
| **Lamplighter** | 1.4 | 5.2 | 6.8 | 7.5 | 4.7 | 2.5 | 2.8 | 10.6 | 44 | 40 | 40 |
| HK417 | 0.5 | 6.1 | 7.1 | 8.3 | 6.1 | 3.1 | 2.5 | 11.1 | 67 | 33 | 34 |
| RPG-7 (sidearm) | 0.1 | 0.1 | 3.5 | 6.3 | 6.6 | 2.6 | 2.1 | 22.9 | 60 | 13 | 13 |
| Scoped Mk-18 | 0.7 | 7.5 | 7.6 | 10.9 | 7.1 | 3.0 | 2.7 | 10.4 | 60 | 32 | 46 |
| HK416D | 0.8 | 6.7 | 8.6 | 9.6 | 7.8 | 3.4 | 2.3 | 11.1 | 69 | 35 | 38 |
| MP7A1 | 0.8 | 6.2 | 7.8 | 9.3 | 7.1 | 3.8 | 2.5 | 11.6 | 63 | 34 | 34 |
| HK416A5 | 0.8 | 7.0 | 8.2 | 9.7 | 7.3 | 3.1 | 2.5 | 11.2 | 68 | 34 | 36 |
| P90 | 0.7 | 5.8 | 7.8 | 8.8 | 7.2 | 3.6 | 3.1 | 12.7 | 47 | 32 | 35 |
| **Fourth of July** (sidearm) | 0.1 | 1.1 | 7.5 | 9.1 | 9.6 | 2.6 | 2.6 | 20.2 | 30 | 10 | 10 |
| Sawn-Off (sidearm) | 0.4 | 9.7 | 10.5 | 16.9 | 8.2 | 2.2 | 4.0 | 12.3 | 58 | 26 | any number |
| AKS-74U | 0.7 | 6.8 | 8.3 | 9.4 | 7.4 | 3.2 | 2.5 | 12.4 | 58 | 31 | 33 |
| M24 Sniper | 0.1 | 12.6 | 9.6 | 11.9 | 9.2 | 3.7 | 2.4 | 13.7 | 87 | 20 | 37 |
| Kriss Vector .45 | 0.7 | 6.6 | 8.6 | 9.9 | 7.6 | 3.4 | 2.8 | 12.2 | 55 | 32 | 32 |
| M16A4 | 0.9 | 6.9 | 8.3 | 10.4 | 7.6 | 3.8 | 2.9 | 11.2 | 53 | 31 | 49 |
| MAC-10 | 0.7 | 8.1 | 9.9 | 9.6 | 6.9 | 3.3 | 3.0 | 13.3 | 57 | 25 | 25 |
| UMP-45 | 0.8 | 7.5 | 9.2 | 10.4 | 8.2 | 4.5 | 3.7 | 13.8 | 48 | 31 | 35 |
| Lever-Action | 0.7 | 11.9 | 11.2 | 13.2 | 9.7 | 5.6 | 4.2 | 13.8 | 51 | 21 | 35 |
| Glock 18 (sidearm) | 2.1 | 13.4 | 17.5 | 22.7 | 13.1 | 4.9 | 6.4 | 19.8 | 35 | 17 | any number |
| Desert Eagle (sidearm) | 1.1 | 15.3 | 17.1 | 17.4 | 13.9 | 6.9 | 5.7 | 22.1 | 27 | 15 | any number |
| .357 Magnum (sidearm) | 1.0 | 17.7 | 15.2 | 18.6 | 14.0 | 7.0 | 6.0 | 20.2 | 32 | 16 | any number |
| Flare Gun (sidearm) | 2.0 | 35.5 | 15.6 | 15.7 | 13.0 | 8.4 | 9.4 | 17.6 | 2 | 9 | any number |
| Dual Pistols (sidearm) | 1.9 | 15.8 | 21.0 | 23.8 | 18.0 | 8.9 | 7.4 | 26.3 | 24 | 16 | any number |
| M9 (sidearm) | 1.9 | 16.2 | 22.6 | 23.6 | 18.8 | 9.5 | 7.2 | 26.1 | 23 | 14 | any number |
| Crossbow | 1.8 | 24.9 | 12.2 | 18.4 | 13.2 | 6.5 | 8.2 | 16.1 | 39 | 13 | 22 |

Each of the two is placed among the 35 others, without the other one: places 12 to 18 of 36 are between the upper third and the middle.

That is one half of it. Those there stand still and apart, and a round is a horde that runs at whoever shoots, close together,
which is where a blast is worth the most. So there is a second measuring with that: eighteen of them at any time, a third Reinforced or
Riot, in the open and through a doorway eight studs wide. Three seeds, how many fall in the first minute:

    python3 -I tests/rig/server.py . special_horde guns=M4A1 seed=1 -v

| | open | doorway | for all that is carried |
|---|---|---|---|
| DAO-12 | 58 | 58 | 62 |
| MK11 Mod 0 | 55 | 50 | 96 |
| M1014 | 53 | 56 | 63 |
| M1A EBR | 51 | 62 | 110 |
| Shotgun | 49 | 49 | 98 |
| M60E4 | 48 | 51 | 108 |
| **Lamplighter** | 58 | 56 | 57 |
| AK-12 | 46 | 45 | 80 |
| M4A1 | 42 | 46 | 79 |
| **Fourth of July** | 40 | 46 | 43 |
| RPG-7 (sidearm) | 38 | 47 | 42 |
| Sawn-Off (sidearm) | 39 | 37 | 38 |
| UMP-45 | 27 | 33 | 64 |

- **The Lamplighter is 14th** in the first table and 16th with the second one counted in. Good against several who stand together, because a
  flame that misses lies there and lights the next one; slow against a single one, because fire is; little against a Tank, who does
  not catch fire. In the first minute of a horde that walks it is among the first three or four, level with the DAO-12, and never alone in
  front; after 51 seconds it is empty, and over all that is carried it is 26th.
- **The Fourth of July is 23rd** in the first table and 17th with the second one counted in, behind the RPG-7, which costs Dollars
  and goes in the same slot. One rocket is one Common; five that stand together often need a second. In the horde that walks it is 15th, and
  its eight rockets are gone after 18 seconds.
- **In good hands** (`player=good`) the Lamplighter brings down 63 to 67 in that minute, the DAO-12 58 to 68 and the M1A EBR 61 to 76.

- **Four who all carry both** (`special_whole`, fifteen waves of Classic) brought down 670 and 676, and four with the M4A1 and the M9 660 to 692.

What the measuring changed:

| | planned | now | why |
|---|---|---|---|
| Lamplighter, how long a flame burns on a zombie | until it falls | 3 s (`flame.lights`) | 46 of those who stand fell in the first minute, more than from any gun one can earn |
| Fourth of July, a reload | 2.6 s | 1.9 s | with the planned numbers it was under the middle |
| Fourth of July, how far the blast reaches | 15 studs | 9 | with 15 studs and 14 rockets it brought down 106 of a horde that walks in the first minute, and the best gun one can earn 60. The burst looks as wide as before |
| Fourth of July, rockets in reserve | 10 | 7 | the same |
| Fourth of July, the blast in the middle | 130 | 180 | less was tried first: with 15 studs and 75 to 100 of damage it still led the horde (53 to 86) or fell to the last third against everybody else |

Three seconds are enough for a plain Common, two flames for a Reinforced one. A flame stayed at 14.
`scripts/weapon_balance.py` holds the flame at three seconds, the rocket under half of the RPG-7's, its reach at nine studs and its reserve at seven.

In EVERY MAN FOR THEMSELVES a flame that hits is worth 25, so it takes four; one that lies there burns a rival as weakly as a pool of fire,
however many lie together, and not through a wall or a door. The rocket takes 70 at the most (`rivalBlast`), and every other blast 95. That was
measured too (`special_duel`: a rival at full health who runs from side to side, at 10, 25 and 45 studs, the usual player, the mean of the
three): with 95 and fifteen studs it was the quickest of all, 2.4 s.

| | seconds | | seconds |
|---|---|---|---|
| MK11 Mod 0 | 2.8 | Fourth of July | 4.2 |
| M1A EBR | 2.9 | DAO-12 | 4.4 |
| Shotgun | 3.8 | Lamplighter | 4.7 |
| RPG-7 | 4.0 | M4A1 | 4.9 |
| M16A4 | 4.1 | AK-12 | 5.3 |

## With parts on them

The workbench (`src/shared/Config/GunsmithConfig.lua`) changes how a gun handles: how it kicks, how
fast it comes up, how wide it shoots, how far, how loud. **No part changes damage, pellets or what a
round goes through**, so nothing in the table above needs another number of shots. A Common has 50
health and an M4A1 does 15: more damage is nothing for a long while and then everything.

Every part gives something and costs something, and the bench shows both. That is a rule the script
holds: a part with nothing under `costs` fails it, and so does one that touches a number it should not.

Three things do move how much a gun does over a long fight: its magazine, its rate and its reload.
`src/shared/Util/GunBuild.lua` works out what a pile of parts makes of a gun, for the server and for
the shooter's own screen alike, and holds it to a limit: 105 a second with the reload counted in for
submachine guns, rifles and marksman rifles, 107 for pistols and shotguns, and for a machine gun six
percent over its own. A pile that would be over it reloads longer until it is not.

`scripts/weapon_balance.py` works out every pile there can be, 34,081 of them, and holds each to the
rules of this page. What the table under WITH PARTS says:

| | plain | the most with parts | a player falls in, plain | the soonest with parts |
|---|---|---|---|---|
| M4A1 | 93 | 99 | 1.12 s | 1.07 s |
| AK-12 | 100 | 105 | 1.11 s | 1.06 s |
| M16A4 | 101 | 105 | 1.23 s | 1.23 s |
| Scoped Mk-18 | 96 | 102 | 0.95 s | 0.92 s |
| M249 | 107 | 112 | 1.20 s | 1.14 s |
| M1014 | 99 | 107 | 0.90 s | 0.85 s |
| DAO-12 | 96 | 99 | 0.73 s | 0.69 s |
| Glock 18 | 51 | 54 | 0.65 s | 0.62 s |

So the best that can be put on a gun is worth 3 to 11 percent.

**In EVERY MAN FOR THEMSELVES** parts count too, but a hit is worth what the plain gun's is
(`DamageService.rivalDamage`). `hitDamage` makes damage out of the rate and the magazine, in whole
hits, so with the numbers of the build a longer magazine would have made a weaker gun. What a part
does there it does by its rate, by how far it carries and by how it handles.

**A suppressor** is heard at 40 percent of the distance, by the horde, by sleepers, by the Witch and by
the Caller. That is worth most to somebody alone, and it costs reach: a round loses its force from 170 studs
on where the plain M4A1 begins at 200. The Crossbow is quiet by itself (`quiet = 0.05`).

A new part: put it into `GunsmithConfig.Parts`, name it for the guns that take it, and run the script.

## EVERY MAN FOR THEMSELVES

There a gun's damage is not asked. `EveryManConfig.hitDamage` works it out from the class and the
pace, so that good body hits beat somebody at full health in 0.6 to 1.5 seconds with any gun but the Crossbow, which needs two bolts and so two seconds. Two
used to stand outside that. The Sawn-Off did it in 0.27 with both barrels; now they leave the
other one at 11 health, unless they were to the head. The M16A4 needed 2.3, because its rate said
800 a minute and a finger does half of that. So `rpm` and `magSize` are what to be careful with:
they move that mode, `damage` does not.

A click up to 0.14 seconds before the gun is ready is kept and fires as soon as it can
(`WeaponController`, CLICK_KEPT); an earlier one is lost. So a lower `rpm` on a gun that is clicked
is felt in the finger before it is seen in the numbers.
