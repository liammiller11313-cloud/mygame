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
