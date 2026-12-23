# Turrets

The Turret ability drops a gun that holds an angle. Since 0.9 it does two things
it did not: you can **sit in it and drive it**, and the **horde attacks it**.

## Manning it

Walk into the seat behind the gun. That is the whole interaction — no prompt, no
key, and the same on all three platforms. Jump (or the touch JUMP button, which says
GET OUT while you sit there, or A on a pad) to get out.

**Only players can sit in it.** A Roblox Seat seats any Humanoid that touches it, and
a collision group does not stop that: touches ignore groups unless
`Workspace.TouchesUseCollisionGroups` is on. So every seat in the turret has
`CanTouch` off, and the turret looks each frame for a living player standing on the
seat and sits them down itself. Anything else found in it is out again in the same
frame, before the gun does anything, and the seat is free at once. Whoever gets out
is not sat down again for three seconds; anybody else can take it right away.

While you are in it:

- **The camera pulls back behind the gun.** Locked first person put it inside the
  gunner's head, two studs behind the barrel, looking at the back of the turret
  with the viewmodel deliberately hidden — you could not tell where the thing was
  pointing. Now the turret, its arc and whatever is coming down it are all in
  frame. Scroll to choose how far back, between 7 and 18 studs.
- The gun aims where **your camera** points and fires on your **normal fire
  button**. With a mouse, hold the **right button** to turn it.
- **The barrel follows your aim, pitch included**, up to 28° — past that it stops
  and the rounds keep going, which is what a real emplacement does.
- **You can miss.** A round that finds nothing still fires: sound, muzzle, and a
  tracer that stops on whatever it buries itself in. A trigger pull that produced
  nothing at all read as the turret being broken rather than as you missing.
- Your own weapon is put away. The viewmodel goes off screen, the trigger does not
  fire it, because it is firing the turret instead, and Aim does not raise its
  sights.
- The bar over the turret reads **MANUAL** instead of **AUTO**.
- It shoots **half again as fast** — 4.5 rounds a second against the automatic
  3.0 — for the same damage per round.

Your shots land on anything within about a body's width of where you point. That
is deliberately forgiving: a raw ray down the barrel misses bodies you are
plainly aiming at, because half an infected rig's parts are invisible to
raycasts for the ballistics path's own reasons.

Empty, it goes back to picking the nearest thing it can see.

**Why sit in it at all.** Damage per shot is identical on purpose. What you buy
is *choosing*: the automatic gun always shoots the Common two studs in front of
it, and a person shoots the Smoker on the roof, or the Tank, or the body about to
reach a downed teammate. Pricing that in damage as well would have made sitting
in it the only correct play.

**What it costs.** You cannot move, you cannot use your own gun, and everything
in the map is walking toward the noise.

## The horde attacks it

Infected within **22 studs** break off and swing at the turret with the same
windup, the same cooldown (a Common rests a tenth of a second longer between two
claws at a person) and the same damage they would spend on a person, scaled by
2.5. Roughly:

| Attacking it | Time to destroy 250 HP |
|---|---|
| One Common | 22 s — one body alone will not finish it before help arrives |
| Five Commons | 4.5 s |
| One Charger | 5.8 s |
| One Tank | 3.1 s |

**Only five bodies at a time.** A turret that diverted a whole wave would be a
better crowd-control tool than the abilities designed to be one, and a wave that
walks past four survivors to punch a box has stopped being a threat. Five is
enough that a badly-placed turret dies in seconds and a well-placed one buys the
team a corridor.

A body only breaks off if the turret is **closer than the survivor it is already
chasing**, so a zombie with somebody in claw range never turns round.

This replaced proximity damage — health that ticked down while a crowd stood near
it. The numbers came out about the same and it read as the turret rusting rather
than being torn apart, and standing next to your own turret in a crowd was free.

## The health bar

Drawn over the turret rather than on your screen, because with up to four of them
in a map "which one is being torn apart" is a question about *where*. It shows:

- A health bar, white → amber → red.
- **AUTO** or **MANUAL**.
- **WALK IN TO TAKE CONTROL**, within 15 studs, when nobody is in it.

It does not draw through walls, and it stops drawing past 90 studs. It also
hides while a cutscene or the end-of-round card has the screen, and comes back
when neither does: it hangs in the world rather than on your screen, so nothing
that clears the screen reached it, and it used to float over the turret in the
helicopter's shots and through the card that ends the round.

## Giving it your own model

`ReplicatedStorage → Assets → Abilities → Turret` (one in ServerStorage still
deploys, but the placement preview cannot use it). See `docs/ABILITY_MODELS.md` for
the parts it looks for (`base`, `gun`, `Muzzle`…). Two things are new:

- **A `Seat` anywhere in your model is used as the gunner's seat.** Model a stool
  and players sit on it. Without one, an invisible seat is placed 2.2 studs behind
  the gun.
- The seat is **not collidable**, so it is not something to trip over in the
  doorway you are defending.

## Numbers

All in `AbilityConfig`, under the Turret definition's `tuning`:

| Key | Value | What it is |
|---|---|---|
| `Damage` | 14 | Per round, both modes |
| `FireRate` | 3.0 | Rounds a second, unmanned |
| `ManualFireRate` | 4.5 | Rounds a second, manned |
| `Range` | 70 | How far it will shoot |
| `Health` | 250 | |
| `Lifetime` | 75 | Seconds, then it packs up |
| `AggroRadius` | 22 | How close a body has to be to turn on it |
| `MaxAttackers` | 5 | How many can attack one turret at once |
| `AttackDamageScale` | 2.5 | A swing against it, as a multiple of a swing against a person |
