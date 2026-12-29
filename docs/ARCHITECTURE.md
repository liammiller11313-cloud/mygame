# Fading Light — Architecture Contract

This is the binding spec. Every module listed here must exist at exactly the
path given, register under exactly the name given, and expose exactly the
methods given. Anything not in this document is an implementation detail and is
free to change.

## Rules that apply everywhere

1. **Never `require` another service.** Services are looked up at call time:
   ```lua
   local Registry = require(ReplicatedStorage.Shared.Util.Registry)
   Registry.get("GoreService"):processKill(model, context, result)
   ```
   Requiring `Shared.*` modules (Config, Enums, Util, Net) directly is correct
   and expected — those have no cycles.

2. **Every service module ends with**
   ```lua
   Registry.register("ServiceName", Service)
   return Service
   ```

3. **Lifecycle.** A service may define `Service:init()` and `Service:start()`.
   The bootstrap requires every module (which registers them), then calls every
   `init()`, then every `start()`. Do work that touches other services in
   `start()`, never at module scope.

4. **Networking.** Discrete events go through `Shared.Net.Remotes`. Continuous
   numbers go through attributes named in `Shared.Net.Attributes`. Never create
   a RemoteEvent by hand, and never poll a value over a remote that could be an
   attribute.

5. **Cleanup.** Anything with a lifetime owns a `Trove` and destroys it. No bare
   `:Connect` on a per-entity signal. What a service connects to one player goes
   into a trove of that player's, cut in `PlayerRemoving`, and never into the
   service's own: a server that runs all day would keep everybody who was ever on
   it.

6. **The server is authoritative.** Clients predict visuals for responsiveness
   and send intent. The server decides all damage, all deaths, all spawns, and
   all inventory. Never trust a client-supplied damage number, target, or
   position without validating it against `GameConfig.HitValidation`.

7. **Luau style.** Tabs, `--!strict` where practical, `stylua.toml` governs
   formatting. Run `./scripts/check.sh` before you consider a file done.

8. **Comments explain *why*.** The configs are already heavily commented with
   design intent; match that voice in the systems. Do not narrate what the code
   obviously does.

## Shared types

Defined in `Shared/Types.lua`, required by anything that touches damage.

```lua
export type DamageContext = {
    attacker: Player?,          -- nil for environmental damage
    attackerModel: Model?,      -- the infected that did it, when not a player
    weaponId: string?,          -- Enums.Weapon
    damageType: string,         -- Enums.DamageType
    region: string,             -- Enums.HitRegion
    hitPart: BasePart?,
    hitPosition: Vector3,
    hitNormal: Vector3,
    direction: Vector3,         -- unit direction of travel
    distance: number,
    piercedCount: number,       -- bodies already passed through
    isFriendlyFire: boolean,
}

export type DamageResult = {
    dealt: number,              -- damage actually applied after all multipliers
    blocked: boolean,           -- true when the hit was rejected outright
    killed: boolean,
    overkill: number,           -- damage past zero health
    goreLevel: string,          -- Enums.GoreLevel
    severedPart: string?,       -- part name when goreLevel is Dismember
    remainingHealth: number,
}

export type HitRecord = {
    model: Model,
    part: BasePart,
    position: Vector3,
    normal: Vector3,
    distance: number,
    region: string,
    result: DamageResult,
}
```

## Server modules

Root: `src/server/` → `ServerScriptService.Server`

### `init.server.lua` — bootstrap
Creates collision groups, requires every service module in dependency-free
order, then runs `init()` on all, then `start()` on all. Wraps each call in
`pcall` and prints a clear error naming the service if one fails, so that one
broken system does not silently take the whole game down.

Collision groups to register with `PhysicsService`:
`Survivor`, `Infected`, `Debris`, `Gib`.
- `Debris` and `Gib` collide with `Default` only — never with `Survivor`,
  `Infected`, each other, or themselves.
- `Infected` collides with `Default` and `Survivor`, and **not with itself**
  (this is essential: a 46-strong horde that self-collides jams in doorways).
- `Survivor` collides with `Default` and `Infected`, and since alpha 79 **not with itself**: players walk
  through each other. Among strangers one player in a doorway shut it for everybody, and a cheat who gives
  their own body an enormous speed throws whoever it touches off the map.
- `Shattered` is a broken window that still keeps bodies out
  (`DestructionConfig.Glass.KeepsBodiesOut`): it collides with `Survivor` and
  `Infected` and with **nothing else**, so every raycast and overlap that runs as
  `Default` — bullets, sightlines, blasts, thrown items — passes through the hole.
  A question about where a BODY can go is asked in the body's own group instead
  (`RaycastUtil.hasLineOfSight`'s `collisionGroup`; the Charger's wall probe), so
  the horde does not take an empty frame for an open path.
- `Legs` meets `Survivor` and nothing else, rays that run as `Default` included. It is
  a Tank's legs, on the machine of whoever stands near one (`Input/LegRoom`): the
  solid part of a Tank, a Metallic or a Bacteria Monster hangs over people's heads.
- `Ghost` is a Versus ghost: `Debris`'s rules, except that a broken window stops
  it as it would stop the body it is about to become.

### `Audio/AudioService.lua` → `"AudioService"`
```lua
AudioService:playAt(def: SoundDefinition, position: Vector3, parent: Instance?, exclude: Player?): Sound?
AudioService:playOn(def: SoundDefinition, part: BasePart, exclude: Player?): Sound?
AudioService:playForPlayer(player: Player, def: SoundDefinition)
AudioService:adopt(root: Instance, bus: string?)
AudioService:stopAll()
```
Returns nil and warns exactly once per unconfigured id (`AudioConfig.isConfigured`).
Enforces `AudioConfig.Mix` voice limits. Never errors on a missing id.
`exclude` is the player who made the sound and has already played their own copy:
a gunshot, a swing, a reload cue. The others in earshot, and everybody watching
from the dead, are each sent a `WorldSound` and their client plays it in the world
(`client/Audio/WorldSoundController`); the server makes no instance and returns
nil. It is billed to the maker's own copy of the category, so two players firing
the same gun do not silence each other.
A `playForPlayer` sound is billed to that listener's own copy of its category
(`UI@<UserId>`), not the server-wide one: it plays in one PlayerGui and is heard
by one client, and a cue played for all eight players at once used to fill the
shared UI budget by itself. `MaxConcurrent` still caps everything together.
A definition built with AudioConfig's `trimmed` plays `length` seconds of its
sample, fades over the last `fadeOut`, and is stopped (`_scheduleCut`, on every
play path).

#### The five sound groups

Every Sound in the game plays through one of five `SoundGroup`s in `SoundService`,
named in `AudioConfig.Groups`. They are how four volumes in SETTINGS reach sounds
that three different machines make:

| Group | Made by | What plays through it | Turned by |
|---|---|---|---|
| `FL_Master` | `MainMenuController` | this client's own sounds: the interface, your gun, the title's chime, the helicopter | MASTER × SOUND EFFECTS |
| `FL_MusicBus` | `Buses` | the round's cues and a map's own track; MUSIC is multiplied into each Sound by `MusicController` | MASTER |
| `FL_AmbienceBus` | `Buses` | the quiet bed in the lobby and between waves, rain, and what is heard outside the main menu (`UI/MenuOutside`) | MASTER × AMBIENCE |
| `FL_BenchBus` | `Buses` | the music of the gunsmith's bench, with MUSIC multiplied in as above; not turned down behind the menu, because most people sit there from it | MASTER |
| `FL_World` | `AudioService` | everything the server plays, a Classic Tool's own sounds, and two things a client plays out in the world: a teammate's gun and everybody's footsteps | MASTER × SOUND EFFECTS |
| `FL_WorldAmbience` | `AudioService` | the server's sounds that make a place (`bus = "Ambience"` on their row: the generators', light towers' and mast's hum, thunder) and the Sounds a builder left on a map's parts | MASTER × AMBIENCE |

- A growl, somebody's breathing and Wally's tune are effects, not ambience: each
  says something is near, and turning the background down must not take a warning
  with it.
- `client/Audio/Buses.lua` sets the volumes. The server writes its two once, before
  they have a parent, because a new `SoundGroup` starts at half volume; it must
  never write them again, or it would put back what each player had turned down.
- The two halves were mixed differently: the client's sounds with MASTER's default
  0.8 on them, the server's without. So the world's pair is turned by MASTER over
  `Mix.MasterDefault`, and the default settings are the balance the game was made at.
- A Sound that arrives with a `SoundGroup` of its own keeps it. `AudioService:adopt`
  puts the ungrouped ones under an instance into one of the world's groups;
  `Buses:join(sound, bus)` does it for a Sound a client made and returns what its
  Volume has to be multiplied by there.
- With the main menu open over a round this player has no body in, the world's two
  groups are at a tenth (`Buses:setMenuOpen`): the camera is following somebody else
  behind the menu, and sound is heard from the camera. The music goes down with them
  while that round runs, and stays where it was as the round ends, so nobody's own
  win or loss is cut short by the menu coming up. The cues this client plays for a
  wave's card, a random event and a dead boss are not played at all there, because
  the words they belong to are hidden with the HUD.

### `Survivors/SurvivorService.lua` → `"SurvivorService"`
Owns survivor health, temp health, stamina, incapacitation, revive, death.
```lua
SurvivorService:spawnSurvivor(player: Player)
SurvivorService:returnSurvivor(player: Player, cframe: CFrame?, health: number, deaths: number, falls: number)
SurvivorService:getState(player: Player): string
SurvivorService:damage(player: Player, amount: number, ctx: DamageContext): DamageResult
SurvivorService:heal(player: Player, amount: number, temporary: boolean, healer: Player?): number   -- what really went in
SurvivorService:incapacitate(player: Player, ctx: DamageContext)
SurvivorService:revive(player: Player, rescuer: Player?)
SurvivorService:kill(player: Player, ctx: DamageContext)
SurvivorService:setPinned(player: Player, by: Model?, kind: string?)
SurvivorService:getAliveSurvivors(): { Player }
SurvivorService:getSurvivorCharacters(): { Model }
SurvivorService:getTeamHealthFraction(): number   -- 0-1, drives Director item placement
SurvivorService:isIncapacitated(player: Player): boolean
SurvivorService:isBodyComing(player: Player): boolean   -- one was asked for and is not here yet; ask for no other
SurvivorService.stateChanged: Signal   -- (player, newState, oldState)
SurvivorService.damaged: Signal        -- (player, amount, ctx)
SurvivorService.died: Signal           -- (player, ctx)
SurvivorService.saved: Signal          -- (rescuer, rescued, how, kind?), how = Revive | Ledge | Defib | Closet | Free
SurvivorService.healedOther: Signal    -- (healer, patient, amount)
SurvivorService.gave: Signal           -- (giver, taker, itemId)
SurvivorService.fading: Signal         -- (player, left), once each time they go down
```
Writes every `Attributes.Player.*` field. Temp health decays on a heartbeat.
`revive` stands them up with 10 health of their own under 30 on loan, and lends whoever
did it 15 (not for a ledge). Without any of their own the next hit puts a survivor
down again however much they have been lent.

**Out of the world.** The engine takes a body apart that falls below the map, and with `RequiresNeck` off its
Humanoid may live on without it. So a body that has not been in the Workspace for a second (`GONE_FOR`) is a
death like any other.

**A revive under fire.** A Common's claw on either of the two makes the hold stand
still for `ReviveHeldUp` (0.5 s) and takes nothing off it; a special's or a boss's
hit, or going down, empties it. One that is let go of is kept for `ReviveKept` (4 s)
for whoever takes hold next. `FL_HelpEndsAt` is moved on by as long as it stands and
`FL_HelpHeldUntil` says until when, so every clock (`UI/HelpClock`) stands with it. A
Common's claw does `IncapClawScale` (0.35) to somebody on the floor. All of it is in
`GameConfig.Survivor`.

**GIVE.** USE on a friend, with a medkit, pills or a bomb in the hand that they have
none of, hands it over on the press. Never Wally. A medkit is HEAL instead for a friend
under 70 health of their own or with a fall against them.

**Not through a wall.** What is only near, and not under the crosshair, is offered when nothing solid is between
(`Shared/Util/ReachClear`, asked by `UI/PromptController`), and the server asks the same of whatever is taken, of a
crate, of a boss's book, of Wally and of everything done to a friend (`_walledOff`). It leans towards yes: the ray goes
from the thing to the survivor, so what a thing lies in is no wall; what nobody can see is none; a railing, a car or a
curb is reached over, and stairs are no wall. Somebody who hangs from a ledge is never asked about, and neither is a
puzzle, a workbench or a hold of a round's own (`Round/WorkHolds`). It also gives in: whoever looks straight at a thing
for `WallStare` seconds is offered it, and after `WallRefusals` times THERE IS A WALL IN BETWEEN on one thing, each inside
`WallPatience` seconds of the last, the next press goes through and the Output names the thing and the wall once.
`GameConfig.Interaction.WallsClient` and `WallsServer` switch the two halves off by themselves.

**No press without an answer.** `Survivors/Refusal.lua`, a helper, says why a press did nothing: a `Notice` with
`no = true`, at most twice a second to one player. `UI/Refusal.lua` is its other half: the sound (`AudioConfig.UI.Refused`)
and the jolt of the small line or of an empty place in the hotbar, a red edge only under REDUCE MOTION. A hold that
something else broke off sends `why` (`Far` or `Hit`) with `InteractPromptChanged`, and the prompt says it for a second
with its bar in red. One that was let go of says nothing. All of it is behind `GameConfig.Interaction.SayWhy`.

**Beside each other.** `Survivors/SpawnApart.lua`, a helper, moves a new body to the nearest free place round the one it
was given when somebody stands there or was put there in the last three seconds: `GameConfig.Survivor.SpawnApart` studs
is what counts as taken, 0 switches it off. The place has to have a floor on the same level, room for a body and no wall
on the way; with none like that the old place is used. Not in the film of the escape, and not in EVERY MAN FOR THEMSELVES.

