# The guns against each other

The numbers are in `src/shared/Config/WeaponConfig.lua`, each with its reason beside it. This page
says what a class is for and puts the guns side by side. After changing a number run

    python3 -I scripts/weapon_balance.py

It prints damage a second, the same with the reload counted in, and how many body shots each
zombie takes; and it fails when one gun is best at everything, a dear one is the worst of its
class, a clicked gun promises a rate no finger has, or a gun beats a player before they can turn
round. `scripts/check.sh` runs it.

## What decides a hit

Damage x where it lands (head 4, chest 1, leg 0.78, arm 0.72) x the distance x what each body it
went through took off. A head shot drops any Common, whatever fired it. A round goes through as
many bodies as `penetration` says and stops in the next one. Enchantments multiply on top (Savage
1.4 is the most); nothing the team buys in a round adds damage. Friends cannot be hurt.

| | Health | | Health |
|---|---|---|---|
| Common | 50 | Boomer | 125 |
| Reinforced | 100 | Spitter | 110 |
| Riot | 160 | Charger | 450 |
| Hunter, Jockey, Tongue | 250 | Tank / Metallic, for four players | 4000 / 6000 |

## What each class is for

- **Pistols**: always there and never empty. Half of what a rifle does.
- **SMGs**: light and quick within 80 studs. Every round does little.
- **Rifles**: good everywhere, best nowhere.
- **Machine guns**: the most over a long fight. Slow to carry, wild from the hip, and six seconds
  of nothing when the belt is out.
- **Marksman rifles**: one body shot for a plain Common and through the one behind it, at any
  range. A miss costs, and at arm's length they are slow. The M24 is for specials: one head shot
  drops every one that is not a boss.
- **Shotguns**: one or two bodies a shell within 25 studs, little at 100. The pump guns get the
  most out of a shell, the M1014 empties itself quickest into one big thing, the DAO-12 goes on longest.
- **Melee**: the ladder is in `WeaponConfig`.

Guns of one cartridge hit about alike: 5.56 does 26 to 28, or 40 from the long M16A4; an automatic
with 7.62 x 51 does 38 or 42. The marksman rifles stand above that because a gun that kills a
Common with one body shot has to do more than 50.

## Side by side

From a simulation of the server's own rules (cone, bloom, falloff, penetration, reloads), not from
play. A *usual* player hits a lone body with 45 shots in 100, one hit in eight of them a head, and
clicks 5.5 times a second; a *sure* one always aims at the middle of the chest. Commons a minute is out of a
horde that does not end, a third of it Reinforced or Riot. Recoil is not in it.

