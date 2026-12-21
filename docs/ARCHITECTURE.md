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
   `:Connect` on a per-entity signal.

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
- `Shattered` is a broken window that still keeps bodies out
  (`DestructionConfig.Glass.KeepsBodiesOut`): it collides with `Survivor` and
  `Infected` and with **nothing else**, so every raycast and overlap that runs as
  `Default` — bullets, sightlines, blasts, thrown items — passes through the hole.
  A question about where a BODY can go is asked in the body's own group instead
  (`RaycastUtil.hasLineOfSight`'s `collisionGroup`; the Charger's wall probe), so
  the horde does not take an empty frame for an open path.
- `Ghost` is a Versus ghost: `Debris`'s rules, except that a broken window stops
  it as it would stop the body it is about to become.

### `Audio/AudioService.lua` → `"AudioService"`
```lua
AudioService:playAt(def: SoundDefinition, position: Vector3, parent: Instance?): Sound?
AudioService:playOn(def: SoundDefinition, part: BasePart): Sound?
AudioService:playForPlayer(player: Player, def: SoundDefinition)
AudioService:stopAll()
```
Returns nil and warns exactly once per unconfigured id (`AudioConfig.isConfigured`).
Enforces `AudioConfig.Mix` voice limits. Never errors on a missing id.
A `playForPlayer` sound is billed to that listener's own copy of its category
(`UI@<UserId>`), not the server-wide one: it plays in one PlayerGui and is heard
by one client, and a cue played for all eight players at once used to fill the
shared UI budget by itself. `MaxConcurrent` still caps everything together.
A definition built with AudioConfig's `trimmed` plays `length` seconds of its
sample, fades over the last `fadeOut`, and is stopped (`_scheduleCut`, on every
play path).

