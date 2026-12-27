# The guns against each other

The numbers are in `src/shared/Config/WeaponConfig.lua`, each with its reason beside it. This page
says what a class is for and puts the guns side by side. After changing a number run

    python3 -I scripts/weapon_balance.py

It prints damage a second, the same with the reload counted in, and how many body shots each
zombie takes; and it fails when one gun is best at everything, a dear one is the worst of its
class, a clicked gun promises a rate no finger has, or a gun beats a player before they can turn
round. `scripts/check.sh` runs it.

## What decides a hit

Damage x where it lands (head 2.5, chest 1, leg 0.6, arm 0.5) x the distance x what each body it
went through took off. No hit kills by where it lands alone: the gun has to bring the rest. A round
goes through as many bodies as `penetration` says and stops in the next one. Enchantments multiply
on top (Savage 1.4 is the most); nothing the team buys in a round adds damage. Friends cannot be hurt.

A swing has its own numbers (head 4, chest 1, leg 0.78, arm 0.72, `GameConfig.BladeRegionMultipliers`),
so a blade or a bat that lands still drops a plain Common wherever it lands.

| | Health | | Health |
|---|---|---|---|
| Common | 50 | Boomer | 125 |
| Reinforced | 100 | Spitter | 110 |
| Riot | 160 | Charger | 450 |
| Hunter, Jockey, Tongue | 250 | Tank / Metallic, for four players | 4000 / 6000 |

Under ARMORED ZOMBIES a Common has half again as much: 75, 150 and 240.

How many hits a plain Common takes, near enough for the gun to have its full force:

| | Head | Chest | Arm | Leg |
|---|---|---|---|---|
| Pistols | 2 | 3 to 5 | 6 to 9 | 5 to 7 |
| .357 Magnum | 1 | 2 | 3 | 2 |
| SMGs | 2 | 3 to 5 | 6 to 9 | 5 to 7 |
| Rifles, machine guns | 1 | 3 (M16A4, HK417, M60E4: 2) | 4 or 5 | 3 to 5 |
| Marksman rifles | 1 | 2 (M1A EBR, M24: 1) | 2 or 3 (M24: 1) | 2 or 3 (M24: 1) |
| Shotguns, a whole blast | 1 | 1 | 1 (DAO-12, M1014: 2) | 1 (DAO-12: 2) |

In one line: a rifle, a machine gun, a marksman rifle and the Magnum put a plain Common down with one
to the head, pistols and SMGs with two; three to the chest from most; an arm costs about twice as many.
The HK416D, the HK416A5 and the M249 do exactly 50 to a head, so past the distance where they begin to
lose force (180 to 200 studs), or through another body, they take two.

## What each class is for

- **Pistols**: always there and never empty. Half of what a rifle does.
- **SMGs**: light and quick within 80 studs. Every round does little.
- **Rifles**: good everywhere, best nowhere.
- **Machine guns**: the most over a long fight. Slow to carry, wild from the hip, and six seconds
  of nothing when the belt is out.
- **Marksman rifles**: one to the head for a plain Common and for a Reinforced one, at 300 studs as
  at ten. A miss costs, and at arm's length they are slow. The M24 is for specials: one head shot
  drops every one but the Charger and the bosses.
- **Shotguns**: one or two bodies a shell within 20 studs, little at 100. The pump guns get the
  most out of a shell, the M1014 empties itself quickest into one big thing, the DAO-12 goes on longest.
- **Melee**: the ladder is in `WeaponConfig`.

Guns of one cartridge hit about alike: 5.56 does 20 or 21, or 28 from the long M16A4; an automatic
with 7.62 x 51 does 27 or 30. The marksman rifles stand above that, at 40 to 56 and the M24 at 125, because
a gun that drops a Reinforced one with one to the head has to do 40.

## Side by side

