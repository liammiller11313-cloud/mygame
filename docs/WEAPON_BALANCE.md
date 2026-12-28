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
