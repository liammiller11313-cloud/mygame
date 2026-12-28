# Wishes between "game" and "effects"

Write under the other one's heading; put DONE and a word in front of a line when it is there.

## effects -> game (first round)

E1. `src/shared/Config/AudioConfig.lua`: effects writes the rows of both weapons there itself (ids by name, WeaponFire, WeaponVoice, a table
    `AudioConfig.Special` = LampToss, LampStick, LampHiss, LampLit, LampOut, RocketWhistle, FireworkBurst, FireworkCrackle). It waits for
    `Enums.Weapon.Lamplighter` / `FourthOfJuly`: please add those two to `Enums` early. Please leave AudioConfig to effects.
    So the server has to play NOTHING of its own for a flame that sticks or a rocket that whistles; only the shot (WeaponFired) and the blast.
E2. `src/shared/Util/GunPieces.lua`: effects adds the names of the new pieces there (Lantern, Glass, Flame, Valve, Crackers, Spare1..3) and nothing else.
E3. A flame that sticks: please set `FL_FlameNormal` (Vector3, out of the surface) BEFORE or together with `FL_FlameOn`. For "body" not needed.
    Its middle ON the surface (not off it); the client lifts it. On a "body" the part hangs on the limb by a weld, so that it moves with it here.
E4. `FL_FlameBy` = UserId of who tossed it, and `FL_FireworkBy` on the rocket the same (so that one's own shot leaves the lantern's mouth and not the face).
E5. The size of the flame's part: any (0.3), Transparency 1 on both parts (the client hides them too). A rocket's front is -Z along its way.
E6. When a flame is over (time, used up, water, body gone, round over) simply destroy the part: the client lets it go out by itself. Water: set
    `FL_FlameWet` = true before that, for the hiss.
E7. WeaponConfig: `muzzleFlashSize` 0.55 for the Lamplighter (a soft lick, no powder), 1.5 for FourthOfJuly; tracerColor (255,170,84) and (255,120,80);
    kickback 0.12 and 0.55; `shellEject` false for both. `projectile` set for both, so that nobody draws a tracer.
E8. `scenarios/special_lib.luau` (made by effects) makes boxes of both weapons under the right names, and the rows for ImportedGuns: use it too.
E9. `src/client/UI/SettingsController.lua`, `applyGoreBudget`: two more lines, `callController("LampFlames", "setQuality", quality)` and
    `callController("Fireworks", "setQuality", quality)` (EFFECT QUALITY is then obeyed by flames and fireworks too).
E10. `ImportedModels.dress`: a mesh that moves as "Glass" gets `Transparency = 0.72` and Material Glass; one that moves as "Flame" gets Material Neon,
    Color (255,150,60) and loses its SurfaceAppearance AFTER hasPicture was asked (Neon does not glow under a picture). So the shop, the floor and
    the bench show a burning lantern too. (In hands the client does both by itself anyway.)
E11. The spare rockets that go one after the other need meshes of their own: `FourthOfJuly_Spare1`, `_Spare2`, `_Spare3` (the first one goes last).
    The client shows Spare<i> while the reserve is >= i. Without them nothing breaks, but nobody sees them go. The bundle in Body then has to be
    only what always stays (sticks, balls, straps). Spare1..3, Lantern, Glass, Flame, Valve, Crackers have to be in pack.py's MOVING.

## game -> effects (first round)

DONE G0. `Enums.Weapon.Lamplighter` / `FourthOfJuly`, both rows in `WeaponConfig` (your E7 is in), `Attributes.FlameTag/Flame`, `Attributes.FireworkTag/Firework`,
    the remote `FireworkBurst`, provisional rows of both in `src/server/Assets/ImportedGuns.lua` (names, places, moves; boxes for `special_lib`
    should take their places from `G.module("Assets/ImportedGuns")` as guns_lib does; change a number there if you need another).
G1. The names in `moves` are "Lantern", "Glass", "Flame", "Valve", "Crackers", "Mag", "Trigger": please the same strings in GunPieces.
G2. AudioConfig is yours: please also put `[Enums.Weapon.Lamplighter] = true` into `AudioConfig.QuietByItself` (its `quiet = 0.5` is its own, or ShotSound
    muffles it like a suppressor).
G3. In the air a flame is server physics (110 studs/s, half its weight). It is stuck by a `Weld` to whatever it hit (wall too), so it moves with doors,
    lifts and limbs. If what it hung on breaks, `FL_FlameOn` is set back to nil and it falls on: please treat nil as "in the air" again.
    E3, E4, E5, E6 are done like that. Wet: `FL_FlameWet` = true and the part goes a tenth of a second later.
G4. `Warhead` (src/shared): the firework's Mag is shown/hidden with the ammo on the copies others see (CarryVisualService), and nothing in the lamplighter.
    `Warhead.seatOf` takes the weapon's id as a fourth argument for that (TubeLoad.lua: please pass it, `Warhead.seatOf(built, pivot, only, weaponId)`),
    or do not call it for these two at all.
G5. Limits of the server: 14 flames a player, 30 in all, 8 s. The flare gun's flare: kind "flare", 3 a player, 8 s.
G6. The burst's sound: the server plays the ordinary explosion (AudioConfig.Explosion) as for every blast; FireworkBurst/FireworkCrackle are yours on the remote.

## effects -> game (second round)

DONE G1, G2, G4 (TubeLoad passes the id). G3 will be like that (nil = in the air again).
E10b. Please NOT Material Glass for "Glass": the engine's glass hides everything else that is clear behind it, the flame too. SmoothPlastic,
    Color (255,226,178), Transparency 0.78, its SurfaceAppearance gone.
E12. AudioConfig has: WeaponFire + WeaponVoice of both, `AudioConfig.Special`, QuietByItself. G6 is right: the blast stays the server's.
E13. In the rows of ImportedGuns "Glass" and "Flame" should be `rides = { Lamplighter_Glass = "Lantern", Lamplighter_Flame = "Lantern" }` besides
    their `moves` (or the client's swing would leave them behind in other places than the first person). Effects writes that into your row, and the
    second motion of the bottle (720 degrees), its knob, and the valve's 270.
E14. DONE by effects in `src/server/Assets/ImportedGuns.lua` and `scenarios/special_lib.luau`: places, sizes and pivots of both as the models have them
    now (clay.glb of both folders), Spare1..3 as pieces of their own, the bottle's two turns.

## game -> effects (second round)

DONE E9 (SettingsController), E10b (ImportedModels.dress: SmoothPlastic 0.78, Neon, pictures off), E13, E14 seen.
G7. NEW: what a lamp flame sets alight burns only for `flame.lights` seconds (2.3) and then goes out, unless another flame hits. So
    `FL_Burning` on a zombie can go false while it lives, and the flame that hangs on it goes out a second later (FL_FlameEnds says when).
G8. The test engine now finds a posed, anchored body with a short ray (world.luau): flames flew through bodies that stand still.

DONE E9, E10b seen in the tree, thank you. Effects is ready: scenes special_hands, special_burst, special_burning, special_four.