From a simulation of the server's own rules (cone, bloom, falloff, penetration, where it lands,
reloads), not from play. A *usual* player hits a lone body with 45 shots in 100, one hit in eight of
them a head, and clicks 5.5 times a second; a *sure* one always aims at the middle of the chest and
clicks as fast as the gun allows, up to eight. Both let a held gun rest for a moment when its cone has
grown past what stands there. Commons a minute is out of a crowd that does not end, a third of it
Reinforced or Riot. The Hunter and the Charger stand alone at 40 studs, the Metallic at 30; a boss has
four players on it who aim at its middle at the usual pace. Recoil is not in it.

How close the crowd stands and how long a player takes from one body to the next are guesses, so read
the table for one gun against another and not for what a round will bring. A difference of a tenth is
none, and the shotguns and the M24 may do a quarter better in a crowd than it says.

| | Commons a minute, usual, at 10 studs | at 40 | at 100 | sure, at 40 | Hunter, usual, s | Charger, sure, s | Tank, four of them, at 10 / 40 / 100, s | Metallic, four, s |
|---|---|---|---|---|---|---|---|---|
| M1911A1 | 26 | 32 | 35 | 46 | 10.7 | 6.5 | 23 / 23 / 23 | 35 |
| M9 | 26 | 32 | 30 | 50 | 11.9 | 7.7 | 26 / 26 / 31 | 39 |
| Dual Pistols | 27 | 33 | 35 | 53 | 10.7 | 6.1 | 24 / 24 / 25 | 36 |
| Glock 18 | 37 | 33 | 24 | 40 | 16.9 | 12.2 | 16 / 32 / 51 | 39 |
| .357 Magnum | 34 | 45 | 49 | 60 | 7.7 | 4.8 | 16 / 16 / 17 | 25 |
| UMP-45 | 44 | 55 | 58 | 79 | 5.5 | 4.8 | 12 / 12 / 14 | 20 |
| PPSh-41 | 53 | 65 | 66 | 90 | 3.0 | 2.2 | 9 / 10 / 10 | 16 |
| MP7A1 | 51 | 63 | 63 | 87 | 4.6 | 2.3 | 10 / 10 / 12 | 16 |
| AKS-74U | 50 | 63 | 59 | 92 | 5.0 | 2.1 | 10 / 11 / 17 | 16 |
| Kriss Vector | 50 | 62 | 63 | 88 | 4.5 | 3.9 | 11 / 11 / 12 | 16 |
| HK416D | 69 | 89 | 100 | 126 | 3.2 | 1.6 | 8 / 8 / 9 | 13 |
| M16A4 | 57 | 73 | 82 | 126 | 4.0 | 2.1 | 10 / 10 / 10 | 16 |
| M4A1 | 67 | 87 | 98 | 123 | 3.1 | 1.7 | 8 / 8 / 8 | 12 |
| AKM | 66 | 88 | 96 | 121 | 3.3 | 1.8 | 8 / 8 / 11 | 13 |
| HK417 | 74 | 100 | 112 | 145 | 3.2 | 1.4 | 8 / 8 / 9 | 13 |
| HK416A5 | 69 | 89 | 100 | 128 | 3.1 | 1.6 | 8 / 8 / 8 | 13 |
| Mk 18 CQBR | 70 | 90 | 99 | 130 | 3.0 | 1.6 | 7 / 7 / 8 | 12 |
| AK-12 | 68 | 88 | 100 | 124 | 2.9 | 1.6 | 7 / 7 / 7 | 12 |
| M249 | 76 | 97 | 109 | 142 | 2.2 | 1.6 | 5 / 5 / 5 | 7 |
| M60E4 | 81 | 107 | 118 | 162 | 2.4 | 1.8 | 5 / 5 / 5 | 7 |
| MK11 | 73 | 98 | 113 | 139 | 3.2 | 2.1 | 9 / 9 / 9 | 13 |
| M24 | 39 | 53 | 59 | 85 | 6.8 | 3.6 | 14 / 14 / 14 | 22 |
| Scoped Mk-18 | 66 | 87 | 99 | 134 | 3.2 | 1.7 | 8 / 8 / 8 | 13 |
| M1A EBR | 71 | 97 | 110 | 154 | 3.2 | 2.4 | 9 / 9 / 9 | 12 |
| Tactical Shotty | 54 | 54 | 11 | 72 | 8.0 | 4.4 | 10 / 16 / 135 | 19 |
| Shotgun | 55 | 63 | 27 | 92 | 4.8 | 2.7 | 9 / 11 / 49 | 15 |
| Sawn-Off | 49 | 41 | 7 | 50 | 13.3 | 10.2 | 12 / 24 / 373 | 27 |
| DAO-12 | 70 | 61 | 10 | 80 | 7.4 | 4.4 | 8 / 15 / 230 | 16 |
| M1014 | 69 | 67 | 13 | 94 | 5.9 | 2.4 | 7 / 12 / 127 | 15 |