### `Survivors/SurvivorService.lua` → `"SurvivorService"`
Owns survivor health, temp health, stamina, incapacitation, revive, death.
```lua
SurvivorService:spawnSurvivor(player: Player)
SurvivorService:getState(player: Player): string
SurvivorService:damage(player: Player, amount: number, ctx: DamageContext): DamageResult
SurvivorService:heal(player: Player, amount: number, temporary: boolean)
SurvivorService:incapacitate(player: Player, ctx: DamageContext)
SurvivorService:revive(player: Player, rescuer: Player?)
SurvivorService:kill(player: Player, ctx: DamageContext)
SurvivorService:setPinned(player: Player, by: Model?, kind: string?)
SurvivorService:getAliveSurvivors(): { Player }
SurvivorService:getSurvivorCharacters(): { Model }
SurvivorService:getTeamHealthFraction(): number   -- 0-1, drives Director item placement
SurvivorService:isIncapacitated(player: Player): boolean
SurvivorService.stateChanged: Signal   -- (player, newState, oldState)
SurvivorService.damaged: Signal        -- (player, amount, ctx)
SurvivorService.died: Signal           -- (player, ctx)
```
Writes every `Attributes.Player.*` field. Temp health decays on a heartbeat.
A revive or a defib that a PLAYER finished sends `Remotes.Event.Rescued`
`{player, rescuer}` to those two people only (LIFELINE's SAVED stamp);
`defibrillate(player, by?)` takes who held the paddles for that credit, and a
rescue nobody performed — a breather stand-up, a debug command — sends nothing.
Applies `GameConfig.Survivor` verbatim — the incap/black-and-white rules are the
L4D ones and must not be simplified.

### `Survivors/InventoryService.lua` → `"InventoryService"`
```lua
InventoryService:getLoadout(player: Player): Loadout
InventoryService:giveWeapon(player, weaponId: string, ammo: number?, reserve: number?): boolean
InventoryService:giveItem(player, slot: string, itemId: string): boolean
InventoryService:getActiveWeapon(player): (string?, WeaponDefinition?)
InventoryService:setActiveSlot(player, slot: string): boolean
InventoryService:consumeAmmo(player, count: number): boolean
InventoryService:beginReload(player): boolean
InventoryService:useItem(player, slot: string): boolean
InventoryService:dropWeapon(player, slot: string): Model?
InventoryService.changed: Signal   -- (player, slot)
```
Mirrors everything into `Attributes.Loadout.*`. Handles shell-by-shell reloads
(interruptible: firing mid-reload keeps the shells already loaded).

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
2. Multiply by `GameConfig.HitRegionMultipliers[ctx.region]`.
3. Apply `WeaponConfig.getFalloffMultiplier` and penetration falloff.
4. Apply `InfectedConfig.damageResistance` or survivor friendly-fire scaling.
5. Honour `headshotAlwaysKills` — a head region hit on a Common is lethal, full
   stop, regardless of the arithmetic. This rule is the game.
6. Route to `SurvivorService:damage` or `InfectedService:damage`.
7. On a kill, compute the gore level via `GoreService:evaluate` and call
   `GoreService:processKill`. A kill by a pellet carrying a shot tally
   (`ctx.shot`) is held until the blast has landed: the blast's later pellets
   that reach the dead body are worked out by steps 2-4 and counted, never
   written, so the roll sees the whole blast's overkill. Everything else
   (health, hitmarker, kill feed) happens on the killing pellet as before.
8. Fire `HitConfirmed` to `ctx.attacker` and `DamageTaken` to a damaged survivor.

### `Combat/BallisticsService.lua` → `"BallisticsService"`
Handles `Remotes.Event.FireWeapon`.
```lua
BallisticsService:resolveShot(shooter: Player, origin: Vector3, direction: Vector3, seed: number): { HitRecord }
```
- Rate-limits per `GameConfig.HitValidation.MaxShotsPerSecond`; over-rate shots
  are dropped silently, not errored.
- Validates the claimed origin is within `PositionTolerance` of the shooter's
  actual head position.
- Generates pellet directions with `ShotPattern.generate(direction, seed, ...)`
  — the same call the client made, so visuals and hits agree.
- Casts with `RaycastUtil.pierce`, treating live infected as pierceable up to
  `definition.penetration`. What the round cannot hurt is a free pass that
  spends no penetration and adds no penetration falloff (up to 12 in one
  cast; past that each costs a point like anything else): corpses, gibs,
  severed limbs, the enchantment book and Versus ghosts, and, with friendly
  fire off (the shipped setting), teammates (who are left out of the cast
  anyway). A prop a blast has thrown is not a free pass: going
  through it costs a point of penetration, and the shot marks it and can
  break it, as it would any scenery.
- Consumes ammo through `InventoryService`, never directly.
- A multi-pellet shot carries one `DamageService:newShot()` tally on every
  pellet's context. A pellet that reaches a body an earlier pellet of the same
  blast killed is still handed to `applyDamage`, which only counts it toward
  that body's gore roll, and `settleShot` rolls the gore once the loop ends.
- Replicates `WeaponFired` to everyone except the shooter, and `TracerEffect` /
  `ImpactEffect` in range.

### `Combat/MeleeService.lua` → `"MeleeService"`
Handles `Remotes.Event.SwingMelee` and `Remotes.Event.Shove`.
```lua
MeleeService:swing(player: Player, origin: Vector3, direction: Vector3)
MeleeService:shove(player: Player, origin: Vector3, direction: Vector3)
```
Melee sweeps a cone and damages up to `penetration` targets, with a strong
dismemberment bias. Shove deals no damage: it staggers everything in
`GameConfig.Shove.Arc`, frees a pinned teammate, and applies shove fatigue.

### `Combat/GoreService.lua` → `"GoreService"`
```lua
GoreService:evaluate(model: Model, ctx: DamageContext, overkill: number, maxHealth: number): (string, string?)
    -- returns (Enums.GoreLevel, severedPartName?)
GoreService:processKill(model: Model, ctx: DamageContext, result: DamageResult)
GoreService:ragdoll(model: Model, impulse: Vector3?)
GoreService:dismember(model: Model, partName: string, direction: Vector3, force: number)
GoreService:gib(model: Model, origin: Vector3, direction: Vector3)
GoreService:spawnBlood(position: Vector3, normal: Vector3, direction: Vector3, scale: number)
GoreService:getActiveCounts(): { ragdolls: number, gibs: number, limbs: number, decals: number }
```
Implements the scoring formula documented in `GoreConfig.Scoring` exactly.
Enforces every ceiling in `GoreConfig.Budget` by recycling the oldest object —
never by refusing to render. Ragdolling replaces `Motor6D`s with
`BallSocketConstraint`s and moves the model to the `Debris` collision group via
`RigUtil.makeDebris`. All visual gore is replicated with
`Remotes.fireInRange("GoreEvent", ...)` using `GoreConfig.Budget.CullDistance`.

### `Infected/InfectedService.lua` → `"InfectedService"`
```lua
InfectedService:spawn(kind: string, position: Vector3, cframe: CFrame?): Model?
InfectedService:despawn(model: Model)
InfectedService:damage(model: Model, amount: number, ctx: DamageContext): DamageResult
InfectedService:getAlive(kind: string?): { Model }
InfectedService:getCount(kind: string?): number
InfectedService:stagger(model: Model, direction: Vector3, duration: number)
InfectedService:ignite(model: Model, source: Player?)
InfectedService.spawned: Signal   -- (model, kind)
InfectedService.died: Signal      -- (model, kind, ctx)
```
Owns one shared update loop that ticks every brain. Do **not** give each
infected its own `RunService` connection — 46 heartbeat connections is how a
horde tanks the framerate.

### `Infected/InfectedBrain.lua`
```lua
InfectedBrain.new(model: Model, definition: InfectedDefinition): Brain
brain:update(dt: number)
brain:setTarget(target: Model?)
brain:destroy()
```
Common infected AI: pick the nearest reachable survivor, path toward them,
re-path on a budget (never every frame), attack on cooldown with a readable
windup, wander when idle. Uses `PathfindingService` with a fallback to direct
movement when a path fails, because a Common that stops moving is worse than a
Common that walks into a wall.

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

### `Director/DirectorService.lua` → `"DirectorService"`
```lua
DirectorService:getPacingState(): string
DirectorService:getTeamIntensity(): number
DirectorService:addIntensity(player: Player, amount: number)
DirectorService:triggerPanicEvent(position: Vector3, waves: number?)
DirectorService:setDifficulty(name: string)
DirectorService:forceState(state: string)   -- debug only
DirectorService.pacingChanged: Signal       -- (newState, oldState)
```
Implements the intensity model and pacing machine from `DirectorConfig`
verbatim. Population is a *target to trickle toward*, never a dump. Broadcasts
`DirectorEvent` for music cues and writes `Attributes.Game.PacingState`.

### `Director/SpawnPlacement.lua`
```lua
SpawnPlacement.find(survivors: { Model }, options: SpawnOptions): (Vector3?, string?)
    -- returns (position, failureReason)
```
Honours every rule in `DirectorConfig.Spawning`: distance band, flow window,
out-of-sight requirement (checked against every survivor's camera cone AND a
line-of-sight raycast), and ground clearance.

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

### `Director/ItemPlacer.lua`
```lua
ItemPlacer:populateSection(section: Instance | { BasePart }, detail: {}?): number  -- a container, or one stretch's pads
ItemPlacer:describeSection(section: Instance | { BasePart }, detail: {})  -- read-only: pads, claimed, held, free
ItemPlacer:spawnPickup(slot: string, itemId: string, position: Vector3): Model?
```
`detail` (both) is the Restock test switch's report row: what the section's pads
hold, and from populateSection the roll, what landed and what failed to build.
Chooses what to place from `DirectorConfig.ItemPlacement`, weighted by
`SurvivorService:getTeamHealthFraction()`. `ItemPlacer:clearPlaced()` takes the
unclaimed shelf stock off the map; it runs on `mapChanged` and at prep.

### `Round/ExtractionService.lua` → `"ExtractionService"`
```lua
ExtractionService:resolve(): ({ string }, boolean)  -- RoundService, inside endRound on a Victory
ExtractionService:wasExtracted(player: Player): boolean
```
**Last Light**: in the final wave of a co-op round, 40 s before the end a road
flare is lit on one of the map's `Events/SupplyDrops` pads 80-320 studs from
the team and the arrow reads EVAC; at 15 s the horde is lured toward it; at 10 s
a searchlight drops onto it. At zero, survivors (upright or downed) within 14
studs are EXTRACTED and earn `ProgressionConfig.Xp.Extraction`; everyone else
who held out HELD THE LINE. Victory is unchanged. The result rides the
`RoundEnded` payload as `extracted` (names) and `extraction` (whether a flare
went up). Numbers in `GameModeConfig.Extraction`; off in Versus and in Campaign,
whose way out is its helicopter.

What it builds, all in `Workspace.FL_Extraction` and all taken down by
`clearEffects` with the round: a 1.3-stud road flare (`Road Flare`: a red
stick, a black cap, a Neon tip) lying at a random heading on the floor under
the pad, with its tip over the pad's centre. Sparks, a small flame and smoke
come off the tip, the red light hangs in the flame, and a 140-stud red pillar
rises from just over the flame (`PILLAR_FOOT`, a stud above the tip), 1.4
studs wide at its foot and widening to 2.7 at the top as it fades, so it still
reads from across the map. Round it, a red band on the ground (`Circle`, one
`CylinderHandleAdornment`, never culled for distance) whose outer edge is
exactly `Extraction.Radius`, so a survivor standing on the band is in the
light. The floor is `RaycastUtil.groundAt` from 3 studs over the pad down to 6
under it, with characters, the `Infected` folder, GoreService's folder,
pickups (`FL_Pickup`, Wally included), turrets (`FL_Turret`) and
`FL_Extraction` left out; with no floor there, the pad's centre is used.
Nothing it builds collides, answers a raycast or takes a touch. The flare and
the band never change once they are built; the searchlight (`Searchlight`)
joins them in the folder at 10 s, a SpotLight 36 studs over the pad whose
visible shaft (`Searchlight Shaft`) ends `RadiusHeight` + 7 studs over it, over
the head of anybody the circle counts, as wide there as its cone: run down to
the floor, the camera-facing ribbon stood as a flat sheet between every
survivor in the circle and the flare. Both beams face the camera, so each
screen fades them where its own camera stands in or beside one
(`client/Effects/LastLightBeams.lua`, started by LastLightController): a local
write of each Beam's Transparency, put back to the server's the moment the
camera is clear, so a survivor standing on the flare no longer looks out
through the pillar.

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
never spent — THROW sets him down ahead. He drops where his carrier goes down,
is pinned, dies or leaves; a drop with no floor sends him home. On the floor
Commons with nobody nearer claw at him (300 health, attacker cap, landing
grace); smashed is gone for the round. His glow fades with
`AtmosphereService:getProgress`. In one piece at Victory: `RoundEnded.wally`,
LIGHTS ON, WALLY MADE IT on the verdict, and `ProgressionConfig.Xp.Wally` for
everyone. Numbers in `WallyConfig`; off in Versus.

### `Director/SleeperService.lua` → `"SleeperService"`
```lua
SleeperService:getNestCount(): number
SleeperService:forceNest(): boolean   -- debug only; still obeys the rules
```
**Sleepers**: nests of Commons laid asleep, heads bowed, beside an ammo crate or
an item shelf 70-220 studs from the team and out of sight. From wave 4 a wave
start rolls for one; a Blackout or Power Failure rolls for up to two. A nest
wakes as a group, after a 0.6 s rise, on gunfire within 46 studs, a survivor
walking into one (closer while crouching), a sleeper being hurt, the lights
coming back on (every nest at once; not when Campaign's POWER ON is what
stopped the dark), or after 75 s on its own. Numbers in
`DirectorConfig.Sleepers`; off in Versus. In Campaign no nest is laid within
`CampaignConfig.Towers.NestClearance` (80 studs) of a lit light tower
(`CampaignService:getLitPositions`).

A sleeper is an ordinary tracked Common put to sleep with
`InfectedService:setDormant(model, true)` (its brain paused, its head bowed by a
C0 write). `InfectedService:getDormantCount()` is what lets the Director leave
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
```
Flow distance is measured along an ordered chain of `FlowNode` parts tagged with
`CollectionService`. Everything about the level is discovered from tags and
attributes so a hand-built map drops in without code changes:

| Tag | Meaning |
|---|---|
| `FL_FlowNode` | ordered by its `FL_Order` attribute; defines the level spline |
| `FL_SpawnNode` | a legal infected spawn point |
| `FL_ItemSpawn` | a candidate pickup location; `FL_Slot` attribute optional |
| `FL_SafeRoom` | a model containing a `Door` part; `FL_Index` attribute |
| `FL_PanicTrigger` | touching it starts a panic event |
| `FL_BossZone` | Tank/Witch may be placed here |

### `Assets/PlaceholderFactory.lua` → `"PlaceholderFactory"`
```lua
PlaceholderFactory:buildInfectedRig(kind: string): Model
PlaceholderFactory:buildWeaponModel(weaponId: string): Model
PlaceholderFactory:buildViewmodel(weaponId: string): Model
PlaceholderFactory:buildPickup(slot: string, itemId: string): Model
PlaceholderFactory:buildTestMap(): Model
PlaceholderFactory:ensureAssets()
```
Builds everything procedurally from parts, at runtime, in code — no `.rbxm`
files. Rigs are proper R15-named part hierarchies with `Motor6D`s so
dismemberment works on them exactly as it will on the user's real models.
Silhouettes must be distinguishable at a glance: a Tank is huge, a Boomer is
round, a Hunter is crouched, a Charger has one enormous arm.

`buildTestMap` produces a small but genuinely playable level — a start safe
room, three connected sections with cover and elevation, a panic-event
crescendo, and an end safe room — fully tagged per the table above.

## Client modules

Root: `src/client/` → `StarterPlayer.StarterPlayerScripts.Client`
Same Registry pattern, same lifecycle.

| Path | Registry name | Owns |
|---|---|---|
| `init.client.lua` | — | bootstrap |
| `Input/InputController.lua` | `"InputController"` | keybinds, forwards intent, exposes `Signal`s per action |
| `Weapon/WeaponController.lua` | `"WeaponController"` | fire loop, bloom, reload, ammo prediction, sends `FireWeapon` |
|  | | *ammo is PREDICTED here. Anything drawing a count reads `getAmmo()`/`getWeaponId()` for the slot `getActiveSlot()` reports, and repaints on `ammoChanged`/`weaponChanged`. Reading `LA.PrimaryAmmo` for the gun in hand puts the counter a round trip behind the muzzle flash — and a local Studio server has no round trip, so it looks perfect while you test it.* |
| `Weapon/ViewmodelController.lua` | `"ViewmodelController"` | first-person model, sway, bob, recoil kick, muzzle flash |
| `Effects/CameraController.lua` | `"CameraController"` | FOV, aim transition, shake, recoil, hit-stop |
| `UI/HudController.lua` | `"HudController"` | survivor panels, ammo, item slots, objective; steps BLEED BARS (`UI/BarFx.lua`) |
| `UI/ItemIcon.lua` | *(none — a helper)* | the hotbar tiles' pictures: each item drawn from its own model in a ViewportFrame, repainted in one light tone and tinted by state, and an empty slot's small dim sign borrowed from `UI/PadGlyph`; built only when a slot's item changes; see `docs/LOOK.md` |
| `UI/CrosshairController.lua` | `"CrosshairController"` | spread-driven crosshair |
| `UI/HitmarkerController.lua` | `"HitmarkerController"` | hit / headshot / kill marks + damage numbers (headshot gold, heavy pops, one boss damage stack per body); builds and steps THE RUN rail (`UI/KillRun.lua`) and CRIT & CONFIRM's kill diamond and struck-through kill tag (`UI/KillConfirm.lua`) |
| `UI/PromptController.lua` | `"PromptController"` | interact prompts and hold progress |
| `UI/SubtitleController.lua` | `"SubtitleController"` | callouts and captions |
| `UI/OverlayController.lua` | `"OverlayController"` | vignette, incap/death screens, chapter cards, bile |
| `Effects/ImpactController.lua` | `"ImpactController"` | tracers, impact sparks, surface hits |
| `Effects/GoreController.lua` | `"GoreController"` | client-side blood, gibs, decals from `GoreEvent` |
| `Effects/OutlineController.lua` | `"OutlineController"` | teammate and item silhouettes |
| `Audio/MusicController.lua` | `"MusicController"` | Director-driven music cross-fades |

Client rules:
- The client may **predict** its own muzzle flash, tracer, recoil and ammo count
  immediately on click, then reconcile from the server. It must never predict a
  kill, a hit number, or a state change.
- Every `ScreenGui` is built in code (no `.rbxmx`), parented to `PlayerGui`,
  with `ResetOnSpawn = false` and the `DisplayOrder` from `UITheme.DisplayOrder`.
- All UI reads colour, size, font and timing from `UITheme`. No literal colours.
  `docs/LOOK.md` is the map of which number does what.
- One `RunService.RenderStepped` connection per controller, maximum. The one
  other frame hook is `SurvivorPoseController`'s `RunService.PreSimulation`: the
  Animator writes every `Motor6D.Transform` just before PreSimulation fires, so
  a pose written there replaces the Animator's for this frame; written in
  RenderStepped it would land a frame late or be overwritten.

---

# Addendum — round-based modes, matchmaking, atmosphere

This supersedes the campaign/safe-room model in the sections above (the old
chapters, not today's Campaign mode). **There are no safe rooms and no
chapters.** A Classic round is a fixed 17 minutes of holding out against fifteen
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
- Team wipe ends the round immediately. Surviving the last wave is a Classic
  Victory; a Campaign round is won only by its escape, when CampaignService ends
  it.
- After `endRound` the results poster has `Matchmaking.ResultsDuration` (8 s) to
  itself. Then a Classic or Versus win opens the map vote, and the lobby counts
  down to the next round off each player's last pick. A wipe, and every Campaign
  round win or lose, instead sends the team back to the main menu
  (`FL_LeftMatch`, `ReturnToMenu`) with no vote, so nothing starts until somebody
  picks a mode. MatchmakingService forgets the picks as a Campaign round ends (on
  `roundEnded`, inside `endRound`), and until its post-round window is over only
  a pick made since counts in the lobby's tally, as a head or as a vote. Whoever
  picks a mode before the send-home (MatchmakingService calls
  `onModePicked(player)`), or sends LeaveMatch, is left out of it. A Versus half
  time does neither. The lobby comes back at `PostRoundDuration` (30 s).
- `getMode(): string` names the mode the round is running. Campaign only (each
  refuses, or answers neutrally, in any other mode): `beginCampaignFinale():
  boolean` (POWER ON swaps the rest of the schedule for the three finale waves),
  `refreshObjective()`, `refreshBudget()`, `isCampaignCutscene(): boolean`,
  `getCampaignWave(): number` (the true count of waves fought; `FL_WaveIndex` is
  the stage, capped at 14 until the finale's 13, 14 and 15, and never under the
  stage at POWER ON: 14, 14 and 15 after one in wave 14 or later),
  `getCampaignFinale(): number` (which finale wave is under way, 1 to 3, off the
  schedule; 0 before POWER ON), `isCampaignReturner(player): boolean` and
  `onModePicked(player)` (MatchmakingService's word that a player picked a mode,
  which takes them off a Campaign poster's send-home).
- Announces via `DirectorEvent` and `Subtitle` — **`Subtitle` currently has no
  server sender at all; RoundService becomes its producer.**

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
- If this server is idle, or already running the requested mode and is inside
  `JoinInProgressUntilWave`, the player joins here. In Campaign the door is the
  finale, not a wave: a round takes joiners until every light tower has been lit
  (`FL_CampaignState` past `Towers`), and a joiner watches until the next breather,
  then drops in beside a lit tower (at the map's spawn when none is lit).
  `requestMode` refuses `"Campaign"` while
  `CampaignConfig.Enabled` is false.
- A player another server's matchmaker sent here (TeleportData.lobbyMode) seeds
  their vote at PlayerAdded. While that mode's round here still takes them, they
  are admitted once their client has booted (`onClientBooted`, called by
  RequestInitialState next to markClientReady), never at PlayerAdded.
- Otherwise query the MemoryStore sorted map for a server running that mode with
  room, and `TeleportToPlaceInstance`.
- If none exists, this server claims the mode and starts a lobby countdown.
- **Must degrade gracefully.** MemoryStore is unavailable in Studio and throws;
  wrap every call in `pcall` and fall back to "run it on this server". A developer
  pressing Play must always get a round, never a matchmaking error.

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
CampaignService:resolve(victory: boolean): CampaignVerdict? -- inside endRound: RoundEnded.campaign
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
  solved; the presses, the fuse's carry and drops, the reset), `TowerPuzzleSpots`
  (at prep, where each tower's fuse, note or tag goes and where its junction box
  mounts; the pure half is ported and pinned in `scripts/campaign_puzzles.py`),
  `TowerPuzzleProps` (the junction box, the fuse and its case, the note, the tag
  and the amber circle, built at the unlock), `Finale` (the radio mast),
  `Landing` (where the helicopter sets down), `Cutscene` (the server side of the
  escape), `Ladder` (the wave schedule), `ModelKit` (names, ground, the sky
  over a point, supplied models, and the journal that puts every borrowed map
  property back) and
  `Types`. The code and the switch order are rolled server-side by
  `Level/Puzzles/TowerCode` and `TowerOrder`, from the same values the note and
  the tag print. Towers and their puzzles' props are built outside the map, in
  `Workspace.FL_Campaign`.
- State reaches clients as attributes (`Attributes.Game.Campaign*`,
  `Attributes.LightTower` on each tower model, its puzzle's `FL_TowerPuzzle`,
  `FL_TowerPuzzleStep` and `FL_TowerPuzzleShown` among them,
  `Attributes.Player.CampaignSeat` and `Attributes.Player.CarryingFuse`); moments
  as `Remotes.Event.CampaignBeat` (TowerReady when a puzzle is solved, and
  FuseDropped, sent by `TowerPuzzles` through the `beat` CampaignService hands it,
  so CampaignService stays the one sender), and each screen in the round says it
  has gone black for the escape with `Remotes.Event.CampaignBlack`. A press on a
  puzzle's prop goes up as `Remotes.Event.TowerPuzzleAct` and is answered, to the
  asker alone, by `TowerPuzzleResult`; neither ever carries the code, the order
  or a panel's solution. Its tags (`FL_CampaignProp`, `FL_CampaignPower`,
  `FL_CampaignRedLight`, `FL_CampaignBeacon` (the one radio mast every screen
  climbs), the towers' `FL_LightTower`, `FL_TowerLamp` and `FL_TowerStrobe`, and
  the puzzles' `FL_TowerFuse`, `FL_TowerNote` and `FL_TowerPanel`, on a prop only
  while it can be pressed) are only ever set in Campaign.
- Numbers in `Shared/Config/CampaignConfig.lua` (`Enabled` hides the whole mode);
  the map author's contracts and the Studio checklist are in `docs/CAMPAIGN.md`.

### Infected animation

Two systems, and which one runs depends on what the rig shipped with.

| | Owner | Drives | When |
|---|---|---|---|
| `Server/Infected/InfectedAnimator` | server | `AnimationTrack`s | the rig harvested ids, **or** `AnimationConfig` supplies them |
| `Client/Effects/InfectedPoseController` | client | `Motor6D.Transform` | neither did |
| `Server/Infected/InfectedBrain:_setSwingPose` | server | `Motor6D.C0` | attack windup, always |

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
lets the brain's windup pose and a walk cycle coexist without either knowing
about the other.

Two rules:

- **A continuous gait must never be driven from the server.** `Motor6D.C0`
  replicates, which is why the brain can pose an attack windup for two property
  writes — but forty-six bodies × eight joints × sixty frames is a quarter of a
  million replicated writes a second. Discrete poses on the server, continuous
  motion on the client.
- **Every animation set declares the rig it addresses.** A Roblox animation is a
  keyframe sequence addressed to named joints: an R6 clip on an R15 rig loads,
  reports itself as playing, and moves nothing. That is worse than doing nothing,
  because `InfectedPoseController` stands down for any body with tracks playing —
  so the body ends up animated by neither, which looks exactly like the T-pose
  bug the whole system exists to fix. `AnimationConfig.rigOf` reads the model's
  actual joints rather than `Humanoid.RigType`, which hand-built rigs routinely
  get wrong.
- **Never assume a joint's hinge axis.** `Transform` is applied inside `C0`'s
  frame, and R6 shoulders carry a ±90° yaw in theirs while R15 shoulders carry
  none — so `CFrame.Angles(theta, 0, 0)` swings an R15 arm forward and an R6 arm
  out sideways. Derive it: `C0.Rotation:Inverse() * Vector3.xAxis` is the
  parent's right axis in joint space, and it is the correct hinge on any rig.

### Survivor poses

The other survivors' bodies are posed in code on each client when they are
downed, hanging from a ledge, pinned by a special or dead; the local body never
is (first person). `Client/Effects/SurvivorPoseController` writes absolute
`Transform`s every frame in `RunService.PreSimulation`, on Motor6D and
AnimationConstraint rigs, R15 and R6, and never touches `C0`, `C1` or an
attachment, so the Animator's own tracks are back the frame a pose lets go.

| | Owns |
|---|---|
| `Shared/Config/SurvivorPoseConfig` | every pose, motion, blend and fitting number |
| `Shared/Util/PoseRig` | the solver: pose tables to Transforms, FK, two-bone IK, the floor fit, `wallFold`, `liftToFloor`, `ledgeTargets` (pure functions) |
| `Client/Effects/SurvivorPoseSelect` | which pose a body's state and partner call for, and the downed pistol's aim |
| `Client/Effects/SurvivorPoseFit` | the floor, ledge and wall rays a pose is fitted to |
| `Server/Infected/Specials/Hunter` | the floor pin: a pinning Hunter moves to the `Pinner` collision group (it collides with Default, so it stays shootable, but not with Survivor, so it can lie on its victim); its corpse keeps the group, and every live exit, and `VersusService._disarm`, put it back to `Infected` |
| `Client/Effects/CameraController` | the pinned victim's low view, clamped before the downed roll |
| `Server/Round/PoseLineup` | the Studio lineup behind `FL_DebugTest "Poses"` (stand-ins in every pose, and down/hang/pin/up for a real survivor) |

Survivors are never ragdolled (DamageService skips `processKill` for them), so a
dead survivor's body holds the Corpse pose until `CharacterRemoving`.
`scripts/pose_previz.py` is PoseRig ported to Python, value for value, and
check.sh runs its checks on block R6 and R15 rigs; `studio-scripts/PoseSelfTest.lua`
prints the same golden lines in Studio for `pose_previz.py --compare`.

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
`CarryVisualService` (backs) use it, so there is no second copy to keep in sync.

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

### `Level/DestructionService.lua` → `"DestructionService"`

Glass that shatters, designer destructibles that splinter, and the world's half of
every explosion. The design is the header of `Shared/Config/DestructionConfig.lua`;
the owner's guide is `docs/DESTRUCTION.md`.
```lua
DestructionService:hit(part: BasePart, position: Vector3, direction: Vector3,
    damage: number, cause: string): (boolean, boolean)   -- broke, and was a pane
DestructionService:blast(position: Vector3, radius: number, damage: number)
DestructionService:restoreAll()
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

Mirrors the Health slot onto the character, so the kit is visible on a survivor's
back to the whole team.

### `Level/AtmosphereService.lua` → `"AtmosphereService"`
The game is called Fading Light. Make that literal: the round opens at dusk and is
pitch dark by wave 7, driven off `RoundService:getElapsed()` rather than a free-
running timer, so the light level always reads as *how far through the round you
are*.
```lua
AtmosphereService:setPhaseFromRound(elapsed: number, total: number)
AtmosphereService:flash(duration: number, intensity: number)   -- explosions, lightning
AtmosphereService:setBossMood(active: boolean)
```
Interpolates `Lighting.ClockTime`, `Ambient`, `OutdoorAmbient`, `Brightness`,
`FogEnd`, `ExposureCompensation` and an `Atmosphere` instance's `Density`/`Haze`.
Tune it dark and cold. Keep `FogEnd` short enough to hide draw distance and long
enough that a Tank is visible before it reaches you.

In Campaign the elapsed time goes through `CampaignService:getSkyElapsed` first: a
notch darker for every light tower that has gone out, and never lighter than
`CampaignConfig.Finale.SkyFloor` of the arc once the radio mast is powered.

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

The thing that flies is a procedural part built unconditionally; the map's model
is **dressing**, applied when there is one. A missing model is not a failure and
is not warned about — it means a grey cylinder, not a throw that does not happen.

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
nothing, and `Restock` runs `LevelService:restockItems` with a report table and
prints one line per item section. `God` and `Calm` are flags read at call time:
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
| `UI/MainMenuController.lua` | `"MainMenuController"` | mode select, server browser, lobby countdown |
| `UI/WaveController.lua` | `"WaveController"` | wave timer, wave pips, wave announcements |
| `UI/InfectedController.lua` | `"InfectedController"` | Versus special-infected class picker |
| `UI/MapVoteController.lua` | `"MapVoteController"` | end-of-round and fresh-server map vote |
| `UI/ScaleLayer.lua` | *(none — a helper, not a controller)* | resolution independence for every ScreenGui |
| `UI/GamepadFocus.lua` | *(none — a helper)* | GuiService.SelectedObject, so a controller can reach a screen |
| `UI/ImageCheck.lua` | *(none — a helper)* | fetches every image id once and warns by name when one will not draw |
| `UI/TouchController.lua` | `"TouchController"` | the on-screen pad, only under the touch scheme |
| `UI/PadGlyph.lua` | *(none — a helper)* | the touch pad's pictures, drawn from Frames (bars, dots, rings, clipped arcs) in a 100-unit box: one per verb, FIRE's per-slot variants, the spectate arrows on FIRE and AIM, one per ability, and the X on the touch ability CANCEL; `UI/ItemIcon` borrows the per-slot ones as the hotbar's empty-slot signs; see `docs/CONTROLS.md` and `scripts/pad_glyph_previz.py` |
| `UI/SettingsController.lua` | `"SettingsController"` | every player preference, and the panel that edits them |
| `UI/UiMotion.lua` | *(none — a helper)* | the motion toolkit every animated piece of UI is built on; see `docs/UI_MOTION.md` |
| `UI/Stage.lua` | *(none — a helper)* | WHEN a transient moment may take the middle of the screen or the top strip; see `docs/UI_MOTION.md` |
| `UI/MarqueeController.lua` | `"MarqueeController"` | the boss card: the name, tier and counter of a boss as it arrives |
| `UI/LastLightController.lua` | `"LastLightController"` | the finale's IN THE LIGHT box, the beam over it and the team row, from `Attributes.Player.InLight`; `getLightState()` feeds WaveController's countdown |
| `UI/LifelineController.lua` | `"LifelineController"` | LIFELINE: a beacon on a ring for a teammate down, hanging or pinned out of sight, and for Wally under attack; the SAVED stamp for a revive, a defib (`Remotes.Event.Rescued`) or a pin save. Draws through `UI/LifelineBeacon.lua` and `UI/LifelineStamp.lua`; pin saves are matched in `UI/LifelineSaves.lua` |
| `UI/BarFx.lua` | *(none — a helper)* | BLEED BARS: what a survivor panel does when its health moves — the damage chunk, border and stripe flashes, jolts, the shine and UP; stepped by HudController |
| `UI/KillConfirm.lua` | *(none — a helper)* | CRIT & CONFIRM's kill diamond and struck-through kill tag; built and stepped by HitmarkerController |
| `UI/LifelineBeacon.lua`, `UI/LifelineStamp.lua`, `UI/LifelineSaves.lua` | *(none — helpers)* | LIFELINE's beacon drawing, its SAVED stamp, and the pin-save matching that pairs a kill with a release of the same kind inside `Lifeline.SaveWindow` (0.5 s) and 12 studs of the freed teammate (`SAVE_RADIUS`; the Tongue, which holds from range, on time alone); the pinned player's BY credit comes off the kill feed, which has no position, so it is kind and time alone: given once the window after their release has closed, only if they are still Healthy or Hurt then (down, dead, hanging or pinned again: no stamp, and the answer is spent either way), and not at all when two teammates killed that kind inside it |
| `UI/MenuIntro.lua`, `UI/MenuFeel.lua` | *(none — helpers)* | LIGHTS ON: the title switching on with the bulb behind the menu — held, dark and silent, while the splash's black lifts and while the map vote's card is up — and the focus, press and pull-chain of PLAY and the nav row, scaled on a face inside each button so its hit rect never moves; stepped by MainMenuController |
| `UI/LastTen.lua` | *(none — a helper)* | LAST TEN: the lobby countdown's last ten seconds, the chip over the shop (`UI/LobbyClock`) in step with it, and the lights going out on zero — a silent zero with the lights left up while the map vote's card is over the menu; stepped by MainMenuController |
| `UI/VoteWinner.lua` | *(none — a helper)* | LAST TEN's map-vote winner beat; stepped by MapVoteController |
| `UI/ShopFloor.lua` | *(none — a helper)* | the moving parts of the shop and Career: stat bars, OWNED chip, balance roll, Career's fills and streak pips; see `docs/UI_MOTION.md` |
| `UI/ServiceTag.lua` | `"ServiceTag"` | a level as a graded chip, a title as RichText; see **Progression on screen** |
| `UI/NametagController.lua` | `"NametagController"` | teammate nametags in prep and breathers |
| `UI/GoalBook.lua` | `"GoalBook"` | what the player is working toward, in words, with `~N ROUNDS` estimates |
| `UI/MenuNameplate.lua` | `"MenuNameplate"` | the menu's top-right plate: chip, name, XP bar, career line, wallet |
| `UI/SafeArea.lua`, `UI/MapDossier.lua`, `UI/FilmGrain.lua` | *(none — helpers)* | for the menu overhaul: the screen's insets and a television's title-safe margin in reference px, with a `changed` signal; each map's and mode's case-file lines read from MapConfig, PuzzleConfig, WeaponConfig, InfectedConfig, GameModeConfig and CampaignConfig; the film grain (specks and scratches, 12 fps, owner-stepped, none under Reduce Motion). See `docs/UI_MOTION.md` |
| `UI/ServiceRecord.lua`, `UI/Covering.lua` | *(none — helpers)* | CAREER's SERVICE RECORD view; the list of screens that draw over the round |
| `Effects/DebrisController.lua` | `"DebrisController"` | the flying pieces of broken glass, wood, stone and metal; bullet chips off hard walls |
| `UI/CampaignController.lua` | `"CampaignController"` | the Campaign card (the numbered route of light towers and the radio mast, the finale's segments, the step line, the ring readout and the stamps) and Campaign's world effects on this screen: the red lights' pulse, the tower strobes, the kindling flicker, phone light culling and the power line |
| `UI/TowerPuzzleController.lua` | `"TowerPuzzleController"` | a press on a light tower's puzzle prop (fuse, note, junction box) sent as TowerPuzzleAct, and TowerPuzzleResult routed to VaultController's keypad or GeneratorController's board on their tower route; draws nothing |
| `Effects/CutsceneController.lua` | `"CutsceneController"` | Campaign's escape, flown on every client from `FL_CampaignCutsceneAt`, and its Studio preview (`CampaignConfig.Debug`: `PreviewReplayKey`, F8, and the round-start `PreviewCutscene`, off); takes the camera and gives it back by five independent exits |
| `Effects/CutsceneTimeline.lua` | *(none — a helper)* | the escape's flight, camera and boarding: pure arithmetic on a landing-zone frame and a time |
| `Effects/CutsceneNight.lua` | *(none — a helper)* | the escape's night light: moonlight on the cutscene's own helicopter, a far-out sheen and a lift on the film's grade, by how dark Lighting.ClockTime says it is; required inside CutsceneController:play, gone with the film |
| `Effects/LastLightBeams.lua` | *(none — a helper)* | Last Light's camera-facing beams (the pillar, the searchlight's shaft) faded on this screen where its camera stands in or beside them; started by LastLightController |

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

### What a survivor is carrying, on the survivor

`Survivors/CarryVisualService.lua` mirrors two slots onto the character model,
server-side, so every client sees the same thing at the same moment:

| Mount | Shows | Anchor |
|---|---|---|
| `Back` | the Health slot, unless it is the selected slot | `UpperTorso` / `Torso` |
| `Hands` | the selected weapon, or a selected medkit | `RightHand` / `Right Arm` |

A weapon is held by lining its `Grip` attachment up with the hand rather than by
a table of per-weapon offsets. `PlaceholderFactory` stamps that attachment on
every world model and every viewmodel — at the model origin for a shape it
authored, guessed from the handle's own box for one it was given — so nothing
downstream has to know what a particular gun looks like.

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

It is always on, with no toggle — a toggle needs a key, and only a keyboard has
one to spare. `GameConfig.Flashlight` carries the reasoning and the numbers, both
shared by the two lights so they cannot drift apart.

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

The only persistent state in the game. Everything else is round-scoped and dies
with the server.

| File | Owns |
|---|---|
| `Shared/Config/EconomyConfig.lua` | earning AND pricing, in one table |
| `Shared/Config/LoadoutConfig.lua` | what a loadout is; `sanitise` is the only way one enters the game |
| `Server/Economy/ProfileService.lua` | the DataStore, the session lock, the in-memory profile |
| `Server/Economy/EconomyService.lua` | the earning rules and the purchase path |
| `Server/Survivors/LoadoutService.lua` | which two weapons you spawn holding |
| `Client/UI/ProfileController.lua` | this client's mirror; the shop and loadout screens both read it |
| `Shared/Config/LeaderboardConfig.lua` | the three global boards, and the shape of a lifetime row |
| `Server/Economy/LeaderboardService.lua` | the OrderedDataStores: publishing at round end, paging on request |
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

**The one rule in `ProfileService`: a profile that failed to LOAD is never
SAVED.** If the store is unreachable the player gets a working default for the
session, marked `degraded`, and nothing is written — the alternative is a
transient outage replacing forty rounds of progress with a starting balance.
Session locking (`lock = {jobId, at}`, taken inside an `UpdateAsync`, stolen only
once stale) exists because Roblox will run one player in two servers at once.
Every operation on the key is an `UpdateAsync`; a Get-then-Set cannot notice a
lock changing between the two.

**The client never names a price.** A purchase carries an item id; cost,
availability and affordability are all answered server-side.

**Balance is an attribute**, not a remote — it moves on every kill. The `+$4`
popup is derived from the delta, so no remote carries it and the round bonus gets
the same treatment for free.

**A loadout is Primary + Secondary only.** Medkits, pills and throwables stay on
the floor of the map: the scavenging loop is most of what makes a level worth
walking slowly through, and a loadout that could carry a kit turns Dollars into a
purchase of survivability rather than of preference.

### Progression on screen

XP, Scrip, levels, orders and the pass were already true on the server. This
is the part a player sees while it happens, and the service record that makes
a long career look like one.

| File | Owns |
|---|---|
| `Shared/Config/RecordConfig.lua` | the service record: eight ladders of 71 marks, 12 earned titles and the seven grades (WICK, CANDLE, TORCH, LANTERN, BONFIRE, LIGHTHOUSE, DAYBREAK). Pure and derived from `lifetime`; nothing in it is stored. Audit check 40 guards its ids, rungs and labels |
| `Client/UI/ProgressionController.lua` | the mirror, plus `pendingRound()` (what this round has earned so far, by the payout's own arithmetic in `ProgressionConfig.fieldXp`), `takeFeats` / `newMarks` / `clearNewMarks` for the marks a sync newly carries, and the menu's one marker (`summaryLine`) |
| `Client/UI/OrdersController.lua` | the orders card's ledger: `+N XP`, `LEVEL n AT ROUND END`, marks and orders as they land, one cue per batch, held behind wave cards |
| `Client/UI/Covering.lua` | the one list of screens that draw over the round; LoadoutController's picker and the orders card both read it. A pure module, not registered and not in CONTROLLERS |
| `Client/UI/ServiceTag.lua` | a level drawn as a graded chip and a title as RichText, read from `FL_Level`, `FL_Callsign` and `FL_Accent`. Registered and in CONTROLLERS, with no init or start |
| `Client/UI/NametagController.lua` | teammate tags in prep and breathers (chip, name, title), compact during a wave; NAMETAGS FULL / COMPACT / OFF in Settings. It asks `LifelineController:isTeammate`, so Versus never tags the other side |
| `Client/UI/GoalBook.lua` | what the player is working toward, in words: the purchase pin while `ProfileController:canPin` holds, else the cheapest unowned roster weapon or buyable ability, else the RPG-7, else ARSENAL COMPLETE; the roster count; the next-tier, next-level and nearest-mark lines; and `~N ROUNDS` estimates from this session's last five Round awards and RoundPayouts. It stores and sends nothing. In CONTROLLERS for its `start`, above MainMenuController |
| `Client/UI/ServiceRecord.lua` | the SERVICE RECORD view in CAREER's right column, swapped with the pass by the footer toggle: eight ladders with the next rung, a dim `+N PENDING` while a round is live, and the twelve titles, worn through SetWornReward. On screen it clears the menu's NEW MARK / NEW TITLE. A pure module required by CareerController |
| `Client/UI/MenuNameplate.lua` | the menu's top-right plate: chip, display name in the worn accent, XP bar, career line, wallet and GoalBook's purchase line. Attached by MainMenuController's build; redraws at most once a frame and not while the menu is disabled. In CONTROLLERS (before MenuBackdrop) with no init or start |

**Nothing in a round is banked until the award.** Everything the round has
earned so far is drawn in the pending colours (AccentBright figures, the
AccentDim segment, TextDim words) and says AT ROUND END or PENDING. Victory,
extraction and Wally are never in it, because the middle of a round cannot
know them; the award card adds them. The lane's port ran 40,000 simulated
rounds: the award is never less than the last pending figure.

**Titles are earned, never bought.** A title is a Callsign id at tier 0.
`ProfileService.setWorn` accepts one only while
`RecordConfig.titleEarned(id, lifetime)` holds (owners may wear any),
`migrate` drops a worn title that no longer qualifies, and a pass claim never
replaces a worn title: CAREER says CLAIMED · TAP TO WEAR instead.
`ProgressionConfig.getReward("Callsign", id)` falls through to the titles, so
every place that already showed a callsign shows a title unchanged.

**The one new saved field is `profile.goal`**, the purchase pin. It is sent
with `Remotes.Event.SetPurchaseGoal` (C→S) and checked by `goalAllowed`: the
item must be priced, not `soon`, not a pass and not owned, and owners cannot
pin. The server throttles it at 0.35 s; the client predicts and sends a
trailing update. It clears when the item is bought, and it is left out of the
save when empty, so most profiles gain no bytes.

**When lifetime folds matters.** LeaderboardService folds the round into
`lifetime` inside the same `roundEnded` fire, before ProgressionService's
award flush yields, so the ProgressionSynced after the award already carries
the round's marks. The ordering note in `init.server.lua`'s MODULES says how
to keep it that way.

### The menu at phone height

`MainMenuController.layoutColumns` measures the title, the mode entries and the
bottom nav row against the real reference height and lays them out so they cannot
overlap. Below `COMPACT_HEIGHT` the poster becomes a phone menu: smaller title,
shorter entries with their pitch lines hidden, and the control briefing dropped.

This exists because at the 0.75 scale floor a phone in landscape reports about
500 reference pixels rather than 900, and the layout had been overlapping itself
there — invisibly on every desktop and tablet, which is the shape of bug that
ships. `verify_menu.py` ports the function to Python and checks nine viewports.

### Settings

`Shared/Config/SettingsConfig.lua` declares WHAT the options are — key, kind,
range, default, category. `UI/SettingsController.lua` owns the store, draws the
panel and decides what applying one means. Adding an option is a change to the
config only.

One panel, opened from the main menu's `SETTINGS` line, from `O` or the
gamepad's view button in a live round, and from a button in the top-right corner
on a phone. Preferences persist through `TeleportService`'s teleport settings, so
they survive the matchmaker moving a player between servers.

**Personal difficulty** is the one setting with a server side. The client sends
`SetDifficulty`; the server coerces it through the same `SettingsConfig` table
and writes `Attributes.Player.Difficulty`, and `DamageService` multiplies damage
arriving AT that player by `SettingsConfig.Difficulty[choice].incomingDamage`.
Every multiplier in that table is at most 1, so the setting can cost a player
difficulty and can never buy them an advantage.

### Where a shot comes from

Two origins, and they are not the same:

- **The ray** starts at `CameraController:getAimCFrame()`. You shoot where you
  look, and the aim carries only its share of the recoil and none of the shake.
- **The tracer** starts at `ViewmodelController:getMuzzlePosition()`. In first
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
  finger as for a trigger.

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
outside a layer. There is nothing there for a scale to correct.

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
  `"(71 Mag) PPSh-41"` is not a valid Luau identifier.
- The supplied rigs are a mix: **Commons, Hunter, Jockey and Tank are R6; the Charger
  (once the Rusher) is R15.** `RigUtil` and `GoreConfig.Dismemberment.Severable` already cover both.
  Never look a Humanoid up by name — the Charger's is named `Zombie`.
- Hunter has both `Head` and `FakeHead`; treat a hit on either as a headshot.