| | Commons a minute, usual, at 10 studs | at 40 | at 100 | sure, at 40 | Hunter, usual, s | Charger, sure, s | Tank, four of them, at 10 / 40 / 100, s | Metallic, four, s |
|---|---|---|---|---|---|---|---|---|
| M1911A1 | 47 | 57 | 60 | 73 | 5.9 | 5.5 | 13 / 14 / 13 | 20 |
| M9 | 47 | 64 | 63 | 77 | 7.1 | 4.8 | 16 / 16 / 19 | 24 |
| Dual Pistols | 52 | 63 | 66 | 77 | 6.2 | 5.0 | 15 / 15 / 16 | 23 |
| Glock 18 | 75 | 82 | 49 | 98 | 7.4 | 5.7 | 9 / 14 / 35 | 20 |
| .357 Magnum | 52 | 68 | 72 | 105 | 4.6 | 3.9 | 9 / 10 / 10 | 15 |
| UMP-45 | 79 | 99 | 99 | 125 | 2.6 | 1.7 | 7 / 6 / 7 | 11 |
| PPSh-41 | 104 | 134 | 134 | 141 | 1.7 | 1.6 | 4 / 4 / 6 | 9 |
| MP7A1 | 100 | 131 | 132 | 120 | 2.2 | 1.8 | 6 / 6 / 8 | 10 |
| AKS-74U | 88 | 111 | 105 | 136 | 2.0 | 1.4 | 6 / 6 / 9 | 8 |
| Kriss Vector | 99 | 122 | 127 | 131 | 1.9 | 1.2 | 6 / 6 / 6 | 10 |
| HK416D | 105 | 141 | 149 | 187 | 1.6 | 1.2 | 5 / 5 / 5 | 8 |
| M16A4 | 82 | 110 | 124 | 186 | 2.4 | 1.5 | 5 / 5 / 5 | 10 |
| M4A1 | 102 | 135 | 146 | 177 | 1.5 | 1.3 | 5 / 5 / 5 | 7 |
| AKM | 103 | 139 | 144 | 190 | 1.5 | 1.3 | 5 / 4 / 6 | 8 |
| HK417 | 102 | 142 | 155 | 214 | 1.3 | 1.0 | 5 / 5 / 4 | 7 |
| HK416A5 | 104 | 145 | 155 | 187 | 1.4 | 1.1 | 5 / 5 / 5 | 7 |
| Mk 18 CQBR | 105 | 138 | 152 | 180 | 1.4 | 1.3 | 5 / 5 / 5 | 8 |
| AK-12 | 107 | 135 | 147 | 187 | 1.4 | 1.2 | 4 / 4 / 4 | 7 |
| M249 | 121 | 164 | 174 | 217 | 1.3 | 1.2 | 3 / 3 / 3 | 4 |
| M60E4 | 128 | 166 | 176 | 246 | 1.4 | 1.2 | 3 / 3 / 3 | 5 |
| MK11 | 101 | 137 | 149 | 233 | 1.9 | 1.4 | 4 / 4 / 4 | 8 |
| M24 | 58 | 77 | 80 | 138 | 6.8 | 3.6 | 13 / 12 / 12 | 18 |
| Scoped Mk-18 | 94 | 122 | 132 | 207 | 2.0 | 1.3 | 6 / 4 / 5 | 8 |
| M1A EBR | 97 | 139 | 146 | 235 | 2.0 | 1.5 | 4 / 4 / 4 | 6 |
| Tactical Shotty | 116 | 133 | 67 | 152 | 4.0 | 2.3 | 6 / 9 / 77 | 15 |
| Shotgun | 119 | 164 | 110 | 191 | 2.1 | 1.5 | 4 / 4 / 24 | 10 |
| Sawn-Off | 73 | 86 | 38 | 106 | 7.7 | 6.0 | 8 / 14 / 217 | 22 |
| DAO-12 | 128 | 158 | 97 | 201 | 3.0 | 2.1 | 4 / 7 / 111 | 11 |
| M1014 | 106 | 148 | 91 | 190 | 2.1 | 1.1 | 4 / 7 / 66 | 10 |

## With parts on them

The workbench (`src/shared/Config/GunsmithConfig.lua`) changes how a gun handles: how it kicks, how
fast it comes up, how wide it shoots, how far, how loud. **No part changes damage, pellets or what a
round goes through**, so nothing in the table above needs another number of shots. A Common has 50
health and an M4A1 does 28: more damage is nothing for a long while and then everything.

Every part gives something and costs something, and the bench shows both. That is a rule the script
holds: a part with nothing under `costs` fails it, and so does one that touches a number it should not.

Three things do move how much a gun does over a long fight: its magazine, its rate and its reload.
`src/shared/Util/GunBuild.lua` works out what a pile of parts makes of a gun, for the server and for
the shooter's own screen alike, and holds it to a limit: 200 a second with the reload counted in for
submachine guns, rifles and marksman rifles, 214 for pistols and shotguns, and for a machine gun six
percent over its own. A pile that would be over it reloads longer until it is not. Of all there are
only the M16A4 with LIGHT TRIGGER and LONG MAGAZINE ever is, and it pays with a tenth of a second.

`scripts/weapon_balance.py` works out every pile there can be, 33,931 of them, and holds each to the
rules of this page. What the table under WITH PARTS says:

| | plain | the most with parts | a player falls in, plain | the soonest with parts |
|---|---|---|---|---|
| M4A1 | 174 | 184 | 1.12 s | 1.07 s |
| AK-12 | 189 | 200 | 1.11 s | 1.06 s |
| M16A4 | 191 | 200 | 1.23 s | 1.23 s |
| M249 | 215 | 223 | 1.20 s | 1.14 s |
| M1014 | 186 | 210 | 0.90 s | 0.85 s |
| DAO-12 | 206 | 213 | 0.73 s | 0.69 s |
| Glock 18 | 108 | 116 | 0.65 s | 0.62 s |

So the best that can be put on a gun is worth 5 to 13 percent, which is less than the next gun is.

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