## With parts on them

The workbench (`src/shared/Config/GunsmithConfig.lua`) changes how a gun handles: how it kicks, how
fast it comes up, how wide it shoots, how far, how loud. **No part changes damage, pellets or what a
round goes through**, so nothing in the table above needs another number of shots. A Common has 50
health and an M4A1 does 21: more damage is nothing for a long while and then everything.

Every part gives something and costs something, and the bench shows both. That is a rule the script
holds: a part with nothing under `costs` fails it, and so does one that touches a number it should not.

Three things do move how much a gun does over a long fight: its magazine, its rate and its reload.
`src/shared/Util/GunBuild.lua` works out what a pile of parts makes of a gun, for the server and for
the shooter's own screen alike, and holds it to a limit: 150 a second with the reload counted in for
submachine guns, rifles and marksman rifles, 153 for pistols and shotguns, and for a machine gun six
percent over its own. A pile that would be over it reloads longer until it is not. Of all there are
only the Scoped Mk-18 with LIGHT TRIGGER and LONG MAGAZINE ever is, and it pays with a fortieth of a second.

`scripts/weapon_balance.py` works out every pile there can be, 33,931 of them, and holds each to the
rules of this page. What the table under WITH PARTS says:

| | plain | the most with parts | a player falls in, plain | the soonest with parts |
|---|---|---|---|---|
| M4A1 | 131 | 138 | 1.12 s | 1.07 s |
| AK-12 | 136 | 144 | 1.11 s | 1.06 s |
| M16A4 | 134 | 142 | 1.23 s | 1.23 s |
| Scoped Mk-18 | 143 | 150 | 0.95 s | 0.92 s |
| M249 | 154 | 160 | 1.20 s | 1.14 s |
| M1014 | 121 | 136 | 0.90 s | 0.85 s |
| DAO-12 | 123 | 128 | 0.73 s | 0.69 s |
| Glock 18 | 76 | 82 | 0.65 s | 0.62 s |

So the best that can be put on a gun is worth 3 to 12 percent.

**In EVERY MAN FOR THEMSELVES** parts count too, but a hit is worth what the plain gun's is
(`DamageService.rivalDamage`). `hitDamage` makes damage out of the rate and the magazine, in whole
hits, so with the numbers of the build a longer magazine would have made a weaker gun. What a part
does there it does by its rate, by how far it carries and by how it handles.

**A suppressor** is heard at 40 percent of the distance, by the horde, by sleepers, by the Witch and by
the Caller. That is worth most to somebody alone, and it costs reach: a round loses its force from 170 studs
on where the plain M4A1 begins at 200.

A new part: put it into `GunsmithConfig.Parts`, name it for the guns that take it, and run the script.

## EVERY MAN FOR THEMSELVES

There a gun's damage is not asked. `EveryManConfig.hitDamage` works it out from the class and the
pace, so that good body hits beat somebody at full health in 0.6 to 1.5 seconds with any gun. Two
used to stand outside that. The Sawn-Off did it in 0.27 with both barrels; now they leave the
other one at 11 health, unless they were to the head. The M16A4 needed 2.3, because its rate said
800 a minute and a finger does half of that. So `rpm` and `magSize` are what to be careful with:
they move that mode, `damage` does not.

A click up to 0.14 seconds before the gun is ready is kept and fires as soon as it can
(`WeaponController`, CLICK_KEPT); an earlier one is lost. So a lower `rpm` on a gun that is clicked
is felt in the finger before it is seen in the numbers.