**Alone and held.** With nobody on the team on their feet, six taps on SHOVE inside four
seconds tear a pinned survivor free for 25 health (never the last point), and then not
again for 90 s (12 s and 15 health for somebody who plays the round alone). `FL_TearFree` is how many taps are still needed, 0 while it cannot be
done. `tapFree` counts them for `MeleeService:shove`. Not in Versus or EVERY MAN FOR
THEMSELVES.
`FL_Colour` is which survivor a player is, the same on every screen.
`Survivors/SurvivorColours.lua`, a helper, hands the numbers out: one a player
for as long as they are here, kept through a dropped connection until the round
is over; whoever is in the round comes first. 1 to 4 are the four colours, the
fifth to the eighth in a round are 5 to 8 and go round the same four, and 0 is
none. While somebody is helping them, `FL_HelpEndsAt` (server time) and
`FL_HelpedBy` say until when and who, so every client counts the same seconds;
`FL_IncapLeft` is how much is left of them on the floor or over an edge.
`FL_HelpedBy` can also be `WallyConfig.Alone.HelperId`, which is Wally and no player (`HelpClock.isWally`).
`FL_Idle` is AFK, written down from the client's own word
(`Remotes.Event.SetIdle`): it is a word on screen, and a ready gate that does
not wait for them, and no rule about health, damage, pay or losing may ever
read it.
A slide (`Remotes.Event.SetSlideState`) starts on the player's own machine, on the
frame the key goes down, and is agreed to here or not: `Survivors/SlideRules.lua`, a
helper, holds who may (upright, running just now, 15 wind, 0.7 s since the last),
takes the wind, and ends one that nobody has said the end of. `FL_IsSliding` is that
answer and what every other screen draws; `FL_SlideWind` says whether there is wind
for another. `isSliding(player)`, `isSlideKill(ctx)` (the weapon in their hands,
during one or half a second after) and `spendTackle(player)` (four Commons a slide,
asked by `MeleeService:tackle`) are for the rest of the server. Nothing a client can
send gives it more than one slide's worth of any of them.
A rescue that a PLAYER made (a revive, a pull from a ledge, a defib, a closet, or a
special shoved or killed off somebody, `creditFree`) fires `saved`, pays, and sends
`Remotes.Event.Rescued` `{player, rescuer, how, kind, xp, dollars}` to those two people
only (LIFELINE's SAVED stamp). `xp` is what `StatsService` really added to the
rescuer's round, `dollars` what `EconomyService:payRescue` paid: both 0 for the same
special off a friend a second time, which is said and not counted.
`defibrillate(player, by?)` takes who held the paddles for that credit, and a
rescue nobody performed, a breather stand-up or a debug command, sends nothing.
Applies `GameConfig.Survivor` verbatim — the incap/black-and-white rules are the
L4D ones and must not be simplified.
`SendCallout`: a line off the wheel goes through `PlayerText.filtered` once for each line,
player and visit (`lineRefused`). Not said when the filter does not answer or changes it:
then `Callout {player, phrase, refused = true}` goes to its sender alone. Nor when the answer
takes longer than `CalloutConfig.LineLate` seconds: the moment it was about is over by then.

### `Survivors/VoiceService.lua` → `"VoiceService"`
```lua
VoiceService:note(key: string, player: Player, about: Player?, kind: string?)   -- something they could say
VoiceService:debugSay(key: string): string?   -- Studio only, past every wait
```
What survivors say by themselves: "Hunter's got me!", "Thanks, Nick!". The moments, their words,
ranks and waits are the rows of `CalloutConfig.Auto`; `note` puts one in the queue, and a step every
half second lets the highest rank that may speak say one line. Everything but a cry for help (rank 3)
waits for the round's captions (`RoundService:captionLeft`), for the hush of the Director and for
whoever has just used the wheel, and there is a most for each rank in a minute. Sent as
`Remotes.Event.Callout` `{player, auto, line, about?, name?}`, numbers and no text, to the speaker's
own side (`SurvivorService:callOut`). It listens to `saved`, `healedOther`, `gave`, `fading`,
`stateChanged` and `DirectorService.surgeWarned`, and looks at the rest itself. Silent in the prep, over
the escape's film and in EVERY MAN FOR THEMSELVES; in Versus it does not name a special in sight.

### `Survivors/Strays.lua` → `"Strays"`
Who has got lost. Once a second: on their feet and more than 60 studs from everybody for 6 s of a
wave (90 in Campaign, and never whoever carries a fuse) writes `FL_AloneFrom`, the UserId of the nearest
friend on their feet, and tells them once; inside 35 it is 0 again. Classic and Campaign only.

### `Survivors/InventoryService.lua` → `"InventoryService"`
```lua
InventoryService:getLoadout(player: Player): Loadout
InventoryService:giveWeapon(player, weaponId: string, ammo: number?, reserve: number?): boolean
InventoryService:giveItem(player, slot: string, itemId: string): boolean
InventoryService:getActiveWeapon(player): (string?, WeaponDefinition?)
InventoryService:setActiveSlot(player, slot: string): boolean
InventoryService:consumeAmmo(player, count: number): boolean
InventoryService:beginReload(player): boolean
InventoryService:useItem(player, slot: string): boolean   -- the remote takes a second word, true, which is STOP: cancelUse
InventoryService:dropWeapon(player, slot: string): Model?
InventoryService.changed: Signal   -- (player, slot)
```
Mirrors everything into `Attributes.Loadout.*`. Handles shell-by-shell reloads
(interruptible: firing mid-reload keeps the shells already loaded).

`Survivors/NewcomerKit.lua` is asked by it for every body it has armed: a medkit and pills in somebody's first round,
pills in the next two (`EconomyConfig.Newcomers`), once a round by UserId, Classic and Campaign only, never over something
in the slot, nothing on a profile that is not there or could not be read. One that arrives while the round is still being
got ready for is made up for. One notice, once `FL_ReadyHold` lets go.

### `Combat/DamageService.lua` → `"DamageService"`
**The single funnel for all damage in the game.** Nothing anywhere may modify a
Humanoid's health directly.
```lua
DamageService:applyDamage(target: Model, baseDamage: number, ctx: DamageContext): DamageResult
DamageService:applyExplosion(position: Vector3, radius: number, damage: number, ctx: DamageContext)
DamageService:newShot(): Shot                       -- one tally per multi-pellet trigger pull
DamageService:shotKilled(shot, model: Model): boolean
DamageService:settleShot(shot)                      -- roll the gore for what the blast killed
DamageService.damageDealt: Signal   -- (target, result, ctx)
```
Responsibilities, in order:
1. Reject if target is already dead or the context is invalid.
2. Multiply by `GameConfig.HitRegionMultipliers[ctx.region]`, or by
   `GameConfig.BladeRegionMultipliers` for a swing. On a boss of
   `InfectedConfig.PeakBosses` it is `GameConfig.BossRegionMultipliers` for both,
   and `BossBladeScale` on top for a swing.
3. Apply `WeaponConfig.getFalloffMultiplier` and penetration falloff.
4. Apply `InfectedConfig.damageResistance` or survivor friendly-fire scaling.
5. Honour `headshotAlwaysKills`, which makes any head hit lethal. Nobody has it
   today: a head is worth 2.5 times the chest, and the gun has to bring the rest.
6. Route to `SurvivorService:damage` or `InfectedService:damage`.
7. On a kill, compute the gore level via `GoreService:evaluate` and call
   `GoreService:processKill`. A kill by a pellet carrying a shot tally
   (`ctx.shot`) is held until the blast has landed: the blast's later pellets
   that reach the dead body are worked out by steps 2-4 and counted, never
   written, so the roll sees the whole blast's overkill. Everything else
   (health, hitmarker, kill feed) happens on the killing pellet as before.
8. Fire `HitConfirmed` to `ctx.attacker` and `DamageTaken` to a damaged survivor.
9. A bullet or a pellet that left an infected alive breaks its step
   (`InfectedService:flinch`), and a close blast that did, once all of it has landed,
   knocks a Common back (`InfectedService:knockBack`). See **What a hit does to a body**.

### `Combat/BallisticsService.lua` → `"BallisticsService"`
Handles `Remotes.Event.FireWeapon`.
```lua
BallisticsService:resolveShot(shooter: Player, origin: Vector3, direction: Vector3, seed: number, claimed: any?): { HitRecord }
```
- Rate-limits per `GameConfig.HitValidation.MaxShotsPerSecond`; over-rate shots
  are dropped silently, not errored. A gun's own rate is held to a due time per
  gun, not to the gap between two shots: packets bunch up on the way here, and a
  gap test threw away up to two in five of an honest player's shots.
- Fires only the gun the packet names (`weaponId`). One that lands after the
  server has changed guns belongs to the gun that was put away, and is dropped.
- Validates the claimed origin is within `PositionTolerance` of the shooter's
  actual head position.
- Generates pellet directions with `ShotPattern.generate(direction, seed, ...)`
  — the same call the client made, so visuals and hits agree.
- Casts with `RaycastUtil.pierce`, treating live infected as pierceable up to
  `definition.penetration`. What the round cannot hurt is a free pass that
  spends no penetration and adds no penetration falloff (up to 12 in one
  cast; past that each costs a point like anything else): corpses and what came
  off them, the enchantment book and Versus ghosts, and, with friendly
  fire off (the shipped setting), teammates (who are left out of the cast
  anyway). A prop a blast has thrown is not a free pass: going
  through it costs a point of penetration, and the shot marks it and can
  break it, as it would any scenery.
- Judges a shot by what the shooter saw (`HitValidation.LagCompensation`). The
  server moves the horde, so a shooter aims at where it was a tenth to a fifth of
  a second ago. The client sends `seen`, the bodies its shot met on its own
  screen and where each stood; `Combat/PositionHistory` says whether a body
  really was within `SeenTolerance` of there in the last `MaxRewindTime`. Each
  pellet is tried against those bodies first, where they stood; one that met a
  body there is cast from the shooter's eye, through whatever is in the way now,
  at the same spot on that body where it is now. A pellet that met none of them
  gets the ordinary cast, which leaves those bodies out, so no body is ever
  tested in two places.
- Consumes ammo through `InventoryService`, never directly.
- A multi-pellet shot carries one `DamageService:newShot()` tally on every
  pellet's context. A pellet that reaches a body an earlier pellet of the same
  blast killed is still handed to `applyDamage`, which only counts it toward
  that body's gore roll, and `settleShot` rolls the gore once the loop ends.
- Replicates `WeaponFired` to everyone except the shooter, and `TracerEffect` /
  `ImpactEffect` in range.
- Puts the shot's seed on every pellet's context (`seed`). `ImpactEffect`, the `GoreEvent`
  of a hit that did not kill and `HitConfirmed` carry it back as `shot`, so that the one
  screen that drew the hit as it fired can leave the echo out (`Effects/HitFeel`). The
  sounds of the hit go to everybody but the shooter.

### `Combat/MeleeService.lua` → `"MeleeService"`
Handles `Remotes.Event.SwingMelee` and `Remotes.Event.Shove`.
```lua
MeleeService:swing(player: Player, origin: Vector3, direction: Vector3, claimsLunge: boolean?, side: number?)
MeleeService:shove(player: Player, origin: Vector3, direction: Vector3)
```
Melee sweeps a cone and damages up to `penetration` targets. What a kill looks like
is `Combat/MeleeKills`': the weapon, the way the swing went (`side`, 1 to the right on
the swinger's screen) and the height it met the body at decide it, and nothing is
rolled. From behind, or on one that was staggering, it is a finisher: the big version,
and a word on `HitConfirmed` (`finisher`) that `UI/KillConfirm` shows. Shove deals no damage: it staggers everything in
`GameConfig.Shove.Arc`, frees a pinned teammate, and applies shove fatigue. From
somebody who is pinned themselves it is a tap towards tearing free (`SurvivorService:tapFree`).

### `Combat/GoreService.lua` → `"GoreService"`
```lua
GoreService:evaluate(model: Model, ctx: DamageContext, overkill: number, maxHealth: number): (string, string?)
    -- returns (Enums.GoreLevel, severedPartName?)
GoreService:processKill(model: Model, ctx: DamageContext, result: DamageResult)
GoreService:ragdoll(model: Model, impulse: Vector3?, region: string?, hit: { at, cuts, stiff, lies, fling }?): number
GoreService:spawnBlood(position: Vector3, normal: Vector3, direction: Vector3, scale: number, model: Model?, ctx: DamageContext?)
GoreService:has(model: Model): boolean              -- is this dead body in its hands
GoreService:remember(model: Model)                  -- whoever makes a body, for BodyPieces.mend
GoreService:clear()                                 -- every dead body at once (a new map does it)
GoreService:getActiveCounts(): { ragdolls: number, leaving: number, moving: number, suppressed: number }
```
Implements the scoring formula documented in `GoreConfig.Scoring` exactly, the
two kills that must leave a body included: a bullet through the head takes the
head off and never bursts the rest, at any range, and a shotgun blast from
`ShotgunGibRange` (10 studs) or further bursts nothing that can lose a limb: it takes
a limb, or the body falls whole. A kind
that cannot be cut up (the Boomer) goes by the score and its own threshold at any
range, and an explosion bursts anything that can burst. With GORE at OFF for
everybody on the server, nothing comes apart.

**All of that is `GoreConfig.Ceiling = "Full"`. The published game is `"Teen"`, and
there no body comes apart, whoever it was and whatever killed it.**
`GoreConfig.staysWhole()` is the one question about it, for the server, every screen
and every line of text that promises something. It is decided where every death goes
through (`processKill`; `ragdoll` and `gib` refuse a cut too) and not by the roll.
What killed a body is told by how it is thrown (`GoreConfig.Throw`): heels over head by
a shotgun up close, round the side a rifle hit, straight down with the head snapped
back, up and out by a blast, spun the way a blade went, off its feet along a bat's
swing. `GoreService:_flung` holds a throw under a ceiling and this side of a low wall.
`MeleeKills.whole` has the three melee kills and their words (SNEAK KILL, SLASHED,
SMASHED). A Classic rocket is Roblox's own `Explosion`, which breaks the joints of the
living too: `BodyPieces.remember` writes a rig down when it is made and `mend` puts it
together again. `scripts/audit.py` check 41 holds the ceiling where it is.

**No killed zombie vanishes.** What the server does with a body:

- **It falls at once, away from the shot** (`GoreConfig.Fall`). `Motor6D`s become
  `BallSocketConstraint`s, the parts weigh what they weigh and are solid, the
  Humanoid's state machine is off for good, and the whole body gets one speed and
  one turn round the place that was hit. The owner's death clip can go first
  (`GoreConfig.DeathAnimation.Enabled`); it is off.
- **What comes off is the body's own part.** A burst (`GoreConfig.Tear`) lets the
  neck, the shoulders and the hips go, a single limb leaves by
  `GoreConfig.Dismemberment`. The pieces stay in the body's model, so their clothes
  stay on, and lie there for as long as the rest. `Combat/BodyPieces` reads which
  part belongs to which piece on any rig, however it was put together. The Boomer
  and the Bacteria Monster lose their trunk instead; the Tank and the Metallic never
  come apart.
- **A melee weapon has kills of its own** (`GoreConfig.Melee`): a long blade takes a
  head, an arm, a leg or the body in two (at the waist on R15, through the hips on R6),
  a knife takes nothing off, a blunt one throws the body or bursts the head. A burst
  head is hidden by each screen and not by the server (`melee.gone` in the event), so
  one with GORE at OFF or LOW keeps it. Bosses fall whole and a Boomer still bursts.
- **It is anchored when every piece has come to rest,** and from then on costs draw
  calls and nothing else.
- **It goes when nobody is looking** (`GoreConfig.Leaving`): when its time is up, or
  when more than `Budget.MaxActiveRagdolls` lie there, and then the oldest first and a
  headshot's last. One that has to go in plain sight gets
  `Attributes.Infected.Going`; every screen sinks and fades it, and the server takes
  it away after that.
- Past `Budget.MaxMovingPieces` loose pieces, a body in a blast loses one limb and
  falls in one piece.

A kill sends **one** `GoreEvent`, with `Remotes.fireInRange` and
`GoreConfig.Budget.CullDistance`, and nothing after it; a hit that does not kill sends
one of the same shape. The fields are in GoreService's header. The rest the body says
for itself: both faces of a cut carry an Attachment, `FL_Joint_` and the limb's name,
its Y axis out of the cut, and the trunk's `Anchored` turning true is what starts the
pool under it. Kills that never pass DamageService (a turret's, a Classic tool's) are
picked up from `InfectedService.died`.

### `Infected/InfectedService.lua` → `"InfectedService"`
```lua
InfectedService:spawn(kind: string, position: Vector3, cframe: CFrame?): Model?
InfectedService:despawn(model: Model)
InfectedService:damage(model: Model, amount: number, ctx: DamageContext): DamageResult
InfectedService:getAlive(kind: string?): { Model }
InfectedService:getCount(kind: string?): number
InfectedService:stagger(model: Model, direction: Vector3, duration: number)
InfectedService:flinch(model: Model, region: string)                       -- a bullet that did not kill
InfectedService:knockBack(model: Model, direction: Vector3, distance: number, pellets: number)
InfectedService:ignite(model: Model, source: Player?, weaponId: string?)   -- whose fire, and which gun's: a burnt body counts for both. Until it falls, or `burnSeconds` after the last call
InfectedService.spawned: Signal   -- (model, kind)
InfectedService.died: Signal      -- (model, kind, ctx)
```
Owns one shared update loop that ticks every brain. Do **not** give each
infected its own `RunService` connection — 46 heartbeat connections is how a
horde tanks the framerate.

`stagger` also writes which way the push went and how long the body stumbles
(`Attributes.Infected.Shoved`), and every screen draws the reel from that. So
anything that knocks a body about should come through here.

Ten times a second the same loop lists the Commons near a survivor
(`_refreshCrowd`), and for each survivor the side with the most room that they
could really walk off by (`_wayOut`). Both hang on the survivor snapshot that
every brain is handed.

### `Infected/InfectedBrain.lua`
```lua
InfectedBrain.new(model: Model, definition: InfectedDefinition): Brain
brain:update(dt: number)
brain:setTarget(target: Model?)
brain:telegraph(seconds: number)   -- arms up that long: an attack is coming
brain:ride()                       -- every frame that something else carries the body: its legs hang
brain:destroy()
```
Common infected AI: pick the nearest reachable survivor, path toward them,
re-path on a budget (never every frame), attack on cooldown with a readable
windup, wander when idle. Uses `PathfindingService` with a fallback to direct
movement when a path fails, because a Common that stops moving is worse than a
Common that walks into a wall.

**Room.** Infected pass through each other, so that a horde never wedges in a
doorway. What keeps twelve Commons from standing in one spot is that each knows
where the others are:

- running in, it is pushed aside by any that is nearer than 2.8 studs, and
  forgets about them for a second and a half when that gets it nowhere;
- it stops at arm's length of its victim, or behind one that has its place there
  already, and steps out of a place that is somebody else's;
- it keeps out of its victim's way out, so there is always a side to leave by if
  the map has one;
- still on its way in, it claws as it walks and does not stop for it. Walking on
  beats that claw, as before.

Specials do none of this: they have business of their own round a survivor. All
the distances are at the top of the module, under **Room**. A Common that stands
in its place loses no claw to a hop or a turn, so it rests `CLAW_REST` longer
between two claws at a survivor. That keeps the horde as dangerous as it was: in
the test it hits 5% less hard than before there was room.

### `Infected/Specials/*.lua`
One module per special: `Hunter`, `Smoker`, `Boomer`, `Charger`, `Witch`, `Tank`.
Each returns:
```lua
{
    onSpawn = function(model: Model, brain: Brain) end,
    onUpdate = function(model: Model, brain: Brain, dt: number) end,
    onDeath  = function(model: Model, brain: Brain, ctx: DamageContext) end,
}
```
Behaviour is specified in the comments of `InfectedConfig`. Pins must always be
breakable by a teammate's shove or by enough damage — a pin the team cannot
answer is a bug, not difficulty.

A wind-up is told the same way by all of them: `Support.pauseBrain(brain)`, then
`Support.telegraph(brain, seconds)`, which puts both arms up for that long.
Sounds go through `Support.playSound(key, part)`, which also sends the words of a
sound that has them (`captions` in `AudioConfig`) as `InfectedCue`, to whoever
is near enough to hear it well.

What is SEEN to leave one is `Specials/Spew`: the Spitter's acid in the air, the
Boomer's stream of bile and the burst when it pops. All of it comes after the
creature has decided, and none of it is read back. See **The acid in the air**.

**Too near to leap** (`InfectedConfig.Near`, `Support.makeRoom`, `Support.keepRoom`). A Charger (10 studs), a Hunter (16), a
Jockey (8) and a Tongue (22) need that much distance for what they are feared for. Nearer than that they only clawed, for as
long as somebody stood still. Now one that is ready claws for `Claws` seconds more (0.6; 2 for somebody alone), goes back
facing them until it has its distance and `Past` studs more, and then attacks with the same warning as ever. After `Most`
seconds (2), or with no room behind it, it goes for them from where it is. Never into a wall, never off an edge, never on a
body a player drives in VERSUS. `Near.Enabled` is the switch. Thirty seconds of somebody alone on EASY who stands still, with
the special put down 3, 6 or 9 studs away (`fix_near_room`):

| | before | now | first attack | damage before | now |
|---|---|---|---|---|---|
| Charger | 0 charges, 22 claws | 2 charges, 14 claws | 4.3 s | 132 | about 100 |
| Hunter | 0 pounces, 43 to 47 claws | 3 pounces, 16 claws | 4.6 s | 184 | about 160 |
| Jockey | 0 leaps, 38 claws | 4 leaps, 13 claws | 3.9 s | 76 | about 54 |
| Tongue | 0 grabs, 31 claws | 2 grabs, 20 claws | 8.6 s | 62 | about 48 |

A Spitter goes on with whoever she has been staring at when her acid is ready.

### `Assets/PuddleModel.lua`
```lua
PuddleModel.acid(disc: BasePart)                       -- the Spitter's pool
PuddleModel.growth(disc: BasePart): Growth             -- a Bacteria Monster's colony
PuddleModel.grow(growth: Growth, radius: number)       -- one step of it, on its own sweep
PuddleModel.waste(disc: BasePart, color: Color3)       -- the split drum's puddle
PuddleModel.splat(disc: BasePart, at: Vector3, across: number, color: Color3)
PuddleModel.dry(disc: BasePart, left: number)          -- its last seconds, 1 to 0
```
What a hazard on the floor looks like. The service lays one round part, keeps it,
and measures from it; this lays the shapes on that part, as its children. The
disc's rim is the rim that hurts and it is never hidden or resized here, and
nothing that looks wet reaches half a stud past it (three small drops of acid lie
further out, and a colony's feelers run a stud or two ahead of it). Parts, a
drawing on the disc's own face, beams for a colony's veins and one emitter, no
lights and nothing to run: twenty-two parts for a pool or a colony. What glows or
is seen through is a real Ball or Cylinder, never a SpecialMesh. A look that
fails warns once and the hazard still hurts.

### `Director/DirectorService.lua` → `"DirectorService"`
```lua
DirectorService:getPacingState(): string
DirectorService:getTeamIntensity(): number
DirectorService:addIntensity(player: Player, amount: number)
DirectorService:triggerPanicEvent(position: Vector3, waves: number?, lead: number?)
DirectorService:isPanicking(): boolean
DirectorService:huntWithPanic()             -- the crowd of the panic just called goes for the team (the frights')
DirectorService:setDifficulty(name: string) -- a HardnessConfig id; RoundService alone, as a round starts
DirectorService:getDifficulty(): string     -- HardnessConfig.current().id, there is no second copy
DirectorService:forceState(state: string)   -- debug only
DirectorService:beginShape(seconds, row?, finale?)  -- RoundService, as a wave of Classic or Campaign begins
DirectorService:getWaveStep(): string?      -- "Stalk" | "Warn" | "Surge" | "Clear" | "Lull", nil without a shape
DirectorService:getShape(): WaveShape.Shape? -- the shape itself, to be read and not written (Events/Moment)
DirectorService:calmFor(seconds)            -- nobody new, and the next wall waits (a tower just lit)
DirectorService:callSurge()                 -- the wave's own wall now (a tower half way)
DirectorService.surgeWarned: Signal         -- (position, side?, seconds, fake): the howl went up
```
Implements the intensity model and pacing machine from `DirectorConfig`
verbatim. Population is a *target to trickle toward*, never a dump. Broadcasts
`DirectorEvent` for music cues and writes `Attributes.Game.PacingState`.

### `Director/WaveShape.lua`
What a wave is made of in Classic and Campaign: a nearly empty street for 8 to 13 s
(`BuildUp`), a howl from the side the wall will come from and 3.5 s to turn round
(`BuildUp`), the wall out of one place (`SustainPeak`), nobody new until it is dealt
with (`PeakFade`), then nobody at all (`Relax`) until the next wall or the breather.
One wall up to wave 8, two from wave 9 on, five in the last, and more of them for five
or more players; Campaign's three last waves have two, two and three. Numbers in
`DirectorConfig.WaveShape`; a wave with a character of its own has a `shape` on its
row in `GameModeConfig.Waves` (4 from behind, 7 two walls close together, 10 and 13
one long silence and one wall). The bodies are the ones the drip sent, measured, so a
round pays the same. `DirectorService` steps it and holds the only one; Versus and
EVERY MAN FOR THEMSELVES never begin one and keep the machine's own pacing. A
breather sends nobody in any mode.

The howl goes to the screens as the `DirectorEvent` `SurgeWarning` ({wave, position,
side, seconds}), to the server as `surgeWarned`, and in words as an `InfectedCue`
([THE HORDE, FAR OFF]). From wave 9 on (6 in Campaign), at most twice a round, nothing follows it for
14 to 20 s; only `surgeWarned` knows which. An event that wants a moment of its own
asks `getWaveStep` whose moment it is, and `hush` or `triggerPanicEvent` makes the
shape stand back by itself.

### `Events/Moment.lua`
Whether this is the time for a fright, and a clock for the ones that need one. An event module that belongs
in one part of a wave calls `Moment.await(context, needs, go)` in its `start` and returns while
`Moment.waiting(context, now)` is true in its `update`: `go` runs once, when the wave is at that step with
enough time left, nobody is down, no boss has only just come and no other panic or silence is on. A wait
that comes to nothing is given back (`context.wasted`; `RandomEventDirector` counts it as never having
been). `Moment.play(context, beats)` does things at their seconds and stands still in a pause. Its rules
for every fright, drawn or waiting, are `EventConfig.Frights`. A module whose banner comes later than its
start sets `context.tellLater` and calls `context.tell()`; `context.siren = false` leaves the siren out.

How many players the round is for (`SurvivorService:getRosterCount`, the dead counted,
the menu not) picks one row of `GameModeConfig.Headcount`, one to eight: how many Commons,
how fast, how many specials and how often, boss health, Tank packs, panics, nests and the
bonus goal. `RoundService` reads it at the top of each phase and hands it to the Director
with the wave's budget, so somebody joining or leaving moves the next wave, never the one
that is running. A new number that depends on the crew is a new column there. One number over
the table, `SHARE`, is how much of all that comes for the guns the game has; it goes together with
`DirectorConfig.WaveShape.BodiesPerSecond`. For somebody alone (`DirectorService:isAlone`) a wall comes
a few at a time, a panic only fills up to `PanicEvent.MostUpAlone`, and ELITE WAVE is never drawn.

**Alone in the round** (`GameModeConfig.Alone`, the reasons beside each number; `ALONE_FAIR` switches it
off): one special at a time in any wave; one who HOLDS people is never sent, by a wave or by an event,
within `HolderGap` seconds of the last one having been there (`DirectorService:_mayHold`), and by then
tearing free is possible again (`TearAgain`, in `SurvivorService:_canTear`). In the first `Early` waves
a wall comes from in front and from one side (`WaveShape`'s `oneSide`: no walkers, nobody left over
called in from elsewhere, no other place than on that side), and there is no fright. After them half of
the walls the dice send from behind do come from there, and only `MostBehind` of one are up at once. A
wave begins with `Quiet` seconds more, a wall waits for them from 64 health down (`HurtAt`), and a restock
puts a medkit out first when none lies about (`ItemPlacer`).

### `Director/SpawnPlacement.lua`
```lua
SpawnPlacement.find(survivors: { Model }, options: SpawnOptions): (Vector3?, string?)
    -- returns (position, failureReason)
```
Honours every rule in `DirectorConfig.Spawning`: distance band, flow window,
out-of-sight requirement (checked against every survivor's camera cone AND a
line-of-sight raycast), and ground clearance.

A node that has lost two bodies in a round (never nearer to anybody in 25 seconds,
`InfectedService.marooned`) is left out until the next one, as long as others are
left (`lostFrom`, `forgetLost`). The Director's warning still names it.

Plus three rules that answer "is this place actually reachable", which is the
question `SpawnVolume` deliberately does not:

- a **height band** against the nearest survivor,
- **overhead cover** — a candidate that is uncovered *and* above a covered team
  is a roof (both halves are needed: cover alone would reject the street outside
  a shop the team walked into),
- **belongsToMap** — the floor must be part of the loaded map, or Terrain.

The first two relax on the ladder; the last two do not. A failure names which
rule did the rejecting, so a starving Director logs `18 in sight, 4 too close`
rather than `could not spawn`.

An anchor need not be where somebody could stand. The lamps that go out one by one hang in the Backrooms' ceiling, and
whatever was sent from there was looked for at the lamp's height and lost. The ring round such a place is drawn over the
floor under it (`overFloor`). And a special, or one of a panic or an event, which are asked for once, is tried for six
seconds before it is given up (`TRY_FOR` in the Director).

### `Director/ItemPlacer.lua`
```lua
ItemPlacer:populateSection(section: Instance | { BasePart }, detail: {}?): number  -- a container, or one stretch's pads
ItemPlacer:describeSection(section: Instance | { BasePart }, detail: {})  -- read-only: pads, claimed, held, free
ItemPlacer:spawnPickup(slot: string, itemId: string, position: Vector3, text: string?): Model?  -- `text`: the line of a build
ItemPlacer:canGiveWay(pad: BasePart, take: boolean?): boolean   -- pills or a bomb of a restock lie on it; `take` puts them away
```
A listed pad may carry `FL_ItemSpawn` or `FL_SpawnPad` (the game's own, below).
Nobody can reserve one of the game's own, so it is left empty while something is
standing on it instead.
`detail` (both) is the Restock test switch's report row: what the section's pads
hold, and from populateSection the roll, what landed and what failed to build.
Chooses what to place from `DirectorConfig.ItemPlacement`, weighted by
`SurvivorService:getTeamHealthFraction()`. `ItemPlacer:clearPlaced()` takes the
unclaimed shelf stock off the map; it runs on `mapChanged` and at prep.
How many a section gets is the roll times the difficulty's `supplies`, once, here, and
never fewer than one where a pad is free.

### `Round/ExtractionService.lua` → `"ExtractionService"`
```lua
ExtractionService:resolve(): ({ string }, boolean)  -- RoundService, inside endRound on a Victory
ExtractionService:wasExtracted(player: Player): boolean
```
**Last Light**: in the final wave of a co-op round, 40 s before the end a road
flare is lit on one of the map's `Events/SupplyDrops` pads, or on open ground the
game finds itself on a map with none (`Events/OpenGround.lua`, below), 80-320 studs from
the team (not the one a supply drop's crate, `FL_SupplyCrate`, stands on, unless
no other will do) and the arrow reads EVAC; at 15 s the horde is lured toward
it; at 10 s a searchlight drops onto it. At zero, survivors (upright or downed)
within 14 studs are EXTRACTED and earn `ProgressionConfig.Xp.Extraction`; everyone else
who held out HELD THE LINE. Victory is unchanged. The result rides the
`RoundEnded` payload as `extracted` (names) and `extraction` (whether a flare
went up). Numbers in `GameModeConfig.Extraction`; off in Versus and in Campaign,
whose way out is its helicopter.

What it builds, all in `Workspace.FL_Extraction` and all taken down by
`clearEffects` with the round, 50 parts at the most: three road flares taped
into a tripod about 2.8 studs tall (`Road Flare`, `Assets/FlareModel.lua`), on
the floor under the pad's center and tilted with it, each burning at its own
end. Sparks and smoke come off all three, the one red light hangs in their
flames, and a 140-stud red pillar rises out of them, 1.6 studs wide at its foot
and widening to 3.1 at the top as it fades, so it still reads from across the
map. Round them, a red circle on the ground (`Circle`) whose outer edge is
exactly `Extraction.Radius`, so a survivor standing on the band is in the light;
EVAC written in it the right way up for the team running in; and twelve light
sticks (`Light Stick`) along the band, each on its own floor, left out where
that is more than 2.5 studs off the circle's. The floor is
`RaycastUtil.groundAt` from 3 studs over the point down to 6 under it, with
characters, the `Infected` folder, GoreService's folder, pickups (`FL_Pickup`,
Wally included), turrets (`FL_Turret`), `FL_Extraction` and any part that is
both invisible and not solid left out; with no floor under the pad, its center
is used. Nothing it builds collides, answers a raycast or takes a touch. None of
it changes once it is built; the searchlight joins it in the folder at 10 s: a
SpotLight straight over the pad, 36 studs up (`Searchlight`), and what is seen of
it, a glowing `Lamp` with a glare round it 12 studs to one side at that height,
on a side with open air between it and the pad, and a soft shaft slanting down
out of it toward the pad. The shaft ends `RadiusHeight` + 7 studs over the pad,
over the head of anybody the circle counts: run down to the floor, the
camera-facing ribbons stood as a sheet between every survivor in the circle and
the flare. Beams face the camera, so each screen fades them, and the fire and
the smoke, where its own camera stands in or beside them
(`client/Effects/LastLightBeams.lua`, started by LastLightController): a local
write of each one's Transparency, put back to the server's the moment the camera
is clear, so a survivor standing on the flare does not look out through the
pillar.

The circle, the word and the beams are `Assets/LightMarks.lua`, which also draws
a light tower's ring and beam, a tower puzzle's amber circle and column, and a
lit Crossroads beacon's column. A circle is round `UIStroke`s on a SurfaceGui on
one flat invisible part, not a `CylinderHandleAdornment`, which the engine draws
with about twenty straight sides; a column is camera-facing Beams laid over each
other, because one alone is a flat strip with hard edges: 32 of them near the
foot, each a step of about 3 percent in brightness, then 16 from about 17 studs
up and 8 from about 40, where nobody is close enough to see the steps (8 in all
for the amber one, 28 for the searchlight's shaft). It comes in from nothing over
its first few studs, so it has no cut end. Nothing in it runs by itself: whoever
made a mark calls its setters when its state changes.

From the flare to the bell it also publishes `Attributes.Player.InLight` on
every survivor still in the fight (downed included), five times a second and
only on change, from the same circle test `resolve()` uses; it goes back to
false when the round ends, the map changes or the server returns to the lobby.
`LastLightController` draws IN THE LIGHT from it and measures nothing itself.
Over the same stretch the arrow is the extraction's: PuzzleService's waypoint
writer neither points it nor takes it down while `FL_WaypointLabel` reads
`Extraction.Label`, because IN THE LIGHT, the beam and GET TO THE FLARE are all
keyed on that label, and a loot room opened in the last forty seconds would
switch them all off while the bell still extracts whoever stands in the light.
ExtractionService takes the arrow down itself on `roundEnded`, `mapChanged`,
the lobby and the next round's wave 1.

### `Events/OpenGround.lua`, a plain module
```lua
OpenGround.warm()                                        -- 4 s after a round's prep opens; once per map; yields a frame
OpenGround.find(near, far, keepOff?, clear?): (Vector3?, string)  -- one place a path gets to, or why not; yields
OpenGround.look(near, far)                               -- each wave: has up to 3 places ready for `reached`
OpenGround.reached(near, far): { Vector3 }               -- known to be reachable; never yields
OpenGround.walk(to): number?                             -- how far on foot from the team, nil for no way; yields
```
Where the flare and a supply drop go on a map with no `Events/SupplyDrops`: the
candidates of Campaign's own finder (`Sites.gather`, asked for the whole map) that are
level, dry, roomy and open to the sky, and that `PathfindingService` reaches from the team
in 500 studs or less, at most 5 paths at a time. Nothing on a map under a roof
(`indoors` or `wayOut` in MapConfig). `Support.dropPoints` never contains any of it: Campaign's
towers read that. ExtractionService asks 10 s before the flare and holds the flare for up to 8 s
while the answer is coming; no way, no flare.

### `Events/JobService.lua` → `"JobService"`
```lua
JobService:isOn(): boolean
JobService:current(): string?                    -- "Signal", "Power" or "Nest"
JobService:tally(): { done: number, asked: number }
JobService:refuses(definition): boolean          -- RandomEventDirector's `eligible`: this event waits for the job
JobService:heldLight(light): boolean?            -- what a lamp was before a job put it out
JobService:add(module)                           -- one more job
JobService:test(key, argument): (string, string) -- TestSwitches' Job:<id>
```
What the radio asks for in Classic: in the break after waves 2, 5 and 8 one of `Events/Jobs/*.lua`, for 90, 100 and
110 s at most and never into the 6 s before the next boss. What a job is made of is at the head of the file. It waits
while a boss stands, while half of those alive are down and while a random event without `besideJob` is on, and is let go
with less than 45 s left. Done: $60 and one bonus goal (75 XP) for everybody taking part; not done: nothing. With no
place for any of them the kill goal (`BonusObjective`) comes with the next wave, unless it has been.
The screens read `GA.JobId`, `JobName`, `JobNoun`, `JobTarget`, `JobCount`, `JobEndsAt` and the thing tagged
`Attributes.JobGoalTag`. Everything it builds is in `Workspace.FL_Jobs`, which is there from prep to the end of the round.
Numbers and the switch: `ClassicConfig.Jobs`.

| job | what it is |
|---|---|
| `Jobs/Signal.lua` | THE SIGNAL: a circle to stand in, with an antenna in it (`Assets/AntennaModel.lua`). At the half the wave's next wall comes; at the end a supply drop lands there |
| `Jobs/Power.lua` | THE POWER: a generator that dies and takes the lamps within 160 studs and the sky with it; holding USE pulls the cord (8 s alone, two are 1.6 times and three 2.2 times as fast). The lamps come back on every end. `Level/StationSpot.lua` finds a level place for it with room to walk past, `Assets/StationModel.lua` is the machine |
| `Jobs/Nest.lua` | THE NEST: one of SleeperService's, of 4, 6 or 8 by the size of the team, with a sign over it for as long as they sleep |

### `Events/JobPlaces.lua`, a plain module
```lua
JobPlaces.find(near, far, room): (Vector3?, BasePart?)   -- the floor of a place, and the item pad if it is one; yields
```
Open ground first, then the map's free item pads, then the floor under the horde's spawn nodes, each with room to eight
sides and a path. Off the workbench, the boards, the generator, the flare and the shut loot room.

### `Round/WorkHolds.lua`, a plain module
```lua
WorkHolds.offer(tag, work)      -- USE is held at anything with this tag; the prompt reads Attributes.Work off the thing
WorkHolds.offerSelf(work)       -- at the place where one stands; one of these, the boards'
```
What a round puts into the world to be worked at, without a branch in SurvivorService for each: a generator, the stack of
boards, a doorway. A `work` says how long it takes, how much of it is done and what comes of it; the file's head has all of it.

### `Events/DarkWave.lua` → `"DarkWave"`
```lua
DarkWave:now(): boolean                     -- TestSwitches' Dark
RandomEventDirector:certain(id): boolean    -- a `quiet` event the round has promised, beside any drawn one
AtmosphereService:failLight(seconds)        -- the sky's light goes once, holds and comes back
```
Four seconds into wave 13 (THE LIGHTS ARE GOING) it starts `Events/Events/LightsWalk`
for certain: the map's lamps go out one by one toward the team, or the sky's light fails for
4 s where there are no lamps near. Nothing while a blackout has them already.

### `Level/AlarmService.lua` → `"AlarmService"`
```lua
AlarmService:canArm(centre: Vector3): boolean
AlarmService:arm(centre: Vector3): boolean      -- Events/Events/CarAlarm; at most 2 a round
AlarmService:tally(): (number, number, boolean) -- cars or windows here, armed so far, one going off
AlarmService.namesCar(name: string): boolean
```
Finds the map's cars by whole words in their names as the map loads (a slice a frame; the
Output lists them), or on a map without any the windows that break. An armed one shows a small
red light; a bullet or a swing on it (`DestructionService:watch`) sets it off for 25 s, and the
nearest Commons within 150 studs walk to places beside it (`InfectedBrain:lureTo`). One more hit
stops it. What it puts up stands in `Workspace.FL_Alarms`; the map's parts are never written to.

### `Round/WallyService.lua` → `"WallyService"`
```lua
WallyService:onPrep()                              -- RoundService, between clearPlaced and the prep restock
WallyService:resolve(): boolean                    -- RoundService, inside endRound on a Victory
WallyService:madeIt(): boolean                     -- ProgressionService, for Xp.Wally
WallyService:claim(player, target)                 -- SurvivorService, interact on the FL_Wally tag
WallyService:setDown(player, aim): boolean         -- ProjectileService, THROW with him in hand
WallyService:releaseFromSlot(player): Model?       -- InventoryService:dropWeapon, any exit from the slot
WallyService:nearest(origin, range, claimant?)     -- InfectedBrain, the turret contract
WallyService:damage(model, amount): number?        -- InfectedBrain, a landed claw
```
**Wally the Night-Light**: a small walrus night-light placed at prep on a free
`FL_ItemSpawn` pad 80-160 studs along the route (reserved from restocks). Taken
into the THROWABLE slot as `Enums.Throwable.Wally` (whatever was there drops);
never spent — THROW sets him down ahead, or at the carrier's feet at the edge of
something high. He drops where his carrier goes down, is pinned, dies or leaves;
a drop with no floor sends him home. If what he stands on is broken away he
comes down with it. On the floor Commons with nobody nearer claw at him (300
health, attacker cap, landing grace), and one that cannot get at him goes back to
people after three seconds; smashed is gone for the round. His glow fades with
`AtmosphereService:getProgress`. In one piece at Victory: `RoundEnded.wally`,
LIGHTS ON, WALLY MADE IT on the verdict, and `ProgressionConfig.Xp.Wally` for
everyone, named on the award card (`ProgressionConfig.Bonuses.wally`). Numbers
in `WallyConfig`; off in Versus. A supplied model of any size will do: his clones are
brought down to `WallyConfig.Size` on the floor and `HandSize` in a hand.

What a player is told of him: the prompt's second line says what he is for, the
team hears it when he is found, the `wally` tip (`LessonConfig`) says how to set
him down, and LIFELINE stands a beacon with his health over him while he is hurt.

**He gets you up when you are alone** (docs/SOLO.md). SurvivorService asks `mayHelp` as somebody with nobody else in the
round goes down, and owns the clock; `beginHelp`, `stepHelp`, `endHelp` and `gotUp` are what he does meanwhile, and
`Round/WallyHands.lua`, a helper, is what is seen and heard of it. `WallyConfig.Alone`.
`Round/AloneBook.lua` (`"AloneBook"`) writes the last wave that began with nobody else in the round into `FL_AloneWave`,
which stays until the next round begins. The two orders with `alonePer` count by it (`ProgressionConfig.deltaAlone`).

### `Round/GunBench.lua` → `"GunBench"`
```lua
GunBench:adopt(map, root)                   -- MapService.load, before the map's parts are counted
GunBench:place()                            -- LevelService:placeSurvivors, before anybody stands on a spawn
GunBench:use(player, target)                -- SurvivorService, interact on the FL_GunBench tag
GunBench:isAt(player): boolean              -- GunsmithService, before it changes a gun in somebody's hands
GunBench:isNear(point, clear): boolean      -- whoever looks for floor to put something on
GunBench:settle()                           -- LevelService:restockItems: ends a search that still runs
GunBench:isOpen(): boolean
```
The gunsmith's workbench as a thing in the world: one a map in Classic and Campaign, open in the
preparation and the breathers. Its place is the map's (`Level/BenchSpot.lua`, a plain module: the
author's part `MapConfig.GunBench.PartName`, or a search that runs 2 ms a frame, once a map, and has no
chance in it), the bench itself the round's: `Assets/GunBenchModel.lua` builds it straight in Workspace
as the survivors get their places, and it goes at `roundEnded`. One unseen part called `Wall` is solid,
a second one in the `Shattered` group is there for the horde's rays only. Everybody at it is got up 3 s
before a wave, by a hit, off their feet, 8 studs away, and with the round.

Whatever is put on a floor in the preparation or later keeps off it: the light towers and open ground
(`Campaign/Sites`, `Events/OpenGround`), the towers' puzzles, supply drops (`Events/Support`), Wally,
item pads (`ItemPlacer`; the game's own ones are laid again, `LevelService:clearStartPads`) and a
player's turret. Anything new that looks for floor asks `isNear`.

### `Level/LootRoomDressing.lua` (a plain module, PuzzleService's)
```lua
LootRoomDressing.prepare(ask)  -- PuzzleService:arm, for a gate with `dress` in PuzzleConfig (Zombieville's: "Volt")
LootRoomDressing.open()        -- openTheRoom: the power is back
LootRoomDressing.clear()       -- PuzzleService:clear, and by itself when the map goes
PuzzleService:debugPowerAll(player): (boolean, string) -- TestSwitches' LootRoom
```
Furnishes a loot room its author left bare. `Level/RoomMeasure.lua` walks the room with rays from the
loot to the gate and says where its floor, walls and ceiling are, in the room's own frame; the plan
then gives each thing of `WISHES` its best place until the room or the budget (`MOST_PARTS`) is used
up, and in a building of more than `BIG` studs of floor those of `MORE` too (`MOST_PARTS_BIG`); `Assets/VoltShop.lua` is what there is to put in, each thing with its sizes. All of it is a thread
that takes 2 ms of a frame. The one model, `Volt Stock Room`, stands straight in Workspace and not in
the map, like the workbench, so nothing that breaks, arms, counts or searches a map's parts meets it.
Solid are only unseen boxes called `Wall`. Another room gets a module like VoltShop, a row in `STYLES`
and a word in its map's gate. Money that lies more than `APART` studs from the weapon is laid beside it,
in the copy that is played.

### `Level/ShutRoom.lua` (a plain module, PuzzleService's)
```lua
ShutRoom.shut(ask)             -- PuzzleService:arm, for a gate with `shut` in PuzzleConfig; not in EVERY MAN
ShutRoom.openings(now)         -- where the other doorways are, nil until they are measured
ShutRoom.holds(point): boolean -- whether a place is cut off by the shutters
ShutRoom.open()                -- openTheRoom: all of them go up with the gate
ShutRoom.clear()               -- PuzzleService:clear, and by itself when the map goes
```
Roll-down shutters in every way into a loot room besides its gate, measured on every floor of the room's
model, in one model `Volt Shutters` straight in Workspace. None comes down on anybody. A survivor who is
inside all the same is set down before the gate, an infected outside the nearest doorway. Whoever places
something for others to reach, or a body, asks `holds`: SpawnPlacement, ItemPlacer, VersusService and
WallyService do.

### `Director/SleeperService.lua` → `"SleeperService"`
```lua
SleeperService:getNestCount(): number
SleeperService:forceNest(): boolean   -- debug only; still obeys the rules
SleeperService:hunt(model: Model)     -- keeps one body on the team until it sees somebody (a wall's)
SleeperService:roomFor(size): number          -- how many of so many there is room for now, 0 for none
SleeperService:layFor(size, near, far): nest?    -- Jobs/Nest; a nest of that size now, or nil
SleeperService:isAsleep(nest): boolean
```
One of a nest breathes (`AudioConfig.Infected.SleeperBreath`, looped on its body, words for it
once from 30 studs), and they wake with a shriek of their own (`SleeperWake`).

**Sleepers**: nests of Commons laid asleep, heads bowed, beside an ammo crate or
an item shelf 70-220 studs from the team and out of sight. From wave 4 a wave
start rolls for one; a Blackout or Power Failure rolls for up to two. A nest
wakes as a group, after a 0.6 s rise, on gunfire within 46 studs, a survivor
walking into one (closer while crouching), a sleeper being hurt, the lights
coming back on (every nest at once; not when Campaign's POWER ON is what
stopped the dark), or after 75 s on its own. Numbers in
`DirectorConfig.Sleepers`; off in Versus. In Campaign no nest is laid within
`CampaignConfig.Towers.NestClearance` (80 studs) of a lit light tower
(`CampaignService:getLitPositions`), and the crates and shelves nearest to where the
team is going next, the next tower or what its puzzle wants found, come first
(`TowerClear`, 25 studs, keeps the spot itself free).

A sleeper is an ordinary tracked Common put to sleep with
`InfectedService:setDormant(model, true)` (its brain paused, its head bowed by a
C0 write; a third argument leaves the head up, for `Events/Caller`). `InfectedService:getDormantCount()` is what lets the Director leave
sleepers out of the horde it paces, and the maroon reaper skips them. They do
count toward the Commons ceiling, and a nest is only laid when the active horde
keeps `HordeHeadroom` of room.

### `Level/LevelService.lua` → `"LevelService"`
```lua
LevelService:getFlowDistance(position: Vector3): number
LevelService:getSurvivorFlow(): number         -- the furthest-ahead survivor
LevelService:restockItems(report: {}?): number -- stock the sections near the team; report fills one row per section
LevelService:getSpawnNodes(): { BasePart }
LevelService:getSafeRooms(): { Model }
LevelService:setObjective(text: string)
LevelService:onSafeRoomReached(room: Model)
LevelService.chapterChanged: Signal
LevelService:getStarts(): ({ Vector3 }, boolean)   -- every place a survivor starts from; whether they are the map's own
LevelService:clearStartPads(taken)          -- lays the game's own pads again, clear of what `taken(point)` says
```
`restockItems` stocks the areas and the stretches of route near the team, and at
the two ends of the map a team is never too far from the first or last stretch
(docs/MAPS_AND_CRATES.md, *Restock sections*). When a map loads with fewer than
`DirectorConfig.ItemPlacement.SpawnPads.MinNear` of its own `FL_ItemSpawn` pads
near the survivor spawn and in reach there, it lays up to four pads of its own
through `Level/StartPads.lua` (a plain module: `near` counts the map's, and
`studio-scripts/MapAudit.lua` asks it too; `lay` finds open floor on foot from the
spawn, and where there is none looks again by looser rules, down to the floor the
team itself stands on; `choose` spreads the pads over it; `told` counts what was
turned down) and says so in one Output line. They live in the live map's copy, so
they go with it.

Flow distance is measured along an ordered chain of `FlowNode` parts tagged with
`CollectionService`. Everything about the level is discovered from tags and
attributes so a hand-built map drops in without code changes:

| Tag | Meaning |
|---|---|
| `FL_FlowNode` | ordered by its `FL_Order` attribute; defines the level spline |
| `FL_SpawnNode` | a legal infected spawn point |
| `FL_ItemSpawn` | a candidate pickup location; `FL_Slot` attribute optional |
| `FL_SpawnPad` | the game's own: an item pad it laid near a bare spawn. Never tag one by hand; Wally, the light towers and the puzzles do not see it |
| `FL_SafeRoom` | a model containing a `Door` part; `FL_Index` attribute |
| `FL_PanicTrigger` | touching it starts a panic event |
| `FL_BossZone` | Tank/Witch may be placed here |

### `Assets/PlaceholderFactory.lua` → `"PlaceholderFactory"`
```lua
PlaceholderFactory:buildInfectedRig(kind: string): Model
PlaceholderFactory:buildWeaponModel(weaponId: string): Model
PlaceholderFactory:buildViewmodel(weaponId: string): Model
PlaceholderFactory:buildPickup(slot: string, itemId: string): Model
PlaceholderFactory:buildLoosePickup(slot: string, itemId: string): Model   -- the same item off the floor: for a back, a hand or the air
PlaceholderFactory:buildTestMap(): Model
PlaceholderFactory:ensureAssets()
```
Builds everything procedurally from parts, at runtime, in code — no `.rbxm`
files. Rigs are proper R15-named part hierarchies with `Motor6D`s so
dismemberment works on them exactly as it will on the user's real models.
Silhouettes must be distinguishable at a glance: a Tank is huge, a Boomer is
round, a Hunter is crouched, a Charger has one enormous arm.

What a pickup nobody supplied looks like is `Assets/PickupModels.lua`: a table of
parts for each of the defibrillator, the pills, the adrenaline, the throwables and
Wally, and a crate for an id nothing knows. `buildPickup` finishes one with its
root, its marker on the floor and its glow. The defibrillator is the one players
see on every map, because no map places one. A supplied model wins over all of
them, wherever it is shown.

`buildTestMap` produces a small but genuinely playable level — a start safe
room, three connected sections with cover and elevation, a panic-event
crescendo, and an end safe room — fully tagged per the table above.

A weapon nobody supplied is the plain shape of its class, but for the Glock 18 and the
Sawn-Off. `Assets/WeaponModels.lua` has a whole model of each, and `buildGun` asks it by
weapon id before it goes by class.

A gun made for this game in Blender comes into the place through Studio's importer, from
`models/`. `Assets/ImportedModels.lua` finds it at boot, before anybody looks a weapon
up, works out from where its meshes lie how it was put down, and gives it its Grip,
Muzzle, Sight and Support. From there on it is a supplied model like any other, whose
meshes also say which of them move by themselves and about what.

What the Campaign's two films are made of comes the same way: the living room in one file, the
street and the helicopter of the escape together in another. `Assets/ImportedRoom.lua` and
`Assets/ImportedCutscenes.lua` say what is in them, and `Assets/ImportedSet.lua` finds each set
before the guns, in Assets, in any folder of it or in the Workspace, looks at each piece by
itself, and lays the good ones into `ReplicatedStorage.FL_LivingRoom`, `FL_IntroStreet` and
`FL_EscapeHelicopter`, each in its own frame (`Shared/Util/FilmPieces` has the folders and what is
written on the pieces). The import itself is taken out of the running game. Where each piece
belongs is in `Assets/ImportedRoomPieces.lua` and `Assets/ImportedCutscenePieces.lua`, which
`models/pack_room.py` and `models/pack_film.py` write. A file whose pictures were changed comes out
under the next number, with letters behind the names of the pieces that have another one (`called`): so
the newer of two imports is the one used, and an older one is known. That is how the helicopter with a
red cross on it is told from the one without (`FL_Repainted`), and `Effects/CutsceneHelicopter.lua`
covers the cross where only the old one is there. How a file was put down, all of them read out
of `Assets/ImportedPlacing.lua`.

## Client modules

Root: `src/client/` → `StarterPlayer.StarterPlayerScripts.Client`
Same Registry pattern, same lifecycle.

| Path | Registry name | Owns |
|---|---|---|
| `init.client.lua` | — | bootstrap |
| `Input/InputController.lua` | `"InputController"` | keybinds, forwards intent, exposes `Signal`s per action |
|  | | *a slot is asked for on the press and answered a round trip later. `getAskedSlot()` is the one asked for meanwhile, `slotAsked` fires on the press, and `slotDropped` if it is not coming (a second without an answer, or on the floor). Whatever shows which slot is chosen asks it first, or it is a round trip behind a thumb going through the weapons. `getUnanswered()` is every request still on its way, for the hands: a gun and then a medkit is that gun until the kit is there.* |
| `Input/IdleController.lua` | `"IdleController"` | whether anybody is at the controls: a minute with no sign of them on their feet in a round, or 25 seconds while others wait for their READY, and it sends `SetIdle` |
| `Input/ItemUse.lua` | `"ItemUse"` | what of the player's own is being used: `getUse()` (Self or Friend, seconds gone, seconds in all), `began`, `ended(kind, done)`, `taken(itemId)`; `getOffer()` is what HEAL would use, held still so it does not blink; `press()` and `stop()` are HEAL and STOP. The server decides everything; this only keeps its clock |
| `Input/SlideController.lua` | `"SlideController"` | the slide of whoever plays here: when one starts, the `LinearVelocity` that moves the body for as long as it lasts, and every way it ends. `isSliding()`, `canSlide()` (a press on CROUCH now would start one) and `readyChanged`. The curve is `Shared/Util/SlideMotion`'s, a pure module, and the numbers are `GameConfig.Slide` |
| `Input/LegRoom.lua` | `"LegRoom"` | keeps people from walking between the legs of a Tank, a Metallic or a Bacteria Monster: a part nobody sees, on this machine only, that lets go rather than push anybody into a wall or off an edge. Where those legs are is `Shared/Util/BigBody`'s, which also ends a slide at them, here and on the server |
| `Input/SlideTackle.lua` | *(none — a helper)* | the Commons a slide is about to go through: asks the server for them and lets the body past meanwhile |
| `Effects/SlideDust.lua` | *(none — a helper)* | the dust at the feet of whoever is sliding, in half the color of the floor |
| `Weapon/WeaponController.lua` | `"WeaponController"` | fire loop, bloom, reload, ammo prediction, sends `FireWeapon` |
|  | | *ammo is PREDICTED here. Anything drawing a count reads `getAmmo()`/`getWeaponId()` for the slot `getActiveSlot()` reports, and repaints on `ammoChanged`/`weaponChanged`. Reading `LA.PrimaryAmmo` for the gun in hand puts the counter a round trip behind the muzzle flash — and a local Studio server has no round trip, so it looks perfect while you test it.* |
| `Weapon/ViewmodelController.lua` | `"ViewmodelController"` | first-person model, sway, bob, recoil kick, muzzle flash |
| `Weapon/HealHands.lua` | `"HealHands"` | the hands that use a medkit, pills or adrenaline in first person, drawn from `ItemUse` and from nothing else, so they end when the use does. One render step after the gun, which it lowers without the gun's controller knowing; `makeWay(seconds)` gives the gun the picture back. `Weapon/HealPose` is where everything is at any share of the time (pure numbers), `Weapon/KitModel` opens any medkit by pressing two copies of it to half their depth |
| `Weapon/GunMotion.lua` | *(none — a helper)* | the pieces of a gun that move by themselves in first person: each kind of gun a file of its own in `Weapon/Guns/`: `BreakOpen` (barrels that tip open, hulls, shells), `Magazine` (slides and bolts, magazines, the left hand), `Shells` (shell after shell, pumped or not), `Pair` (two pistols), `Staged` (all that are loaded like no other: revolver, flare gun, launcher, belt, bolt; each is a table of moments in `Plays`), `Held` (how large and how near one with a stock is), `Lights` (the glowing vials that say what is left), `Charm` (what swings), on top of `Rig` (the pieces, both arms, and where they are). Only a gun out of Blender has any (`Assets/ImportedModels` marks them, `Shared/Util/GunPieces` names them). It keeps no clock: WeaponController says what is in the gun and how far a reload has got |
| `Effects/CameraController.lua` | `"CameraController"` | FOV, aim transition, shake, recoil, hit-stop |
| `UI/HudController.lua` | `"HudController"` | survivor panels, ammo, item slots, objective; steps BLEED BARS (`UI/BarFx.lua`). `getSurvivorColor(player)` and `getSurvivorMark(player)` are who somebody is, for everything else that draws them |
| `UI/TeamPanel.lua` | *(none — a helper)* | the one word on a survivor panel, in order of what matters most (UP IN 3, HELP!, BLIND, B&W, AFK, and on a teammate with nothing wrong RELOADING, NO AMMO, LOW AMMO or what is in their hands), and its colours; three small marks beside a teammate's panel for a kit, pills and something to throw, not on a phone; it gives the name what that word leaves, and strikes out a dead player's |
| `UI/RivalsKit.lua` | *(none — a helper)* | EVERY MAN FOR THEMSELVES: how many lives somebody has, the dots that say so, and what the clock at the top counts to |
| `UI/KillTally.lua` | *(none — a helper)* | the number of kills at the end of each survivor panel, off `FL_RoundKills`; yours has a skull and a beat, larger at 25, 50, 100, 150 and every hundred. `skull` is the drawing, which the results use as well. `KILL COUNTER` in SETTINGS |
| `UI/Identity.lua` | *(none — a helper)* | a player's name as every screen prints it: capitals, in their colour, with their number in front when PLAYER COLORS is on COLORBLIND |
| `UI/HelpClock.lua` | *(none — a helper)* | the seconds until whoever is helping a survivor is done, and who that is, for the panel, the status card and LIFELINE, and how much is left of a hold for the prompt's bar. It stands still while a claw holds the revive up and never goes back |
| `UI/ItemIcon.lua` | *(none — a helper)* | the hotbar tiles' pictures: each item drawn from its own model in a ViewportFrame, in its own colours and textures, on a lighter plate, with its state in the tint and the plate; a gun is turned by `Shared/Util/ModelFacing`, which first person and `PlaceholderFactory` ask as well, so a picture and both hands always agree (`WeaponConfig.modelRotation` corrects all three, and the gun in `UI/WeaponPreview`; `iconRotation`, which only pictures read, is for the four Classic Tools Roblox holds itself); an empty slot's small dim sign is borrowed from `UI/PadGlyph`; built only when a slot's item changes; see `docs/LOOK.md`, and `studio-scripts/IconSheet.lua` to see them all |
| `UI/CrosshairController.lua` | `"CrosshairController"` | spread-driven crosshair, in the player's own style (`setStyle`; the spread is not theirs to change); `sample(parent)` draws the picture of it in SETTINGS. For a gun with a `scope` in WeaponConfig it says when the eye is at it, and `getScope()` how far |
| `UI/ScopeView.lua` | *(none — a helper)* | what that eye sees: a round picture with a mil dot cross, black round it out to the edges of the glass, its middle lit in the player's crosshair color, and a soft shadow when the view swings. CrosshairController steps it. The gun is not hidden meanwhile: `ViewmodelController` holds it down out of the picture, so its bolt is still worked and heard and a shot starts from its muzzle |
| `UI/HitmarkerController.lua` | `"HitmarkerController"` | hit / headshot / kill marks + damage numbers (a head hit orange, gold when it killed, heavy pops, one boss damage stack per body); builds and steps THE RUN rail (`UI/KillRun.lua`) and CRIT & CONFIRM's kill diamond and struck-through kill tag (`UI/KillConfirm.lua`) |
| `UI/PromptController.lua` | `"PromptController"` | interact prompts and hold progress, in the same words on every device; what taking something would drop; not what is only near and behind a wall (`Util/ReachClear`); a used crate's EMPTY · BACK IN 94; what broke a hold off; SHOVE NICK FREE; GIVE PAIN PILLS TO NICK; the taps of somebody held with nobody left to come; on touch the prompt is the button, sized to its own words |
| `UI/Refusal.lua` | *(none, a helper)* | what a press that did nothing sounds and looks like: one sound, at most twice a second, and a short jolt of the piece it was about (a red edge only under REDUCE MOTION) |
| `UI/BoardsController.lua` | `"BoardsController"` | boards in Classic: `offer(root)` for the prompt, the words on sets and stack (each screen writes its own, on its own copy of `Attributes.Work`), the pale planks, the count beside the slots. Started after PromptController |
| `UI/CalloutController.lua` | `"CalloutController"` | pings and messages: a tap on PING asks the server to mark what is under the crosshair, a hold opens `UI/CalloutWheel.lua`, and what comes back (`Remotes.Event.Callout`) is drawn as a mark on the thing or a chip over the speaker, and so is what survivors say by themselves (`VoiceService`; the SURVIVOR CALLOUTS setting). `SurvivorService` decides what was pinged and what it is called, with `Shared/Config/CalloutConfig.lua`, and sends it to the pinger's own side only. Ten seconds between two messages (`CalloutConfig.LineEvery`, Roblox's rule), during which the wheel opens dimmed and counts; pings keep their 1.6. Marks keep off LIFELINE's beacons, the waypoint's arrow and the countdown, each of which says where it is (`getBoxes`, `getCountdownRect`) |
| `UI/SubtitleController.lua` | `"SubtitleController"` | callouts and captions, one line at a time. A line of rank 2, somebody in trouble, goes in front and cuts the running one short, which comes back after it; while nobody is speaking, also what a special infected is heard to do and which side it is on (`InfectedCue`, the INFECTED CAPTIONS setting) |
| `UI/PinCard.lua` | *(a helper)* | the words on the screen of somebody who is held: HUNTER HAS YOU, NICK IS 14 M AWAY, and TAP SHOVE while `FL_TearFree` says it would help. `OverlayController` draws them on its status card |
| `UI/OverlayController.lua` | `"OverlayController"` | vignette, incap/death screens (and who is getting you up, and in how long), the card of somebody who is held (`getCardBox` is where that card stands, down or held, for the marks that keep off it), chapter cards, bile, and when `UI/LensBlood.lua` draws |
| `UI/KilledBy.lua` | *(none, a helper)* | what got you: A CHARGER GOT YOU, A ZOMBIE GOT YOU, YOUR OWN BLAST GOT YOU, and by name in EVERY MAN. It listens to the kill feed, whose word may come before the state or after it. A teammate is never named, and what nobody knows stays YOU ARE DEAD. `UITheme.Death.NameKiller` |
| `Effects/ImpactController.lua` | `"ImpactController"` | tracers, impact sparks, and what a round leaves in a surface: a pit in a broken rim, by material, or a splat of paint |
| `Effects/MuzzleFlash.lua` | *(none — a helper)* | the two frames of fire at the end of a barrel, in your own hands (`ViewmodelController`) and in a teammate's (`ImpactController`): its shape by the weapon's class, its size by `muzzleFlashSize`, its color by `tracerColor`, no two shots alike, and in your own hands never over what is in the sights |
| `Effects/GoreController.lua` | `"GoreController"` | everything a `GoreEvent` shows: blood, wounds, cut ends, meat; see **Blood, wounds and meat** |
| `Effects/HitFeel.lua` | `"HitFeel"` | your own shot, on the frame you fire it: the puff, the thud and the jolt of what this screen has it meeting, the sparks, the hole and the knock on a wall, and which of the server's effects are its echo; see **What a hit does to a body** |
| `Effects/Rumble.lua` | *(none — a helper)* | the buzz of a phone or a controller for your shots, your kills and what lands on you, ten a second at most; `CameraController` calls it, and VIBRATION in SETTINGS turns it off |
| `Effects/OutlineController.lua` | `"OutlineController"` | teammate and item silhouettes, and the Campaign's next thing to do (`UI/CampaignGuide`) |
| `Audio/MusicController.lua` | `"MusicController"` | Director-driven music cross-fades. In a wave of Classic and Campaign: the bed while it is quiet, the pulse from the howl on, the drums with the wall. At the gunsmith's bench a track of its own in the place of the bed. In Classic the drums get heavier with the parts of the round (`ClassicConfig.Music.Drums`), from wave 13 on there is no soft bed under a wave (but in its opening silence, in a hush and while a Witch cries), and once the flare of Last Light burns the Tank's track plays. Nothing of it under the main menu |
| `Audio/Buses.lua` | `"Buses"` | the five sound groups and what turns each one; see **The five sound groups**, under `Audio/AudioService.lua` |
| `Audio/SoundCut.lua` | *(none — a helper)* | ends a trimmed recording (`AudioConfig`'s `length` and `fadeOut`) for the sounds a client plays out of a pool: the gun in your hands and the interface |
| `Audio/SoundCheck.lua` | `"SoundCheck"` | fetches every id of the bank once, guns first, says which did not come, and has the cues of a refused one play their old sound (`Shared/Util/SoundStandIn`; the server asks for itself in `AudioService:start`) |

Client rules:
- The client may **predict** its own muzzle flash, tracer, recoil and ammo count
  immediately on click, and which of its guns is in hand immediately on the key,
  then reconcile from the server. It must never predict a
  kill, a hit number, or a state change. A shot the server refuses changes no
  attribute, so `BallisticsService` also publishes how many it has dealt with
  (`Attributes.Player.ShotsHeard`, ten times a second at most), and the counter goes
  back to the server's number once that is every shot sent.
- Every `ScreenGui` is built in code (no `.rbxmx`), parented to `PlayerGui`,
  with `ResetOnSpawn = false` and the `DisplayOrder` from `UITheme.DisplayOrder`.
- All UI reads colour, size, font and timing from `UITheme`. No literal colours.
  `docs/LOOK.md` is the map of which number does what.
- One `RunService.RenderStepped` connection per controller, maximum. A
  survivor's joints are posed in `RunService.PreSimulation` instead, by
  `SurvivorPoseController`, and by `Effects/StandInJoints` while a joint of a copy
  in the escape is turned. The Animator writes every joint's `Transform` just
  before PreSimulation fires, so a pose written there has the last word for this
  frame; written in RenderStepped it would land a frame late or be overwritten.
  `Input/SlideController` is the third and last file to use it, and writes no joint:
  the speed it asks the body for has to be there before physics takes the frame.

---

# Addendum — round-based modes, matchmaking, atmosphere

This supersedes the campaign/safe-room model in the sections above (the old
chapters, not today's Campaign mode). **There are no safe rooms and no
chapters.** A Classic round is a fixed 15 minutes of holding out against fifteen
escalating waves, defined in `Shared/Config/GameModeConfig.lua`. A Campaign round
has no clock: it climbs Classic's first fourteen waves and then overtime, until
POWER ON swaps what is left for the finale's three waves, and it ends when the
team escapes or is wiped (see `Round/CampaignService.lua` below).

That changes what the Director is *for*, but not what it *does*. The wave schedule
decides WHEN pressure happens; the Director still decides WHAT and HOW MUCH inside
each wave, still reads team intensity, still refuses to spawn in someone's field of
view, and still places items based on how badly the team is hurting. It works
inside a wave's budget instead of inventing its own pacing.

## New server modules

### `Round/RoundService.lua` → `"RoundService"`
Owns the round lifecycle in every mode. Replaces LevelService's old chapter loop
entirely. Versus rides its clock (VersusService), and Campaign is a handful of
branches behind `getMode() == "Campaign"`; CampaignService (below) owns the
objectives and tells it what to say, how hard to lean and when the finale begins.
```lua
RoundService:startRound(mode: string)
RoundService:endRound(outcome: string)          -- Enums.RoundState
RoundService:getState(): string
RoundService:getWaveIndex(): number
RoundService:getWave(): WaveDefinition
RoundService:isBreather(): boolean
RoundService:getTimeRemaining(): number          -- to the end of the whole round
RoundService:getWaveTimeRemaining(): number      -- to the end of the current phase
RoundService:getElapsed(): number
RoundService:skipTo(wave: number): boolean       -- a test's: on to the break before that wave; Classic and Versus, forward only
RoundService.waveChanged: Signal                 -- (index, definition)
RoundService.phaseChanged: Signal                -- (isBreather, index)
RoundService.roundEnded: Signal                  -- (outcome)
```
- Drives `Attributes.Game.RoundState`, plus new attributes `FL_WaveIndex`,
  `FL_WavePhase` ("Prep" | "Active" | "Breather" | "Over"), `FL_RoundEndsAt`,
  `FL_WaveEndsAt` (both absolute `workspace:GetServerTimeNow()` stamps so the
  client can render a smooth countdown with no per-frame remote traffic).
- Applies `GameModeConfig.Classic`: prep window, per-wave population and spawn-rate
  scaling handed to the Director, boss releases at wave start, breather restock and
  dead-player respawn.
- `startRound` loads the map, asks for a body for everybody in the match at once,
  and gives those five seconds; then the clock starts and the prep begins, without
  whoever is still loading. Until it does, nothing on the clock runs
  (`isSettingUp()`). A survivor whose body has still not come after 20 seconds no
  longer counts as somebody who could save the team (`canTeamRecover`), and a body
  that comes after its player has left the round is taken away as it arrives.
- Team wipe ends the round immediately. Surviving the last wave is a Classic
  Victory; a Campaign round is won only by its escape, when CampaignService ends
  it.
- After `endRound` the results poster has `GameModeConfig.resultsTime(mode)` to
  itself: `Matchmaking.ResultsDuration` (8 s), `CampaignResultsDuration` (20 s)
  after a Campaign, or `MatchResultsDuration` (14 s) when the last half of a VERSUS
  match was lost, because who won the match is only said on that poster. Then a Classic or Versus win opens the map vote, if anybody is left in
  the match to play the next one, and the lobby counts down to the next round off
  each player's last pick. A wipe, and every Campaign round win or lose, instead
  sends the team back to the main menu
  (`FL_LeftMatch`, `ReturnToMenu`) with no vote, so nothing starts until somebody
  picks a mode. Who goes is settled as the round ends. After a Campaign round it is
  everybody in the match; after a wipe, everybody but those who picked a mode while
  it ran and never got a body in it, who were promised the next one. Whoever
  picks a mode before the send-home (MatchmakingService calls
  `onModePicked(player)`), or sends LeaveMatch, is left out of it: PLAY AGAIN on
  the poster does both. MatchmakingService forgets the picks of everybody on that
  list (`isGoingHome(player)`, asked on `roundEnded`, inside `endRound`), and until
  the post-round window is over only the picks it kept and those made since count
  in the lobby's tally, as a head or as a vote. A Versus half time does neither.
  The lobby comes back at `PostRoundDuration` (30 s) after a win, and two seconds after the send-home
  after a wipe or a Campaign round. RoundService says when as the round ends (`restUntil`), and
  MatchmakingService's clock and its picks go by that.
- **Coming in late, and coming back** (docs/PAUSE_AND_LEAVING.md has the rules).
  MatchmakingService lets somebody into a running round and asks `letIn(player)`
  what becomes of them: `"in"` (they are on the team already), `"breather"` or
  `"wave"` (they watch, and join then: `_dropInWaiting`, at each breather and as
  each wave of Campaign's finale starts) or `"watch"`. RoundService remembers by
  UserId who used LEAVE MATCH out of the round, and what somebody had spent of it
  when they left the server; `returnSurvivor` gives that back to a player who
  returns (one who went before it had cost them anything gets a new body, as a
  newcomer does), and `isComingBack(player)` is how MatchmakingService knows to put
  them in as their client boots, and Campaign's escape to stand them up with the
  dead. `hasWayIn()` is whether anybody could still join the team: what the menu
  calls JOIN IN PROGRESS.
- `getMode(): string` names the mode the round is running. Campaign only (each
  refuses, or answers neutrally, in any other mode): `beginCampaignFinale():
  boolean` (POWER ON swaps the rest of the schedule for the three finale waves),
  `refreshObjective()`, `refreshBudget()`, `isCampaignCutscene(): boolean`,
  `getCampaignWave(): number` (the true count of waves fought; `FL_WaveIndex` is
  the stage, capped at 14 until the finale's 13, 14 and 15, and never under the
  stage at POWER ON: 14, 14 and 15 after one in wave 14 or later),
  `getCampaignFinale(): number` (which finale wave is under way, 1 to 3, off the
  schedule; 0 before POWER ON).
- Announces via `DirectorEvent` and `Subtitle` — **`Subtitle` currently has no
  server sender at all; RoundService becomes its producer.**

### How hard a night is (`Round/DifficultyVoteService.lua` → `"DifficultyVoteService"`)
```lua
DifficultyVoteService:begin()                    -- MapVoteService, the moment the map is known
DifficultyVoteService:isActive(): boolean
DifficultyVoteService:cast(player, id)           -- CastDifficultyVote; only while it is open, only a known id
DifficultyVoteService:consume(): string          -- RoundService, as a round starts: what it is to be
DifficultyVoteService:holds(mode): boolean       -- MatchmakingService, when its countdown is over
DifficultyVoteService:heldUntil(mode, at): number -- and for the time it tells the screens
```
EASY, MEDIUM, HARD and DEVIL are the rows of `HardnessConfig`; docs/DIFFICULTY.md has them as a table and
says what each number does. `HardnessConfig.current()` is the row of the running round on both sides, read
from `Attributes.Game.Difficulty`, which only `DirectorService:setDifficulty` writes, once, as a round
starts. Whoever joins late meets the same. Between rounds it stays what the last round was. In VERSUS and
EVERY MAN FOR THEMSELVES it is Medium, always. MEDIUM is 1 in every column: `scripts/audit.py` holds it.

- **The vote** is in Classic and Campaign (`HardnessConfig.Modes`), after the map's: 12 seconds. Whoever is
  in the match is asked; a vote from the menu counts its voter in, as one for a map does. A tie goes to the
  easier one. Nobody voted: MEDIUM, or EASY where nobody is past level `Newcomers`. Alone, the first press
  settles it. Settled (no vote still out could change it), 2 seconds are left, and somebody joining gets
  the rest of the time back. A voter who leaves takes the vote along; if the only ones who voted leave
  before the round, the others are asked.
- **The lobby waits for it** and for nothing else: `holds` is asked when the countdown is over, ends a map
  vote that is still open as the round's start would have, and says no as soon as the winner has stood for
  `Vote.Show` seconds. `endsAt` in `LobbyStateChanged` has the wait in it from the start.
- **A flip** to a mode without one closes it with no winner; a flip back opens it again with what had been
  said, for what is left of 30 seconds in all.
- **After a won Classic round** it follows the map vote, over the results and into the countdown after them.
  The next round begins when it always did, 50 seconds after the last (`scripts/audit.py`, rule 13).
- **A round that is forced to start** takes it as it stands.
- `HardnessConfig.Enabled` off: no vote, no remote is heard, every round is Medium, and what is paid has no
  `night`.
- **The pay** is `Economy/NightPay.lua`, a plain module: `win` times the win bonus (Dollars from
  EconomyService, XP from ProgressionService) and `scrip` (ProgressionService), for a won round, to whoever is
  alive at its end or got away and was in it for `HardnessConfig.Stay` of its waves. Both payloads say so in
  `night = { hardness, extra, scrip }`; it is in their sums already. `scripts/economy.py` holds what an
  evening on each of them earns against one on MEDIUM.

- **Alone in one's very first round** nobody is asked, and it is EASY (`TourConfig.PlayNow`, docs/SOLO.md).

### The six parts of a Classic round (`Round/StageService.lua` → `"StageService"`)
```lua
StageService:starts(wave: number): string?          -- the name of the part this wave opens, for its card
StageService:isEnd(wave: number): boolean           -- whether a part ends with it; never the last wave
StageService:finish(wave: number, seconds: number): string? -- in the break: the XP, and what is said about the next wave
StageService:test(key, argument)                    -- FL_DebugTest "Stage:<n>"
```
`ClassicConfig.Stages.List`: PREPARATION 1-3, ESCALATION 4-6, PRESSURE 7-9, SURVIVAL 10-12, FINAL STRETCH 13-14, FINAL
STAND 15. RoundService asks it, and does without where it says nothing (another mode, the switch off, an error).
The wave table is untouched: no part makes a wave longer, larger or harder. At the end of a part everybody who is
neither dead nor only watching is credited one `stages` (`StatsService:credit`), which `ProgressionConfig.Xp.Stage`
makes 30 XP, and the break after it restocks for certain, unless the night's modifier has no restock at all.
`FL_Stage` is the part the round is in, 1 to 6: the prep counts as part 1, and a break belongs to the part before
it. 0 outside a Classic round. `WaveChanged.stage` carries the name with the first wave of a part only.

What a Classic round is from its first wave to its last, for a player, is in docs/CLASSIC.md.

### `Round/FindService.lua` → `"FindService"`
What is found in a Classic round. It tells everybody, once a round, who took the loot room's gun
(`InventoryService.pickedUp`, ids from `PuzzleConfig`), and in one round out of four lays a gun with the paint `Gold` on
one of the map's own item pads in the break after wave 6 (after 9 when no pad would do), 40 to 160 studs from the nearest
survivor. `FL_Gold` marks it for as long as nobody has had it; the enchantment goes on through `EnchantService:apply` when
it is taken. It is the round's and never gets into a profile. Numbers and switch: `ClassicConfig.Finds`.
What a thing on the floor is called, for a prompt, a ping and this, is `CalloutConfig.pickupName(node)`.

### Every man for themselves (`Round/EveryManService.lua`, `Round/EveryManSpots.lua`)

```lua
EveryManService.schedule(count: number): { any }            -- the calm, then the stages; 3 players or fewer skip two
EveryManService:prepare()                                   -- RoundService, before the bodies: entries, spots, the light's middle. Yields
EveryManService:onPrep() / :onStage(entry)
EveryManService:isOver() / :stillIn() / :hasRoom() / :isAway(userId)
EveryManService:letIn(player: Player, door: boolean): string            -- "in" or "watch"
EveryManService:resolve(elapsed: number): any               -- everybody ranked; `RoundEnded.everyman`
EveryManService:stop()
EveryManService:wonLastRound(player): boolean? / :payFor(player): number / :tookPart(player): boolean
```

- An ordinary round of `RoundService` with its own list of stages: no ready gate, no breathers, no wipe. It ends as a
  `Victory` when one is left. Every line of it in `RoundService` asks `everyMan()`, which is nil in every other mode.
- `Util/Rivals` answers for both sides whether the round is this mode, who may hurt whom, and how wide the light is.
  `GameConfig.Survivor.FriendlyFireEnabled` stays false.
- **Exactly one winner, always.** An entry per player, by UserId: In, Waiting (dead, back in 6 s), Away (connection
  lost, or no body for 20 s), Out. Who is Away has 45 s, and coming back costs a life. In the last stage a death is final and
  nobody who is Away can return. Two who fall within 0.1 s: more zombies. Someone who left never wins over someone who did not.
- Lives are `SurvivorService`'s ledger (`FL_Deaths`, `FL_Eliminated`); there is no second count.
- **Spots** are places with a path to the map's spawn and back, looked for once per map: the map's own places and the
  pathfinder, or `Campaign/Maze`'s walk on a FIND THE WAY OUT map and wherever the pathfinder finds too little. The Output says how
  many, and how, at the first round on each map.
- **The light**: six attributes a step, the radius worked out on both sides (`Rivals.radiusAt`). Outside it
  `SurvivorService:damage` with `weaponId = "Light"`.
- **Drops**: `Events/SupplyDrop` with a marker of ours; random events are off.
- The horde follows `stillIn()`, without the kinds that hold somebody (`EveryManConfig.NoSpecials`), and a boss comes near anybody
  instead of to the map's boss zone. No pause, no requisitions, no Wally.
- Pay is by place (`payFor`); out of lives and off to another match, it is paid on the way (`settleEarly` of
  `EconomyService` and `ProgressionService`). `LeaderboardService` leaves the boards alone.
- `EveryManConfig.Debug.Solo` in Studio: one player can start it and look around.
- **Hurting each other** is `DamageService.applyDamage`'s: a hit on another player goes by `EveryManConfig.hitDamage` (kind of
  gun and pace), never by its damage to zombies, and is refused while `Rivals.canHurt` says no. Rounds, bottles, rockets and
  blades stop in a player (`playersStopRounds`, `fliesThrough`, `MeleeService.swing`).
- **Shots at a running rival are rewound** like shots at the horde: `PositionHistory` follows the players too in this mode, and
  `WeaponController.sightings` names them. `readSightings` never takes the shooter's own body.
- Nobody goes down: `incapacitate` is `kill`. No revive, medkit or ledge for a rival; pings and messages stay your own
  (`sameSide`); a paper is only for whoever read it (`NotesService`). The last three slots are left on the floor (`_spill`).
- **A beaten player's body** goes through `GoreService` like a zombie's: thrown by what did it, always whole, counted in the same
  budgets, faded and removed the same way. It is the avatar itself, not a copy: `SurvivorService.leaveBody` sets
  `Player.Character` to nil just before the new one is loaded, so the engine has nothing to take away. Until then it is still
  their `Character`, and their camera stays on it. Avatars with AnimationConstraints for joints are read by `BodyPieces` too.
- The Brickbattle Tools hurt a rival through their `creator` tag (`NativeToolService._hitRival`), the rocket launcher by its blast
  (`_goesOff`), and all four are out of the hand while the fight is not open.

On the screen (all of it reads the attributes; no remote of its own):

- `UI/RivalsController`: the card under the clock (one face at a time: the calm, BACK TO THE LIGHT, what a stage changed, SAFE), the
  list of who is still in over your own panel (not on a phone), the dark outside the light, and the card of whoever is out.
- `UI/RivalsKit` *(a helper)*: lives, the dots that say them, and what the clock counts to; for the controller above, `TeamPanel`,
  `DeathNotice`, `SpectateController` and `WaveController`.
- `Effects/LightRingController`: the wall of light, on `Rivals.radiusAt` exactly.
- **Nothing of a team.** `LifelineController:isTeammate` answers no for everybody, and the panels, beacons, lessons and callouts
  ask it. `OutlineController`, `PromptController`, `BackpackController` and `TeamPanel.isShown` ask `Rivals.isOn` themselves. A name tag is
  the bare name of a rival in plain sight. Dead with a life left, the camera stays at your own body.
- `HitConfirmed.rival` is a name on the hit marker and never a zombie: not in THE RUN and not in the counts.

### `Round/VersusService.lua` → `"VersusService"`
Splits the server as evenly as possible into survivors and playable special
infected, per `GameModeConfig.Versus`.
```lua
VersusService:startVersus()
VersusService:getTeam(player: Player): string    -- Enums.Team
VersusService:requestSpawnAs(player: Player, kind: string): boolean
VersusService:getAvailableKinds(player: Player): { string }
VersusService:swapTeams()
VersusService:getScores(): { [string]: number }
```
Infected players spawn as ghosts for `InfectedGhostTime`, pick a spot, then
materialise. Respawn on `InfectedRespawnTime`. `InfectedMaxSameKindAlive` forces
the team to coordinate rather than all picking Tank. The class picker's options
(`InfectedSpawnOptions`, from `_sendSpawnOptions`) go only to a player with a
live ghost, and `_beginGhost` sends them, forced, the moment one exists: the
picker opens on them and takes the pad's focus, `requestSpawnAs` refuses every
pick until there is a ghost, and every join or leave broadcasts them while
`active` is set, so without that test the scoreboard, the lobby and any Classic
round after a match would open a dead picker on every ex-infected player.

Each player's role is published twice: the `VersusTeamChanged` remote on every
assignment and swap, and `Attributes.Player.VersusRole` (an `Enums.Team`) beside
it, cleared when the player leaves the roster or the match is stopped. Read the
attribute, not the event history: a remote fired before a client's listeners
connect is queued for the first listener only, so a player who joins mid-match
hears their own side in one controller at most. The boss card, the wave report
(WaveController's cleared card) and LIFELINE's teammate test all read the
attribute (LifelineController does not listen to `VersusTeamChanged`). Both are
published only while a match is being managed (`announce` returns while
`active` is false), so the unsplit round that runs while `startVersus` waits on
`wanted`, short of `MinPlayersToStart`, marks nobody Infected; the match's start
announces everybody. And the role outlives a match: a finished match keeps its
sides for the next one on the same server (`active` is never cleared, and
`stopVersus` only runs from `destroy`), and a player who joins later is still
given one, so it can be set during a Classic round on that server. Every reader
therefore asks `Attributes.Game.Mode` first and reads the role only while it is
Versus.

### `Round/MatchmakingService.lua` → `"MatchmakingService"`
One place, one round per server. Uses `MemoryStoreService` for a cross-server
browser and `TeleportService` to move players.
```lua
MatchmakingService:requestMode(player: Player, mode: string)
MatchmakingService:getLobbyState(): { mode: string, countdown: number, players: number }
MatchmakingService:advertise()
MatchmakingService:onClientBooted(player: Player)  -- the bootstrap's RequestInitialState
```
- If this server is idle, or already running the requested mode, the player joins
  here (`RoundService:letIn` says when). There are two doors. For a player who is
  in this server, Classic and Campaign stay open for as long as there is a way
  onto the team, and after that they are let in to watch, up to Campaign's escape:
  sending them looking elsewhere would split two friends up. For everybody else,
  which is what the browser advertises, Classic closes with its last wave and
  Campaign once every light tower has been lit (`FL_CampaignState` past `Towers`).
  Versus takes joiners up to `JoinInProgressUntilWave`, from anywhere.
  `requestMode` refuses `"Campaign"` while
  `CampaignConfig.Enabled` is false.
- A tie in the lobby's vote goes to the mode more people have picked since the last
  round began (a pick for that round's own mode is answered once it is over), then
  to the one being counted down to, then to the default. Somebody
  who has picked nothing still counts for the default, except in a party's own
  server once it has played: there they count for nothing. `pickedBy` in
  `LobbyStateChanged` is whose pick the countdown is for, and the menu puts it on
  PLAY and on the mode's card for whoever the last round sent home.
- A player another server's matchmaker sent here (TeleportData.lobbyMode) seeds
  their vote at PlayerAdded. While that mode's round here still takes them, they
  are admitted once their client has booted (`onClientBooted`, called by
  RequestInitialState next to markClientReady), never at PlayerAdded. So is a
  player whose connection dropped out of the round running here.
- A party's code carries the mode START was pressed for in that same field, all
  evening. In the party's own server it is the first round's and no more. Whoever
  comes by the code after that brings no vote: they are let into the round that is
  running, whatever its mode, and between rounds go along with what the others pick.
- Otherwise query the MemoryStore sorted map for a server running that mode with
  room, and `TeleportToPlaceInstance`. Not for a player who is here with friends,
  in a party of two or more (`LobbyService:hasCompany`) or in a party's own
  server: one press would put one of two friends among strangers. For the same
  reason `RoundInProgress.private` takes FIND ANOTHER SERVER off the late card.
- If none exists, this server claims the mode and starts a lobby countdown.
- **A host's pick is the party's** (`pickForParty`). Everybody in it who is in the
  menu gets the same pick, their votes in before the host's is answered, and
  reads whose it was (`PartyPicked`). Not somebody who is in the running round,
  whose client is still loading, or who has picked for themselves since. Nor
  somebody who used LEAVE MATCH, however long ago, until they say that they are back
  (`cameBack`): a mode picked, PLAY AGAIN, a vote for the next map, READY UP, or JOIN. (The vote also puts
  them in the next round, unless that is against other players: see Quick match.)
  RETURN TO LOBBY on the poster after a round is not leaving. Saying yes to an invitation
  while the lobby counts down to the host's pick is the same (`onPartyJoined`).
- **Must degrade gracefully.** MemoryStore is unavailable in Studio and throws;
  wrap every call in `pcall` and fall back to "run it on this server". A developer
  pressing Play must always get a round, never a matchmaking error. After three failures in a row the store
  is left alone for two to three minutes, and then tried again.
- **The lobby's clock ends.** Another mode in front gives a new one of `LobbyCountdown`, but never further than a
  minute from the first (`LOBBY_LONGEST`): where one player's pick decides, they could hold everybody up for
  as long as they liked.
- **It ends sooner when nothing is open.** The map and the difficulty voted for, and everybody on the server has picked
  (a vote counts as a pick, except into a mode against other players): 8 s are left (`LobbyCountdownDecided`), alone on
  the server 5 (`LobbyCountdownAlone`). It only ever takes time off. Not in the first round of a party's own server,
  whose people arrive one by one, not while a party here is on its way out (`LobbyService:isSending`) or somebody
  searches, and not with one map in the roster, where there is no vote (`nothingOpen` in MatchmakingService).
- **A move that comes to nothing.** Roblox can take a move and never carry it out, and say nothing. After
  35 seconds (`MOVE_LOST`) the player can pick again here; their own screen gives up HOLD ON at 40.
- **A round whose start breaks off** half way is given back to the lobby (`RoundService:isSettingUp`), as long
  as nobody has a body yet.

**Who has said nothing has no vote** for the lobby's mode (`GameModeConfig.Matchmaking.SilenceCounts = false`). It used to
count as one for Classic. If nobody has decided, or what they picked cannot start with these people, it is Classic as before.

### Quick match (`Round/QuickSearch.lua`, `UI/QuickMatchController.lua`)

```lua
MatchmakingService:quickMatch(player: Player, only: string?)              -- QUICK MATCH, pressed
MatchmakingService:startSearch(player: Player, only: string?, wasLeft: boolean?)
MatchmakingService:stopSearch(player: Player, text: string?)
QuickSearch.pick(page, own, only, canJoin): Entry?                        -- pure: where to go, nil is stay
QuickMatchController:begin(only: string?)                                 -- client: ask, and show the card
```

- QUICK MATCH looks for other people in any mode; `only = "EveryMan"` in that one alone. The card of EVERY
  MAN FOR THEMSELVES, pressed with nobody here to fight, is the same search.
- In this order, again every `SearchBrowseEvery` seconds: somebody here who has asked for a mode, or a round here
  that still takes people; then a server in the browser; then this server is listed itself, as an EVERY MAN
  lobby with one player. After `SearchAloneAfter` seconds the card says that nobody is around, and it goes on.
- **Two who wait never swap places.** Of two servers where somebody waits the one with more people is better, then
  the smaller JobId, and only the one on the worse of the two moves. Any other lobby or round is always fair game.
- Never moved: somebody with a party of two or more, on a private server, or with company here.
- `QuickMatchState` tells the client every change (`Looking`, `Alone`, `Moving`, `Found`, `Off`); the client says so
  itself if no answer comes. A failed move goes back to looking, without that server for half a minute.
- **Against other players only who picked it.** VERSUS and EVERY MAN FOR THEMSELVES (`GameModeConfig.AgainstPlayers`)
  count who asked for them (`headsFor`), not who is here: VERSUS starts with four who did. Whoever has not stays in
  the menu as it starts (`LeftMatch`), without the body they may still have from a round that was won. Neither a
  vote for the map nor staying on after a win is asking; a host's pick is, for the party. `FL_Picked` tells each
  client what its player has asked for: the vote's card and the menu's clock say PLAY TO JOIN to whoever is not in it.
- Whoever has said nothing is no vote against EVERY MAN FOR THEMSELVES. Its lobby shows no
  clock and opens no vote until there are two.

### `Round/LobbyService.lua` → `"LobbyService"`
Playing with people you already know: the party, its code, and the server browser
as a list to choose from. A party is state on one server, sent as `PartyState`;
only START and a typed code send anybody to another server. What was refused, and why, comes back on
`LobbyResult` as a short reason, which the PLAY panel (`UI/PlayController`) puts
into words.
```lua
LobbyService:createLobby(player: Player, mode: string)      -- opens a party here; again, changes its mode
LobbyService:inviteToParty(player: Player, userId: number, mode: string?)   -- opens the party too, if there is none
LobbyService:respondToParty(player: Player, accept: boolean)
LobbyService:leaveParty(player: Player)                     -- the host's closes it
LobbyService:removeMember(player: Player, userId: number)   -- host only
LobbyService:setReady(player: Player, ready: boolean)       -- a word to the others; starts nothing
LobbyService:hostPicked(player: Player, mode: string): { Player }   -- for pickForParty: the others in it
LobbyService:launchParty(player: Player)                    -- START: one reserved server, everybody at once
LobbyService:joinLobby(player: Player, code: string)
LobbyService:listServers(player: Player, mode: string)      -- FIND SERVERS, and remembers the rows it sent
LobbyService:listedServer(player: Player, jobId: string): row?
LobbyService:hasCompany(player: Player): boolean            -- somebody else is in a party with them
```
- **The code leads to where the party is**: to this server, by its JobId, while
  they gather, and to the reserved one from START on, with the same six
  characters. Nobody can join a private server (`game.PrivateServerId` is not
  empty) by its JobId, so no code is made in one. The code its people came in by
  (`TeleportData.lobbyCode`) is kept instead, renewed for as long as the server
  lives, and sent to all of them in `PartyState.code`, party or not: somebody
  whose game closed can only come back if a friend in there can read it out.
- **A party nobody has come to yet is not in the way.** Its host can still be
  invited to another, and saying yes closes it. Two friends who each open one
  could not get together otherwise. And if each presses INVITE on the other, the
  second press is a yes. A second NOT NOW in a row holds for twenty seconds against that host.
- **A code is a way into the party, not only to its server.** Typed here, or
  brought along (`TeleportData.lobbyCode` from another server,
  `GetJoinData().LaunchData` from Roblox's own invitation), it seats its owner in
  the party while it stands here (`joinHere`). LaunchData for a party that is
  somewhere else is followed like a typed code, once.
- **One code for each player.** Whoever opens a party a second time on the same server gets the code they
  had. A new one is only made once START has taken the old one along.
- **READY is forgotten** when a round begins, the mode changes or somebody leaves.
- **START is refused while the party is too small** for its mode's
  `MinPlayersToStart` (`toofew`; only Versus asks for more than one). A party
  keeps the server it reserved, so pressing START again sends whoever is left
  after the others.
- **A move can fail after Roblox has taken it** (`TeleportInitFailed`). It is made
  once more for that player. If that fails too, the host is told and has START
  back (`notmoved`), and once nobody is on the way any more the code leads to
  where the party stands again. If the host has already gone, the one left behind
  is sent the code and the host's name (`leftbehind`) and their JOIN page opens
  with it typed in. So is anybody who had not answered the invitation yet. A
  typed code that fails twice answers `teleport`.
- **A pressed row of FIND SERVERS goes to that server.** The client sends the
  row's JobId with `RequestMode`; MatchmakingService takes it only if
  `listedServer` says this server showed that row to that player, finds it in the
  browser again, and moves them. Until the move is made nothing else about them
  has changed, so a server that is full or gone leaves them where they were, with
  a sentence.
- **FIND SERVERS reads up to `ListPages` pages of 100** (5; 0 is one page of 24, as before), sorts all of it with
  `QuickSearch.sooner` and shows the best `ListShown` (24). The code of a listed row is looked for in the same pages.

### `Round/CampaignService.lua` → `"CampaignService"`
The third mode's objectives: the light towers, the radio mast (the map's
`Finale Beacon`) and the escape. RoundService drives the round; this owns the
objectives and is asked by it.
```lua
CampaignService:onPrep()                                    -- RoundService's prep, in Wally's slot
CampaignService:getClause(): string?                        -- the objective line's clause
CampaignService:getRespawnCFrame(slot: number): CFrame?     -- breather respawns and drop-ins
CampaignService:getPressureScale(): (number, number)        -- the dark spreading, at the budget seam
CampaignService:onFinaleSurvived()                          -- the escape
CampaignService:resolve(victory: boolean, elapsed: number?): CampaignVerdict? -- inside endRound: RoundEnded.campaign, and `seconds` in it when the clock came with the call
CampaignService:isCutscene(): boolean                       -- PauseService, SurvivorService:damage
CampaignService:isActive(): boolean
CampaignService:getState(): string        -- "" | Prep | Towers | Unlocked | Finale | Cutscene | Ended
CampaignService:getSkyElapsed(elapsed: number, total: number): number  -- AtmosphereService
CampaignService:refusesEvent(intensity: number): boolean    -- RandomEventDirector
CampaignService:getLitPositions(): { Vector3 }              -- SleeperService
CampaignService:canPowerOn(target: Instance): boolean       -- SurvivorService, the POWER ON hold
CampaignService:getPowerSeconds(): number
CampaignService:onPowerOn(player: Player, target: Instance)
CampaignService:getVerdict(): CampaignVerdict?              -- kept until the next Campaign prep
CampaignService:hasEscaped(player: Player): boolean
```
- Every read but `getPowerSeconds` gives its neutral answer outside a Campaign
  round (nil, `{}`, `false`, `""`, `(1, 1)`, or the elapsed time unchanged), so
  callers need no mode check of their own.
- The work is in plain modules under `Round/Campaign/`, not services: `Sites`
  (where the towers stand, never with anything solid over where the lamps go
  while a clear spot fits: `ModelKit.overhang`, asked again of the real lamps by
  `Towers.build`),
  `Towers` (one tower's rule and look), `TowerPuzzles`
  (the job each tower asks for before it lights: a tower that has one unlocks
  Sealed, is stepped there instead of by `Towers.step`, and goes Dark once
  solved; the presses, the pouring, the board the fuse's wires are and how
  that stands, the reset), `TowerPuzzleDeal` (the ladder: which puzzle each tower of a
  round gets, and which column of `TowerPuzzles.Ladder` a level reads), `TowerPuzzleCarry`
  (what is brought to a box, the fuse, a can or the key: taken, dropped, sent home),
  `TowerPuzzleKeeper` (the one of the horde who has the key), `TowerPuzzleKit` (what those
  share: the rows a press is looked up in, the circles, what is published),
  `TowerPuzzleSpots`
  (at prep, where each tower's fuse, note or tag goes and where its junction box
  mounts; the pure half is ported and pinned in `scripts/campaign_puzzles.py`),
  `TowerPuzzleProps` (the junction box, the fuse and its case, the note, the tag
  and the amber circle, built at the unlock: the parts the game talks to),
  `TowerPuzzleModels` (what those look like: rows of parts and the lettering on
  them, which nothing looks up) and `TowerPuzzleThings` (the same for the can, the key and
  the newer faces of the box; both of them ask `TowerPuzzleMeshes` first, which has the can, the key, the fuse, its
  case and the junction box as meshes where the place has `Puzzle-1.glb`), `Finale` (the radio mast),
  `Landing` (where the helicopter sets down), `Cutscene` (the server side of the
  escape), `Ladder` (the wave schedule), `ModelKit` (names, ground, the sky
  over a point, supplied models, and the journal that puts every borrowed map
  property back) and
  `Types`. The code and the switch order are rolled server-side by
  `Level/Puzzles/TowerCode` and `TowerOrder`, from the same values the note and
  the tag print. The wires behind tower 1's fuse are dealt and judged by
  `Level/Puzzles/TowerFuse`, which knows the fewest turns a board needs; where the
  current runs on one is `Shared/Util/WireFlow`, one rule for the server that says
  the lamp is lit and the screen that shows it (`UI/FuseBoard`), and both are ported
  and pinned in `scripts/campaign_puzzles.py`. Towers and their puzzles' props are built outside the map, in
  `Workspace.FL_Campaign`.
- On a map with `wayOut` (the Backrooms) the same state machine plays FIND THE WAY OUT, and four more modules
  are used: `Maze` (walks the floor on foot from the spawn, once per loaded map, and says where the lights and
  their fuse, note and tag go; it makes no Instance), `WorkLights` (the cable on the floor and the lamps in the
  ceilings), `WayOut` (the exit door: which one, when it opens, who is at it, and the way out in the
  helicopter's place), and the client's `Effects/ExitController` (black, the last shot, white). `ctx.maze` and
  `ctx.finale.door` are nil everywhere else. Its words are `CampaignConfig.WayOutWords`: `CampaignConfig.Copy`,
  `.Guide` and `.Nudge` answer by `FL_CurrentMap` at the moment they are asked, so read a word where it is
  said and never copy one as a file loads.
- Before the first wave of somebody's first Campaign round on a server there is a film on their screen
  (`Effects/IntroController`, written down in `Shared/Config/IntroConfig`). `Round/Campaign/Intro` is the
  round's side of it: `RoundService:_enterPrep` asks it who watches (`FL_Intro` on the Player, `FL_IntroAt`)
  and for how much longer the READY gate may wait, `_stepHold` puts the gate's cap back when the last of them
  has sent `Remotes.Event.IntroDone`, has left, or has had `IntroConfig.Server.Longest`, and `readyTally`
  counts whoever is watching, idle or not. It also puts up to three of the owner's Commons into
  `ReplicatedStorage.FL_IntroBodies` as plain bodies, once.
- State reaches clients as attributes (`Attributes.Game.Campaign*`,
  `Attributes.LightTower` on each tower model, its puzzle's `FL_TowerPuzzle`,
  `FL_TowerPuzzleStep` and `FL_TowerPuzzleShown` among them,
  `Attributes.Player.CampaignSeat`, `Attributes.Player.CarryingFuse` with
  `CarryingWhat`, and `Attributes.Player.ConnectingFuse`); moments
  as `Remotes.Event.CampaignBeat` (TowerReady when a puzzle is solved, CleanFuse
  after it when it was done without a wrong try, and FuseIn and
  FuseDropped (`name`: a Fuse, a Can or a Key), sent by `TowerPuzzles` through the `beat` CampaignService hands it,
  and Nudge when RADIO reminds a team that is getting nowhere,
  so CampaignService stays the one sender), and each screen in the round says it
  has gone black for the escape with `Remotes.Event.CampaignBlack`. A press on a
  puzzle's prop goes up as `Remotes.Event.TowerPuzzleAct` and is answered, to the
  asker alone, by `TowerPuzzleResult`; neither ever carries the code, the order,
  a panel's solution or the fewest turns a fuse's board needs. Its tags (`FL_CampaignProp`, `FL_CampaignPower`,
  `FL_CampaignRedLight`, `FL_CampaignBeacon` (the one radio mast every screen
  climbs), the towers' `FL_LightTower`, `FL_TowerLamp` and `FL_TowerStrobe`, and
  the puzzles' `FL_TowerFuse`, `FL_TowerNote` and `FL_TowerPanel`, on a prop only
  while it can be pressed, and `FL_TowerKey` on the one who has the key) are only ever set
  in Campaign. A can is poured in by a hold of `SurvivorService`'s (`Pour`), which asks
  `CampaignService:canPour` and tells it when the hold is let go of or done.
- Numbers in `Shared/Config/CampaignConfig.lua` (`Enabled` hides the whole mode);
  the map author's contracts and the Studio checklist are in `docs/CAMPAIGN.md`.

### Infected animation

Two systems walk a body, and which one runs depends on what the rig shipped with.
Two more turn a few joints on top of either.

| | Owner | Drives | When |
|---|---|---|---|
| `Server/Infected/InfectedAnimator` | server | `AnimationTrack`s | the rig harvested ids, **or** `AnimationConfig` supplies them |
| `Client/Effects/InfectedPoseController` | client | `Motor6D.Transform` | neither did |
| `Server/Infected/InfectedBrain:_poseArms` | server | `Motor6D.C0`, both shoulders | arms up: every special's and boss's wind-up |
| `Client/Effects/InfectedMotion` | client | `Motor6D.C0` of its own copy only: shoulders, chest, head, hips and legs | a Common's claw, a special's arms on their way up and down, the reel of a shove, the chest lagging behind the feet, and the flinch of a hit, with the leg or the arm that was hit; put back exactly; under Reduce Motion the arms alone |

Animation sources are tried rig-first, then `Shared/Config/AnimationConfig`, then
procedural. A rig that shipped its own walk keeps it — it knows its own
proportions better than a generic package does — and `AnimationConfig` only fills
the roles left over.

`AnimationConfig` is keyed **by rig**, not by kind: R6 and R15 each have a
complete set, so every body in the roster gets real clips and the procedural
poser is now the fallback for a rig that is neither. A per-kind override exists
for the day one kind should move differently, and is still checked against the
rig before it is used.

The engine resolves a joint as `C0 * Transform * C1:Inverse()`, which is what
lets raised arms, a flinch and a walk cycle coexist without the clip knowing
about either.

**The legs follow the ground, not the order.** `InfectedAnimator` measures how far
the root came since the last tick and plays the walk or the run at that speed
(`AnimationConfig.gaitRate`), so a body held up against its victim stands, and one
that rolls to a stop walks to it. A new order is believed for a quarter of a
second, so the legs start with the body. Walk and run are one track where they are
one clip. Whether a change of speed reaches a client is documented nowhere, so each
screen checks it against the ground too (`InfectedPoseController`'s `matchLegs`).

**A claw is a number.** `Attributes.Infected.Claw` counts a Common's claws, and
every screen draws each one, hands down as the damage lands. The server's own copy
keeps its arms down, because a shot is judged by that copy: with the arms up in
front of the face, one headshot in ten on a clawing Common hit an arm. A rig with
an attack clip of its own is not counted and plays that.

Rules:

- **A continuous gait must never be driven from the server.** `Motor6D.C0`
  replicates, which is why the brain can pose a special's windup for two property
  writes — but forty-six bodies × eight joints × sixty frames is a quarter of a
  million replicated writes a second. Discrete poses on the server, continuous
  motion on the client.
- **`InfectedMotion` is the only thing on a client that writes a zombie's `C0`.**
  It remembers what the server holds there, lays its turn on that, and takes it
  afresh when the server writes. A second writer would take that turn for the
  server's, and the body would stay bent. Anything new that turns a joint on a
  screen goes through it, as the flinch does.
- **What a screen adds stays near what the server has.** No root is ever moved on
  a client: `HitValidation` compares exactly that. And on a body of a Common's size
  the drawn head is never more than about 0.6 studs from the server's, which is why
  chest and head tip 18 degrees at the most.
- **Every animation set declares the rig it addresses.** A Roblox animation is a
  keyframe sequence addressed to named joints: an R6 clip on an R15 rig loads,
  reports itself as playing, and moves nothing. That is worse than doing nothing,
  because `InfectedPoseController` stands down for any body with tracks playing —
  so the body ends up animated by neither, which looks exactly like the T-pose
  bug the whole system exists to fix. `AnimationConfig.rigOf` goes by the names
  of the model's own parts rather than `Humanoid.RigType`, which hand-built rigs
  routinely get wrong.
- **Never assume a joint's hinge axis.** `Transform` is applied inside `C0`'s
  frame, and R6 shoulders carry a ±90° yaw in theirs while R15 shoulders carry
  none — so `CFrame.Angles(theta, 0, 0)` swings an R15 arm forward and an R6 arm
  out sideways. Derive it: `C0.Rotation:Inverse() * Vector3.xAxis` is the
  parent's right axis in joint space, and it is the correct hinge on any rig.

### Special poses

A special with a file in `Config/InfectedPoses/` does not move by its clips. Its brain
says one word at every change of phase, `Attributes.Infected.Act` =
`"name|when|arg"` (`InfectedBrain:act`, `Support.act`), and the body is posed from that
word, its time, the ground it covers and its own seed:

| Piece | Does |
|---|---|
| `Config/InfectedPoses/<Kind>.lua` | the numbers of one kind; the format is written down in `init.lua` there |
| `Util/InfectedPose.lua` | the maths, pure: a file, a rig and a word in, one `Transform` a joint out |
| `Infected/InfectedPoser.lua` | poses the server's copy, which is the one a shot is judged by |
| `Effects/SpecialPoseController.lua` | poses it on every screen |

A body that is **one skinned mesh** goes the same way. `Assets/BoneRig` knows such a mesh by its name and its bones, and
before the rig is scaled it takes away whatever was round it and builds an R15 skeleton of unseen parts after the
bones, with the mesh worn like a hat (an `Accessory` without a `Handle`, so everything that goes over a body's own parts
leaves it alone). Each bone carries the name of its part and where it lies in it (`Util/BoneSkin`), and
`Effects/BoneController` puts it there on every screen, as `Bone.Transform`, just before the picture is drawn. A
pose, a clip, a flinch or a fall needs to know nothing of it. `Attributes.Infected.Poses` names the file it moves by when that is
not its kind's. A new one is a row in `BoneRig`'s list.

- **A gait may go backwards** (`back = true` in a file's `gaits`, and an act that names it): the feet go the way the body
  goes, whichever way it looks. It is how a special makes room before it leaps. A standing foot slides 0 to 1 stud a second
  at 10 to 13 studs of speed; with the ordinary walk it was more than 20.
- **Both sides run the same function**, in `PreSimulation`, into `Motor6D.Transform`. What
  only one side knows may still the body (Reduce Motion) and never bend it.
- **`C0` stays as it was**: the server's, and on a screen `InfectedMotion`'s, which keeps
  the flinch for these bodies and nothing else. The brain raises no arms on them.
- **A kind without a file, a rig that cannot be posed and a body too far off** move by
  their clips.
- **Every act runs by the horde's clock** (`InfectedPose.clock`), which stands still in a
  solo pause.
- The server looks whether its first bodies of each kind are where the pose has them. In Studio
  the Output says so: `[SpecialPoses] Charger: server and pose agree (0.00 studs)`. **If they are
  not**, five looks in a row, that kind goes back to its clips and its raised arms, on the server
  and on every screen (`Attributes.Game.PosesOff`, `InfectedPoser`), and a warning says which:
  a shot is judged by the server's body, and a head shown somewhere else could not be hit.

### Survivor poses

The other survivors' bodies are posed in code on each client when they are
downed, hanging from a ledge, pinned by a special, dead or sliding; the local body
never is (first person). `Client/Effects/SurvivorPoseController` writes absolute
`Transform`s every frame in `RunService.PreSimulation`, on Motor6D and
AnimationConstraint rigs, R15 and R6, and never touches `C0`, `C1` or an
attachment, so the Animator's own tracks are back the frame a pose lets go.

| | Owns |
|---|---|
| `Shared/Config/SurvivorPoseConfig` | every pose, motion, blend and fitting number |
| `Shared/Util/PoseRig` | the solver: pose tables to Transforms, FK, two-bone IK, the floor fit, `wallFold`, `liftToFloor`, `ledgeHang`, `ledgeTargets` (pure functions) |
| `Client/Effects/SurvivorPoseSelect` | which pose a body's state and partner call for, and the downed pistol's aim |
| `Client/Effects/HealProps` | what is round a teammate who is healing: the kit open on the floor, the roll in the hand, the bands on the arm, their own kit and gun hidden meanwhile. Off `Attributes.Player.Healing` and `HealSeconds`, as the poses HealKneel, HealStand and HealFriend are |
| `Client/Effects/SurvivorPoseFit` | the floor, ledge and wall rays a pose is fitted to; the way and the slope of a slide |
| `Server/Infected/Specials/Hunter` | the floor pin: a pinning Hunter moves to the `Pinner` collision group (it collides with Default, so it stays shootable, but not with Survivor, so it can lie on its victim); its corpse keeps the group, and every live exit, and `VersusService._disarm`, put it back to `Infected` |
| `Client/Effects/CameraController` | the pinned victim's low view, clamped before the downed roll |
| `Server/Survivors/CarryVisualService` | the gun or the item in the hand and the medkit or defibrillator on the back; empty hands on a ledge |
| `Server/Round/PoseLineup` | the Studio lineup behind `FL_DebugTest "Poses"` (stand-ins in every pose, and down/hang/pin/up for a real survivor) |

**A survivor's joints come in two kinds, and nothing may look for just one.** An R6
avatar has `Motor6D`s, and so has any body that was saved with them. An R15
avatar under Roblox's Avatar Joint Upgrade has `AnimationConstraint`s instead,
not one Motor6D among them, and their `C0` and `C1` can be read but not written
(writing one is an error). Both hold a part at `C0 * Transform * C1:Inverse()`.
Another survivor is posed through `PoseRig`. A joint of somebody's copy in the
escape is turned through `Effects/StandInJoints`: by the `C0` of a Motor6D, and
on an AnimationConstraint by the same turn layered into `Transform`, on top of
its clip. The infected are the game's own rigs, or models of yours, and stay on
Motor6Ds: the procedural poser, the attack windup and dismemberment look for
nothing else.

**In a slide the arms are the gun's, not the pose's.** The run and the weapon's hold
go on playing under it, and the hold is a clip nobody here can read. So the pose has
the hips, the legs, the back and the head, and each arm keeps the turn in the world
that the clip gives it, hung from wherever the back has put the shoulder
(`PoseRig.holdTurn`): the body lies back under a gun that stays on its target, and a
shot or a reload plays as ever. With a melee weapon Roblox's hold is one arm only, and
the other is the pose's (`SlideOneHand`). The legs point where the body is going and
the chest where it faces, up to 50 degrees apart.

Survivors are never ragdolled (DamageService skips `processKill` for them), so a
dead survivor's body holds the Corpse pose until `CharacterRemoving`.

Three rules from the alpha61 test, where the poses were measured and photographed
on a second player's screen:

- **What hangs on a limb is held by a `Weld` with its offset written in `C0`**
  (`holdAt`, in CarryVisualService and in PoseLineup). A `WeldConstraint` has no
  offset you can set: it takes one from wherever its two parts stand when it
  wakes. On real survivors that was always the right place: a standing survivor's
  gun was in the same spot of the hand on the server and on a client, and a downed
  teammate's pistol where it belongs. It was the lineup, which dresses its bodies
  before they enter the world, whose pistols hung one and two studs from the hand,
  the same on every side. An offset that is written down has no wrong moment, so
  there is one rule, and nothing for the poser to correct.
- **The ledge is worked out from the avatar's own arms** (`PoseRig.measure`,
  `ledgeHang`). The body hangs as low as they are long, holding on by the ends of
  its hands, and as far off the wall as they are thick; with the elbows out it is
  mostly the hand's X, not its Z, that faces the wall. A long real hand has its
  fingers over the lip just so. Laid flat over the lip instead, it would lift the
  whole body by most of a hand's length and stand its head over the edge. Nobody
  hangs holding a gun: the hands mount (or a Classic Tool) goes while `FL_State`
  is `LedgeHanging` and comes back after.
- **A posed body is never an anchored one the server moves a frame at a time.**
  The lineup's ridden column was. Its joints held, but clients drew its arms and
  legs studs behind it, which looks like a body torn apart. Real bodies are moved
  by whoever simulates them, as one unanchored assembly (a ridden survivor by
  their own client, the Jockey on them by the server), and a real ride was seen in
  one piece. The lineup's stand-ins stand still.

`scripts/pose_previz.py` is PoseRig ported to Python, value for value, and
check.sh runs its checks on block R6 and R15 rigs, and the ledge on eleven other
builds too (a real avatar the test measured, and ten made odd on purpose);
`studio-scripts/PoseSelfTest.lua` prints the same golden lines in Studio for
`pose_previz.py --compare`, and `studio-scripts/PoseWeldProbe.lua` says, on
either side of a running game, whether every gun is in its hand, every grip on
its lip and every body in one piece.

### `Level/RedCross.lua` (a helper)

Finds red crosses in a map by their shape and paints them white or green, on the
running copy. `MapService.load` calls `RedCross.clear(root, mapId)` once the map is in
the Workspace (a union shows its shape to rays only there) and before `mapChanged`, so
whatever is copied out of the map afterward, the medkits above all, has been looked
over with it. `RedCross.look(root)` finds and changes nothing:
`studio-scripts/CheckCrosses.lua` uses it. A map of 13,000 parts takes some ten
milliseconds. Why at all, and what stays red: docs/MAPS_AND_CRATES.md.

### `Level/MapItemService.lua` → `"MapItemService"`

Owns every item folder in the live map — `Medkits`, `Pain Pills`,
`Adrenaline Shots`, `Molotovs` and `Pipe Bombs`, declared in
`MapConfig.MapItems`. Dresses each model as a
pickup where it stands and refills that spot once the item it produced is
**spent**. Listens to `InventoryService.pickedUp` and `.itemConsumed` — not
`.changed`, which cannot tell a spend from a drop, a swap or a death, and
refilling on those would print items.

It is also where the ART for these three comes from: `getTemplate(itemId)` hands
back the map's own model, and both `PlaceholderFactory` (pads) and
`CarryVisualService` (backs and hands) use it, so there is no second copy to keep
in sync.

### `Level/LedgeService.lua` → `"LedgeService"`

Turns a fall off an `FL_LedgeCatch` volume into a hang. Owns the geometry and
nothing else: it works out where the lip is, which way the survivor was going and
where the solid ground behind it is, then hands all three to
`SurvivorService:ledgeHang`. That service owns the state, the clock and the body;
this one knows nothing about survivors beyond "upright" and "falling".

The test is **arithmetic against the cached box, not a raycast**, and that is the
whole reason the volumes can be `CanQuery = false`: an invisible part a ray can
hit is one a *bullet* can hit, and a wall that eats shots fired over a balcony
would be a worse bug than the one this fixes. It samples the line between each
body's last position and its current one, so a fast fall cannot tunnel through a
shallow net — endpoints alone miss a 4-stud net from 82 of 115 start heights.

### `Level/BoardService.lua` → `"BoardService"`
```lua
BoardService:near(position, range): boolean      -- is there a set of boards
BoardService:count(): number
BoardService:smash(plank, from?): boolean        -- the whole set in one blow
BoardService:test(key, argument): (string, string) -- FL_DebugTest "Boards:<n>"
```
The stack at the workbench, the carrying (`Attributes.Player.Boards`, written nowhere else), sets of four planks in
`Workspace.FL_Classic.Boards`, and the look whether the horde still has a way. The file's head has the four rules that keep
anybody from being locked in. `Shared/Util/Openings` says where boards can be nailed up, one function for both sides: the
prompt asks it from the player's own body, the server from its copy of that body. It also has the planks' places (the pale
ones and the real ones share them), what USE does at a set (`task`) and whether one gets at it (`reaches`).
`Assets/BoardModel.lua` is the planks, the posts, the stack and what is carried on a back, all out of parts.
`ClassicConfig.Boards`.

### `Infected/Tearing.lua`, `Level/WildWood.lua` (plain modules)
How a Common tears at boards in Classic, asked by `InfectedBrain`. It looks for standing wood on the next steps of its path
and on the straight line, takes one of the numbered places at it, hauls (`FL_Tear` counts the hauls for the clients, and
`InfectedPoseController` draws one for each), waits in a second row, and lets go when it is shoved, staggers, dies or has
somebody within reach. An infected with no armed wood near asks one number and no ray. `ClassicConfig.Tear`.
`WildWood` arms the map's own loose wood on the spot when a Common walks on the spot before it, through
`BarricadeService:add`. OFF (`ClassicConfig.Wild`); `MapAudit` prints `wood the horde could tear: N`.
`BarricadeService` keeps the places (`claimPlace`, `freePlace`: a lease of 3 seconds), takes a set in one blow (`smash`) and
answers `isNear` and `getStandingCount`; docs/BARRICADES.md.

### `Level/DestructionService.lua` → `"DestructionService"`

Glass that shatters, designer destructibles that splinter, and the world's half of
every explosion. The design is the header of `Shared/Config/DestructionConfig.lua`;
the owner's guide is `docs/DESTRUCTION.md`.
```lua
DestructionService:hit(part: BasePart, position: Vector3, direction: Vector3,
    damage: number, cause: string): (boolean, boolean)   -- broke, and was a pane
DestructionService:blast(position: Vector3, radius: number, damage: number)
DestructionService:restoreAll()
DestructionService:watch(part: BasePart, listener: (() -> ())?)   -- AlarmService: a bullet or a swing met this part
DestructionService:isBroken(part: Instance): boolean
DestructionService:isBreakable(part: Instance): boolean
DestructionService:isProtectedByName(part: Instance): boolean   -- inside something protected by NAME on the live map
```
`cause` is a `DestructionConfig.DamageScale` key — `Bullet`, `Melee`, `Blast`,
`Crush`. Every caller reaches it through a guarded `Registry.find`, so a missing
service costs the broken glass and never the shot:

| Caller | Call |
|---|---|
| `BallisticsService.resolveShot`, scenery branch | `hit(…, "Bullet")`; a pellet that breaks a pane carries on through it once at `Glass.PierceDamageScale`, and sends no `ImpactEffect` or paint for the part that broke. Launchers are left to their blast. |
| `ProjectileService:_impactRound`, scenery | `hit(…, "Bullet")`; a contact round carries on through a pane the same way |
| `MeleeService:swing`, the wall ray | `hit(…, "Melee")` with the swing's damage |
| `DamageService:applyExplosion`, **after** the body loop | `blast(…)` — every explosion in the game; not for fire |
| `Charger` `hitWall` | `hit(…, "Crush")` with the slam's damage; the charge goes on if the part broke and no longer collides |
| `Tank` `stepDirect` | `hit(…, "Crush")` with its swing damage on whatever blocks it |
| `RoundService.startRound`, right after `maps:ensure` | `restoreAll()` |
| `BarricadeService` `claimedBy` (material scan only, `BarricadeConfig.ArmByMaterial`) | `isProtectedByName`, then `isBreakable` — the objective's wood is never armed, and wood a designer tagged is not a barricade |

- **`hit` is O(1) for a part that can never break** — a weak-keyed `decided`
  cache, like PaintService's. It sits in the pellet loop and allocates nothing
  on that path.
- **It hides, it never destroys.** Transparency, collisions, queries, touches,
  shadow, collision group and every decal, light, gui, emitter and prompt on the
  part are snapshotted, then hidden; `FL_Broken` marks the part. `restoreAll`
  puts it all back, refills unit health and returns every thrown prop.
- **Protection is by tag and by NAME**, walked up each part's ancestry and
  memoised per node and per name: `DestructionConfig.ProtectedTags` and
  `ProtectedFolders`, the `MapConfig.MapItems` folders, `MapConfig.Indestructible`
  and everything `PuzzleConfig.forMap` names. A unit holding anything protected
  does not break at all, and warns once.
- **One reliable `WorldBroken` event per break, and one per blast**, sent with
  `Remotes.fireInRange` to `Network.CullDistance`, at most
  `Network.MaxEntriesPerEvent` rows. Each row is
  `{part, position, direction, kind, power, seed, transparency}` —
  `transparency` is the part's look before it was hidden, because its own has
  already replicated as 1 by the time a client reads the row. A row is also
  what takes a part's holes and blood down on every client, so a blast breaks
  no more than `MaxEntriesPerEvent` things and puts every break's first row
  ahead of a crate's extra ones: only extra pieces are ever dropped. A blast's
  event also carries `moved`, the box of every prop it threw.
- **Blasts** use one `GetPartBoundsInRadius` filtered to the live map, nearest
  first, with a sightline to each prop and destructible when
  `Blast.RequireSight` is on (windows and barricades are part of the walls and
  are not asked). A barricade under any protection rule is left alone, the
  barricade's own tag aside. Loose props are thrown server-owned for
  `Props.OwnershipSeconds`, in the `"Debris"` collision group until they land
  so they never fling a body, and one falling past `FallenPartsDestroyHeight`
  is caught and put back.
- Forgets everything on `MapService.mapChanged`, and every answer it worked out
  at each `restoreAll`.

### `Survivors/CarryVisualService.lua` → `"CarryVisualService"`

Mirrors the Health slot and whatever is selected onto the character, so the whole
team can see a medkit or a defibrillator on a survivor's back and what is in their
hands. See **What a survivor is carrying, on the survivor**.

### `Level/AtmosphereService.lua` → `"AtmosphereService"`
The game is called Fading Light. Make that literal: the round opens at dusk and is
pitch dark by wave 7, driven off `RoundService:getElapsed()` rather than a free-
running timer, so the light level always reads as *how far through the round you
are*.
```lua
AtmosphereService:setPhaseFromRound(elapsed: number, total: number)
AtmosphereService:flash(duration: number, intensity: number)   -- explosions, lightning
AtmosphereService:setBossMood(active: boolean)
AtmosphereService:hasSky(): boolean
AtmosphereService:test(key, argument)                          -- FL_DebugTest "Morning"
```
Interpolates `Lighting.ClockTime`, `Ambient`, `OutdoorAmbient`, `Brightness`,
`FogEnd`, `ExposureCompensation` and an `Atmosphere` instance's `Density`/`Haze`.
Tune it dark and cold. Keep `FogEnd` short enough to hide draw distance and long
enough that a Tank is visible before it reaches you.

In Campaign the elapsed time goes through `CampaignService:getSkyElapsed` first: a
notch darker for every light tower that has gone out, and never lighter than
`CampaignConfig.Finale.SkyFloor` of the arc once the radio mast is powered.

**The morning.** A Classic round that was won, over a map with a sky, gets light in `ClassicConfig.Morning.Seconds`
(7): out of the light of that moment through gray into a low sun, with the clock going on past midnight and never
back. It stays through the results and the vote, and the place's own light comes back whole as the state leaves
Victory. The last 12 seconds before the bell already pale by a tenth. Under a roof (`MapConfig` says which)
it is half as much and the sun stays where it is. A wipe, every other mode and the switch off give the place's light
back at once, as before. `RoundEnded.dawn` is true when it gets light; the results poster opens a little from the top.

### `Combat/ProjectileService.lua` → `"ProjectileService"` — **built**
```lua
ProjectileService:throw(player: Player, itemId: string?, origin: Vector3?, direction: Vector3?, power: number?)
```
Handles `Remotes.Event.ThrowItem`. Pipe bomb (attracts the horde, then explodes via
`DamageService:applyExplosion`), molotov (a fire pool that ignites infected through
`InfectedService:ignite`), hazardous waste (a lure zone that holds a wave in one
place for fifty seconds).

**Everything but the id is optional, and that is what decides where a bomb goes.**
`ThrowItem` supplies a camera ray, so a throw aimed up onto a balcony arrives
there. `InventoryService`'s UseItem path supplies neither, and the server then
falls back to its own view of the character — a level `LookVector`. Both are
legitimate entry points; only one of them aims. Anything new that throws should
send a ray unless it genuinely means "straight ahead".

The thing that flies is a procedural part built unconditionally, and invisible; the
model is **dressing** on it, the map's own or the one that comes with the game when
no map has any. A missing model is not a failure and is not warned about, and it
never changes how a throw flies or bounces.

### `Combat/FlameService.lua` → `"FlameService"`
```lua
FlameService:clearAll()   -- every flame out at once: the end of a round
```
The small flames of the LAMPLIGHTER and the flare of the Flare Gun, from the shot until they are out. `BallisticsService` has
checked the shot like every other (who holds it, how fast, how many are left), and this file decides the rest: one part in the
air with half its weight, stuck by a weld to what it met, eight seconds, and what comes within its reach catches fire through
`InfectedService:ignite`, whose damage and whose kill count for whoever tossed it. It is a small fire: with `flame.lights` it goes out by
itself that long after the last flame (a molotov's burns until the body falls, and is never shortened by one of these). Three have caught fire at one flame and it is
used up. Fourteen a player and thirty in all: with one more, the oldest goes out. A flame whose wall breaks falls on, one in water
hisses out, one on a body goes with the body, and all of somebody's go when they leave.

What a client gets is the part with its tag and its attributes (`Attributes.FlameTag`, `Attributes.Flame`): where it is, whose, on
what, which way is out. The light, the fire and the sounds are drawn from those (`Effects/LampFlames`), and nothing a
client says about a flame is heard. The rocket of the FOURTH OF JULY is a round of `BallisticsService` like the RPG's, with a
smaller blast; where it bursts, `Remotes.Event.FireworkBurst` says which of the five fireworks it is.

### `Round/TestSwitches.lua` → `"TestSwitches"`
```lua
TestSwitches:debugTest(value: string): string   -- the FL_DebugTest listener; "done" | "queued" | "refused"
TestSwitches.isGod(): boolean                    -- God on (Studio only)
TestSwitches.isCalm(): boolean                   -- Calm on (Studio only)
ExtractionService:debugRun(): (boolean, string) -- its LastLight; started, and what to tell the tester
```
**Studio only.** Listens to `Attributes.Game.DebugTest` (`FL_DebugTest`) while
`RunService:IsStudio()`, the `FL_DebugEvent` pattern: cleared on start and as
soon as it is read, every refusal printed with its reason. `Book` drops an
enchantment book in front of the first live survivor (`EnchantService:dropBook`),
`Tank` releases one through `DirectorService:releaseBoss`, `LastLight` runs
Last Light on its own clock through ExtractionService's real step, recording
nothing, `Dark` runs wave 13's lights (`DarkWave:now`), `Wall` brings the wave's next wall or a false alarm
(`DirectorService:callSurge`), and `Restock` runs `LevelService:restockItems` with a report table and
prints one line per item section. `Badge` shows a badge's card and earns nobody one. `Beta:<days>` is the strip in the menu that
many days before Beta, `Bouncer` puts three made-up people on REMOVED AND BANNED, `Stairs` says which first step everybody is on,
`Watch` what the server has noticed about how they move, `Words` lets the wheel's filter fail, and `Intro:BigSkip` is the film of a
first round. `Season` hands over to
`SeasonService:debug`, which puts the profiles aside (`ProfileService:lendSeason`) as `Smith` does. `Stage`, `Job`, `Boards`,
`Gold` and `Morning` are Classic's and go to the service that has them, which answers with a word and a reason (`test`). `Poses` and `Models` hand over to
`Round/PoseLineup` and `Round/ModelLineup`; the second stands up the things the
game builds in code, from the builders a round calls and taken down to their looks
(anchored, found by no ray and no touch, no tags, no attributes, no sounds). Where
a round's own call also does something, its file answers the look alone:
`EnchantService:bookModel`, `ExtractionService:flareModel`,
`ProjectileService:wasteModel`, `Tank.buildRock`, `Spitter.layPool` and
`BacteriaMonster.grownColony`. `God` and `Calm` are flags read at call time:
SurvivorService asks `isGod` in `damage`, the downed and hanging clocks,
`ledgeHang` and the body's `Humanoid.Died` handler, which turns a death the
engine causes in a round (the void, a Brickbattle tool) into a respawn at a
spawn point with the starting loadout; InfectedService's `spawn` and
DirectorService's `_drainQueue` ask `isCalm`. Every one of those guards also
checks `RunService:IsStudio()`, and outside Studio both flags only ever answer
false; the module registers and does nothing else. See `docs/RANDOM_EVENTS.md`,
*Studio test switches*.

## New client modules

| Path | Registry name | Owns |
|---|---|---|
| `UI/MainMenuController.lua` | `"MainMenuController"` | the title, PLAY, the mode page, the nav row, the words on tonight's sheet and on the results poster, and where the menu stands |
| `UI/WaveController.lua` | `"WaveController"` | wave timer, wave pips, wave announcements |
| `UI/InfectedController.lua` | `"InfectedController"` | Versus special-infected class picker |
| `UI/PlayedInfected.lua` | `"PlayedInfected"` | a zombie player's own line in VERSUS: kind, health with its number, the key and what JUMP does. `getVerb()` and `padHas(action)` for TouchController; sets `TeamPanel.under` (how much stands under the panels) and `HudController:setUnarmed`. Reads the body VersusTeamChanged names, or the one in `Workspace.Infected` marked `FL_Controller`. `GameModeConfig.Versus.OwnLine` |
| `UI/PlayNow.lua` | *(none, a helper)* | PLAY for somebody who has never finished a round, and ALL MODES beside it. Made, placed and stepped by MainMenuController. `TourConfig.PlayNow` |
| `UI/MapVoteController.lua` | `"MapVoteController"` | end-of-round and fresh-server map vote |
| `UI/DifficultyPage.lua` | `"DifficultyPage"` | HOW HARD IS TONIGHT?, the vote after it: the page, its clock, this player's press and what takes it away. Drawn from `DifficultyVoteState` alone, which carries the whole vote every time; answers with `CastDifficultyVote`. `isOpen()` from the moment it is asked, `getDecided()` from the answer until the round starts, `open()`, `close()`, and two signals: `changed`, and `asked` for a new question. It pushes itself to the menu like the map's (`setVoteOpen(on, "DifficultyPage", quiet)`), and is off with `HardnessConfig.Enabled` |
| `UI/DifficultyCard.lua` | *(none, a helper)* | one of its four sheets of paper: the tears, all out of Frames, the words, the faces (`UI/PartyFace`), the stamp. Colors by the number of claws, `UITheme.Difficulty` |
| `UI/HardnessWord.lua` | *(none, a helper)* | how hard it is, in words, for every other screen: PREPARE · HARD, the title of the Campaign's film, the pause sheet's RESUME, tonight's sheet, SURVIVED ON HARD and what that paid (`night` in RoundPayout and ProgressionAwarded). Nothing in VERSUS and EVERY MAN, and MEDIUM only in the pause sheet |
| `UI/ScaleLayer.lua` | *(none — a helper, not a controller)* | resolution independence for every ScreenGui |
| `UI/GamepadFocus.lua` | *(none — a helper)* | GuiService.SelectedObject, so a controller can reach a screen |
| `UI/WayBack.lua` | *(none — a helper)* | B and Backspace: which screen a press closes. One listener for all of them; the one on top goes, and only that one. `front()` is that screen, for anything else that belongs to it alone |
| `Effects/WorkedGuns.lua` | *(none, a helper)* | what moves on the guns in everybody else's hands: a lever and its bolt after each shot, a crossbow that stands there drawn or shot. Nothing is sent for it |
| `UI/Later.lua` | *(none, a helper)* | a page is built when somebody reaches for it; see **Pages that are built late** |
| `UI/FreeSpot.lua` | *(none, a helper)* | where a card that comes by itself may lie on the page that is open: `find(gui, width, tall, top)` looks at every button and every word that is on, and answers with the place that takes the least away. Never on the way out (`Back`, `Close`, `Resume`), on Roblox's two buttons, on the lobby's clock or on another card (`CARDS`, where a new one has to go in). Asked when a card comes and when another page opens. An invitation to a party uses it on phones, IN YOUR INVENTORY on phones and tablets. `UITheme.Panel.StepAside` |
| `UI/TabKeys.lua` | *(none — a helper)* | LB and RB through the tabs of the screen on top, sunk so that they are not a weapon as well, and the two signs at the ends of the row while a controller is in use |
| `UI/ImageCheck.lua` | *(none — a helper)* | fetches every image id once and warns by name when one will not draw |
| `UI/TouchController.lua` | `"TouchController"` | the on-screen pad, only under the touch scheme; an ability's button is its readout there, from `AbilityController:getReadout`. `point(verb)` makes one button glow until it is pressed, for whoever is teaching; `takeDrag()` is how far the thumbs on FIRE, JUMP and CROUCH have slid, which `CameraController` turns the view by |
| `UI/TouchLayout.lua` | *(none — a helper)* | where the in-round interface stands on a phone, on a tablet and round a thumb: the thumbstick, the left column, the pad's places, the countdown under the strip, the prompt's room, the round-start picker's. Every number two controllers have to agree on. `now()` is the screen in reference px, `onChanged` a resize or a change of input; copied and pinned by `scripts/touch_hud.py`; see *Phones and tablets* in `docs/UI_MOTION.md` |
| `UI/TopStack.lua` | *(none — a helper)* | WHERE each card under the round clock goes: one ordered strip, who steps aside in it, whether a piece fits over a phone's pad, and whether a nametag or a turret's bar is behind it |
| `UI/PadGlyph.lua` | *(none — a helper)* | the touch pad's pictures, drawn from Frames (bars with their corners off, pills, dots, rings, clipped arcs) in a 100-unit box: one per verb, FIRE's per-slot variants, the spectate arrows on FIRE and AIM, one per ability, and the X that cancels a placement on touch; `UI/ItemIcon` borrows the per-slot ones as the hotbar's empty-slot signs; see `docs/CONTROLS.md` and `scripts/pad_glyph_previz.py` |
| `UI/PadItem.lua` | *(none — a helper)* | an item's own button on the pad, USE, THROW and HEAL: filled, with the item's picture, its word and a ring that fills. TouchController says which and when |
| `UI/KeyCap.lua` | *(none — a helper)* | what to press, drawn: a key with soft corners, a controller's button, or the touch pad's own picture, off the live keymap; its tick. For the tips and the HOW TO PLAY page |
| `UI/BadgeCard.lua` | `"BadgeController"` | BADGE EARNED: one card after the other, in the tips' place in a round and at the top over the menu, whenever nothing else has the eyes; `UI/BadgePlate` is the badge on it. See *Economy/BadgeService* |
| `UI/LessonController.lua` | `"LessonController"` | TIPS: one card, one tip at a time, at the moment it matters, with a tick when it is done and never again after that. `MOMENTS` says when each is due and what counts as having done it; what it says is `Shared/Config/LessonConfig`; see *Tips and the first page* |
| `UI/BriefController.lua` | `"BriefController"` | TONIGHT'S JOB, once, at the ready gate of a first Campaign round, in the place of REQUISITIONS; and HOW TO PLAY, from PAUSE and SETTINGS |
| `UI/TourController.lua` | `"TourController"` | WALLY SHOWS YOU AROUND: a first-time player through the money, the shop, the inventory, the orders, friends and the modes, with everything dark but the one thing meant; `TourSpot` draws it, `TourFace` is Wally, `Shared/Config/TourConfig` has the words; see *The way round the menu* |
| `UI/PauseController.lua` | `"PauseController"` | the button in the corner and the list behind it; the one place that asks for the solo pause and lets it go, for as long as the list or a panel it led to is up; LEAVE MATCH asks in the list itself what it costs (`leaving`, `UITheme.Pause`); see `docs/PAUSE_AND_LEAVING.md` |
| `UI/TurretSeat.lua` | *(none — a helper)* | for the one who sits in a turret: their own head, what they wear and whatever else of them the line of sight runs through is not drawn, and the line at the foot of the screen says how to get out. Driven by `TurretController` |
| `UI/SettingsController.lua` | `"SettingsController"` | every player preference, and the panel that edits them |
| `UI/UiMotion.lua` | *(none — a helper)* | the motion toolkit every animated piece of UI is built on; see `docs/UI_MOTION.md` |
| `UI/Stage.lua` | *(none — a helper)* | WHEN a transient moment may take the middle of the screen or the top strip; see `docs/UI_MOTION.md` |
| `UI/MarqueeController.lua` | `"MarqueeController"` | the boss card: the name, tier and counter of a boss as it arrives |
| `UI/LastLightController.lua` | `"LastLightController"` | the finale's IN THE LIGHT box, the beam over it and the team row, from `Attributes.Player.InLight`; `getLightState()` feeds WaveController's countdown |
| `UI/LifelineController.lua` | `"LifelineController"` | LIFELINE: a beacon for a teammate down, hanging or pinned, or dead while you carry a defibrillator, and for one who has strayed (`FL_AloneFrom`), or for the friend to go back to when that is you: over them while they are on the screen, on a ring while they are not; and the same for Wally under attack; the SAVED stamp for every kind of rescue, with what it was worth (`Remotes.Event.Rescued`). Draws through `UI/LifelineBeacon.lua` and `UI/LifelineStamp.lua` |
| `UI/RoundBar.lua` | *(none — a helper)* | what fills a bar with round ends: how long and how tall a fill is at a share of its bar, so that none ever stands out of the ends; health, a boss's, a hold, a reload and the wave's pips are all its |
| `UI/BarFx.lua` | *(none — a helper)* | BLEED BARS: what a survivor panel does when its health moves — the damage chunk, border and stripe flashes, jolts, the shine and UP; stepped by HudController |
| `UI/KillConfirm.lua` | *(none — a helper)* | CRIT & CONFIRM's kill diamond and struck-through kill tag, and the plates SLIDE KILL and a melee finisher get; built and stepped by HitmarkerController |
| `UI/LifelineBeacon.lua`, `UI/LifelineStamp.lua` | *(none — helpers)* | LIFELINE's beacon drawing, and its SAVED stamp: the name, and under it +40 XP, +$25 for whoever did it |
| `UI/SplashLight.lua`, `UI/SplashFoot.lua`, `UI/SplashLoad.lua`, `UI/SplashCard.lua` | *(none — helpers)* | the loading screen SplashController runs: the torch and the lamp over the studio's picture, the tip and the bar at the foot, what is fetched for the menu meanwhile, and the plain title card for when it is off |
| `UI/TipLine.lua` | *(none, a helper)* | one of the loading screen's tips as a line with its key words in it, for the loading screen, for somebody who waits (LessonController) and for HOLD ON |
| `UI/MenuIntro.lua`, `UI/MenuFeel.lua` | *(none — helpers)* | LIGHTS ON: the title switching on with the bulb behind the menu — held, dark and silent, while the splash's black lifts and while the map vote's card is up — and the focus, press and pull-chain of PLAY and the nav row, scaled on a face inside each button so its hit rect never moves; stepped by MainMenuController |
| `UI/LastTen.lua` | *(none — a helper)* | LAST TEN: the lobby countdown's last ten seconds, the chip over the shop (`UI/LobbyClock`) in step with it, and the lights going out on zero — a silent zero with the lights left up while the map vote's card is over the menu; stepped by MainMenuController |
| `UI/VoteWinner.lua` | *(none — a helper)* | LAST TEN's map-vote winner beat; stepped by MapVoteController |
| `UI/ShopController.lua` | `"ShopController"` | the shop: the catalogue, the money, what is whose, and the layout of the gun counter at every size; the only place Dollars are spent, and CARRY THIS, which puts a gun you own into the loadout you spawn with |
| `UI/ShopRoom.lua` | *(none — a helper)* | where the shop is: the menu's lamp (`UITheme.Backdrop`'s photograph, `UI/BulbFlicker`, `UI/FilmGrain`), the counter, and the one number that is the light; has a frame loop only while the shop is open |
| `UI/BulbFlicker.lua` | *(none — a helper)* | a bulb that will not hold steady, as one number: the breath, the stutters and the long brown-outs. MenuBackdrop and ShopRoom each ask one of their own |
| `UI/ShopRack.lua` | *(none — a helper)* | the wall of guns: a hook for each, by class and price, with its picture (`UI/ItemIcon`), its paper or its stamp. A picture exists only while its gun is on the screen, at most one is made a frame, and none is left when the shop closes |
| `UI/ShopTag.lua` | *(none — a helper)* | a price on a string, the stamp, and a sale: the tag torn off and the stamp coming down |
| `UI/ShopShells.lua` | *(none — a helper)* | a gun's numbers as shells, beside the gun you carry: bright for what you would gain, hollow for what you would lose |
| `UI/GunOutline.lua` | *(none — a helper)* | the painted outline of a kind of gun, for one with no model |
| `UI/ShopFloor.lua` | *(none — a helper)* | the shop's balance roll, and Career's fills, streak pips and claims; see `docs/UI_MOTION.md` |
| `UI/InventoryController.lua` | `"InventoryController"` | INVENTORY: everything that belongs to a player, in six pages, under the menu's light; the first is LoadoutController's editor. `open(page?)`, `close()`, `isOpen()`, `reopen()`, `hasNews()`, `changed`, `spot(name)`; see `docs/INVENTORY.md` |
| `UI/SeasonController.lua` | `"SeasonController"` | THE STREET, the page of THE LONG NIGHT. Full screen like INVENTORY. Sends `TakeGift` and `BuyGift` with a lamp's number and nothing else, hears `GiftTaken`, and draws what ProgressionController has. `open(lamp?)`, `openSheets()`, `close()`, `isOpen()`, `isOn()`, `hasNews()`, `line()`, `lampOf(kind, id)`, `spot(name)`, `changed`. Builds nothing while `SeasonConfig.StartsAt` is 0. In the menu's row it has the place of CODES while a season is on; codes are then typed in from GOT A CODE? on the page and in SETTINGS. Loaded before CodesController, whose panel opens over it on the same DisplayOrder |
| `UI/Season/Street.lua`, `Lamp.lua`, `GiftCard.lua`, `Meter.lua`, `Ways.lua` | *(none, helpers)* | the night, the road, the rain and the thirty lamps (one is made when it comes near and hidden when far); the gift that is picked, how far one is, what lights the most |
| `UI/Season/Sheets.lua`, `SheetBoard.lua`, `SheetStamp.lua` | *(none, a page)* | MISSIONS, the second tab of THE STREET: `Sheets.new(parent, "wide" \| "low" \| "narrow") -> { refresh, focus, news, destroy }`. Four clipboards on a wide screen, two and two on a tablet, one on a phone. A new stamp comes down the first time its sheet is looked at. `UI/VoteCaseFile` says `3 OF 8 STAMPS` on a map's card where it fits |
| `UI/SeasonWord.lua` | *(none, a helper)* | the words for what lies on the street, for INVENTORY and the workbench: `placeOf(kind, id)`, `shown(definition, have)`, `short(place)` (LAMP 12), `how(place)`, `canOpen()`, `open(place)`. Asks SeasonController and says nothing without a season |
| `UI/AwardLamp.lua` | *(none, a helper)* | what a round did for THE LONG NIGHT, on AwardController's card: a scrap of paper beside a wide one (`placeTag`), a line on a narrow one (`placeLine`) |
| `UI/ThingPicture.lua` | *(none, a helper)* | the picture of anything one can be given (paint, charm, look, Scrip): `new(parent, { flat }?)`, `set(kind, id)`, `resize(w, h)`, `destroy()`, `words(kind, id, amount)`. COSMETICS draws its paints and charms with it as well |
| `UI/FeedbackController.lua` | `"FeedbackController"` | when Wally asks (after the 1st, 4th and 12th finished round, on the menu's front page, after everybody else who has something to say there), TELL SPACECASE201 from SETTINGS, PAUSE and the strip of tape on the menu (`tell()`), and what happens to a line when a round takes the player. `UI/FeedbackCard.lua` is the paper it stands on, a strip above a phone's keyboard while one writes; `UI/TourFace.lua` has three moods for it |
| `UI/FeedbackPage.lua` | `"FeedbackPage"` | WHAT PLAYERS SAY, for the owner: a day's faces and notes, day by day. Only built on an owner's machine |
| `UI/Inventory/*.lua` | *(none — helpers)* | its pages and what they are made of. `Own` is the only one that asks the mirrors and sends anything |
| `UI/ServiceTag.lua` | `"ServiceTag"` | a level as a graded chip, a title as RichText, and a player's card as one line; see **Progression on screen** |
| `UI/NametagController.lua` | `"NametagController"` | teammate nametags in prep and breathers |
| `UI/GoalBook.lua` | `"GoalBook"` | what the player is working toward, in words, with `~N ROUNDS` estimates |
| `UI/MenuNameplate.lua` | `"MenuNameplate"` | the menu's top-right plate: chip, name, XP bar, career line, wallet |
| `UI/LastCall.lua` | *(none — a helper)* | the strip of paper in the menu's top bar that says Beta is coming, with ALPHA SURVIVOR on it (`Config/BetaConfig`). Made, laid out and stepped by MainMenuController, and never made with `LastCall` off or once Beta is out |
| `UI/MenuCinema.lua` | `"MenuCinema"` | the menu's letterbox, gate and film grain, and the subtitle line under PLAY; builds, steps and gates `UI/MenuOutside`; stepped by MainMenuController |
| `UI/MenuTonight.lua` | `"MenuTonight"` | NOW SHOWING: takes over the lobby panel MainMenuController builds (`attach`) and is the only writer of where its lines stand; the map's picture, STARRING and the pips; `getLeft()` for whatever has to stop short of it |
| `UI/PicturePatches.lua` | *(none — a helper)* | `attach(label, behind)` once for a label that may show a picture with a red cross in it: small patches in the color of what is beside it, from `PictureConfig.Covers`, that stay where they belong however the label is cropped, resized, tinted or faded. MenuTonight, VoteCaseFile and MapVoteController |
| `UI/MenuParty.lua` | `"MenuParty"` | who you are playing with, on the menu itself: the row of round places between the title and PLAY, an invitation's card (X and Y on a controller), and one line of news; attached, laid out and stepped by MainMenuController, told the party by PlayController (`show`) |
| `UI/PlayerListController.lua` | `"PlayerListController"` | WHO IS HERE, in the place of Roblox's player list, which `MainMenuController.applyCoreGui` keeps off for as long as `PlayerListConfig.Enabled`: `open()`, `close()`, `toggle()`, `isOpen()`, `leavesControls()` (true while Tab is only held). Its round button is told where it may be by MainMenuController (`setButtonVisible` in a round, beside the pause button's; `setMenu`), and PlayController says when the party is another one (`partyChanged`). No loop, and no remote but an owner's (`BouncerAct`); rows listen to attributes only while it is up. The callsign or title somebody wears stands between their badges and what they are doing, where a row has the room. Off, nothing of it is built |
| `UI/BouncerButtons.lua` | *(none — a helper)* | REMOVE, BAN and LET BACK IN for one person, with their questions: `new(parent, onDone, onAsk?)`, `set(person, can)`, `resize(w, h)`, `asking()`, `rest()`, `first()`, `destroy()`. A strip never changes its height, and what has just appeared takes no press for `BouncerConfig.Settle` |
| `UI/BouncerPage.lua` | `"BouncerPage"` | REMOVED AND BANNED, for the owner: who left in the last half hour, who is banned, a name to type. Opened from the head of WHO IS HERE, to which its CLOSE leads back (`close()` alone does not). Only built on an owner's machine |
| `UI/NameCard.lua` | (a plain module) | the seventeen name cards of `LookConfig` (the plain one, twelve to buy or earn, and the four of THE LONG NIGHT), drawn out of frames, lines and gradients: `NameCard.new(parent, width)` (`width / 4` high) with `show(info)`, `resize(width)`, `live(on)`, `destroy()`; `NameCard.of(player)` reads what somebody wears, `NameCard.watch(player, fn)` says when that changes. A worn color is moved toward black or white until it can be read on the card. A new card is a row in `LookConfig` and a design under the same id here |
| `UI/PartyPage.lua`, `UI/PartyFace.lua` | *(none — helpers)* | the PARTY page of the PLAY panel (places, code, everybody else here, READY, Roblox's invite window), made by PlayController; one round place, used by both and by the card |
| `UI/BestLine.lua` | *(none, a helper)* | YOUR BEST or NEW BEST for the results poster: Classic's `bestWave`, Campaign's `bestCampaignWave`, against the wave this round reached. Read when RoundEnded comes, which is before the new record does. Nothing for a first round, a record that was not read, Versus, EVERY MAN and somebody who only watched. `UITheme.Reveal.Best` |
| `UI/TeamLine.lua` | *(none, a helper)* | the line under the results' table: what a Classic team did together, kills, saves and jobs. ResultsReveal draws it where 20 points are left above PLAY AGAIN, so never on a phone |
| `UI/TeamPoster.lua` | *(none — helper)* | how a Campaign ends for two or more: the team's numbers, a card for each player, NOBODY LEFT BEHIND; and where everything on that screen stands (`plan`). Made, stepped and skipped by UI/ResultsReveal, which works out the titles and why each is somebody's |
| `UI/SidePoster.lua` | *(none, a helper)* | what the results poster says to somebody who played the infected in VERSUS: `write(payload, labels, wave, waves, clock)` (true if they won the half, false if not, nil if they were no infected) and `match(match)`, the line with who won. Called by UI/MainMenuController |
| `UI/ModeCards.lua`, `UI/MenuOutside.lua` | *(none — helpers)* | the faces of the mode cards, stepped by MainMenuController; what is heard outside the safe room, and the dust, stepped by MenuCinema |
| `UI/SafeArea.lua`, `UI/MapDossier.lua`, `UI/FilmGrain.lua` | *(none — helpers)* | for the menu overhaul: the screen's insets and a television's title-safe margin in reference px, with a `changed` signal, and the calls every scrim, tint and bar in the client reaches the edges of the glass by on a phone with a notch (`cover`, `inner`, `bleed`, `edges`); each map's and mode's case-file lines read from MapConfig, PuzzleConfig, WeaponConfig, InfectedConfig, GameModeConfig and CampaignConfig; the film grain (specks and scratches, 12 fps, owner-stepped, none under Reduce Motion). See `docs/UI_MOTION.md` |
| `UI/ServiceRecord.lua`, `UI/Covering.lua` | *(none — helpers)* | CAREER's SERVICE RECORD view; the list of screens that draw over the round |
| `Effects/DebrisController.lua` | `"DebrisController"` | the flying pieces of broken glass, wood, stone and metal; bullet chips off hard walls |
| `Effects/BoneController.lua` | `"BoneController"` | a monster that is one skinned mesh, its bones put where its unseen parts are, once a frame; see **Special poses** |
| `Effects/BossScare.lua` | `"BossScare"` | the start one player gets when the owner's Bacteria Monster is suddenly in front of them; see `docs/BOSSES.md` |
| `Effects/HazardController.lua` | `"HazardController"` | a Spitter's acid on its way through the air, the bubbles of its pool swelling, and a Bacteria Monster's colony throbbing; see **The acid in the air** |
| `Effects/AbilityEffects.lua` | `"AbilityEffects"` | what an ability looks like, from `AbilityEvent`: turret tracers, the frost field, the airstrike's mark, plane and blasts, the heal's ring, the walrus's breath |
| `Effects/GroundMarks.lua` | *(none — a helper)* | the three circles of floor an ability draws (frost, strike, heal): lines on one flat sheet whose outer edge is the radius the server sent, and what stands up along it; moved by AbilityEffects |
| `UI/CampaignController.lua` | `"CampaignController"` | the Campaign card (what to do next, how far it is and why, the numbered route of light towers and the radio mast, the finale's segments and the stamps) and Campaign's world effects on this screen: the red lights' pulse, the tower strobes, the kindling flicker, phone light culling and the power line |
| `UI/CampaignGuide.lua` | *(none — a helper)* | the one next thing to do in a Campaign round, for whoever the camera is behind: `read()` gives the sentence, the line under it, where it is and what the sign over it says, worked out from what the server publishes and never empty. The card, the sign, the outline, the towers' boards, the prompt at their box and the tips all ask it, so no two can disagree; the words are `CampaignConfig.Guide` |
| `UI/ClueGuide.lua` | *(none — a helper)* | the same for a Classic round: what comes next on the way to the loot room, out of what PuzzleService publishes (`GA.ClueStep`, `PuzzleConfig.GoalTag`); drawn by the sign, the outline and the counter's card |
| `UI/ClueLine.lua` | *(none — a helper)* | its two lines on that card: an arrow, what to do, how far, and what it is |
| `UI/JobGuide.lua` | *(none, a helper)* | the same for what the radio asks for: the tagged thing and the job's name, before the next clue; nothing while one stands in the circle; drawn by the sign |
| `UI/Signpost.lua` | *(none — a helper)* | the sign over that thing, or beside the crosshair with an arrow while it is out of sight; WaypointController builds it, steps it and answers for where it is (`getBoxes`), and draws its own arrow for nothing the guide is on (`CampaignGuide.owns`) |
| `UI/Arrow.lua` | *(none — a helper)* | the round arrow the card and the sign turn |
| `UI/TowerPuzzleController.lua` | `"TowerPuzzleController"` | a press on a light tower's puzzle prop (fuse, note, junction box) sent as TowerPuzzleAct, and TowerPuzzleResult routed to VaultController's keypad or GeneratorController's board on their tower route; draws nothing |
| `UI/NotesController.lua` | `"NotesController"` | the papers the team has read (`NotesKept`, from `Level/NotesService`): the tile at the hotbar's end, the key, and the line under the page. The page itself is VaultController's reader, by `openKept` |
| `UI/FuseBoard.lua` | *(none — a helper)* | CONNECT THE FUSE: the board GeneratorController draws for a tower's fuse, twelve round tiles of wire between the fuse and the lamp, with the current shown as it runs (`Shared/Util/WireFlow`); laid out in whole pixels, built once for each board, stepped and closed by GeneratorController. On a touch screen every tile has a clear button `Over<n>` above the wires, because a finger is given to what lies on top |
| `UI/EchoBoard.lua` | *(none — a helper)* | REPEAT THE SIGNAL: a light tower's four lamps that show a row and are pressed in the same order (`Level/Generators/Echo`); opened, stepped, sent and closed by GeneratorController, as the next two are |
| `UI/DialBoard.lua` | *(none — a helper)* | TUNE THE SIGNAL: a radio's knob, two arrows, a screen with a wave on it and LOCK (`Level/Generators/Dial`) |
| `UI/CrankBoard.lua` | *(none — a helper)* | START THE GENERATOR: a cord to hold and let go while a needle is in the green, and the engine it turns (`Level/Generators/Crank`) |
| `UI/BoardSigns.lua` | *(none — a helper)* | what those three say with: the one line at the top, the steps, the hand that shows it once, checks, crosses, arrows, a plate of sheet metal |
| `Effects/CutsceneController.lua` | `"CutsceneController"` | Campaign's escape, flown on every client from `FL_CampaignCutsceneAt`, and its Studio preview (`CampaignConfig.Debug`: `PreviewReplayKey`, F8, and the round-start `PreviewCutscene`, off); takes the camera and gives it back by five independent exits |
| `Effects/CutsceneTimeline.lua` | *(none — a helper)* | the escape's flight, camera and boarding: pure arithmetic on a landing-zone frame and a time |
| `Effects/CutsceneNight.lua` | *(none — a helper)* | the escape's night light: moonlight on the cutscene's own helicopter, a far-out sheen and a lift on the film's grade, by how dark Lighting.ClockTime says it is, and through the Sighting and the start of Inbound a stronger far look (a brighter edge and body, solid rotor blades, a brighter beam, its lamps as points of light), and no drawn beam where Spotted has its lamp at the lens's side or behind it; required inside CutsceneController:play, gone with the film |
| `Effects/CutsceneClear.lua` | *(none — a helper)* | keeps the escape's subject in sight: at each cut it looks along the lines the coming shot will look along, to the helicopter, the people or the mast's top light, and what of the live map covers them or is round the lens (whole trees and props; never ground, walls, buildings or the Campaign's own things) is not drawn until the next cut, on this screen only; still cameras are placed as if it were not there; the size of the helicopter is read off its parts, before it is dressed in meshes (`airframe`); required inside CutsceneController:play, and the film's trove puts everything back |
| `Effects/CutsceneSpotted.lua` | *(none — a helper)* | where the escape's Spotted camera stands, and through how wide a lens: the places round the team weighed once, over the three seconds before the shot, against the map, the radio mast and the survivors' own bodies as they are dressed, for the one that shows most of you, the others and the helicopter that finds them; no frame of it over 12 ms or so, and on a machine too slow to weigh them all the best found by the shot; required inside CutsceneController:play, writes only the cutscene's own frame |
| `Effects/StandInJoints.lua` | *(none — a helper)* | the joints of an avatar's copy in the escape, on either of the two kinds Roblox builds avatars on (Motor6D, or the upgraded AnimationConstraint): finds them, counts them, says which it found when a copy is refused, and turns one on top of its clip (the arms at a high door; a door sitter's outer arm, knees and neck); required inside CutsceneController, let go of with the copy |
| `Effects/IntroController.lua` | `"IntroController"` | THE LAST QUIET NIGHT, the film a Campaign round opens with, on each screen that has `FL_Intro`: black in the frame the menu goes, the house built under that, one clock with one stop in it, SKIP, and one way out that gives everything back and sends `IntroDone`. `holds()` and `ended` are for what opens by itself at the ready gate. `CutsceneController:isRunning` answers for it |
| `Effects/Intro/Shots.lua` | *(none — a helper)* | the film's camera at film time `t`, out of `IntroConfig.Shots`: pure |
| `Effects/Intro/Cast.lua`, `CastPoses`, `CastProps` | *(none — helpers)* | who is on the couch (copies of the avatars, made by CutsceneController's own three functions, posed through `Shared/Util/PoseRig`), what is in their hands, and the one in the street; `Cast.zombie()` gives the news one too |
| `Effects/Intro/Night.lua` | *(none — a helper)* | `Lighting` as the film needs it, written again every frame over what `AtmosphereService` writes, and at the end exactly what that last wanted |
| `Effects/Intro/Sounds.lua` | *(none — a helper)* | every sound of the film but the voices: one table of cues, each once, and one of beds, each a line over the film |
| `Effects/Intro/Titles.lua` | *(none — a helper)* | the black, the letterbox, the captions, TURN ON THE TV, SKIP and the title |
| `Effects/Intro/Room*.lua`, `Street.lua` | *(none — helpers)* | the living room and the street outside it, built of parts, and all that moves in them by itself |
| `Effects/Intro/RoomImported.lua` | *(none — a helper)* | the same house and street as meshes, where the place has them (`ImportedPieces`): asked for while the lobby counts down to a Campaign round (`foresee` in IntroController), waited for 3 seconds at most from the first black (`MESH_WAIT`), and each takes the place of the parts of that name, which `RoomKit` then does not build |
| `Effects/ImportedPieces.lua` | *(none — a helper)* | what was modeled in Blender for the films, for whoever builds a thing of it: asks for the meshes of one or more sets out of their folders in `ReplicatedStorage` (`Shared/Util/FilmPieces`), says which are there with their pictures, and puts copies of them where they belong, as they are, in one color, or glowing |
| `Effects/CutsceneHelicopter.lua` | *(none — a helper)* | the escape's helicopter as meshes: asks for its 16 pieces early in a Campaign round and once more under the black before the flight, and, where all of them are there, puts them over the helicopter out of parts once that has been measured, and takes out the parts they draw. All of it or none; required inside CutsceneController |
| `Effects/PaintAhead.lua` | *(none — a helper)* | draws copies of meshes in a corner of the glass where nobody can see them, so that Roblox fetches what they are painted with before they are seen; CutsceneHelicopter uses it early in a Campaign round and again from the finale on |
| `Shared/Util/SoftShaft.lua` | *(none — a helper)* | a shaft of light with no hard edge: a Beam with a puff of smoke for its picture (the street lamp of the first film, the searchlight of the escape), or several Beams one inside the other (the lamps of a light tower, 4) |
| `Effects/Intro/Television*.lua`, `News*.lua` | *(none — helpers)* | what is on the TV and who is on the news. `NewsGuest` is the owner's own newsreader (a model `News Reporter` in `ReplicatedStorage.Assets`) and `NewsGuestDana` the owner's own reporter (`Dana`), each in place of the one out of plain shapes; `NewsGuestBody` is what they share: finding, copying and measuring somebody, what hangs on which bone, the face, and one who cannot be bent. `PoseRig` bends them. A mouth goes by the voice where one is heard (`TelevisionNews.mouth`), and by the letters where none is |
| `Effects/Intro/Lines.lua` | *(none — a helper)* | `IntroConfig.Lines` as they are said in this round: the map's name or the Backrooms' own, and which of them has a recording (`AudioConfig.IntroVoice`). The captions, the voices and the mouths all read this |
| `Effects/Intro/Voice.lua` | *(none — a helper)* | the lines said out loud by Roblox's own speech or a recording, through a small TV speaker, acted by each line's curve. At most six requests a film and never one twice, because the whole game may make one a minute and six more a player. A recording that does not load is asked for as speech, and may take the seventh |
| `Effects/Intro/VoiceTryout.lua` | *(none — a helper)* | Studio only: the switch `FL_DebugTest` `Voices` says the newsreader's, Dana's and the advert's lines in other voices of Roblox's, with their numbers on the screen, to choose `IntroConfig.Voices` by ear |
| `Effects/LastLightBeams.lua` | *(none — a helper)* | Last Light's camera-facing beams (the pillar, the searchlight's shaft), its fire and its smoke, faded on this screen where its camera stands in or beside them; started by LastLightController |

### The acid in the air

A third of a second before a Spitter's pool appears, the acid leaves its mouth.
The pool is the hazard and nothing about it waits for this; the glob only says
where it came from and after whom.

- The server hangs one `Attachment` tagged `Attributes.SpitTag` in the creature's
  head (`Specials/Spew.spit`), with `Attributes.Spit.Target` (whose feet it is
  steered at) and `Flight` (seconds until it lands). Every client flies its own
  glob from it on `RenderStepped`, connected only while one is in the air. Moved
  by the server it would arrive as half a dozen positions.
- Where the pool will lie is not known until the wind-up ends, so the glob stops
  short of the floor until the marker carries `Landed`, set in the same frame as
  the pool is laid. It cannot come down anywhere else.
- A marker that goes without `Landed` was cut short: a shove, a death, the target
  gone, a despawn, no floor. The glob goes on that frame. That is why it is a
  marker and not a remote, which would need a second one to call it back.

### The pieces of a broken thing

`Effects/DebrisController.lua` is the client half of destruction, built the way
gibs are. The server hides the part and sends one `WorldBroken` event (see
`DestructionService`); every client in range throws its **own** pooled pieces
from it, so nothing is replicated and a late joiner sees the hole and no flying
glass.

```lua
DebrisController:chip(position: Vector3, normal: Vector3, material: Enum.Material)
DebrisController:setEnabled(value: boolean)
DebrisController:setQuality(scale: number)
DebrisController:getActiveCounts(): { fragments: number, chips: number }
```

- A ring of pooled parts in `Workspace.FL_Debris`, never under `CurrentMap`:
  `max(floor(DebrisConfig.Budget.MaxFragments × GoreConfig.BudgetScale[class]),
  MinFragments)` slots, re-measured on `Device.changed`, built lazily and never
  destroyed. `CanQuery`, `CanTouch` and `CastShadow` off, collision group
  `"Debris"` (probed with a pcall; `CanCollide = false` without it).
- Per row: culled past `DebrisConfig.Life.CullDistance` from the camera, styled
  by `DebrisConfig[kind]`, copying the broken part's material, colour and
  pre-break transparency, seeded with `Random.new(seed)` so every client throws
  the same pieces. Settled pieces are anchored; the last `Life.FadeSeconds`
  fade every frame; gone at `Life.Seconds`.
- A particle burst per break through `ImpactController.spawnImpact` with no
  bullet hole, and the holes already on a part cleared when it breaks — and
  off every box in a blast's `moved`, where a thrown prop stood.
- `chip` is called by `ImpactController` for Stone, Wood and Metal impacts:
  `DebrisConfig.Chips`, rate-limited, off on phones.
- Silent — the server plays the break. Wired into
  `SettingsController.applyGoreBudget` like `GoreController`.

### What a hit does to a body

All of its numbers, and a switch for each of the four, are in `Shared/Config/HitFeelConfig`.
How far a joint turns is with the poses (`FLINCH` in `InfectedPoseController`, `BUCKLE` and
`FLING` in `InfectedMotion`).

| | Where | What |
|---|---|---|
| `Stride` | `InfectedBrain:flinch` | a round that does not kill slows the body for a moment: a Common by where it was hit, a leg longest; a special a little; a boss not at all |
| `Blast` | `InfectedService:knockBack` | two pellets or more of one blast from within 18 studs give a Common that lives the stagger of a shove, 0.45 s |
| `Own` | `Effects/HitFeel.landed` | the puff, the thud, the jolt and the sparks of your own shot on the frame of the press, whatever the ping |
| `Stumble` | `InfectedService:_stepStumble` | a boss staggers at three marks of its health; see docs/BOSSES.md |

- **Nothing is pinned.** After a hold a body is left alone for as long as it was held, so the
  fastest gun slows it half of the time at most. A body that drives itself (`pause`) or is off
  the ground is not held at all, and a speed somebody else sets while it is held stands.
- **What is drawn early never says that it counted.** Marker, number, fall, points and kill
  wait for the server. A shot it refuses leaves a puff.
  What is known beforehand to be refused draws nothing: a rival in EVERY MAN FOR THEMSELVES
  before the fight is open, or one who has only just come back.
- **The echo is known by the shot's seed**, not by the time. What this screen did not draw
  comes from the server as before, so a hit is never without anything.
- **The jolt says where.** Yours comes from the shot itself, somebody else's from the part its
  `GoreEvent` names, anything else from the drop in health, as for the trunk. A leg or an arm
  shows it with the limb, and the head goes no further for any of them than for the trunk.

### Blood, wounds and meat

`GoreController` is the client half of a kill. Nothing it draws is replicated: every
client in range feeds the seed of the one `GoreEvent` to `Random.new` against the same
map, and gets the same splat on the same wall.

| File | What it draws |
|---|---|
| `Effects/GoreController.lua` | what is in the air, on four emitters a slot, and which of the rest an event asks for, by its `cause` (`GoreConfig.Cause`) |
| `Effects/GoreShapes.lua` | nothing: what a splat, a pool, a hole, a cut end and a lump are made of, as rows of flat ovals. Every color comes from here, out of `GoreConfig.palette()` |
| `Effects/GorePieces.lua` | the parts, made once and painted again, and who gives up a place when all are in use |
| `Effects/GoreMarks.lua` | splats, what runs down from them, single drops, pools, and the black a blast leaves |
| `Effects/GoreWounds.lua` | holes, and both ends of what came off, welded to the body |
| `Effects/GoreMeat.lua` | loose meat |
| `UI/LensBlood.lua` | blood on the visor: splats at the rim on the side it came from, what runs down from them, the wipe of a medkit, and the veins of somebody nearly dead. OverlayController says when; `GoreConfig.ScreenBlood` how much, by device |
| `Effects/KillFlash.lua` | where bodies stay whole, the light of the blow: a blade's slash, a bat's ring, a headshot's pop, and dust (`GoreConfig.Blow`) |
| `Effects/GoreLeaving.lua` | a body that leaves while somebody looks (`Attributes.Infected.Going`), and skin burnt black |

```lua
GoreController:setEnabled(value: boolean)                 -- GORE; these three are
GoreController:setGibs(value: boolean)                    -- SettingsController's
GoreController:setQuality(scale: number)                  -- applyGoreBudget
GoreController:clearMarks(cframe: CFrame, size: Vector3)  -- DebrisController, a box that broke
GoreController:clearAll()                                 -- the map is going
GoreController:spawnBlood(position: Vector3, normal: Vector3?, scale: number?)
GoreController:hitPuff(position: Vector3, normal: Vector3, pellets: number, share: number)  -- HitFeel, your own shot
GoreController:screenBlood(count: number?, color: Color3?)
GoreController:getActiveCounts(): { [string]: number }
```

- **Blood lands where it was thrown.** A splat is followed through its fall, and fitted to
  what is there when it arrives: every oval of it lies on something with all of it, or is
  cut back to the edge. A mark goes along with a door that moves and goes away with a
  board that breaks; blood on its way to a window that breaks flies on through it.
- **A pool waits for the body.** The trunk's `Anchored` turning true starts it.
- **What is on a body is welded to it** and stays in `Workspace.FL_Gore`, never in the
  body's own model. There are more cuts under a bomb than places for them, so each end is
  remembered while its body lies there and the places go to the ends nearest to the eye.
- **Nothing is built when somebody dies.** `GoreConfig.Slots` has the rings by device, filled
  a few a frame after joining: at most 122 parts drawn on a phone, 286 on a tablet, 424 on
  a console and 1010 on a computer. What a crowd that dies at once asks for is spread over a
  few frames, 1.5 ms of each.
- **One color.** `GoreConfig.BloodStyle` is `"Red"` or `"Green"`, and no file that draws a
  zombie's blood has a color of its own. A survivor's own is `UITheme.Color.Blood`.
- **GORE** is FULL, LOW (half the splats; no meat, wounds or bone) or OFF (none of it, and what
  is there goes). `GoreConfig.Ceiling` is the most this place allows whatever a player
  picks: `"Full"`, `"Toned"` (LOW), `"Teen"` (below) or `"Clean"` (OFF, and the server takes
  nothing apart).
- **Where bodies stay whole** (`"Teen"`, which is what is published) none of the above is
  drawn but fire. A hit is a puff gone in a third of a second; a kill leaves one splat about
  a stud wide close behind it and one dark stain beside the body, which goes when the body
  does (`GoreConfig.Little`). `GoreConfig.WholeSlots` caps what lies about: 6 splats and 12
  stains on a computer, 3 and 6 on a phone. The lens gets two or three small drops after a
  bad hit and nothing from a kill. The row in SETTINGS is BLOOD, ON or OFF; OFF keeps the
  light of the blow, which is not blood.

### What a survivor is carrying, on the survivor

`Survivors/CarryVisualService.lua` mirrors two slots onto the character model,
server-side, so every client sees the same thing at the same moment:

| Mount | Shows | Anchor |
|---|---|---|
| `Back` | the Health slot, unless it is the selected slot | `UpperTorso` / `Torso` |
| `Hands` | whatever is selected: the weapon, medkit, defibrillator, pills or throwable; nothing while hanging from a ledge | `RightHand` / `Right Arm` |

A weapon is held by lining its `Grip` attachment up with the hand rather than by
a table of per-weapon offsets. `PlaceholderFactory` stamps that attachment on
every world model and every viewmodel — at the model origin for a shape it
authored, guessed from the handle's own box for one it was given — so nothing
downstream has to know what a particular gun looks like.

An item is shown as the model it lies on the floor as: the map's, the user's, or
the one that comes with the game (`PlaceholderFactory:buildLoosePickup`). Only a
medkit can have nothing to show, on a map without one.

This is not only decoration. `ImpactController` resolves another player's muzzle
flash by searching their character for an attachment named `Muzzle`, falling back
to a guessed point in front of their face. Every world weapon model carries one,
so a gun in somebody's hands moves their muzzle flash to its barrel with no
change on the client at all.

`ViewmodelController` hides the LOCAL player's own copy, keyed to whether the
camera is third-person rather than to whether the viewmodel is up — a downed
survivor's viewmodel goes away while their camera stays at their head.

### The flashlight

`AtmosphereService` opens the round under a low orange sun and is pitch dark by
wave 7. Until this existed that ramp was pointed at nothing — the map went black
and the survivors had no way to see into it.

Two lights per survivor, and they are not the same light:

- **The world beam** hangs off the weapon in their hands (`CarryVisualService`),
  so a teammate's beam sweeping a doorway is a real read from forty studs. Only
  weapons carry one: a survivor who has pulled their medkit out goes dark for the
  length of the heal.
- **The view beam** is the local player's own, carried by the camera
  (`Client/Effects/FlashlightController`), because a gun points where the ARM
  points and a player aims with the CAMERA. `ViewmodelController` switches off
  the owner's world beam for them alone, so nobody sees two coincident lights.
- **Its color** is what somebody wears (`FL_WornLight`, written by LookService). A color takes light away, so its lamp is
  turned up by as much (`Shared/Util/TorchColor`): nobody sees better or worse for it. A change colors the lamp that is
  there and does not build the gun again.

It is always on, with no toggle — a toggle needs a key, and only a keyboard has
one to spare. `GameConfig.Flashlight` carries the reasoning and the numbers, both
shared by the two lights so they cannot drift apart.

The view beam is turned down in front of near things (`Near`): at full strength a
paper on the wall, a white door or a pile of money at arm's length is one white
shape with a glow round it. Three short rays say how near they are; glass is
looked through, and a body never counts, so nothing gets darker round a zombie.

The `brightness` setting is the other half of playing in the dark: a client-side
`ColorCorrectionEffect` owned by `OverlayController`, lifting mid-tones without
opening the fog, so a phone in daylight is not a different game.

Shadows are off on both: four shadow-casting spotlights in a horde is the most
expensive thing this game could ask a phone to draw, and against fog that thick
the shadows are invisible.

### Animations

`Shared/Util/AnimationCache.lua` owns one `Animation` instance per asset id, for
the life of the server, and preloads them. Nothing else may build one.

Two things make an animation fail intermittently, and both were happening:

1. **Destroying the `Animation` after `LoadAnimation`.** The track resolves its
   asset fetch *through* that instance, so destroying it leaves the track
   pointing at nothing — which works when the id was already cached and silently
   never plays when it was not.
2. **Not preloading.** A track whose asset has not arrived reports `IsPlaying`,
   has `Length == 0`, and moves nothing. Forty zombies spawn in the first ten
   seconds of a round.

A third made it hard to diagnose: `LoadAnimation` does **not** throw for an id
that is missing, private, or owned by another account — it returns an ordinary
track that never plays. `PreloadAsync`'s per-asset status is what actually knows,
so `AnimationCache.hasFailed(id)` is how a broken id gets named in the log.

Roblox only plays animations owned by the place's creator or by Roblox itself.
An id uploaded under a personal account, in a group-owned game, fails exactly
this way — and that is now the message you get.

Audit check **9j** rejects both `Instance.new("Animation")` outside the cache and
any destroy-after-load.

### Dollars, the shop, and loadouts

The only persistent state in the game but for the choices on the settings screen
(**Settings**, below). Everything else is round-scoped and dies with the server.

| File | Owns |
|---|---|
| `Shared/Config/EconomyConfig.lua` | earning AND pricing, in one table |
| `Shared/Config/LoadoutConfig.lua` | what a loadout is; `sanitise` is the only way one enters the game |
| `Server/Economy/ProfileService.lua` | the DataStore, the session lock, the in-memory profile |
| `Server/Economy/EconomyService.lua` | the earning rules and the purchase path |
| `Server/Survivors/LoadoutService.lua` | which two weapons you spawn holding |
| `Client/UI/ProfileController.lua` | this client's mirror; the shop, the loadout screen and INVENTORY read it |
| `Shared/Config/LeaderboardConfig.lua` | the three global boards, and the shape of a lifetime row |
| `Server/Economy/LeaderboardService.lua` | the OrderedDataStores: publishing at round end, paging on request. Nothing is published from Studio, and no row without a real account behind it (a Studio test's players are -1, -2) is published or shown |
| `Client/UI/LeaderboardController.lua` | the RANKS panel |

The profile carries a **`lifetime`** row alongside the balance — the only totals
in the game that survive a rejoin, and what the global boards rank. Its shape
comes from `LeaderboardConfig.blankLifetime` rather than a literal, so a board
can never name a field the profile does not have. `ProfileService.recordLifetime`
is the only thing that writes it and folds each field by its own rule: a *best*
is replaced when beaten, a *total* is added to. See `docs/LEADERBOARDS.md`.

**Earning and pricing live together** because they are two ends of one number.
`scripts/economy.py` models a round from the real wave table and the real
catalogue and fails when the roster stops taking 30–40 rounds to unlock; it runs
in `check.sh`. The one thing it cannot derive is how many infected a player kills
— the Director replaces what you shoot — so that is a stated assumption printed
in every report.

**What a gun is worth is checked too.** `scripts/weapon_balance.py` works out every
gun's damage with its reload counted in from the real config and holds the classes to
what `WeaponConfig`'s header says of them; it runs in `check.sh`. The guns side by
side are in `docs/WEAPON_BALANCE.md`.

**The one rule in `ProfileService`: a profile that failed to LOAD is never
SAVED.** If the store is unreachable the player gets a working default for the
session, marked `degraded`, and nothing is written — the alternative is a
transient outage replacing forty rounds of progress with a starting balance.
Session locking (`lock = {jobId, at}`, taken inside an `UpdateAsync`, stolen only
once stale) exists because Roblox will run one player in two servers at once.
Every operation on the key is an `UpdateAsync`; a Get-then-Set cannot notice a
lock changing between the two.

**One account has one session on a server.** Somebody whose connection dropped is
often back on the same server before the last write of their old session has
landed, or before Roblox has taken their old Player out, and the lock cannot tell
the two apart: both carry this server's id. So the new session ends the old one,
waits for its last write, and only then reads. And that last write is tried for
as long as the lock lasts (`LOCK_TTL`), not five times, because no later one makes
up for it: a store that did not answer as a round ended used to cost whoever left
on the scoreboard all of it.

**The client never names a price.** A purchase carries an item id; cost,
availability and affordability are all answered server-side.

**Balance is an attribute**, not a remote — it moves on every kill. The `+$4`
popup is derived from the delta, so no remote carries it and the round bonus gets
the same treatment for free.

**A loadout is Primary + Secondary only.** Medkits, pills and throwables stay on
the floor of the map: the scavenging loop is most of what makes a level worth
walking slowly through, and a loadout that could carry a kit turns Dollars into a
purchase of survivability rather than of preference.

### Name cards, colors, badges and the last rounds: what is saved

| module | registry name | what it does |
|---|---|---|
| `Shared/Config/LookConfig.lua` | *(none, data)* | the cards and colors: what each opens at and costs, and which are earned |
| `Shared/Config/BadgeConfig.lua` | *(none, data)* | the badges, in the order of their page |
| `Economy/ProfileService.lua` | `"ProfileService"` | `looks`, `badges` and `history` in the profile, and every rule of who has what |
| `Economy/LookService.lua` | `"LookService"` | answers `BuyLook` and `WearLook`, and keeps `FL_WornCard`, `FL_WornColor`, `FL_WornLight` and `FL_WornBadges` in step |
| `Economy/RoundBook.lua` | `"RoundBook"` | writes each round into the history of whoever was in it |

```lua
ProfileService:getLooks(player): { owned, worn }     -- owned: everything that may be put on, bought or earned;
                                                     -- worn: { Card: id?, Color: id?, Badges: "A,B"? }, nil for none
ProfileService:getWorn(player): worn                 -- that half alone
ProfileService:ownsLook(player, id): boolean
ProfileService:buyLook(player, id): (boolean, reason?)   -- "notready" "unknown" "owned" "earned" "season" "level" "scrip"
ProfileService:wearLook(player, kind, id): boolean   -- "" takes it off. True when that is what is worn now
ProfileService:getBadges(player): { [id]: true }
ProfileService:earnBadge(player, id): boolean        -- true the first time only
ProfileService:wearBadges(player, ids): boolean      -- "A,B,C", kept to those that are earned
ProfileService:addHistory(player, row, instead?): boolean
ProfileService:getHistory(player): { row }           -- newest first, eight at most
ProfileService.leaving                               -- (player): the last moment something can go into a profile
ProfileController:getLooks() / getBadges() / getHistory()   -- the client's copy, never nil
```

**What is earned is not stored.** A card with an `earn` is had by the lifetime record, asked every time, so whoever
had done it before there was a card has it at once. The owner of the game has every card and color the same way, and
none of it is in the save. What is bought is.

**A row** is `{ mode, map, difficulty, wave, won, kills, revives, when }`. `difficulty` is nil in VERSUS and EVERY MAN
FOR THEMSELVES, `when` is `os.time()`, and `mode` and `map` are always ones this build has: a row with another is
dropped on the way in, so a screen can look both up. Whoever leaves in the middle has a row at once, not won, and if
they are back and play it to the end the real one takes its place. A Versus match is one row for both halves, won by
`VersusService:wonLastMatch`. A round that never reached its first wave is none.

**Leaving has a signal of its own.** The profile of somebody who leaves is let go of in the handler of
`PlayerRemoving`, and Roblox promises no order among those. So whoever has something to write down at that moment
listens to `ProfileService.leaving`, which is fired before, and does not wait in it.

**The second copy.** A server of an older build writes only the fields it knows, so an evening on one would cost a
player every card they had bought. The workbench had that problem first, and has a second copy under a key of its
own. These, and THE LONG NIGHT's four, have theirs INSIDE the bench, as a gun that does not exist (`smith.guns.Keepsakes`): builds from
alpha 75 on carry a gun they do not know along unread, in the profile and in the spare, and for older ones the spare
has it. Beside `smith` in the spare it would have been gone in a minute, because a server of alpha 75 to 79 writes
the spare anew with `smith` alone in it. No join asks the store for anything more than it did. A field of a later
build that must not get lost goes in there too, and this build carries it along (`later.fields`). A new field with a
name of its own goes into `KEPT` in ProfileService as well, or it is taken for a later build's.

**Unknown is not wrong.** A look or a badge this build has never heard of is kept unread and written back as it was,
worn or not, and no screen is told of it.

**A gun that is not there today.** The five guns of `Guns-6.glb` are only in the game while that file is in the place
(`Util/NewGuns`). While it is not, what somebody owns, has killed and carries of them waits in `profile.arms`, and goes into the
record under its own name all the same. A server of an older build would drop it there, so it is in the second copy as well
(`armsOf`). `tests/rig/worlds/newguns_worlds.py` plays that through, with a server of alpha 79z in between.

The two of `Guns-7.glb` go the same way under a name of their own, `arms7`: a server of alpha 80a or 80b knows `arms` and
would throw out of it what it has never heard of, and carries `arms7` along unread. With it goes who has their passes, for the minute
in which Roblox does not answer (`grants`). `tests/rig/worlds/special_worlds.py` plays it with both of those builds.

`tests/rig/worlds/saving_worlds.py` plays all of this through with the real code of alpha 74, 75, 76 and 79z on
one DataStore. `scripts/economy.py` holds the prices against an hour a day: the first card in the first evenings, and
not everything in a week.

### THE LONG NIGHT: watts, lamps and gifts

What it is, how it is started and stopped, and how the next one is made: docs/SEASON.md.

| module | registry name | what it does |
|---|---|---|
| `Shared/Config/SeasonConfig.lua` | *(none, data)* | the lamps, what lies under them, what a round is worth, when it begins and ends |
| `Economy/ProfileService.lua` | `"ProfileService"` | `season`, `seasons`, `sheets` and `told` in the profile, and who may take what |
| `Economy/SeasonService.lua` | `"SeasonService"` | what a round lights, `TakeGift` and `BuyGift`, the words for no |
| `Economy/SheetService.lua` | `"SheetService"` | the eight stamps of every map, and Wally's dare |

```lua
ProfileService:getSeason(player): { id, watts, taken, bought, day }      -- a copy, never nil
ProfileService:getSheets(player): { [mapId]: { [stampId]: true } }       -- a copy, never nil
ProfileService:addWatts(player, watts, day?): (before, after)            -- the same twice when nothing was added
ProfileService:takeGift(player, lamp): (ok, why?, gift?)                 -- "notready" "over" "unknown" "dark" "taken"
ProfileService:buyGift(player, lamp): (ok, why?, gift?)                  -- and "degraded" "owned" "scrip"
ProfileService:stamp(player, map, stampId): boolean                      -- true only when new and written down
ProfileService:settleSeason(player): boolean                             -- true when something was given
ProfileService:toldToday(player): number                                 -- texts to the owner (FeedbackService)
ProfileService:addTold(player)
SeasonService:payRound(player, row, facts): { watts, before, after, lines, stamps, dare, scrip }?
SeasonService:grant(player, watts): (before, after)
SeasonService:isOn(): boolean
SheetService:settleRound(player, row, wave, victory): { stamps, dare }   -- once a round, from payRound; never waits
SheetService:wasAlone(player): boolean                                   -- nobody else was ever in this round
ProgressionService:sync(player)                                          -- everything of theirs, sent again
```

A gift is `{ kind, id?, amount?, also?, instead? }`: `also` is the second thing under the last lamp, `instead` the id
of what lies there when 40 Scrip were given in its place, because it was theirs already.

- **A round** is paid by `ProgressionService.awardRound`, which asks `payRound` once for everybody a round pays, after the
  orders are settled and before the write. Nothing in there may yield. `payRound` asks `SheetService:settleRound` for the
  stamps in a thread of its own: one that throws or waits costs a stamp and never the round.
- **Watts are for whoever did something**: eight kills, or a revive, a tower's light, somebody freed or healed. In EVERY MAN
  and VERSUS eight hits on a rival, or a body among the infected. A Versus match is paid once, when it is over, by the time
  of both halves and the match's winner; its first half pays only the first round of the day.
- **Nothing is given twice.** The bit of a lamp and the thing under it are one step without a yield, so two hundred
  presses in a second are one gift. The day of the last first round is written with its watts. A day is
  `os.time() // 86400`, as for the orders, and one ahead of this server's counts as today.
- **An older server in between** keeps `season`, `seasons`, `sheets` and `told` unread in the second copy.
  **A later season on a server of this build** is put aside whole under its id (`seasons`) and never touched.
- **The end.** `settleSeason` runs at every load and whenever the day is looked at outside of a round. What is lit and not
  taken is given by itself, its bits are set, and the row stays, so no other server can give it again. No screen says so.
  The client is still sent the season, with an `endsAt` that is past, so the street can be looked at.
- **With `StartsAt` 0** nothing is counted, sent, sold or answered.
- **Stamps** are paid only where `stamp` says that one is new: `SheetConfig.Scrip` each, `SheetConfig.Full` more for the
  eighth of a map. As a profile loads, `Out` is stamped once for every map whose Campaign somebody had already escaped from.
  Nothing is stamped for a profile that is only lent, nor in a round in which God or Calm was on.
  `NightPay.stayed(player)`, the rule for having missed more than half of a night, holds for `Held`, `Wally` and `Hard`.
- **The dare** is chosen when a round starts, among what the most players are missing and what can be done that night. It
  stands in `Workspace.FL_Dare` as `Map:Stamp` until the lobby, and Wally says it once to everybody it is open for,
  after the opening captions and before wave 1.

`tests/rig/worlds/watts_worlds.py` plays the saving through with the real code of alpha 74, 75, 76, 79z and the first half
of 80a on one DataStore. `scripts/economy.py`, THE LONG NIGHT, says how many weeks the street takes.

### What players say

`Economy/FeedbackService.lua` (`"FeedbackService"`): HOW WAS THAT ROUND? and TELL SPACECASE201. It checks what a player
sends, has Roblox's filter read every line, counts faces by mode and map, writes a day's page into the DataStore
`FL_Feedback_v1` (at most once a minute and server, and when the server ends; never in Studio), and answers `AskFeedback`
for owners only. No name, no UserId, no time finer than the day. `Economy/PlayerText.lua`, a plain module, is one text a
minute for each player whatever it is for, and the filter with its second and third try; GunsmithService uses it as well.
Remotes: `SendFeedback` and `AskFeedback` up, `FeedbackAnswer` and `FeedbackPage` down. Keys: `day_<days since 1970>_<0 to 7>`.
The marks `felt1`, `felt4` and `felt12` in `taught` say that a question was asked; SHOW TIPS AGAIN keeps them.
`FeedbackConfig.Enabled`. For the owner: docs/FEEDBACK.md.

At the foot of the count stands LOOKED LIKE CHEATING: how many people were noticed for what that day, out of how many who
played (`odd`, kind to people, and `played` in the day's page). The kinds are the Watchbook's, the words `BouncerConfig.word`'s.
The same goes to Roblox as the custom event `Noticed`, once for each person, kind and visit. No name and no UserId in either.

### What nobody can do, and who is sent away

| module | registry name | what it does |
|---|---|---|
| `Security/Watchbook.lua` | *(none, a plain module)* | the server's memory of what somebody did that nobody can: `note(player, kind, how?)`, `of`, `total`, `played`, `takeDay`, `takePlayed`, `noted`, `forget`. It lasts as long as they are here, and half an hour longer (BouncerService), and never punishes. The day counts accounts, not visits. `Flung`, thrown at a speed of the body's own, can be somebody else's doing: nobody is put out for it |
| `Security/MoveWatch.lua` | `"MoveWatch"` | whether bodies go where legs could take them: Fast, Far, Air, Wall. `excuse(player, seconds, why, own?)` for whoever moves a body on purpose; `own` when it is not the server but something in the player's hand, and then it is still looked at whether they come down again |
| `Security/WatchRules.lua` | *(none, data)* | its numbers and its two switches, `Enabled` and `Act`. On the server only |
| `Security/Habits.lua` | *(none, a plain module)* | tells a bad moment from a habit in what clients send: Shots, Hits, Reach. `mayAsk(player, what)` for a handler that answers every press in words, `paused(player)` for everything a survivor can do, `fine(player, what)` takes back what was counted when the same thing is in order again. Each gun has a clock of its own and drawing them has one; a Classic Tool's pace is its own and is not asked. It keeps twelve seconds of where each body has been, for shots that come late |
| `Security/GateService.lua` | `"GateService"` | hears every remote beside whoever answers it, and counts (Flood) |
| `Security/GateRules.lua` | *(none, data)* | the numbers and switches of those two. On the server only. `Pass.Ask` is empty until it has been tried in the published game (docs/BACKLOG.md) |
| `Security/BouncerService.lua` | `"BouncerService"` | REMOVE and BAN, for `GameConfig.isOwner` and nobody else. `turnedAway(player)`: sent away at the door as they came in, and RoundService says nothing of their going |
| `Round/LeaveMatch.lua` | *(none, a plain module)* | LEAVE MATCH by the player's press or by the server's: `left` and `putOut(player)` |

**MoveWatch** asks first whose body it is (network owner, anchored, seat, state), so whatever moves a survivor the way this
game does it, `SetNetworkOwner(nil)` and back again, is known without a word. Whoever moves one otherwise calls `excuse`. With
`Act` false it writes into the Watchbook and touches nobody; with `Act` it puts them back to where they last stood honestly,
and after `OutAfter` notes in one round takes them out of it through `Round/LeaveMatch`. **Whoever has to hear of LEAVE
MATCH connects to `LeaveMatch.left`, never to the remote.**

**Every handler refuses for itself**, silently and by its own rules. Habits is told what was asked for and finds out whether it
goes on, and only that is written down. A new remote that acts on the round asks `Habits.paused(player)` as well: in a paused
round (PauseService) nothing is done. The numbers never go into `src/shared`, where a client could read them.

**What a survivor has running keeps its time in a pause.** An ability's module may have `waited(seconds)`, which AbilityService
calls once as the round goes on; a special's may have `onPaused(model, paused)` for whatever moves by itself, like the mover on
a Jockey's victim (InfectedService); `InfectedBrain:waited` moves the brain's own deadlines, and ProjectileService those of
bombs, fires and puddles. A new effect with a deadline on `os.clock` needs one of these.

**A Classic Tool** fires by its own scripts. Roblox sets it off by itself as well, with a tap on the world and with R2 when
nothing of ours has the button. For as long as FIRE would do nothing (empty, in a reload, a page up, on the floor)
`WeaponController` sets the Tool's `ManualActivationOnly`, and only our own `Tool:Activate()` can.

**REMOVE** is `Player:Kick` and a UserId in memory (`isOut(userId)`): whoever comes back to this server is sent away at the
door. **BAN** is `Players:BanAsync` for the whole game, for a day or a week without the person's other accounts, for good with
them. It needs `Players.BanningEnabled` (on unless somebody switched it off in Studio; no script can read or set it), and does
not work in Studio. No script can list bans (Creator Hub can: Moderation, Bans), so they are written down in the DataStore `FL_Bans_v1`, key `bans`: `{ v, list = { { i = UserId,
a = when, e = until, or -1 } } }`, at most 200, those that are over thrown out at each write. A ban that was lifted on another
server is lifted here when they come in (`byRoblox`). An act waits twenty seconds for the one before it, and what Roblox answers
later than that changes nothing any more: what was done last stands (`latest`). For the owner: docs/FAIR_PLAY.md. What stands beside a name is
the Watchbook's, sent to owners who are looking and to nobody else. Remotes: `BouncerAct` up, `BouncerNews` down.
`BouncerConfig.Enabled`.

### The first steps

`Economy/StairsService.lua` (`"StairsService"`) counts the first nine steps of somebody new for Roblox's onboarding funnel,
and sends one custom event `RoundEnd` for everybody at the end of each round (`StairsConfig`). It keeps nothing. It hears of a
round's end from `RoundBook.written(player, row, left, again)`, and that the loading screen is gone from the remote `MenuSeen`.
`Round/FirstRound.lua`, a plain module, says who has never finished a round, and whether the round that is on is one player's
first and nobody else's. RoundService takes the short gate, prep and first quiet of `GameModeConfig.FirstRound` by it, and
`Round/Campaign/Intro` the film (`IntroConfig.FirstRound`). Before there is a round `MatchmakingService:isFirstAlone()` asks it: the
countdown and the vote for the map are `FirstRound.Vote` seconds then, and whoever comes while they run brings the twenty back, counted
from when it was opened (`lengthen` in both). The vote goes by the lobby's own count (`MatchmakingService:isShort()`), and the lobby is
never short under a vote that is open for longer (`MapVoteService:isWhole()`), or one would cut the other off. It is the one case in
which a vote's end moves later. For the owner: docs/FIRST_STEPS.md.

### The gunsmith

`docs/GUNSMITH.md` has all of it: for the owner, and a chapter for each half with what to know before changing something.

| module | registry name | what it does |
|---|---|---|
| `Shared/Config/GunsmithConfig.lua` | *(none, data)* | the parts, paints and charms with their prices and levels, what each does to a gun, what a gun learns by |
| `Shared/Config/GunSeats.lua` | *(none, data)* | where each part sits on each gun. Written by `models/source/seats/make_seats.py`, never by hand |
| `Shared/Util/GunBuild.lua` | *(none, a helper)* | a build as one line (`"M4A1\|Sight=Holo;Paint=Rust"`) and the finished numbers of a gun with it, the same on both sides |
| `Shared/Util/GunName.lua` | *(none, a helper)* | which letters a gun's name may have |
| `Shared/Util/GunParts.lua`, `GunPaint.lua`, `SmithPieces.lua` | *(none, helpers)* | put a build on a fresh copy of a gun: `GunParts.fit(model, weaponId, line, name)`; the coats of paint; the pieces by name |
| `Shared/Util/PartBlocks.lua`, `BenchBlocks.lua` | *(none, helpers)* | every part, charm and piece of the bench out of blocks, for a place without the files. A charm that glows has a `Glow` point: `SmithPieces.Wide` says how wide the shine round it is (0: none, only the light) and `SmithPieces.Tone` its color; without them it is the light bulb's. The small light itself is made on the client only (`GunParts`) |
| `Shared/Util/ShotSound.lua` | *(none, a helper)* | the sound of a shot by the gun's build: a suppressed one is the same recording, softer and shorter |
| `Shared/Util/GunPaint.lua` | *(none, a helper)* | `worn(weaponId, paint)` says which pattern a paint has on a gun in this place: its own, or the one its row names as `like` while its own was not imported (the six of THE LONG NIGHT, `models/Paint-3.glb`). Whoever looks for a coat asks there and never reads `paint.pattern` for it |
| `Assets/ImportedPuzzle.lua`, `ImportedPuzzlePieces.lua` | *(none, helpers)* | what the owner imported for the towers' puzzles, laid out in `ReplicatedStorage` (`FL_TowerPuzzles`); the second is written by `models/pack_puzzle.py` |
| `Assets/ImportedSmith.lua`, `ImportedSmithPieces.lua` | *(none, helpers)* | what the owner imported, laid out in `ReplicatedStorage` (`FL_Gunsmith`, `FL_Coats`); the second is written by `models/pack_smith.py` |
| `Economy/GunsmithService.lua` | `"GunsmithService"` | buying, putting on, naming, and what a gun learns. Every request is checked here |
| `Round/GunBench.lua` | `"GunBench"` | the bench inside a round (its own section above) |
| `UI/SmithStore.lua` | *(none, a helper)* | this client's copy of who owns what, each gun's level and build, and what is new |
| `UI/GunsmithController.lua`, `UI/Gunsmith/*.lua` | `"GunsmithController"` | the workbench on the screen: `open(weaponId?, from?)`, `close()` |
| `UI/SightMark.lua` | *(none, a helper)* | the mark in a sight one looks through, where the next shot goes |
| `Weapon/Guns/Fitted.lua`, `LaserSight.lua`, `Effects/TeamLasers.lua` | *(none, helpers)* | a build in first person, the player's own laser, everybody else's |

### Progression on screen

XP, Scrip, levels, orders and the pass were already true on the server. This
is the part a player sees while it happens, and the service record that makes
a long career look like one.

| File | Owns |
|---|---|
| `Shared/Config/RecordConfig.lua` | the service record: 24 ladders of 145 marks (four campaigns, the nine lifetime counters, the weekly orders, two for EVERY MAN FOR THEMSELVES, eight kinds of weapon), 27 earned titles, eight personal bests and the seven grades (WICK, CANDLE, TORCH, LANTERN, BONFIRE, LIGHTHOUSE, DAYBREAK). Pure and derived from `lifetime` and `weaponKills`; nothing in it is stored. Audit check 40 guards its ids, rungs, labels and counters |
| `Client/UI/ProgressionController.lua` | the mirror, plus `pendingRound()` (what this round has earned so far, by the payout's own arithmetic in `ProgressionConfig.fieldXp`), `takeFeats` / `newMarks` / `clearNewMarks` for the marks a sync newly carries, `takeRecords` for the personal bests it beat, and the menu's one marker (`summaryLine`). `ask()` fetches a fresh sync: CAREER does as it opens, and the controller itself just after midnight UTC |
| `Client/UI/OrdersController.lua` | the orders card's ledger: `+N XP`, `LEVEL n AT ROUND END`, marks and orders as they land, one cue per batch, held behind wave cards. The day's three orders have rows; the first match and the first win of the day and the week's orders do not, and a finished weekly order is said across the header |
| `Client/UI/Covering.lua` | the one list of screens that draw over the round; LoadoutController's picker and the orders card both read it. A pure module, not registered and not in CONTROLLERS |
| `Client/UI/ServiceTag.lua` | a level drawn as a graded chip and a title as RichText, read from `FL_Level`, `FL_Callsign` and `FL_Accent`. Registered and in CONTROLLERS, with no init or start |
| `Client/UI/NametagController.lua` | teammate tags in prep and breathers (chip, name, AFK, title), compact during a wave; NAMETAGS FULL / COMPACT / OFF in Settings. It asks `LifelineController:isTeammate`, so Versus never tags the other side |
| `Client/UI/GoalBook.lua` | what the player is working toward, in words: the purchase pin while `ProfileController:canPin` holds, else the cheapest unowned roster weapon or buyable ability, else the RPG-7, else ARSENAL COMPLETE; the roster count; the next-tier, next-level and nearest-mark lines; and `~N ROUNDS` estimates from this session's last five Round awards and RoundPayouts. It stores and sends nothing. In CONTROLLERS for its `start`, above MainMenuController |
| `Client/UI/ServiceRecord.lua` | the SERVICE RECORD view in CAREER's right column, swapped with the pass by the footer toggle, in sections: campaigns escaped, personal bests, the lifetime ladders with the next rung and a dim `+N PENDING` while a round is live, weapon mastery with the favourite weapon, and the earned titles, worn through SetWornReward. On screen it clears the menu's NEW MARK / NEW TITLE. A pure module required by CareerController; `words` and `favourite` are what INVENTORY's RECORDS says as well |
| `Client/UI/MenuNameplate.lua` | the menu's top-right plate: chip, display name in the worn accent, XP bar, career line, wallet and GoalBook's purchase line. Attached by MainMenuController's build; redraws at most once a frame and not while the menu is disabled. In CONTROLLERS (before MenuBackdrop) with no init or start |

**The player card** is ServiceTag's as well: one line of what somebody has done,
`3 CAMPAIGNS WON · 14 MARKS · FAVORITE M4A1`, read from `FL_CampaignWins`,
`FL_Marks` and `FL_FavouriteWeapon`, which ProfileService publishes beside the
level. What there is none of is left out, and somebody new has no line at all.
`ServiceTag.wear` puts the chip and the title on a name that is already in a
list and `ServiceTag.card` the line under it, for the teammates in BACKPACK. Any
other list of players can call the same two; the PARTY page has faces, and only the
chip and the title beside a name.

**Nothing in a round is banked until the award.** Everything the round has
earned so far is drawn in the pending colours (AccentBright figures, the
AccentDim segment, TextDim words) and says AT ROUND END or PENDING. Victory,
everything paid on top of one, and the orders that ask for a win or an escape
are never in it, because the middle of a round cannot know them; the award card
adds them. The lane's port ran 40,000 simulated rounds: the award is never less
than the last pending figure.

**Titles are earned, never bought.** A title is a Callsign id at tier 0.
`ProfileService.setWorn` accepts one only while
`RecordConfig.titleEarned(id, record)` holds (owners may wear any),
`migrate` drops a worn title that no longer qualifies, and a pass claim never
replaces a worn title: CAREER says CLAIMED · PICK TO WEAR instead.
`ProgressionConfig.getReward("Callsign", id)` falls through to the titles, so
every place that already showed a callsign shows a title unchanged.

**The purchase pin is one saved field, `profile.goal`.** It is sent
with `Remotes.Event.SetPurchaseGoal` (C→S) and checked by `goalAllowed`: the
item must be priced, not `soon`, not a pass and not owned, and owners cannot
pin. The server throttles it at 0.35 s; the client predicts and sends a
trailing update. It clears when the item is bought, and it is left out of the
save when empty, so most profiles gain no bytes.

**When lifetime folds matters.** LeaderboardService folds the round into
`lifetime` and `weaponKills` inside the same `roundEnded` fire, before
ProgressionService's award flush yields, so the ProgressionSynced after the
award already carries the round's marks. The ordering note in
`init.server.lua`'s MODULES says how to keep it that way.

### The papers the team keeps

`Level/NotesService` holds every paper somebody has read this round: PuzzleService's
clues and a light tower's note or tag. The two owners call `keep` once they have
settled that the player is standing at it and may have it, and the words are read
off the paper itself. The whole list goes to every screen on each change
(`NotesKept`) and to whoever joins. There is no message the other way, so a client
has only what somebody was in front of. A tower's goes when its puzzle is solved
(`drop`), all of them when a round ends and when the next begins.
For a mode with no teams, `send` is the one place that decides who hears of it.

### The gun in a loot room

The map holds it, as a model of its owner's. When its weapon has a model made for this game
(`Assets/ImportedModels`), `Level/Puzzles/RoomWeapon` puts that one in its spot as PuzzleService
looks the room over at the start of a round, before anything keeps a copy of it. Where theirs
points is read by `Util/ModelFacing`, like every gun that is drawn. The name stays, so
everything that knows the gun by its name (the copy kept for the next round, what a
wall that breaks must leave alone) goes on as it did.

### What a round is counted for

StatsService keeps one row per player per round, and everything below reads it.
Nothing a client sends can add to any of it. A rejoin is a new Player, so a row
whose player's connection dropped is kept by UserId until the round is over and
given back to them if they return in time, with their kills by weapon; the money
line of the results poster (EconomyService) and the player list's two totals are
kept the same way.

A row's `kills` is also an attribute on the player, `FL_RoundKills`, written wherever
the row moves and nowhere else. The number beside a health bar is that one, so it
and the one on the results cannot differ.

| Counted | How |
|---|---|
| `shots`, `hits`, `accuracy` | `BallisticsService.resolved` fires once for every trigger pull the server turned into a ray, with whether it hit an infected or a survivor. A swing, a rocket and the four Classic Tools never get that far, so none of them is ever a miss |
| `shotgunDamage` | health really taken off a target by a weapon of class `Shotgun` |
| `heals`, `bonus`, `lights` | credited by the service that saw it, through `StatsService:credit`: a medkit used on a teammate, a bonus goal met, a light tower's ring stood in |
| `stages` | the parts of a Classic round they were not dead at the end of, 30 XP each (`StageService`) |
| `bestRun` | the most kills in a row, each within `ClassicConfig.Runs.Window` of the last, on a clock that a solo pause stops. In every mode, and only there from the first kill on (read it with `or 0`). At 25 and 50 the survivor says so, in Classic |
| `downs` | every time they were knocked down. `incaps` cannot say this: it is read off an attribute a medkit puts back to 0 |
| `revives` | getting a teammate up off the floor, a defibrillator, a closet, and a pull from a ledge, the last at most once a minute for the same person hanging |
| `frees` | a special shoved or killed while it had hold of a teammate, once for each special |
| `saves` | `revives` and `frees` together |
| `covers` | an infected killed while it was after a teammate and within 12 studs of them. One that had hold of them is a `frees` and not this as well |
| `healed` | health that really went into teammates, a medkit's or a FIELD MEDIC's. Never pills, and never yourself |
| `friendlyFire` | damage to somebody else. Your own bomb on yourself is not |
| kills by weapon | `StatsService:weaponKills`, kept beside the row because nobody needs it until the end. A body that burns to death counts for the gun that lit it |
| `since` | the first wave they had a body in, gone again when they press LEAVE MATCH. Somebody the round will pay nothing has none, and that is how their own screen knows to draw nothing as pending |

`frees`, `covers` and `healed` are not counted in Versus or EVERY MAN FOR THEMSELVES, whose
rounds pay what they always did.

**Who is paid.** A player is paid for a round (XP, Dollars, orders, the boards)
when they were on the server for a wave of it and took part, with no LEAVE MATCH
since (picking the mode again to watch the rest does not undo it): a body at some
point, however late, or a place on the infected side of Versus
(`StatsService:tookPart`). Somebody who read the menu through a whole round used
to be paid for all of it. The client draws nothing as pending for them either.
Somebody back from a dropped connection took part before it, so they are paid,
and have a row on the poster, though the round ended before it let them in again.

**A round belongs to the day it was played under.** The orders on a player's
card when a round begins are the ones it is counted for and paid from, even if
midnight UTC passes in the middle; the day and the week turn over once it has
been paid. That holds for somebody who drops out after midnight and is back before
the end. A profile holding a day one ahead of this server's clock is left
alone, so two servers a few seconds apart cannot wipe each other's counters.

### What a round pays beyond its XP

| | Where it is decided | What is saved |
|---|---|---|
| Three daily orders | `ProgressionConfig.QuestPool`, from the day number | `quests`, `questDay` |
| First win of the day, 500 XP | `ProgressionConfig.FirstWin`, a fourth order that is always up | the same two |
| First match of the day, won or lost, 150 XP and 5 Scrip | `ProgressionConfig.FirstMatch` (`FirstMatchEnabled`), up beside the first win; walking out pays nothing | the same two |
| The first match ever, $750 | `EconomyService.settleOne`, from `EconomyConfig.FirstMatchPay`: a profile that was read and has 0 `lifetime.rounds`, a round that got to its first wave, not in EVERY MAN FOR THEMSELVES. `LeaderboardService` counts the round after that, in the same fire, and nothing waits in between: the order of the two in MODULES is what makes it once. `RoundPayout.first` says it | the money only |
| Three weekly orders, 1,000 XP and 80 Scrip each | `ProgressionConfig.WeekPool`, from the week number (Monday to Monday, UTC) | `weekly`, `questWeek`, and `lifetime.weeklies` when all three are done |
| Winning beside a friend, 100 XP | `ProgressionService`, which asks Roblox at the start of each wave so that nothing waits at the end. Everybody in a private server counts as a friend | nothing |
| A rescue, $25 at once, the first 6 a round and once in 45 s for the same friend | `EconomyService:payRescue`, from `EconomyConfig.RescueReward`; not in Versus or EVERY MAN FOR THEMSELVES | the money only |
| NOBODY LEFT BEHIND, 150 XP and $150 for everybody | `CampaignService`, as the finale is survived and before the film stands the dead up: two or more in it, and nobody dead (down, hanging or held is alive). `together` and `fallen` in the verdict | the money and the XP |
| The daily drop | `ProgressionConfig.DailyDrop`, rolled by the server once a day's claim is accepted | the money only |
| A campaign escaped | `LeaderboardService`, for whoever was on the helicopter | `lifetime.campaignWins` and one counter a map (`RecordConfig.Campaigns`) |
| Weapon mastery | nothing is paid: marks and titles | `weaponKills`; the eight counts by kind of weapon are added up from it every time |
| Personal bests | `ProgressionService`, Classic and Campaign only | `lifetime.fastestEscape`, `bestCampaignWave`, `bestRound`, `longestRound`, `bestRevives`; 0 is no best yet |
| The longest run and the most kills of one round | the same, in every mode but Versus, with `ClassicConfig.Runs.Enabled` | `lifetime.bestRun`, `bestKills` |
| Waves survived | `StatsService:stayOf`, from each player's first body to where they were out for good; Classic and Campaign | `lifetime.wavesSurvived` |
| EVERY MAN FOR THEMSELVES | `ProgressionService`, two counts and nothing else; no board hears of it | `lifetime.rivalRounds`, `rivalWins` |
| What the radio asked for, $60 and 75 XP each, three times a round at most | `JobService`, `ClassicConfig.Jobs.Dollars` and the credit `bonus`; Classic | the money and the XP |

None of it changes how anybody fights. The first win, the first match and the friend bonus are
named on the award card through one list, `ProgressionConfig.Bonuses`: another
one needs a row there and a line in `awardRound`, and no screen has to change.

**The fastest escape** is only written for a player who was there from wave 1, in
a round where the mast was powered and the finale fought, and only when
RoundService handed `CampaignService:resolve` the round's own clock. With any of
that missing nothing is written, because a record made by a mistake would stand
for ever.

**Roblox badges.** Every title in `RecordConfig.Titles` has a `badgeId`, 0 for
none, and the game needs none of them. To add one: make the badge on the Creator
Dashboard (the experience, then **Badges**), paste its id into the title's row,
publish. LeaderboardService awards it as the title is earned, and to everybody
who earned it earlier the next time they join. It never awards one from Studio.
If Roblox refuses (an id from another experience, a badge that is switched off),
the server's Output says so once, and it asks again after their next round.

How one is given on Roblox at all is `Economy/RobloxBadges.lua`, a plain module that
the titles and the game's own badges below share.

**Three facts for other players' screens** are Player attributes ProfileService
writes on load and as each round is added: `FL_FavouriteWeapon` (an id or ""),
`FL_CampaignWins` and `FL_Marks`.

### `Economy/BadgeService.lua` → `"BadgeService"`
```lua
BadgeService:earn(player, id): boolean   -- they have done it; true when it is new to them
RobloxBadges.mayGive(player): boolean    -- Economy/RobloxBadges, a plain module
RobloxBadges.give(player, badgeId, what): boolean -- yields; false: ask again later
```
The nineteen badges of `Shared/Config/BadgeConfig` (`docs/BADGES.md` is the owner's
table). Each is earned exactly when its sentence there is true. (Roblox's own service of
that name is `game:GetService("BadgeService")`, and only `RobloxBadges` talks to it.)

A badge is kept in the profile (`ProfileService:earnBadge`, `getBadges`), told to its
player (`BadgeEarned {ids, before}`, one message for all that happens in one moment), and
given on Roblox when it has an id there. Off (`BadgeConfig.Enabled`), nothing listens and
nothing is told.

| Heard by | Which |
|---|---|
| `ProfileService.changed`, half a second later, off the service record (`COUNTED`) | rounds, wins, escapes by map, revives, bosses, kills with a blade or a club, weeks. Revives, bosses and blades count with what the running round has so far, so the 25th revive earns it there and then |
| the same, off the bench | a gun with a name, a paint and a charm at once |
| `RoundService.roundEnded` | the same rounds, wins and escapes again, for a profile that has no record (Studio without a store, one that could not be read); won alone; won on HARD or DEVIL and alive; EVERY MAN won |
| a call of `earn` | a light tower (`CampaignService`, beside the credit `lights`: everybody on their feet in its ring), Wally picked up (`WallyService:claim`) |
| `FL_VaultSolved` | a loot room in Classic, for everybody alive as it opens, who are the ones paid for it |

**There to the end** is what everything a round pays goes by (`StatsService:tookPart`, no
LEAVE MATCH). **Alone** is nobody else with a body in the round from its start to its end,
by UserId. **HARD and DEVIL** go by what `HardnessConfig.current()` was as the first wave
began, and only in the modes that ask; alive is on their feet, down or held, and in
Campaign as the finale was over, before the film stands the dead up. In EVERY MAN FOR
THEMSELVES a win is a badge as well, and nothing else of that mode is.

**Never** on a profile that is lent for a test (`Smith`), and the two for HARD and DEVIL
not with `God` or `Calm` on. A profile that could not be read earns for the evening and
is not offered anything on Roblox.

**What was done before there were badges** is given as the profile loads, all of it in one
message with `before`. Somebody new has only ALPHA SURVIVOR then, which is told like any
other. That one ends with `BetaConfig.Out`. From then on `ProfileService` decides, the first
time a server of Beta reads a profile, whether its player was here before (THE DAY BETA
GOES OUT in its header), writes that down as `beta` in the same write as the badge, and
`BadgeService` only tells them. `docs/BETA_DAY.md` has that day in order. ALPHA SURVIVOR is written into the save
before Roblox is asked for theirs, so no server that dies can leave somebody with the one and not the other. And once there
is a mark, `ProfileService.hasLook` goes by the badge for the card ALPHA, whatever the switch says.

**On Roblox** every earned one with an id is offered four seconds after a join, at every
round's end and as it is earned, one after the other with 1.5 seconds in between. What
Roblox refuses is asked for again the next time, and said once in the server's Output.

No remote comes in: nothing a client fires can earn one.

`UI/BadgeCard` (`"BadgeController"`) shows it. It waits until nothing else has the
player's eyes: no film, card, panel, vote, results or tip, and nobody down. In a round it
has the tips' place and never shares it (`LessonController` waits for `isUp`, and the
team's arrow keeps off `getRect`); over the menu it is at the top, where the XP card is.
The one card for everything done before only comes there. `UI/BadgePlate` is the badge
itself, at any size from 28 to 160 px: Roblox's picture once it has loaded, and its letter
until then and when it never does. In Studio `FL_DebugTest` = `Badge:<id>` or
`Badge:before` shows the cards.

### The menu at phone height

`MainMenuController.layoutColumns` works down from the title and up from the nav
row in reference pixels, and gives PLAY, the heading row and the mode cards what is
between them; `MenuTonight:layout` does the same for tonight's sheet. Below
`COMPACT_HEIGHT` the poster becomes a phone menu: a smaller title, PLAY without its
strapline, no subtitle line, and on the mode page no title at all, so that a card
is tall enough for a thumb.

This exists because at the 0.75 scale floor a phone in landscape reports about
500 reference pixels rather than 900, and the layout had been overlapping itself
there — invisibly on every desktop and tablet, which is the shape of bug that
ships. `scripts/campaign_lobby.py` models the layout, pinned to its statements, and
sweeps every height from 480 to 1600 at six aspects, with two modes and with three.

A phone with a notch draws wider than it lets a button stand. The menu's ScreenGui
goes to the edges of the glass, so the photograph, the letterbox and the grounds of
the results poster and HOLD ON fill it, and everything read or pressed hangs from a
frame over the safe area (`SafeArea.inner`).

Roblox's own bar is read in one place, `SafeArea.read()`. Its answer counts from the corner inside the notch, on every
device: it asks `GuiService:GetInsetArea` for the bar and takes the notch off itself, so it does not matter whether
`TopbarInset` counts from the glass or from inside the notch. Nobody subtracts `SafeArea.edges()` from it. If that call is
missing, or its width does not fit, `TopbarInset` is taken as it is.

### Pages that are built late

`Later.on(name, build)` gives back `furnish`, which builds once; the screen calls it first thing in `open` (and `come`,
`ask`, `spot`), so everything is there in the frame it is opened in. `Later.ready(name)` builds it a little sooner: the
menu's row calls it when a mouse, a thumb or a controller reaches the word. CAREER, INVENTORY, THE STREET, GUNSMITH and the
vote for the difficulty are built this way (the last builds itself 1.5 s after the vote for the map starts, long before it
can come up). Each still makes its ScreenGui in `init`, because which screen is in front, and what `WayBack` closes first,
goes by that order. The menu alone went from 9,094 things to about 5,500 on an iPhone 14, and from 9,151 to about 5,570 on a
computer. `Enabled` in UI/Later is the switch. A line that belongs to a page goes into the function `Later` calls, not into
`init`.

### What a finger presses

Everything a thumb presses is at least 56 reference pixels either way (`UITheme.Panel.Thumb`), drawn or not; that is
about 42 points on a phone. `Widgets.reach(button, up, down, left?, right?)` makes the part that is pressed larger than what
is drawn: the button grows and its own padding keeps everything on it where it was. Only on screens with touch.
`Widgets.face(button)` is the drawn plate for a button whose own color would grow with it, and `Widgets.closeReach` does it
for the CLOSE of a panel, up over the panel's edge. `tests/rig/scenes/touch.luau` goes over every button there is.

### Every button answers

A button made with `Widgets.button` lays a dark sheet over itself while it is held (a Frame `PressSheet` inside the
button, not Active, destroyed when the finger lifts, slides off or scrolls the list) and makes the menu's tick when a
press was followed by no other sound (`UiSound.since()` says how long ago anything was heard). `Widgets.press` puts
another look in the sheet's place, `Widgets.downOn(button, piece)` says which piece of it the sheet covers (or a child
named `Plate` in a clear button), `Widgets.still(button)` leaves the sheet away, `Widgets.silent(button)` the tick, and
`Widgets.heard(cue)` plays a better sound than the tick. What lies in the gunsmith's drawer or hangs on his board answers
by its paper tag. `UITheme.Panel.PressEverywhere` is the switch: off, each button has only what its own screen gives it.
`UITheme.Panel.PressSheet` (0.62) is how much of a held button is still seen through the dark.

### Tips and the first page

A new player is told what to do when there is something to do. `Shared/Config/
LessonConfig.lua` has the words, `UI/LessonController.lua` the moments, and neither
ever names a key: what is drawn is asked of the keymap as it is then (`UI/KeyCap`).

Five rules. A tip comes only when its moment has gone on for a second or two with
nothing done about it. It goes with a tick when THIS player does the thing, and
without one when the moment passes or a teammate did it. What has been done once,
told or not, is written down (`taught`, under *Settings*) and never mentioned again.
One at a time, and danger takes the card from everything else (`rank`,
`GivesWay`). And nothing at all until it is known what was taught before, because a
player of forty rounds told to walk in the middle of a fight is worse than a new one
told late: `LessonController:knows()`.

To add one: a row in `LessonConfig`, and a row in `MOMENTS` with `now`, `wait` and
`did`. A tip with nothing to do about it (`read`) needs no `did`. A light tower's
puzzle is taught in pictures (`strip`), the first time each kind is met, by the step
`UI/CampaignGuide` says is next.

Somebody who is dead has nothing to learn by doing and time to read. The same card then
says one of the loading screen's tips (`TipConfig`), the one about what got them first
(`about` on the tip) and another every nine seconds. None is written down as taught, a tap
puts them away until the next death, and TIPS off is off for these too. A tip for one mode
only says so (`mode`). On a phone it stands between the level bar and the health bars, to the
left of the card that says whom you watch; where it has no room (`isClear`), as on a phone held upright, there is none.
Not in EVERY MAN, not for the infected, not while the death card is up and not with nobody
left to watch. `TipConfig.Waiting`: `Enabled`, `After`, `Every`, and `HoldOn` for the tip
under MOVING YOU TO ANOTHER SERVER. A new special infected needs a tip with `about = "<its kind>"`.

### The way round the menu

Tips teach a round. `UI/TourController.lua` teaches the rest, by itself for somebody who has never
finished a round and was never offered it, and from TAKE THE TOUR in SETTINGS for everybody. The steps and
their words are `Shared/Config/TourConfig.lua`, in order.

Every frame it asks where the player is (`MainMenuController:page`, the shop's `isOpen`) and shows the step for
that place. With anything else up, a vote, an invitation, a panel, HOLD ON, it is gone and comes back after. A
round ends it, and what was left is offered on the one card that comes after the first finished round that paid,
unless they have said no since. A card takes no press for its first quarter of a second.

`UI/TourSpot.lua` is four dark frames round a hole, on one ScreenGui. There is nothing over the lit thing, so
that gets its press from Roblox. Everything runs in a pcall that ends in `letGo`, which switches
that ScreenGui off first. It holds no input and no cursor, so there is nothing else to give back.

A screen hands out what may be lit by name: `spot(name)` on `MainMenuController`, `ShopController`, `MenuNameplate` and
`MenuParty` returns the objects, and the button a controller goes to. To add a step: a row in `TourConfig`, and
a name in the `spot` of the screen it points at.

Two marks in `taught`: `tour` (it was offered) and `tourpaid` (the card after a first round). SHOW TIPS AGAIN clears
both. The money is `EconomyConfig.TourPay`: the client says `TourDone`, `ProfileService:payTour` pays once in a
profile's life (`tourPaid`) and never into a degraded one, and `TourPaid` says what it was. A server still on
a build from before the field drops it when it saves that player, who could then be paid a second time: one
more reason to restart every server after a publish.

### Settings

`Shared/Config/SettingsConfig.lua` declares WHAT the options are — key, kind,
range, step, unit, default, category, and the ways of playing a row means
something for. `UI/SettingsController.lua` owns the values, draws the panel and
decides what applying one means. A new row needs no UI work; what it means is one
branch of `applySetting`.

One panel, opened from the main menu's `SETTINGS` line, from the pause menu, and
from `O` on a keyboard. It has five tabs: GRAPHICS, AUDIO, CONTROLS, CROSSHAIR and
GAMEPLAY. A row is listed only where it does something
(`SettingsConfig.shownFor`): a touch screen has no key rows, no MOUSE SENSITIVITY
and no TOGGLE SPRINT, and only a touch screen has LOOK SENSITIVITY and BUTTON
NAMES. The list is drawn again when the player picks up another input while it is
open. A row that is not listed keeps its value and is still applied.

FIELD OF VIEW is `CameraController`'s. A weapon's `aimFov` is written against 70, so
at any other view its zoom is worked out again to magnify by the same amount
(`zoomedFov`), and `ViewmodelController` holds the gun further off in a view under
70 and nearer in one over it, so from the hip its outline keeps its size and its
corner (`VIEW_SHARE`). It comes no nearer than the device can draw (`leastDepth`, from
the camera's near plane), and down the sights it does not come nearer at all.
AIM and LOOK SENSITIVITY are there too: Roblox makes the
turn and `scaleLook` leaves a share of it, on foot and on a turret alike. For a thumb
that is on FIRE, JUMP or CROUCH, whose touch Roblox's camera never sees, `turnByThumb`
makes it first. The
Director's own idea of what a player can see is
`DirectorConfig.Spawning.SightCheckFovDegrees`, which has to be at least as wide as
the widest view that can be chosen on an ordinary 16:9 screen; a phone held sideways
or a very wide monitor can see a little past it with the setting near its end.

**From one visit to the next.** This client carries a choice from server to server
itself, in `TeleportService`'s teleport settings, and `Server/Economy/SettingsStore.lua`
keeps it for the next evening: a DataStore of its own (`FL_Settings_v1`), never the
profile's, with no lock. The client asks once, as it starts (`RequestSettings`), and
is answered when the store has answered (`SettingsLoaded`), which may be late or
never. Nothing waits for it: until then the defaults are in force, or what a
teleport brought. What the player has changed here, or brought from the last
server, is newer than the store and wins. The choices go back as one whole table
(`SaveSettings`), at most every 2.5 s, and at once when the screen closes or
Roblox's own menu opens over it, because that is how a player leaves. They are
written at most every 30 s and once as the player leaves — and never before the
store has been read, so a table that could not be read is not written over. Every
value passes `SettingsConfig.clean` in both directions, and a key kept for one verb
that another verb has by now is left out, as the row itself would refuse it. That goes
for a key a teleport carried in as well: the last server may have been running an older
version of the game, with other keys.

**Keys.** A row refuses a key that something else has and says what: another verb,
or walking, the chat, the pause menu, going back and this screen, which are not in
the keymap (`SPOKEN_FOR`). On a controller the rows say which button each verb is on; none can
be changed from there, because every button has a verb. MELEE has no button of its own
there, and its row names the two that go round the weapons. RESET DEFAULTS puts every
verb back on the keys it shipped with, which `InputController` remembers
(`restoreKeys`), and it has to be pressed twice, because what it throws away was
kept for good.

**What was taught** is kept in the same table, in the one row nobody sees: `taught`,
of the kind `marks`. That is a list of short words that only ever grows, "Hunter
brief heal", and no choice of anybody's (`SettingsConfig.readMarks`). So two of them
are never weighed against each other but joined, by the client as an answer comes and
by the server as it writes; a write that brings nothing but a mark leaves the rest of
the table, and its time, as they were; and RESET DEFAULTS does not touch it. A number
in front, "2 Hunter brief", counts how often the player has asked for SHOW TIPS
AGAIN, and a list with a higher number stands over one with a lower: an old list that
turns up late, from another device or a slow goodbye, takes nothing back.

**Personal difficulty** is the one setting the server acts on. The client sends
`SetDifficulty`; the server coerces it through the same `SettingsConfig` table
and writes `Attributes.Player.Difficulty`, and `DamageService` multiplies damage
arriving AT that player by `SettingsConfig.Difficulty[choice].incomingDamage`.
Every multiplier in that table is at most 1, so the setting can cost a player
difficulty and can never buy them an advantage. On HARD and DEVIL it does not count
(`HardnessConfig.NoPersonal`), and the setting's own line says so.

### Where a shot comes from

Two origins, and they are not the same:

- **The ray** starts at `CameraController:getAimCFrame()`. You shoot where you
  look, and the aim carries only its share of the recoil and none of the shake.
- **The tracer** starts at `ViewmodelController:getMuzzle()`, and stays on it until
  the round has left the barrel, because the gun moves on under it. In first
  person the gun sits below and right of the eye, so a tracer drawn from the
  camera visibly leaves the player's face.

Same hit point either way — only the line between differs, and the line is the
only part anybody sees. The camera origin is still what goes over the wire and
what `rememberEcho` records, so the server's copy of a shot you already drew is
still recognised as yours.

### Input schemes

`InputController:getScheme()` returns `"Desktop"`, `"Touch"` or `"Gamepad"` —
which input the player is **using**, not what the device has, because a laptop
with a touchscreen and a pad plugged in is all three. It follows the last
deliberate press and fires `schemeChanged`. Anything that draws a key glyph,
sizes a tap target, or decides whether to put buttons on screen reads it.

Two rules follow from it:

- **A screen a player must act on captures gamepad focus when it opens and
  releases it when it closes** (`GamepadFocus`). Without that, a controller has
  no cursor and the screen is dead — every button present, none reachable. A
  release that never happens is worse: selection stuck on a hidden button eats
  every D-pad press in the game afterwards.
- **On-screen buttons call `InputController:raise(action, down)`**, never a
  remote directly. That keeps one definition of what a verb costs — the disabled
  check, the held-state bookkeeping and the forward are the same code for a
  finger as for a trigger. JUMP is the one verb a key never brings here: Roblox's
  own script answers Space and A, and `InputController` writes `Humanoid.Jump` for
  a thumb, one render step after that script has written its own. So a jump is
  heard from `onBegan("Jump")` or the humanoid's state, on all three schemes, and
  not from `UserInputService.JumpRequest`, which our button does not raise.

And one for leaving: **a screen that can be backed out of hands `WayBack.on` its
ScreenGui and what closes it**, and never listens for B itself. Two screens that
both listened both closed on one press. Backspace is the keyboard's B. Escape is
Roblox's and never a way back.

And one for tabs: **a screen that has them hands `TabKeys.on` its ScreenGui, the Frame
they are in, and what a step to either side does**, and never listens for LB and RB
itself. What that hands back is where the highlight lands: something to press in the new
tab, or nothing to leave it where it is. A list with no tabs is not one of these. PLAY's
four ways in and the two ability slots are choices on a page, and the stick reaches them.

### Screen layout contract

Two rules, and everything on screen follows both.

**1. Lay out in reference pixels, never in hardware pixels.** Offsets are chosen
against a 900px-tall viewport. Every ScreenGui that draws in offsets puts its
content inside `ScaleLayer.new(gui)` and parents to the returned Frame, never to
the ScreenGui. `UITheme.Scale` / `UITheme.scaleFor` own the factor, so two layers
built by two controllers always agree — which is what lets `WaveController` hand
`HudController` a pixel inset and have it land correctly on a phone.

The one boundary that has to convert: anything reading a real screen coordinate
(`WorldToViewportPoint`, a mouse position) must divide by `ScaleLayer.getFactor()`
before using it as an offset inside a layer. `AbsolutePosition`/`AbsoluteSize`
need no conversion — both already account for the scale.

Full-bleed washes with no offsets in them (the vignette, the teleport fade) stay
outside a layer. There is nothing there for a scale to correct. Full-bleed is to
the edges of the glass, past a phone's notch, and so is the backdrop of a screen
with words on it, whose words stay inside: `docs/UI_MOTION.md` says which
`UI/SafeArea` call does which, and `scripts/screen_edges.py` fails on a wash or
a backdrop that makes none.

**2. `UITheme.DisplayOrder` owns the stack.** No controller invents its own
number. Ties are resolved by ScreenGui creation order, which is boot order, which
is not a decision anyone made — so anything that must cover something else gets
its own entry. The map vote sits **above** the menu because the vote runs at the
same time as the end-of-round scoreboard, not after it.

## Asset loading

`Assets/PlaceholderFactory` keeps its name and API but changes behaviour: it now
**prefers the user's real models** and falls back to procedural grey-box only when
one is absent.

```
ReplicatedStorage/Assets/
    Infected/<Kind>/     one or more rig variants — pick one at RANDOM per spawn
    Weapons/<modelName>  third-person / world model
    Viewmodels/<modelName>
```

- `<Kind>` matches `Enums.Infected` exactly. `Common/` holds ~13 variants and the
  random pick is what makes a horde read as a crowd instead of a clone army.
- Weapon models are found by `WeaponConfig` **`modelName`**, not by the enum key —
  `"(71 Mag) PPSh-41"` is not a valid Luau identifier. A model that is plainly meant
  for a weapon under a name that is not quite its own ("Machette", "Sawed-Off
  Shotgun") is given the `modelName` at boot, before the asset survey and before any
  module: `Shared/Util/ModelNames`. So the lookups, five of them on both sides, stay as
  strict as they are, and the names are settled in one place.
- A picture on one of the place's models that Roblox refuses to this game is swapped for its stand-in at
  boot, before anything is moved or copied: `Assets/PictureStandIns`, after the list in
  `Shared/Config/PictureConfig`. Copies made later have it by themselves, on both sides.
  A picture with a red cross in it goes the same way (`Emblems` there). For the pictures of the menu
  the same file has patches (`Covers`), which `UI/PicturePatches` lays over whatever label shows one.
- The supplied rigs are a mix: **Commons, Hunter, Jockey and Tank are R6; the Charger
  (once the Rusher) is R15.** `RigUtil` and `GoreConfig.Dismemberment.Severable` already cover both.
  Never look a Humanoid up by name — the Charger's is named `Zombie`.
- Hunter has both `Head` and `FakeHead`; treat a hit on either as a headshot.
