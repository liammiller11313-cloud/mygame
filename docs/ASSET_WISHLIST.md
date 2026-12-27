# What to build in Studio

The code is ready for every asset on this list. Today each one falls back to a grey box, a stand-in sound, or silence (for map markup, the feature it feeds is silently switched off). Your work replaces the stand-in with no other change; the few items that also need a one-line code change say so. Your place may already have some of these, and the code cannot see your Studio place, so the first section shows how to check before you build anything.

**Tags.** Impact: 5 = every player sees or hears it constantly, 4 = every round, 3 = often, 2 = sometimes, 1 = rare polish. Effort: S = an hour or two, M = about a day, L = several days. "check" = it may already be done, so look first.

**Ground rules for every item**
- Models go in `Assets/<Category>/<Name>` under ReplicatedStorage or ServerStorage. The category folder name is exact. The item name is tried exactly, then again with case, spaces and punctuation ignored, so `Pipe Bomb` matches `PipeBomb` (src/server/Assets/PlaceholderFactory.lua:354-405). A Model, a Tool, or a Folder of several variants all work. A weapon's name may even be a letter off (`Machette`) or another common one (`Sawed-Off Shotgun`): the server gives that model the right name for as long as it runs, and a `[Fading Light]` line says what to rename it to (src/shared/Util/ModelNames.lua, docs/WEAPON_MODELS.md).
- These must match exactly: ammo models and ability models (both in ReplicatedStorage), map model names, and every `FL_` tag and attribute.
- Inside a map, folder and prop names ignore case, spaces, punctuation and one trailing "s". Digits still count (src/shared/Config/MapConfig.lua:218-228, 302-307).
- Weapons, infected rigs, throwables, pickups and enchantment books are cleaned on load: Scripts, Sounds, ProximityPrompts, ClickDetectors, BodyMovers and Cameras inside them are deleted, and meshes, textures and SurfaceAppearance stay (PlaceholderFactory.lua:470-483, 612-623). Ability models (`Assets/Abilities`) and ammo models (`Assets/Ammo`) are used exactly as they are, so keep them free of scripts: a Script left inside a turret would run on the server (src/server/Abilities/Abilities/Turret.lua:240-249). An ability model must be a Model; an ammo model a Model or a single Part.
- Survivor clips (gun holds, launcher, special and melee) must be made for the place's avatar type. That is R15 unless Game Settings > Avatar says R6; check it, or the RIG column of `studio-scripts/CheckAnimations.lua`, before animating.
- Publish every image, sound and animation from the account or group that owns the place. Otherwise it works for you in Studio and fails, or plays nothing, for everyone else.

## How to tell what you already have

1. **The boot banner (server Output).** Its `assets` line is a survey of your folders by exact name, taken before any module loads and after weapon models with a nearly right name have been given the right one (`surveyAssets` in src/server/init.server.lua). The format is `"%s · infected %d/%d kinds (%d rigs) · weapons %d/%d · viewmodels %d/%d"`, so it reads like:
   ```
     assets      PARTIAL — the rest is grey-boxed · infected 9/11 kinds (N rigs) · weapons N/45 · viewmodels N/45
   ```
   The label says `YOUR MODELS` only when every count is full, and `GREY-BOX — nothing under Assets/; every rig, gun and viewmodel is procedural` when nothing matched. It counts infected by kind id only, so your `Metallic Boss` and `Bacteria Monster` folders never count there: 9/11 and `PARTIAL` are normal with everything in place. If `weapons` is lower than `viewmodels`, some guns live only in `Assets/Viewmodels`.
2. **The `[PlaceholderFactory]` lines just above it** are what the game actually ended up with. Trust them over the banner (`ensureAssets` in PlaceholderFactory.lua):
   - `[PlaceholderFactory] weapons N supplied / M grey-boxed · viewmodels N / M · infected N kinds supplied / M grey-boxed · bosses (tall x wide): … · rigs: …`
   - `… weapon(s) are drawn as grey-box stand-ins … (searched: …)` lists the exact names to use.
   - `… carry no Handle part and no Grip attachment …`, or `its longest side` / `ASSUMED` in `which way each supplied weapon points and which side is its top`, means: add `Grip` and `Muzzle`. `then modelRotation …` after either means somebody has already corrected that gun in WeaponConfig.
   - `no grey-box shape for weapon class "LMG"` (or `"Launcher"`, `"Special"`) means a gun with no model at all (`buildGun` in PlaceholderFactory.lua).
   - `still grey-boxed, no model supplied yet: …` lists infected kinds with no rig. `animating from the built-in clips … <Kind> [R6|R15]` tells you which rig build to animate each kind on.
3. **When a map loads (server):** `[LevelService] N flow nodes over X studs, N spawn nodes, N boss zones, N item sections, N panic triggers; survivors start from …` (zeros mean an untagged route; `falling back` means no start pads), `[MapItemService] N spawn point(s) in the live map: …`, `[AmmoCrateService] N crate(s) armed`, `[ExtractionService] this map has no Events/SupplyDrops parts; no extraction this round`, and `[RandomEvents] the map's Events/Lights folder has N part(s) in it and no Light objects …`.
4. **Client console (F9):** `[ImageCheck] …` names a picture that will not draw (often a Decal id). `[SoundCheck] N of M sound id(s) across K cue(s) will not play on this client.` On the server, `[CarryVisualService] animation 75535245272034 is a hold pose with no keyframes in it …` means that hold is empty again, and teammates hold those guns one-armed.
5. **Command-bar scripts:** `studio-scripts/CheckAnimations.lua` (turn on Studio Access to API Services in Game Settings > Security; prints FETCH / LENGTH / RIG per weapon clip, then where a gun points in each: a hold near 0 is level), `studio-scripts/RigDoctor.lua` (OK / FIXED / NEEDS per infected rig), `studio-scripts/WhichClips.lua` (which clip each rig uses). For maps, `studio-scripts/MapAudit.lua` (new, read-only): paste it into the command bar in Edit mode. Per map, it prints every folder, tag, prop, light, pad, glass pane and vote picture the game looks for, and it changes nothing. It asks Roblox who owns each vote picture; set `CHECK_IMAGES = false` at its top to keep it offline.
   For pictures, `studio-scripts/CheckPictures.lua` (read-only, Edit mode as well): it asks Roblox for every picture in the place and prints the ones it refuses, on how many things each is, and the full name of one of them. The numbers in `FIND` at its top are looked for everywhere, in scripts too.
   For red crosses, `studio-scripts/CheckCrosses.lua` (the same way): the ones out of parts, the unions and meshes that may be one, and the pictures a person has to look at.
6. **Test pictures and sounds on a published server with a second account.** An asset owned by the wrong account works for its uploader in Studio and fails for everyone else (docs/ALPHA_02.md:63-67).

## The biggest wins

Ranked by impact, then by effort. Sounds rank high because they play constantly and each one is a quick swap. The model, render, animation and level jobs are numbers 2, 3, 9, 10, 11 and 12.

1. **Done.** ~~**The Common infected's voice.**~~ Four deaths, four groans and three snarls are in. A real death sound for `AudioConfig.Infected.CommonDeath`, plus 4–6 variants for `CommonIdle` and 3–5 for `CommonAttack`.
   - Why: Commons die hundreds of times a round, and every death is the attack snarl slowed down. Impact 5 · effort S · docs/AUDIO_NEEDED.md (Common infected).
2. **An R6 zombie attack swing, 2–3 variants (check first).** Send Claude the ids for `attack` in `ZOMBIE_R6` (src/shared/Config/AnimationConfig.lua:112-128), or write them into `Assets/Infected/Common/<variant>/FL_Animations/attack` with `studio-scripts/AddClips.lua`. Its `CLIPS` template has no `attack` line, so add `attack = <id>,`; set `OVERWRITE = true` to replace a clip a rig already has.
   - Why: a Common with no attack clip has its claw drawn in code. That is a real swing since alpha66 (src/client/Effects/InfectedMotion.lua), so this is worth less than it was. Any attack clip takes its place (`_setSwingPose` in src/server/Infected/InfectedBrain.lua). Some of your rigs may already carry one, because a stock Animate script's `toolslash` counts as an attack, and a config clip only fills a role the rig left empty. Check with `studio-scripts/WhichClips.lua` or the boot line `(N other rig(s) use theirs)`. Impact 2 (5 before alpha66) · M · docs/ARCHITECTURE.md (Infected animation).
3. **The experience icon.** One 512 × 512 square image, uploaded on the Creator Dashboard (not in Studio).
   - Why: it is the first picture every new player sees, before the game draws anything. Skip it if you already made a real one. Impact 5 · M · look: docs/LOOK.md.
4. **Done.** ~~**A body-fall sound.**~~ Three recordings. `AudioConfig.Gore.BodyFall`, 3–4 variants.
   - Why: it plays on nearly every kill, and today it is the dirt bullet-impact pitched down. Impact 4 · S · docs/AUDIO_NEEDED.md (Gore).
5. **Done.** ~~**A real explosion.**~~ `AudioConfig.Explosion` plays a blast and a boom together, for pipe bombs, both RPG-7s and every airstrike shell.
   - Why: every pipe bomb, RPG-7 and Walrus Spec blast is the shotgun sample pitched down about an octave. Impact 4 · S · no doc lists it; spec under Sound below.
6. **Voices for four specials.** `AudioConfig.Infected.TongueIdle`, `TongueGrab`, `TongueDrag`, `TongueBurst`, `BoomerIdle`, `BoomerHeave`, `BoomerBurst`, `HunterPounce`, `HunterClaw`, `SpitterIdle`, `SpitterSpit`.
   - Why: they share three borrowed samples (a creature growl, a monster bellow and the Common's groan) told apart only by pitch, and hearing a special is how players counter it. Impact 4 · S each · `HunterPounce`, `BoomerIdle`, `BoomerHeave` and `SpitterIdle` are in docs/AUDIO_NEEDED.md (Tier 2); the rest are specced under Sound below.
7. **Done.** ~~**The round's three big cues.**~~ The build-up has its own track, the boss card its own braam, and the wave start adds an air-raid siren (`UI.WaveSiren`, trimmed to 7 s) under the roar. `AudioConfig.Music.Buildup`, `AudioConfig.UI.BossArrive`, `AudioConfig.UI.WaveIncoming`.
   - Why: the build-up is the horde track turned down, the boss card is the loot gate slowed down, and wave start is the sound a Common makes when it spots you. Impact 4 · S each · docs/AUDIO_NEEDED.md (MUSIC; UI motion pass).
8. **Done.** ~~**Wally's music box.**~~ His tune loops, and the stand-in chime is off. `AudioConfig.Wally.MusicBox`.
   - Why: it is how the team finds Wally by ear; today a borrowed chime plays every 5 s instead. Impact 4 · S · docs/AUDIO_NEEDED.md (Wally).
9. **Four enchantment books.** `Assets/Enchantments/EMBER`, `FROSTBITE`, `LEECH`, `SAVAGE`. One book recoloured four ways is fine.
   - Why: the first boss killed on each boss wave (5, 8, 11 and 15) drops one. The game builds a real book in code (tooled leather with a raised border, a titled spine, a strap and clasp, brass corners, a glowing sigil, and one mark of its own each: scorched, frozen, fed on by a leech, clawed), so a supplied model is optional. Impact 2 · S · no doc; spec under Weapons below.
10. **Supply-drop and extraction pads on each map (optional since alpha72).** 6–8 named Parts in `Events/SupplyDrops` inside `Zombieville`, `Clinton`, `Crossroads` and `Backrooms`.
    - Why: without them the game looks for open ground itself, on every map but the Backrooms. Your own pads win, stand where you want them, and give the radio a name to say. Impact 2 · S · docs/RANDOM_EVENTS.md.
11. **An R6 zombie sprint.** New ids for `run` in `ZOMBIE_R6` (AnimationConfig.lua:121; today it is the walk id).
    - Why: 75% of Commons sprint, and they play the shamble at 1.3× speed. Impact 4 · M · docs/ARCHITECTURE.md (Infected animation).
12. **Route markup on any map without it (check first).** When a map loads, the server prints `[LevelService] N flow nodes over X studs, …` (src/server/Level/LevelService.lua:1466-1467); zero flow nodes means no route. Crossroads is the one known to have none (LevelService.lua:1104-1107). Run `studio-scripts/TagMap.lua` on just that map (`MAP_FILTER`), then fix by hand. It places `FL_FlowNode` (numbered with `FL_Order`), `FL_SpawnNode`, `FL_ItemSpawn` and `FL_SurvivorSpawn`. Re-running it deletes that map's previous `FL_Nodes` folder, hand fixes included (studio-scripts/TagMap.lua:21-22).
    - Why: with no route the Director spawns the horde by distance alone, so it comes from behind as often as ahead, and items never restock where the team is fighting. Impact 4 · M · docs/MAPS_AND_CRATES.md (Tagging a map).

Close behind (impact 4, effort M or more): night lighting in `Events/Lights`, the Witch and Tank clips, the store thumbnails, and a fifth map.

## Weapons

WeaponConfig has 45 weapons: 39 guns and launchers and 6 melee. Four of them are Brickbattler's Pack Tools that run their own scripts. Your gun models are most likely in already: Alpha 02 counted 34/37 world and 37/37 first-person models, and Alpha 04 added the four Classic Tools and the Tesla Rifle. What is left is the layer around them. World models go in `Assets/Weapons` (ServerStorage or ReplicatedStorage). The code tries the model name, then the weapon id, then the display name (`weaponTemplate` in PlaceholderFactory.lua).

- [ ] **2 · S** `Assets/Enchantments/EMBER`, `FROSTBITE`, `LEECH`, `SAVAGE` (forgiving: `Ember` works, `Ember Book` does not; src/server/Combat/EnchantService.lua, buildBook)
  - One upright book, about 1.6 × 2.1 × 0.45 studs, PrimaryPart at its centre, +Y up (it spins about Y and bobs). Colours: EMBER rgb(240,132,48), FROSTBITE rgb(122,196,226), LEECH rgb(140,196,96), SAVAGE rgb(198,62,62). The built one (src/server/Assets/EnchantBookModel.lua) shows the layout to copy: spine down the -X edge, covers facing -Z and +Z, everything centred on the PrimaryPart so it spins about its own middle, and a sigil per enchantment (EMBER a flame, FROSTBITE a snowflake, LEECH a drop, SAVAGE three claw slashes).
  - Just build the look: the game anchors it, makes it walk-through and bullet-through (the `Debris` collision group, still queryable for the TAKE prompt), and adds a PointLight in the enchantment's colour if your model has no light of its own (src/server/Combat/EnchantService.lua, buildBook). Neon trim helps it read in the dark. No doc.
- [ ] **4 · S · check** Every gun's world model in `Assets/Weapons`, not only in `Assets/Viewmodels`
  - A Viewmodels entry is never used as the world model, so that gun looks right to its holder and is a grey box, or empty hands, to teammates, on item pads and in the shop. Done when the banner's `weapons N/45` equals `viewmodels N/45`. A gun that has a copy in both folders needs the two built the same way round: `studio-scripts/GunFacingProbe.lua` says `DIFFER` for one that is not. Doc: docs/WEAPON_MODELS.md.
- [x] **3 · S** Re-publish Animation `75535245272034`, the third-person shotgun hold (`IDLE_SHOTGUN`, src/shared/Config/AnimationConfig.lua:317)
  - It was once published with no keyframes, so teammates held `Shotgun`, `Tactical Shotty`, `M1014`, `DAO-12`, `Sawn-Off` and `NostalgicPump` one-armed. It has them now: the alpha 61 probe read a shotgun holder's arms in a hold of its own.
- [ ] **3 · S · check** A `Sight` attachment in `Scoped Mk-18`, `M1A EBR` and `MK11 Mod 0`, and a lens reticle if one of them gets a scope
  - These hide the crosshair when aimed (aimFov 45 or less), so their sights are the only aiming mark. Put `Sight` where the eye looks along them, or at the centre of the rear lens, within 2.5 studs of the pivot, and keep the glass mostly clear. The `M24 Sniper` needs none: the game draws what one sees through its scope (`scope` in WeaponConfig).
  - The game puts a `Sight` on the centre of the screen when the gun is aimed. Doc: docs/WEAPON_MODELS.md.
- [ ] **3 · M · check** `Grip` and `Muzzle` attachments in each gun the boot log names
  - That means the ids in the "carry no Handle part and no Grip attachment" line, and any gun the facing line gives `its longest side` or `ASSUMED`. `Grip` goes at the closed palm (rotation 0,0,0 on a model built barrel along −Z, +Y up; otherwise its front down the barrel and its top up); `Muzzle` at the barrel tip. For `Dual Pistol`, one of each inside each half. If that gun has a `modelRotation` line in WeaponConfig, have it deleted in the same change, or the gun will turn the wrong way in both hands and on the hotbar. Doc: docs/WEAPON_MODELS.md.
- [ ] **2 · S · check** Held copies of the loot-room guns: `Assets/Weapons/Flamethrower`, `FlintLock`, `NostalgicPump` (`Tesla Rifle` has been in since Alpha 04)
  - Picking up the map prop deletes it, and the hands then show `Assets/Weapons/<name>`. Flamethrower and FlintLock have no grey box, so a missing copy is empty hands. Duplicate the map prop and add `Grip` and `Muzzle` (the Flamethrower's at the nozzle). Doc: docs/PUZZLE_CLUES.md.
- [ ] **2 · S** `ReplicatedStorage/Assets/Ammo/Magazines/Rocket` (exact name)
  - The RPG-7 holds it in front of the camera for 3.6 s of every reload; the code-built one is a PG-7 of 18 parts, so this is optional. A PG-7 style rocket, about 0.34 × 0.34 × 0.95 studs, long axis on Z, warhead toward −Z. Wrap a MeshPart in a Model to keep its SurfaceAppearance. Doc: docs/AMMO_MODELS.md.
- [ ] **2 · S** Shells: `ReplicatedStorage/Assets/Ammo/Magazines/Round_12ga` and `Flare Shell`, and `ReplicatedStorage/Assets/Ammo/Casings/Flare Shell (spent)` (exact names; the two flare names go in different folders)
  - Round_12ga 0.11 × 0.11 × 0.3, star-crimped. Flare Shell 0.15 × 0.15 × 0.3, orange. The spent case 0.15 × 0.15 × 0.26, blackened. Long axis on Z, base toward +Z. The code-built ones are crimped, printed and coloured this way already. Doc: docs/AMMO_MODELS.md.
- [ ] **2 · M** Third-person launcher clips for `RPG-7` and `RPG-7 Walrus Spec`: four ids for `AnimationConfig.Weapon.Launcher` (AnimationConfig.lua:364-369)
  - R15, arms and upper torso. idle: the tube on the right shoulder. fire: a shoulder jolt under 0.3 s. reload: about 4.0–4.5 s, a rocket pushed into the muzzle. equip: about 0.85 s. Today they borrow the rifle set. No doc.
- [ ] **2 · M** Third-person clips for `Flamethrower`, `Tesla Rifle` and `FlintLock`: ids for `AnimationConfig.Weapon.Special` (AnimationConfig.lua:370-375)
  - R15. idle: a low two-handed hip carry. fire: short and subtle (it restarts on every shot, ten a second on the Flamethrower). equip: about 1.0 s. No reload needed. No doc.
- [ ] **2 · M** Dropped magazines in `ReplicatedStorage/Assets/Ammo/Magazines/` (exact names): `Mag_Pistol`, `Speedloader_357`, `Mag_SMG`, `Mag_STANAG`, `Mag_AK`, `Mag_Marksman`, `Mag_Drum`
  - Height on +Y, feed lips up, in that order: 0.16×0.5×0.09, Ø0.26×0.18, 0.15×0.62×0.1, 0.16×0.76×0.11, 0.17×0.82×0.13 (curved), 0.17×0.66×0.13, Ø0.52×0.16 (flat faces on ±X), every part welded to the PrimaryPart. The code-built ones have their curve, ribs, floor plate and a round on top, so these are optional. Which gun drops which: docs/AMMO_MODELS.md.

- [ ] **3 · S** Effect textures. Each is one line of code today, so send Claude the image ids. Make them white or grey on transparency so the code can tint them, square, 128–256 px, uploaded as Images under the place owner.
  - Blood in the air: `SOFT_TEXTURE` (src/client/Effects/GoreController.lua, and the same smoke in GoreWounds and GoreMeat) is engine smoke, stretched along its flight for the spray and the gouts and left round for the mist. It reads as blood; a droplet sprite would give the spray an edge. Only the flash of the hit is still Roblox's sparkle.
  - Impacts: `SPARK_TEXTURE` and `DUST_TEXTURE` (src/client/Effects/ImpactController.lua).
  - Smoke: the gun's (`buildFlash`, src/client/Weapon/ViewmodelController.lua) and the cloud a dead Tongue leaves (`SMOKE_PICTURE`, src/server/Infected/Specials/Tongue.lua) are engine smoke.
  - Explosions: `SMOKE_TEXTURE` and `SPARK_TEXTURE` (src/server/Combat/ProjectileService.lua).
  - Fire: `FLAME_TEXTURE` and `FLAME_SMOKE_TEXTURE` (src/client/Effects/AbilityEffects.lua).
  - Bile and acid in the air: `SMOKE_TEXTURE` (src/server/Infected/Specials/Spew.lua and src/client/Effects/HazardController.lua) is engine smoke today, so a Boomer's stream is made of soft puffs. The same droplet sprite as for blood, in white, would make both look wet.

**You may already have these.** A missing one is a grey box, or empty hands where noted. Spec for all: a Model or Tool, barrel along −Z, +Y up, with `Grip` and `Muzzle`, built at the size teammates should see. Tables: docs/WEAPON_MODELS.md.
- [ ] Rifles: `M4A1`, `HK416A5`, `Mk 18 CQBR`, `AK-12`, `AKM`, `M16A4`, `HK416D`, `HK417` (you may already have this)
- [ ] SMGs: `(71 Mag) PPSh-41`, `Kriss Vector .45`, `MP7A1`, `UMP-45` (the starting primary), `AKS-74U` (you may already have this)
- [ ] Pistols: `M1911` (the starting and downed sidearm), `M9`, `.357 Magnum`, `Flare Gun`, `Glock 18` (optional: the game has a finished one of its own); and `Dual Pistol`, one Model holding two child Models with a part named `Handle` each (you may already have this)
- [ ] Shotguns: `Shotgun`, `Tactical Shotty`, `M1014`, `DAO-12`, `Sawn-Off` (optional: the game has a finished one of its own) (you may already have this)
- [ ] Marksman rifles: `Scoped Mk-18`, `M1A EBR`, `MK11 Mod 0`, `M24 Sniper` (you may already have this)
- [ ] Melee, blade or head along −Z: `Machete`, `Fire Axe`, `Baseball Bat`, `Pipe`, `Knife` (you may already have this; check the Machete, which studio-scripts/OrganizeMelee.lua still lists as "if you add one")
- [ ] `M249`, `M60E4`, `RPG-7`, `RPG-7 Walrus Spec`. These classes have no grey box, so a missing one is empty hands and an empty shop preview (you may already have this)
- [ ] Brickbattler's Pack Tools in `ReplicatedStorage/Assets/Weapons` only, as Tools, exact names, scripts kept: `ClassicSword`, `ClassicPaintballGun`, `ClassicSlingshot`, `ClassicRocketLauncher`. The banner's `pack` line says `own Tool MISSING` if the paintball gun, slingshot or rocket launcher is not found; the sword is only checked when someone equips it (init.server.lua:900-922) (you may already have this)
- [ ] The other 12 third-person gun clips in AnimationConfig.lua:289-333 (13 ids in all, with the shotgun hold above). Re-publish any that CheckAnimations reports as refused or zero-length (you may already have this)

**Polish**
- [ ] A `Muzzle` at the front of `RPG-7 Walrus Spec`. In the same change, ask Claude to delete its `modelRotation` (`RPG7WalrusSpec` in src/shared/Config/WeaponConfig.lua), or it will point backwards.
- [ ] Belt-fed clips for `M249` and `M60E4`: `AnimationConfig.Weapon.LMG` (AnimationConfig.lua:358-363); reloads of 5.6 s and 6.0 s.
- [ ] A hold and a shot for the submachine guns, made together and held level: `AnimationConfig.Weapon.SMG` (AnimationConfig.lua:386-391). Today they borrow the rifle's two, and keep a reload of their own.
- [ ] A hold, a shot and a reload for `Dual Pistol`: both arms out, a pistol in each hand, both pointing ahead. The pair needs a row of its own in `AnimationConfig.Weapon` with them; today it borrows the one-pistol clips, whose hold clasps the hands together, so on a teammate's screen the two guns cross.
- [ ] Ejected brass in `ReplicatedStorage/Assets/Ammo/Casings/`: `Casing_9mm`, `Casing_45ACP`, `Casing_357`, `Casing_556`, `Casing_762`, `Casing_12ga`. The code-built ones already read well; keep yours to a few parts. Doc: docs/AMMO_MODELS.md.
- [ ] Melee hold and draw clips (R15 idle and equip). Claude adds a `Melee` row to `AnimationConfig.Weapon`; today melee uses Roblox's one-armed hold.
- [x] The Walrus Spec's round: it fires tiny Wallys now, out of whichever model of Wally the game has (yours, if one is in `Assets/Pickups` or `Assets/Throwables`). A model called `Walrus Ammo` is not looked for any more.
- [ ] Optional: a first-person-only model in `ServerStorage/Assets/Viewmodels/<same name>`, or a custom floor look in `ServerStorage/Assets/Pickups/<Slot>_<WeaponId>` (for example `Primary_M4A1`).

## Infected

InfectedConfig has 11 kinds: `Common`, six specials (`Hunter`, `Jockey`, `Charger`, `Tongue`, `Boomer`, `Spitter`) and four bosses (`Witch`, `Tank`, `Metallic`, `BacteriaMonster`). By the Alpha 02 and Alpha 04 notes, every kind already runs on your rig. What is missing is motion: every kind shares one of two stock clip sets.

How clips plug in:
- A clip for every R6 body: send Claude the ids for `ZOMBIE_R6` (src/shared/Config/AnimationConfig.lua:112-128).
- A clip for one kind: `studio-scripts/AddClips.lua` writes it into `Assets/Infected/<Kind>/<rig>/FL_Animations/<role>/`. Set `TARGET` to the folder name exactly (for example `"Metallic Boss"`), fill in `CLIPS`, then set `APPLY = true`. Roles: idle, walk, run, attack, death, jump, fall, climb.
- Make each kind's clips on the rig build its boot line shows (`[R6]` or `[R15]`). The code sets looping and priority itself. Make walks and runs for 16 studs/s at normal speed on the unscaled rig; the code speeds them up to match.

- [ ] **5 · M** R6 attack swing, 2–3 variants: `attack` in `ZOMBIE_R6`, or `Assets/Infected/Common/<variant>/FL_Animations/attack`
  - Arms, torso and head only. Contact at about 0.22 s, 0.6–0.8 s in all. Try an overhead double claw, a lunging grab and a backhand. A `ZOMBIE_R6` entry also reaches every other R6 kind. Doc: docs/ARCHITECTURE.md (Infected animation).
- [ ] **4 · M** R6 sprint, 2–3 variants: `run` in `ZOMBIE_R6` (AnimationConfig.lua:121)
  - An arms-forward, flailing runner, a 0.6–0.8 s seamless loop. Give the Tank its own run (below), or it inherits this one. Doc: docs/ARCHITECTURE.md.
- [ ] **4 · M** Witch: `idle`, `run`, `attack`, optional `death` (AddClips, `TARGET = "Witch"`)
  - idle is the mourning loop: crouched or kneeling, face in hands, shoulders heaving, 3–5 s. Today she stands upright while she cries. run: a lunging, clawed sprint. attack: a two-claw slash, contact at 0.25 s. death: 1.1 s or less. Doc: docs/BOSSES.md.
- [ ] **4 · M** Tank: `run`, `idle`, `attack`, `death` (AddClips, `TARGET = "Tank"`)
  - run is its moving role almost all the time: a heavy, knuckle-dragging lope for 16 studs/s on the unscaled rig (about 5.8 studs tall). idle shows through the swing windup, the rock tear and the EXPOSED window, so make it read as "about to act". attack plays only on barricade smashes. Doc: docs/BOSSES.md (The Tank).
- [ ] **3 · S** An R15 death clip: `death = { id }` under `ZOMBIE_R15` only (AnimationConfig.lua:159-197), or per kind with AddClips
  - Every body ragdolls on the kill frame today: death clips are switched off (`GoreConfig.DeathAnimation`), and no R15 body (the Charger, and any kind the boot line tags `[R15]`) has one. Make a 0.6–1.0 s stagger that ends low, and switch them on; the ragdoll finishes the fall. Never put one id under both R6 and R15. Doc: docs/ARCHITECTURE.md.
- [ ] **3 · M** Hunter: `idle`, `fall` and `jump`, `run`, `attack` (AddClips, `TARGET = "Hunter"`)
  - idle: crouched on all fours, coiled, 2–3 s. It is the 0.55 s pounce warning and also the pinning pose. fall and jump: an arms-forward leap. run: a four-limbed lope. Keep the parts `Head`, `FakeHead` and `Hunch`. No doc.
- [ ] **3 · M** More R6 shambles and idles for crowd variety: extra ids in `walk` and `idle` of `ZOMBIE_R6` (AnimationConfig.lua:119-120)
  - 2–3 walks (1.0–1.4 s cycles) and 1–2 idles (2–4 s). Each body picks one at spawn.
- [ ] **3 · M** More R6 deaths: extra ids in `death` (AnimationConfig.lua:127)
  - 1.1 s or less each, ending low (knees buckle, spin and drop, head snaps back).
- [ ] **3 · M** Charger (R15): `run`, `idle`, `attack`, `death`
  - run: head down, the huge arm out front. It doubles as the pose while it carries a survivor.
- [ ] **3 · M** Tongue: `idle`, `walk`, `attack`
  - idle: leaning back, braced to pull. The tongue leaves the root at (0, 1.2, −0.6), so keep the mouth there, and keep the part named `tongue` (lowercase).
- [ ] **3 · M** Boomer: `walk`, `idle`, `attack`
  - walk: a belly-first waddle. idle: a retching heave; it doubles as the 0.7 s vomit windup.
- [ ] **3 · M** Jockey: `idle`, `run`, `attack`
  - idle: a knees-up crouch, arms forward. It is also its riding pose, 2 studs above the survivor. run: a skittering hop.
- [ ] **2 · S** Metallic rig: in `Assets/Infected/Metallic Boss/Metallic`, rename the parts `Part` and `triangle` to `Mask` or `Hat` if they sit over a real `Head`
  - Shots on them count as torso hits today (docs/ALPHA_02.md:223-226). Doc: docs/BOSSES.md.
- [ ] **2 · M** Spitter: `idle`, `walk`, `run`, `attack`
  - idle: head back, throat swelling. It plays through the 0.6 s spit windup.
- [ ] **2 · M** Metallic: `walk`, `idle`, `attack`, `death` (AddClips, `TARGET = "Metallic Boss"`)
  - walk: a long, heavy mechanical stomp. idle: drill arms raised; it shows through every attack phase. Doc: docs/BOSSES.md.
- [ ] **2 · L** Second variants: another Model next to the first in `Assets/Infected/<Kind>/`. One is picked per spawn.
  - Best value: a second `Tank` (packs of 2–3 can arrive on waves 8 and 11) and a second `Hunter`. Keep every variant of a kind on the same rig build.

**You may already have these.** Rig rules: a Humanoid with an Animator, a part named `HumanoidRootPart` directly under the Model, Motor6D joints, and a part named `Head` (README.md, Zombie models).
- [ ] `Assets/Infected/Common/<any name>`, your Common variants; the folder must be `Common` (`Commons` does not match). A trailing 24–27 in a model's name makes a Riot body and 28–34 a Reinforced one, so give those numbers only to armoured models. Sleeper nests reuse these rigs (you may already have this)
- [ ] `Tank`, built at normal humanoid size (about 5.8 studs); the code scales it 2.35× to 13.6 studs (you may already have this)
- [ ] `Witch`, `Hunter`, `Jockey`, `Tongue`, `Boomer`, `Spitter` (you may already have this)
- [ ] `Charger`. The folder must be named `Charger`. It was the Rusher when the models were made, and a `Rusher` folder is never read; `studio-scripts/OrganizeAssets.lua` now renames it (you may already have this)
- [ ] `Metallic Boss` holding the `Metallic` rig, sized to 17 studs by the code (you may already have this)

**Polish**
- [ ] An R6 climb: `climb` in `ZOMBIE_R6` (AnimationConfig.lua:124), today Roblox's own clip. Seen only on ladders and trusses. AddClips' template has no `climb` line, so add one.
- [ ] Bacteria Monster clips: `walk`, `idle`, `attack`, `death` (AddClips, `TARGET = "Bacteria Monster"`). It appears only in the Backrooms finale and the rare Harbinger finale.
- [x] `Assets/Infected/Bacteria Monster/<rig>`, sized to 12 studs by the code. The owner's own is there, one mesh with bones in it, and it moves by them (`docs/BOSSES.md`): no clips are needed.

## Survivor gear and pickups

Survivors are the players' own avatars (R15 unless Game Settings > Avatar says R6; nothing in the code forces either), and the first-person arms are copied from them, so there is no character or arms model to make. The six map item families are the items' art everywhere: floor, item pads, a survivor's back, the hand and flight. Only the lowest-numbered model of each family (`Medkit 1`, `Molotov 1`, and so on) is copied into hands, onto pads and into flight.

- [ ] **3 · M · check** `ReplicatedStorage/Assets/Abilities/Turret` (exact name, a Model; src/shared/Util/AbilityAssets.lua:31-58)
  - Parts found by exact lowercase name: `base` stands on the floor; `gun` turns (pivot at its swivel, barrel down the pivot's −Z; it yaws freely and pitches ±28°). Inside `gun`, one Attachment per barrel whose name starts with `Muzzle`. Optional `Seat`. About a 2.6-stud footprint, barrel about 3 studs up, no scripts.
  - Without it: a dark slab with an orange block, and no placement preview. One in ServerStorage still deploys, but the placement preview cannot use it. Doc: docs/ABILITY_MODELS.md, docs/TURRETS.md.
- [ ] **2 · S** `ReplicatedStorage/Assets/Pickups/Health_Defibrillator` (forgiving; `Defibrillator` also works)
  - A portable case with two paddles, 1.6–2.0 studs wide, front facing −Z, no scripts. It drops only while a teammate is dead. Today the game builds its own: an orange rescue unit with a lit heart trace and two paddles, worn on the back and held by its handle (src/server/Assets/PickupModels.lua). Yours would replace it on the floor, on the back and in the hands; put a `Grip` attachment on its handle.
- [ ] **2 · S · check** An Attachment named `Grip`, and a PrimaryPart, on `Medkit 1`, `Pain Pills 1`, `Adrenaline Shot 1`, `Molotov 1`, `Pipe Bomb 1` and `Hazardous Waste 1` in each map, and on `Assets/Throwables/Wally`
  - Put `Grip` where the fingers close (bottle neck, injector barrel, kit handle, Wally's base), with the item's forward along −Z and +Y up. Without it the hand grips the middle of the bounding box. Check with Test > Clients and Servers and two players. Doc: docs/WEAPON_MODELS.md (Grip).

- [ ] **4 · S** A label for the pill bottles: one square picture for the part `Paint` inside every `Pain Pills` model
  - Roblox refuses the one the bottles have (`71391765427627`), so they are blank on every map. Upload the new one with the account this game belongs to, and write its **Image** id (not the Decal id) into `PictureConfig.Refused` (src/shared/Config/PictureConfig.lua). The server puts it on every bottle as it starts, before the first map is up; the place itself is not changed, and until the id is there nothing happens.
  - No red cross in it, and no white cross on red. White on green is free for everybody.
  - Any other refused picture goes the same way: its number and its stand-in, one line. Only the maps of a SurfaceAppearance cannot be changed by a script. The Output names one of those, and it has to be changed by hand in Studio.

**You may already have these.**
- [ ] Map items in each map (folder names forgiving): `Medkits/Medkit 1…11`, `Pain Pills/Pain Pills 1…9`, `Adrenaline Shots/Adrenaline Shot 1…7`, `Molotovs/Molotov 1…6`, `Pipe Bombs/Pipe Bomb 1…7`, `Hazardous Wastes/Hazardous Waste 1…7` (you may already have this)
  - A map without `Medkits` has no medkits at all. The medkit is worn on the back at 0.7 scale by its PrimaryPart, its sign on the −Z face (a white cross on green, never a red one). Throwables stay under 2.6 studs with the pivot at the centre of mass; give the pipe bomb its own small red bulb. A map missing a throwable family falls back to `Assets/Throwables/PipeBomb`, `Molotov` or `HazardousWaste`, and then to the one the game builds itself. Number every model. Doc: docs/MAPS_AND_CRATES.md.
- [ ] `Ammo Crate/Ammo Crate 1…6` in each map. Number every crate: a model named plain `Ammo Crate` can be taken for the folder (you may already have this)
- [ ] `ReplicatedStorage/Assets/Throwables/Wally`. You said it works. Lights inside him are deleted on the floor, so make the belly glow with Neon (you may already have this)

**Polish**
- [ ] `ReplicatedStorage/Assets/Abilities/Become Walrus` (exact, with the space): Motor6Ds for the head, flippers and tail, and exactly one looping Animation (about 1 s) inside. A birthday-code ability, so few players see it. Doc: docs/ABILITY_MODELS.md.
- [ ] Airstrike meshes: `JetMeshId`, `JetTextureId`, `BombMeshId`, `BombTextureId` in `AbilityConfig.Definitions.Airstrike.tuning` (src/shared/Config/AbilityConfig.lua:358-361). The catalogue meshes there work. Yours: nose along −Z, drawn at Scale 10 (jet) and 6 (bombs). Doc: docs/ABILITY_MODELS.md.

## Maps and the world

Four maps live in `ServerStorage/Maps`: `Zombieville`, `Clinton`, `Crossroads` and `Backrooms` (exact model names). Nothing here is a grey box. The gaps are markup the code reads, and a map without it silently switches that feature off. Run the map audit (How to tell, step 5) first.

- [ ] **2 · S · optional** `Events/SupplyDrops` in each map: one plain anchored Part per site, 6–8 per map
  - The `Events` folder can sit anywhere in the map; `SupplyDrops` must be inside it (src/server/Events/Support.lua:83-95, 315-328). Every part under `SupplyDrops` is a site, so keep props out. Name each part for its place: the radio says "Drop is down near the <name>" (a pad left as `Part` or `Pad 3` gets only a distance).
  - Leave a clear circle about 28 studs wide (extraction radius 14). Spread them out: the flare picks one 80–320 studs from the team. Drops rest on the part's top, so lay it flush with the ground. The extraction's road flares stand on the floor under the pad and their red circle, 28 studs across, is drawn at that floor's height; a pad left standing proud lifts both onto its top, and the circle then floats past the pad's edges. Doc: docs/RANDOM_EVENTS.md.
- [ ] **4 · M · check** Route tags on any map whose `[LevelService]` line shows zero flow nodes (Crossroads, at least): `studio-scripts/TagMap.lua` (`MAP_FILTER` for one map, `REVERSE_ROUTE = true` if the team starts at the wrong end), then fix by hand. Re-running it replaces the map's `FL_Nodes` folder, hand fixes included.
  - It writes `FL_FlowNode` (number attribute `FL_Order`), `FL_SurvivorSpawn`, `FL_SpawnNode` and `FL_ItemSpawn` into `FL_Nodes` inside each map. Drag spawn nodes out of sightlines. On the Backrooms, delete `FL_Nodes/SurvivorSpawns` so its six SpawnLocations win; use the alpha62 script or later there, because the older one tagged the top of the ceiling.
  - Better item pads than TagMap's: flat Parts tagged `FL_ItemSpawn` on shelves and crate tops, inside each area's own top-level model (each top-level model is one restock section, unless its pads run along more than about 240 studs of the route and there are more than five of them). Put at least two within 160 studs of the survivor spawn, or the game lays four plain ones on the ground there itself. Doc: docs/MAPS_AND_CRATES.md (Restock sections).
- [ ] **4 · M · check** Night lighting in `Events/Lights` in each map: fixtures holding a `PointLight`, `SpotLight` or `SurfaceLight`
  - By wave 10 the map's own fixtures are most of the light. Without this folder the game finds the map's own lamps (EventConfig.Fallback: at least 8 besides the radio mast, or no blackouts; MapAudit says which), so author it only to choose the lamps yourself, and know that lamps inside it can no longer be shot out. Use real Lights, not Neon (only Light.Enabled is switched). Never name a fixture model `Light`, `Lights`, `Events` or `EmergencyLights`. Turn Shadows off on most, for phones. Doc: docs/RANDOM_EVENTS.md.
- [ ] **4 · L** A fifth map: one Model in `ServerStorage/Maps/<NewId>`; Claude adds its MapConfig row
  - Parts, not Terrain; anchor everything. Then: 4+ SpawnLocations, the six item folders, Ammo Crates, TagMap plus hand fixes, rescue closets, the `Events` folders, breakable glass and boards, and a 2.2:1 vote picture. Send Claude the id, display name, blurb and image id. Doc: docs/MAPS_AND_CRATES.md.
- [ ] **2 · S · optional** `Gunsmith Bench` in each map: one Part, where the workbench of Classic and Campaign rounds should stand
  - Without it the game stands the bench against a wall near the start and says where in the Output (`[GunBench]`). The bench goes on the floor under the part and is worked at from the side of the part's front face; leave 12 × 10 studs. The part is taken out of every running copy, so its look does not matter. Doc: docs/MAPS_AND_CRATES.md (The workbench).
- [ ] **3 · S** SpawnLocations on `Crossroads`: 4 or more, anywhere inside the map, each facing the way that survivor should face
  - Crossroads has none and no route, so the team is dropped in a ring near the middle of its items (src/server/Level/LevelService.lua:1103-1110). Confirm with `survivors start from 4 SpawnLocation(s) in the map`. Doc: docs/ALPHA_04.md.
- [ ] **3 · S · check** Windows that shatter: `Glass` or `Ice` material, anchored, CanCollide on, Transparency 0.85 or less, standing up, thinnest side 1.2 studs or less, face 1.5–400 square studs
  - Anything else is silently bulletproof; the audit says why for each pane. One pane per frame. Doc: docs/DESTRUCTION.md.
- [ ] **3 · S** Boss arenas: invisible boxes tagged `FL_BossZone`, 2–3 per map along the route (needs the route tags)
  - Anchored, CanCollide, CanQuery and CanTouch off, Transparency 1. The footprint is the search area (about 80 × 90). Bosses still spawn 45+ studs away and out of sight. Doc: docs/MAPS_AND_CRATES.md.
- [ ] **3 · S** Crescendo triggers: invisible volumes tagged `FL_PanicTrigger` across a doorway or bridge, 0–2 per map
  - The first survivor inside starts a horde, once per round (example size 34 × 14 × 34). Doc: docs/MAPS_AND_CRATES.md.
- [ ] **3 · S** Boarded doors and windows where the horde must come through: put the parts in a folder named `Barricades` in the map (anchored, CanCollide on). A map without that folder has no barricades.
  - Several planks beat one slab; each breaks on its own. MapAudit lists the wooden parts the old material rule would have armed, a good list to pick from. Doc: docs/BARRICADES.md.
- [ ] **3 · M · check** Zombieville generators: `Puzzle/Generator 1` … `Generator 5`, number painted large on two sides, PrimaryPart on the engine block
  - A missing one turns the whole objective off for the round. Doc: docs/ZOMBIEVILLE_GENERATORS.md.
- [ ] **3 · M** Rescue closets, 2–3 per map: a Model tagged `FL_RescueCloset` (tag its door part too)
  - About 8 × 12 × 8 studs with a 7 × 11 door. Put the Model's WorldPivot on the floor just outside the door, facing out: the rescued survivor appears there. A lamp over the door helps. Build one prefab and reuse it. No doc.
- [ ] **3 · M** Destructible crates, pallets and fences: Models tagged `FL_Destructible`, or placed directly in a folder named `Destructibles`
  - Each Model breaks as one unit. Health is volume × 4 (40–1500) unless you set the number attribute `FL_DestructibleHealth`. A unit holding anything protected (pickups, puzzle props, spawns, event folders) never breaks. Doc: docs/DESTRUCTION.md.
- [ ] **2 · S** `Events/EmergencyLights`: 3–8 red or amber fixtures with Light objects over exits
  - They switch on 2.2 s after the mains die. Needs `Events/Lights` first. Doc: docs/RANDOM_EVENTS.md.
- [ ] **2 · S** Roof and shell models named `Roof`, `Wall` or `Ceiling` in Zombieville, Clinton and Crossroads, so nothing spawns on top (the Backrooms already does this)
  - The name can be on any model above the part, except one straight under the map. Doc: docs/MAPS_AND_CRATES.md.
- [ ] **2 · S** Survivable drops: a Part tagged `FL_LedgeCatch` along a chosen lip
  - Top face level with the floor, reaching about 16 studs out. Doc: docs/MAPS_AND_CRATES.md (Ledges you can survive).
- [ ] **2 · S** Loose props for blasts to throw: unanchored bins, chairs and cones, mass 600 or less, not jointed to anything anchored. Doc: docs/DESTRUCTION.md.
- [ ] **2 · S** A per-map Sky: a Sky as a direct child of the map model, six faces of a dusk-to-night horizon (not for the Backrooms). Doc: docs/LOOK.md.

**You may already have these.** Verify only; the round-start `[PuzzleService]` line names any prop it cannot find.
- [ ] Zombieville: `Lootroom` holding `Lootroom Gate`, plus `Tesla Rifle` and `Dollar Stackpile`. Doc: docs/ZOMBIEVILLE_GENERATORS.md (you may already have this)
- [ ] Clinton: `KFC Code Door` with a part named `Door`; clues `Clipboard`, `House Number`, `ID Card`, `Note`; `Flamethrower` and `Dollar Stockpile` (either spelling works: `Dollar Stackpile`, with an "a", pays just the same). Clipboard's PrimaryPart must be the paper and ID Card's the card; Note and House Number need one too, the part their own SurfaceGui is on (studio-scripts/MapAudit.lua names it). Doc: docs/PUZZLE_CLUES.md (you may already have this)
- [ ] Backrooms: `Fuse Box 1` … `Fuse Box 4`, `Clue 1` … `Clue 4`, `Backrooms Lootroom` (holding `Wooden Boards`, `Exit Door 1`, `Exit Door 2`, `Lootroom Teleport`, `Lootroom Exit`), `FlintLock`, `Dollar Stackpile` (you may already have this)
- [ ] Crossroads: `Beacon 1` … `Beacon 4` (PrimaryPart = the fire bowl), `Crossroads Lootroom` with a part named `Gate`, `NostalgicPump`, `Dollar Stackpile`, and `LostTemple` (exact, case-sensitive) (you may already have this)

The map item folders and ammo crates are under Survivor gear; map music under Sound; vote pictures under UI.

## Campaign

The third mode (light the towers, power the radio mast, leave on the helicopter) is on the menu from alpha52. It needs nothing built: the light tower and the helicopter are code-built (src/server/Assets/LightTowerModel.lua, src/shared/Models/HelicopterModel.lua), and a map with no radio mast sends the signal from its last light tower instead. The model contracts (folders, exact names, the named parts and what each one does, and what happens when one is missing) are in docs/CAMPAIGN.md, section 2, beside how a round plays, how to test it in Studio and the playtest checklist; the names below are the ones its code looks for.

- [ ] **3 · M** A `Finale Beacon` (the radio mast) in each map but the Backrooms, whose Campaign ends at an exit door: `Red Beacon Light` models up the mast and a `Power Switch` part at its hut door, both inside it, and optionally a `Helicopter Pad` part (inside the mast's model or not) on open flat ground 30 to 120 studs from its foot. A plain blocky `Power Switch` can be swapped for the game's own breaker cabinet with `studio-scripts/BuildPowerSwitch.lua`, which only lists them until you tell it to swap. Optional `Light Tower Spot` parts place the light towers by hand (one tower per marker, up to five). To replace the built-in models, `Assets/Objectives/Light Tower` and `Assets/Objectives/Helicopter`; `studio-scripts/BuildLightTower.lua` and `studio-scripts/BuildHelicopter.lua` build an editable copy of each. Sounds: docs/AUDIO_NEEDED.md (Campaign). Doc: docs/CAMPAIGN.md.

## Sound and music

Every sound is a row in `src/shared/Config/AudioConfig.lua`, cited here by its key (search the file for it). A Sound placed inside an Assets model is deleted on load, so sounds go in by id.
- To swap one: upload it (or pick one on the Creator Store) under the place owner, add a named entry to the `ID` table, and point the row at it. Or just send Claude the id.
- For variants, change `sound(ID.X, …)` to `varied({ ID.X1, ID.X2, … }, …)`. Music, footsteps, the rain loop and weapon loops take one id only.
- Once a borrowed row has its own sound, reset its pitch band to about 0.95–1.05.
- Use a new id rather than editing a shared one: `ID.ShotgunBlast` alone feeds 11 cues.
- Creator Store search terms for every cue: docs/AUDIO_NEEDED.md (Roblox Creator Store — search terms).

**Main menu**
- [ ] **2 · S** The menu's outside sounds: door, horde, overhead, radio and generator want their own recordings. docs/AUDIO_NEEDED.md, *Menu outside*.

**Infected**
- [x] **5 · S** `AudioConfig.Infected.CommonDeath`, today the attack snarl pitched down
  - 4–6 short, wet death gurgles or exhales with a collapse, 0.4–1.2 s, mono, dry. Doc: docs/AUDIO_NEEDED.md (Common infected).
- [x] **4 · S** Variants for `Infected.CommonIdle` and `Infected.CommonAttack`
  - Idle: 4–6 low groans, 1–3 s. Attack: 3–5 snarls, 0.3–0.8 s, with a hard start. Today one sample each, and the Boomer borrows the groan.
- [ ] **4 · S** Tongue: `Infected.TongueIdle`, `TongueGrab`, `TongueDrag`, `TongueBurst`
  - Idle: a wet, rattling cough, 1–2 s; it carries 420 studs and hearing it is the counter. Grab: a lash and a choke, under 1 s. Drag: strained choking while it reels someone in. Burst: a wet pop and a gas hiss.
- [ ] **4 · S** Boomer: `Infected.BoomerIdle`, `BoomerHeave`, `BoomerBurst`
  - Idle: a bloated, wet gurgle that says "it is walking up to you", 1–2 s. Heave: a retch that says "about to vomit", under 1 s. Burst: a big wet splatter with a gassy tail, 1–1.5 s.
- [ ] **4 · S** Hunter: `Infected.HunterPounce`, `HunterClaw`. Keep `HunterIdle`.
  - Pounce: a launched shriek, under 1 s. Claw: frenzied clawing and screeching while it pins someone, 1–2 s. Doc: docs/AUDIO_NEEDED.md (Tier 2).
- [ ] **4 · S** Spitter: `Infected.SpitterIdle`, `SpitterSpit`
  - Idle: a gurgling, acidic hiss or cackle, 1–2 s. Spit: a hocking wind-up and spit, under 1 s; it marks the dodge window.
- [ ] **3 · S** Charger: `Infected.ChargerIdle` (fast ragged panting) and `ChargerPummel` (heavy slams and grunts). Keep `ChargerCharge`.
- [ ] **3 · S** Witch: `Infected.WitchStartle` (a sharp shriek, about 1 s) and `WitchSummon` (a rising wail into a scream, 2–3 s). Keep `WitchCry`.
- [ ] **3 · S** `Infected.TankStagger`: a strained, winded heave when a Tank whiffs. It means "hit it now".
- [ ] **3 · S** Tank rock landing: a boulder crash with debris, 1–2 s. It needs its own row (today `Impact.Concrete`, src/server/Infected/Specials/Tank.lua:418-421), so send Claude the id.
- [x] **3 · S** Metallic: `Infected.MetallicWind` (drills spinning up, about 1 s; its only charge warning) and `MetallicVent` (a long steam hiss, 1.5–3 s; the damage window). Doc: docs/AUDIO_NEEDED.md (Metallic).
- [ ] **3 · S** More `Infected.CommonAlert` variants: 2–3 crowd choruses turning on you, 1–2 s.
- [ ] **3 · M** Metallic: `Infected.MetallicStep`, `MetallicCharge`. Mechanical, and never mistakable for the Tank.
- [ ] **2 · S** Bacteria Monster: `Infected.BacteriaRoar`, `BacteriaBloom`, `BacteriaDeath`. Everything wet and low.
- [ ] **2 · S** `Infected.JockeyRide`: manic cackling while it steers someone, 1.5–3 s.

**Weapons, gore and breaking**
- [x] **4 · S** Explosion: a new `ID.Explosion` for `SOUND.Explosion` at src/server/Combat/ProjectileService.lua:371 (a one-line change; send Claude the id)
  - A 2–4 s blast: hard transient, low boom, debris tail, mono. 2–3 variants welcome.
- [x] **4 · S** `AudioConfig.Gore.BodyFall`: a limp, boneless flop, 0.4–0.9 s, 3–4 variants. Doc: docs/AUDIO_NEEDED.md (Gore).
- [ ] **3 · S** Gore: `Gore.Gib` (a heavy wet burst, 0.8–1.5 s), `Gore.Dismember` (a wet tearing rip), `Gore.Decapitate` (a clean "shk" and a wet aftermath, unlike the headshot crack).
- [ ] **3 · S** `WeaponReload.MagIn`: a magazine seating with a click, 0.3–0.6 s. Today it is MagOut's sample, so every reload starts and ends on one sound.
- [x] **3 · S** `WeaponFire.UMP45`: a meatier .45 SMG, 3–5 variants under 0.35 s. It is the starting gun, and today it shares one SMG sample with three others.
- [ ] **3 · S** `WeaponFire.FlareGun`: a hollow thump and a flare's sizzle, 0.5–1 s. It also fires the extraction flare.
- [ ] **3 · S** Pipe-bomb beep: a sharp chirp under 0.1 s with no tail, for `SOUND.Beep` at ProjectileService.lua:373 (send Claude the id).
- [ ] **3 · S** `Destruction.Glass` (a window shattering, 1–2 s), and `Barricade.Hit` / `Barricade.Break` (a claw on boards in 2–3 variants, then planks splintering loose). Doc: docs/BARRICADES.md.
- [ ] **3 · M** Gun families, 3–5 variants each (optional): the 12-gauge guns (`Shotgun`, `TacticalShotty`, `M1014`, `DAO12`, `SawnOff`, on new ids), the other SMGs (`PPSh41`, `KrissVector`, `MP7A1`), the AR family (`M4A1`, `HK416A5`, `Mk18CQBR`, `M16A4`, `HK416D`, `M249`) and the AK family (`AKS74U`, `AK12`, `AKM`). Doc: docs/AUDIO_NEEDED.md (Weapon fire).
- [ ] **2 · S** `WeaponFire.RPG7` (a back-blast and a whoosh) and `WeaponFire.FlintLock` (a flint snap, a pan whoosh, a black-powder boom).
- [ ] **2 · S** `Destruction.Wood`, `Stone`, `Metal`, `Soft`: a crate splintering, masonry giving way, sheet metal tearing, a dull thud.
- [ ] **2 · S** The hazardous-waste drum splitting: today a glass bottle (ProjectileService.lua:1897). It needs its own row.
- [ ] **2 · S** Optional: `WeaponFire.NostalgicPump` as the classic Roblox shotgun blast (your own upload), M1911 variants, the 9mm pistols (`M9`, `DualBerettas`, `Glock18`), 7.62 (`HK417`, `M60E4`) and the marksman rifles (`ScopedMk18`, `M1AEBR`, `MK11`).

**Round, events and survivors**
- [x] **4 · S** `AudioConfig.Music.Buildup`: a low, quickening pulse, 20–40 s, seamless, ideally in the Horde track's tempo and key. One id only. Doc: docs/AUDIO_NEEDED.md (MUSIC).
- [x] **4 · S** `AudioConfig.UI.BossArrive`: one low brass-and-sub braam, 1–2 s. Doc: docs/AUDIO_NEEDED.md (UI motion pass).
- [x] **4 · S** `AudioConfig.UI.WaveIncoming`: a wave-start alarm, 1–2 s (a distant air-raid horn, or a deep hit and a far crowd roar).
- [x] **4 · S** `AudioConfig.Wally.MusicBox` (`id = EMPTY`): a tinny music-box tune, 8–15 s, seamless loop. The stand-in chime stops by itself once it is set. Doc: docs/AUDIO_NEEDED.md (Wally).
- [ ] **3 · S** `Event.RainLoop` (empty): a seamless rain bed, 10–30 s, no thunder. Doc: docs/RANDOM_EVENTS.md (Sounds).
- [ ] **3 · S** `Event.Radio`: a squelch and a static burst, 0.5–1.5 s. It plays at every extraction flare.
- [ ] **3 · S** `Survivor.Incap`: a heavy fall, a pained cry and a breath, 1–2 s, not the death scream.
- [x] **3 · S** `UI.TubeStrike` (a dry fluorescent-starter tick under 0.1 s) and `UI.TeammateDown` (two radio pips). Doc: docs/AUDIO_NEEDED.md (UI motion pass).
- [ ] **2 · S** The two UI motion-pass stings that are left: `UI.BossBarCrack`, `InLight`. Specs: docs/AUDIO_NEEDED.md (UI motion pass).
- [ ] **2 · S** `Event.Thunder` (a crack and a long rumble, 2–3 variants), `Survivor.AdrenalineUse` (an injector click and hiss with a gasp; docs/ADRENALINE.md), and `Wally.Hurt` / `Wally.Smashed` (a toy night-light knocked, then breaking).
- [ ] **2 · S** Objective sounds that need their own row: a beacon catching fire (src/server/Level/PuzzleService.lua:3509-3513, today a generator start-up) and Clinton's vault door opening (PuzzleService.lua:2485-2491, today the menu tick).
- [ ] **2 · S** Ambience beds for `Zombieville` and `Clinton`: one Sound as a direct child of each map model in `ServerStorage/Maps`
  - A seamless 1–3 minute bed (wind, sirens, dogs; building hum, HVAC, creaks). The game loops it under the wave music. Doc: docs/MAPS_AND_CRATES.md (A map with its own music).
- [ ] **2 · M · check** Positional ambience: small looped Sounds inside parts of a map (a fluorescent buzz, a car alarm, dripping pipes). They follow AMBIENCE in SETTINGS, so a player can turn them down; keep them quiet all the same.

**You may already have these.** Real recordings; nothing to source.
- [ ] Zombieville generator sounds: check that `Generator.Run` loops without a click when five run at once (you may already have this)
- [ ] The Flamethrower, melee swings and hits, bullet impacts, the reload bank, the infected cues that own their sample (`HunterIdle`, `JockeyIdle`, `ChargerCharge`, `WitchCry`, `TankRoar`, `TankFootstep`), survivor voice and footsteps, the core UI sounds, the round music, the Walrus sounds, the Crossroads and Backrooms map tracks, and the Brickbattler's Pack Tools' own sounds (you may already have this)

**Polish**
- [x] `UI.PullChain`: a bulb pull-chain clack, under 0.3 s.
- [ ] Optional own rows: a breaker clunk for the Backrooms fuse boxes (PuzzleService.lua:3310-3314) and a book thud for the enchant drop (src/server/Combat/EnchantService.lua, dropBook).
- [ ] `WeaponFire.Magnum357` variants.

## UI art and the store page

The game has five image hooks, seven pictures in all (the four map cards count separately), plus an empty film-grain slot, and every one that matters already has an image set. The tape, brackets, vignettes and title are built in code on purpose, and the shop and loadout spin the real 3D weapon models, so no weapon icons are needed. There are no badges, no developer products, and one game pass. The biggest gap is outside the game: the Roblox page. Its text, the words for its pictures and what must never be on an ad are in docs/STORE_PAGE.md.

- [ ] **5 · M · check** The experience icon: Creator Dashboard, this experience (not in Studio). A square 512 × 512 PNG or JPG.
  - It shows at about 100–150 px, so use one subject that reads as a silhouette, with no small text: a bare bulb burning orange (#E2942C to #FFB042) in warm near-black (#0B0A08), with infected hands reaching into its light. If you use a word, only LIGHT, in Special Elite (free on Google Fonts). Never pure #000 or #FFF.
  - Make two and keep the one that gets more clicks. Look: docs/LOOK.md.
- [ ] **4 · M · check** Experience thumbnails: Creator Dashboard, 4–6 images at 1920 × 1080 (16:9)
  - Shoot in Studio with the game's own lighting: four survivors back to back in a pool of light, a map at golden hour beside the same spot at night, a boss, the four maps, Wally glowing in a dark room, the IN THE LIGHT finale beam. 1–4 words each in Oswald capitals; keep faces and words off the edges. Look: docs/LOOK.md. The words for each, and what must not be on one (a red cross, a brand's logo): docs/STORE_PAGE.md.
- [ ] **3 · S · check** The BRICKBATTLER'S PACK image on Roblox: the pass's own page among this experience's passes on the Creator Dashboard (gamePassId 1975538258, src/shared/Config/PassConfig.lua:97)
  - Roblox's own purchase window shows this image, not the in-game art. Upload the same art as `PassConfig.Passes[1].image` (PassConfig.lua:100), 512 × 512, subject centred.

**You may already have these.**
- [x] Map vote pictures, `image` in src/shared/Config/MapConfig.lua: `Zombieville` :159, `Clinton` :165, `Crossroads` :175, `Backrooms` :198. All four are your own uploads; the Backrooms card was replaced with your own (`81534538414243`) in place of an old id that may not have been yours.
  - A replacement or a sharper reshoot: about 1280 × 584 (2.2:1), bright, one landmark in the upper middle and the subject inside the centre 818 × 584 (phones crop the sides), no text. Use the Image id, not the Decal id.
  - [ ] **Zombieville's needs a new one, without the red cross on the army tent.** That cross is the emblem of the Red Cross and may not be in a game or its ads (docs/MAPS_AND_CRATES.md says why). Until then the game lays a small patch in the color of the roof over it. Take the picture in Studio while the tent has no cross, or a white one on dark green: 1280 × 584 or larger in the same shape (2.2:1), the same view if you like it, no red cross anywhere in it. Then put its Image id at `image` of Zombieville in MapConfig.lua. The patch belongs to the old picture's number and is gone by itself.
  - The main menu's NOW SHOWING sheet uses the same four pictures, so nothing new is needed for it. The backdrops below are the vote's alone.
- [x] Map vote backdrops, `backdrop` in src/shared/Config/MapConfig.lua (optional, per map): the full-screen picture behind the vote's cards while that map is in focus, and behind its winner reveal. About 1920 × 1080 (16:9), a wide moody view with the landmark in the upper third (the header sits there and the cards cover the middle), no text. A map without one shows its card picture there instead. All four maps have one, all your own: Zombieville (`78058733807837`), Clinton (`77101509538933`), Crossroads (`104163115479249`) and Backrooms (`94199484442800`).
  - [ ] **Zombieville's needs a new one too**: the same tent is a little right of its middle, with a small red cross on each slope of the roof. 1920 × 1080, no red cross on the tent, its Image id at `backdrop` of Zombieville. Until then two small patches cover them.
- [ ] Mode card pictures, `Pictures` in `UITheme.ModeCard` (src/shared/Config/UITheme.lua): a picture for each mode, over the card's words on a computer and behind them on a tablet or a phone. Empty keeps the drawing, and so does an id that will not load. Three are in, all your own uploads of 26 December: Campaign (`140535780770701`, in place of `118965070373288`), Versus (`93742356640033`) and Every Man (`122728557660128`). **Classic waits for yours.** What a computer's card shows of each was read off photos of the real menu (`left` and `right`): say if one still cuts off what its picture is about.
  - **How to put one in.**
    1. In Studio: **View → Asset Manager → Import**, and pick the picture. Use the account the game belongs to. Roblox looks at every picture before it lets it show, which can take a while.
    2. In Asset Manager open **Images**, right-click the picture and copy its id.
    3. Make sure it is the **Image** id and not the Decal id, which is as long and draws nothing: put a Decal on any part, paste the number into its **Texture** and press Enter. The number that stands there afterwards is the right one. Delete the part again.
    4. Send the number, and which mode it is for. Nobody has to cut the picture.
  - **What makes a good one.** 1920 × 1080 is fine. No words on it and nothing of the screen (no ammo, no clock). On a computer the card is upright and as wide as a thumb on a big screen, so whatever is far from the middle makes everything smaller: best is one thing, or two close together, in **less than half of the width**. An iPad's card shows nearly the whole width and has its words over the left half, from a third of the way down, so what matters most stands right of the middle. Nothing but sky along the top edge: it is drawn out to the top of a computer's card. Dark or bright does not matter, the words have a dark edge. No red cross, no brand (docs/STORE_PAGE.md).
  - **Which lines take the numbers**, in `Pictures`: `Campaign`, `Classic`, `Versus` and `EveryMan`, each with `image = "rbxassetid://NUMBER"`. `shape` is the picture's width over its height, `16 / 9` for all four. `left` and `right` say what of its width a computer's card shows, as shares from its left edge: `0.28` and `0.72` for the middle, closer together for a bigger picture. `x` and `y` are the spot in the middle of a tablet's or a phone's card, or as near as the picture's edge lets it; `0.5` and `0.5` do for nearly every picture.
- [ ] Main-menu photo, `UITheme.Backdrop.Image` (src/shared/Config/UITheme.lua:306). Only to replace it: one clean, ungraded photo of a bare bulb in the dark, 1920 × 1080 or larger, bulb in the upper middle; the code tints and darkens it. Doc: docs/LOOK.md (you may already have this)
- [ ] Splash logo `IMAGE` (src/client/UI/SplashController.lua:47): square, a 1024 × 1024 light mark on transparency with about 8% padding. Splash chime `CHIME` (:51): 1–2 s with a sharp start; it is hard-coded, not in AudioConfig (you may already have this)
- [ ] Pack art in the shop, `PassConfig.Passes[1].image` (PassConfig.lua:100): 512 × 512, no words or price (you may already have this)

**Polish**
- [ ] Claw marks for the menu's sheet (optional; the frame-built ones ship): a 512 × 384 PNG on transparency, three tapered gouges raking from upper right to lower left at about 32° from horizontal, the middle one longest (about 440 px, the others about 380 and 330), 10–16 px at their widest. Grooves near-black #0B0A08 shading to #843A2A along the lower third, with a torn-paper lip, #847D72 and 2–3 px wide, along each upper-left edge. An 8 px clear margin; no glow, shadow or splatter. Send the Image id, not the Decal id.
- [ ] A QUARANTINE stamp for the vote's dossier slip (optional; the typed one ships): a 512 × 128 PNG, white on transparency so the code can tint it, the word in a condensed stencil or typewriter face inside a 6 px box, with real rubber-stamp wear. Send the Image id.
- [ ] Film grain, `UITheme.Dread.HazeImage` (UITheme.lua:752, empty today): a seamless 128 × 128 PNG of black single-pixel specks with random transparency on a transparent background. The code tiles it untinted at 95.5% transparency over every screen (src/client/UI/Dread.lua:165-176). Send Claude the Image id. Doc: docs/LOOK.md.

## Ideas beyond what the code hooks today

Each of these needs a small code hook as well as the art.

1. **Survivor state animations (R15):** a downed loop, a reviving kneel, a get-up, a ledge hang and pull-up, a pinned pose per special, and short use clips (medkit, pills, defib, throw). Today a downed, hanging or pinned teammate stands upright; the code would play them from `SurvivorService:_setState` and `_beginInteract` (SurvivorService.lua:730, 2619).
2. **Third-person melee swings and a throw:** 2–3 R15 swings, a shove and an overhand throw. Today teammates see nothing when you swing or throw (no Melee row in AnimationConfig.Weapon, and MeleeService never starts a clip).
3. **Signature moves for the specials and bosses:** the Hunter's pounce, the Jockey's ride, the Charger's carry, the Boomer's vomit, the Spitter's spit, the Witch's startle, the Tank's swing and rock tear, the Metallic's drill wind-up. `InfectedAnimator:playOnce` already exists. A rock mesh about 5.5 studs across could replace the Tank's code-built one, a torn chunk of road in 48 pieces (asphalt with a scrap of yellow line, slabs of concrete, clods of earth, rebar and the end of a pipe: `Assets/TankRockModel`), so it is polish now, not a fix. A mesh would hang on the same unseen 4.33-stud core as dressing, so the throw and the blast stay as they are.
4. **Gun effect art beyond the particle textures:** 3–4 muzzle-flash frames, bullet-hole decals per surface, an explosion flipbook with a scorch decal, and an electric-arc Beam texture for the Tesla Rifle. The muzzle flash is a small glowing middle and a few beams (`src/client/Effects/MuzzleFlash.lua`, the Tesla Rifle's arcs as well) and a bullet hole is four small Parts (`spawnHole` in src/client/Effects/ImpactController.lua), so these need a hook as well as the art.
5. **Gore meshes:** 6–10 small gib meshes and a stump cap, if anything. Splats, pools, wounds, cut ends and meat are pressed ovals laid by the code (src/client/Effects/GoreShapes.lua), which need no picture, take the light like something wet and fit a stair or a corner, so splat and pool decals are not needed. The droplet sprite is already a hook (Weapons, Effect textures).
6. **Icons and badges:** 6 ability icons, and 512 × 512 badge icons for milestones the profile already tracks (escaping each of the four campaigns, first victory, 250 revives, 10 bosses). The hotbar draws the items' own models and the phone buttons draw their own signs, so neither needs images. The code that awards a badge is there: once one exists on the Creator Dashboard, its id goes into the title's `badgeId` in RecordConfig.Titles.
7. **Finale and objective props:** a burning flare where the Flare Gun's shot lands, and a lamp and exhaust on each generator. (The supply drop has its crate and parachute, the Crossroads beacons have their fire and the defibrillator shows on whoever carries it: the game builds all three.)
8. **Sounds with no hook yet:** the Metallic and the Bacteria Monster play the Tank's theme and could each have their own, per-surface footsteps, a molotov fire crackle, the airstrike jet and incoming shells, a defib charge and zap, shield, cryo, heal and turret sounds, and a second survivor voice set.
