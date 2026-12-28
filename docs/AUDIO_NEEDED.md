# Sound & Music Brief — Fading Light

**Most of this bank is filled in now.** 156 named ids in
`src/shared/Config/AudioConfig.lua` are real, and many cues are stand-ins wearing
another cue's sample. This document is the list of what is still wanted, not a brief for
an empty bank.

**The list of 23 December (alpha70).** Found by the owner, each for the cue it is on:

| Recording | Cue | How much of it plays |
|---|---|---|
| mag out, mag in, bolt pull | every magazine gun's reload | up to 1.2 s each |
| 45 pistol | M1911A1 | 1.5 s |
| 12 gauge | the Pump Shotgun, the Tactical Shotgun, the Nostalgic Pump | 1 s; the game plays the pump itself, after the shot |
| smg fire | MP7A1, Kriss Vector, PPSh-41 | 0.9 s for each bullet, the shot and its tail |
| machine gun | M249, M60E4 | 0.9 s for each bullet, the shot and its tail |
| beast roar | the Charger's charge | 3 s |
| beast wounded roar | the Tank, when its swing hits nobody | 1.8 s |
| ground slam | the Metallic's pound (low) | 2.4 s |
| creature shriek | the Hunter's leap | 1.8 s |
| snake hiss | the Spitter, walking (low) and spitting (high) | 1.5 s and 1 s |
| monster cough | the Tongue | 1.6 s |
| monster gurgle, retch | the Boomer, walking and vomiting | 2.2 s and 1.8 s |
| drill spin up, steam release | the Metallic, before a charge and overheated | 1.6 s and 2.4 s |
| helicopter loop | the escape | all of it, looped |
| rain loop | the rain | all of it, looped |

**And three of 24 December (alpha72), for the owner's own Bacteria Monster:**

| Recording | Cue | How much of it plays |
|---|---|---|
| screech | his voice: when he comes, and every 9 to 15 s | 5 s |
| jump-scare | one player alone, who turns round and has him in front of them (`Effects/BossScare`) | 4 s |
| kill | his claws put somebody on the floor, or finish them there | 5 s |

**And twelve of 25 December (alpha77):**

| Recording | Cue | How much of it plays |
|---|---|---|
| rpg fire | the RPG-7's launch. The Walrus Spec keeps its walrus, and the Classic Rocket Launcher what it had | 1.8 s, so that a blast in the recording is not a second one |
| flare gun | the Flare Gun, and the flare the helicopter comes for | 2 s |
| suppressed shot | every gun with a suppressor on it (`AudioConfig.Suppressed`), highest and softest for a submachine gun, then a pistol, a rifle, a machine gun, and lowest for a marksman's | 0.3 s for each bullet; 0.4 s a pistol, 0.6 s a marksman's |
| sniper rifle shot | the M24 | 2.2 s |
| car crash | the film before a Campaign round, the patrol car (`AudioConfig.Film.Crash`) | 2.8 s, from its very beginning |
| window banging | the film, his hands on the window: once at full, then twice more, at half and at a third (`Film.Window`) | 1 s each |
| door pounding | the film, three hits on the front door (`Film.Door`) | 0.3 s for each hit |
| police siren | the film, coming nearer until the crash, which ends it (`Film.Siren`) | all of it, looped |
| rock crack | the Metallic, 0.7 s before it pounds the ground (`MetallicPoundWind`) | 1 s, from its very beginning |
| mechanical roar | the Metallic's roar (`MetallicRoar`) | 4 s |
| spray paint | the gunsmith, a can going along the gun (`UI.SprayPaint`); softer for the next ones when somebody goes through them | 1.2 s |
| wrench | the gunsmith, a part that is screwed on (`UI.Wrench`), and a little lower for one that comes off (`UI.WrenchOff`) | 0.75 s and 0.6 s |

**And eight of 26 December (alpha79), for moments that still had another cue's sample:**

| Recording | Cue | How much of it plays |
|---|---|---|
| car horn | a car's alarm, every 0.9 s for 25 s (`Event.CarHorn`) | 0.55 s: a honk is over as the car's lamps go out |
| thunder clap | a thunderstorm, half a second to a few seconds after the flash (`Event.Thunder`) | 7 s |
| body slide | everybody's slide, from its beginning each time (`Footstep.Slide`) | as long as the slide goes, looped |
| breaker switch | a light tower's lamps coming on, and the Backrooms' exit (`Campaign.TowerLit`); smaller and higher as the loot room behind VOLT gets its light (`LootRoom.Breaker`) | 2 s and 1.2 s |
| metal clang | a boss about to knock out a lit tower (`Campaign.TowerThreat`) | 1.4 s |
| electric spark | the current closing in a light tower's fuse (`Campaign.FuseSpark`); quiet and higher from the coil in the loot room (`LootRoom.CoilSpark`) | 0.9 s and 0.7 s |
| monster grunt | the Tank's arms going up, 0.4 s before the blow (`Infected.TankSwing`) | 1 s, from 0.5 s in: the recording is quiet for its first 0.52 s (`startsAt`) |
| syringe injection | an adrenaline shot (`Survivor.AdrenalineUse`) | 1.5 s |

Three things to listen for in all of these, because nobody here has heard them:

- **A quiet beginning.** The rock crack and the monster grunt are warnings, the crash, the bang and the pounding go with a
  picture, and of the car horn only the first half second is heard: each has to start with its hit. One that has half a second of something before it is late.
- **The door.** 0.3 s of it is one hit even out of a fast row of them. If the recording is a single hit with
  a tail, the 0.3 in `AudioConfig.Film.Door` can be 0.6.
- **How loud.** Each volume is the first number after the id, in the cue's own row.

`studio-scripts/CheckStarts.lua` measures the first of these for every warning in the game: how far into its recording it is loud, how
long that is after its beginning is played, and when the blow lands. A row that is late gets a start (`startsAt` in `AudioConfig`).

Nobody has measured any of these outside Studio. `studio-scripts/CheckSounds.lua` does: which of them
this place may play, how long each is, and then it plays them. **A gun's recording has to be
one shot,** and `smg fire` and `machine gun` are: every bullet plays one, with its tail
(`AUTO_SHOT` in `AudioConfig`, 0.9 s). One that is a burst would have to be cut to its first
shot there, at about a third of a second.

(`NEW = true` at its top is only the thirty-four of 25 and 26 December: these twenty, and the fourteen of the interface and the
gunsmith, which are further down.)

Every one of these cues keeps the sound it had before (`standIn` on its row). If Roblox
refuses a new recording, the old one plays instead, and `[SoundCheck]` or `[AudioService]`
says which.

**Filled from your own uploads:** the Common infected's death (four), idle groan
(four) and attack snarl (three); the Spitter's death; the body fall (three); the
explosion (`AudioConfig.Explosion`: a blast and a boom played together, for pipe
bombs, both RPG-7s and the airstrike); the UMP-45 (three); an air-raid siren at
wave start (`UI.WaveSiren`, the first 7 s of a long recording, under the roar);
the boss arrival braam; the build-up track; and Wally's music box. Rows marked
**filled** below are those.

An empty row is silent on purpose and warns once at startup, then stays quiet.

> **A silent cue does not prove the row is empty.** Audio is licensed per place:
> an id that is moderated, private, or uploaded under an account that does not
> own this place fails **per player** — it plays perfectly in Studio for whoever
> uploaded it and is silent for everyone else, and the game's own code cannot
> see the difference. If a cue is missing in a real server and its row is
> populated, that is the first thing to check.

Volumes, pitch ranges, rolloff distances and voice priorities are **already
tuned** in that file. You only supply ids.

> **The single most important thing in this document:** get 3–5 variations of
> anything you hear more than once a second (gunshots, flesh impacts, common
> infected vocals). The engine pitch-shifts them automatically. One unvaried
> gunshot at 900rpm turns an SMG into a buzzsaw, and one unvaried zombie groan
> turns a horde of 46 into an obvious copy-paste.

---

## TIER 1 — the game feels broken without these

### Weapon fire
By an enormous margin the sound you hear most. Each of your guns gets its own.

| Gun | What it should sound like |
|---|---|
| **M1911A1** | **Filled.** Dry, sharp, slappy .45 crack. Short tail. It's the fallback gun — it should sound *adequate*, not powerful. |
| **.357 Magnum** | Enormous. Slow. Room-filling with a long concrete tail. Firing it indoors should feel like a mistake you made. |
| **Shotgun** | **Filled** (the three pump guns; the M1014 and the DAO-12 still share the old blast). Two layers: a deep chest-hitting boom, then the mechanical *chk-CHK* of the pump as its own separate sound. The pump is half of why shotguns feel good. |
| **PPSh-41** | **Filled** (one recording for this, the Vector and the MP7, pitched apart). Frantic, tinny, high-cyclic. A sewing machine. 71 rounds of it. |
| **Kriss Vector** | **Filled**, see the PPSh. Very fast, flat, almost no low end. Reads as a blur rather than individual shots. |
| **MP7A1** | **Filled**, see the PPSh. Light, papery, high-pitched. Small caliber energy. |
| **UMP-45** | **Filled** (three recordings, one shared with the other SMGs). Slower, meatier, thumpier than the other SMGs. You should hear the .45. |
| **RPG-7**, **Flare Gun**, **M24** | **Filled.** The MK11, the M1A EBR and the Scoped Mk-18 still share one sniper's shot. |
| **with a suppressor** | **Filled** (one recording for all of them, pitched by the kind of gun). A dry clap and the action, nothing that rings. |
| **AKS-74U** | Sharp bark with a distinctive metallic ring. Louder than it should be for its size. |
| **AKM** | Deep, heavy, throaty. The most *aggressive* sounding gun in the set. |
| **AK-12** | Tighter, cleaner, more modern than the AKM. Same family, less snarl. |
| **M4A1** | The reference AR sound: balanced crack, moderate tail. |
| **HK416A5** | Slightly higher and snappier than the M4. |
| **Mk 18 CQBR** | Short barrel = louder, blastier, more concussive. |
| **Scoped Mk-18** | Same body as the Mk 18, but with more air around it. |
| **M1A EBR** | Big, authoritative, single-shot 7.62. Long tail that carries across the map. |
| **Machete** | Not a gunshot — a fast air *whoosh*. |
| **Tesla Rifle** | ~~Wanted~~ **— filled in, and it is the only weapon in the game with a voice of its own.** Six cues rather than one: the arc, the charge that leads it, the recharge that replaces a magazine change, an idle hum under the trigger, a fizzle instead of a dry click, and a power-on when you pick it up. See `AudioConfig.WeaponVoice` and the note below. |

Also needed: **dry fire** (a hollow click — the player has to *feel* empty before
they read the number), **mag out / mag in / bolt release**, **shell insert** for
the shotgun, and **pump**.

### Flesh impact — the confirmation you connected
Only two sounds, and they carry an enormous amount of weight:

- **Flesh** — a wet, heavy thud. Close-mic'd, no reverb.
- **Bone** — a sharper, higher crack. **This is the headshot sound.** If flesh and
  bone sound the same, the headshot multiplier has no audible existence and
  aiming stops feeling like it matters.

### Gore
- **Dismember** — a wet tearing rip. Fabric and meat.
- **Gib** — a burst. Heavier, lower, with debris scatter in the tail.
- **Decapitate** — a clean sharp *shk* plus a wet aftermath.
- **Body fall** — **filled** (three). A limp, boneless flop. No impact "thud" — bodies aren't rocks.

---

## TIER 2 — the early-warning system

In Left 4 Dead these are not flavour. A player who knows the Hunter growl
survives; one who doesn't, doesn't. **Treat these as gameplay, not decoration.**
Each needs to be identifiable in under half a second through a firefight.

| Sound | Character |
|---|---|
| **Hunter idle** | A low, tightening growl that builds. The sound of something *deciding*. This is your only warning before it leaps. |
| **Hunter pounce** | **Filled.** A shriek, launched. Doppler-ish. |
| **Jockey idle** | High, unhinged giggling. Genuinely unpleasant. It should make players turn around. |
| **Jockey ride** | Cackling laughter that continues while it's steering someone — that's how teammates locate the victim. |
| **Charger idle** | Fast, ragged, panting breath. Something moving quickly toward you. |
| **Charger charge** | **Filled.** A bellow as it commits. **This is the dodge cue** — it needs a hard, unmistakable transient at the front. |
| **Boomer gurgle** (`BoomerIdle`) | **Filled.** Something wet and bloated, sloshing as it walks. Heard every 4 s while it closes in, so it must not tire the ear. |
| **Boomer heave** (`BoomerHeave`) | **Filled.** A retch. It starts the vomit and plays again as that lands, so nobody may mistake it for the gurgle. |
| **Spitter hiss** (`SpitterIdle`, `SpitterSpit`) | **Filled.** A hiss, nothing like a growl. Heard every 4 s while it walks up or backs off to reload, and as it rears up to spit. |
| **Adrenaline shot** | **Filled.** The injector itself: a hard click and a hiss. It carries further than the pill bottle on purpose, because a teammate hearing it has learned that somebody is about to run at something. |
| **Slide** (`Footstep.Slide`) | **Filled.** About a second of cloth and boot scraping along concrete, with a hard start and a soft end, one that loops without a seam for a long ramp. It is heard by everybody near, and most often by the player doing it, so it must not be harsh. |
| **Witch cry** | Distant, quiet sobbing. Audible from very far away, and genuinely unsettling. This one should make players *slow down*. |
| **Witch summon** | A rising wail that resolves into a scream — the moment she calls the horde. Everyone in the round should know what just happened. |
| **Witch startle** | A shriek, then silence. |
| **Tank roar** | The set-piece announcement. Huge, guttural, longer than you think it needs to be. |
| **Tank footstep** | Heavy, low, ground-shaking. Loops while it runs. Should be audible through walls. |
| **Tank swing** (`TankSwing`) | **Filled.** One short grunt of effort with a hard front. The blow lands 0.4 s after it starts, so all of the warning is in the first tenth. The recording that is there now has half a second of nothing before it, and is played from 0.5 s in. |

### Metallic — two of the seven are placeholders today
Roar, wind, pound wind, vent and slam have recordings of their own. The other `Metallic*` cues in
`AudioConfig.Infected`, the charge and the step, are existing samples re-pitched: they work, they
are distinguishable, and neither of them is right.

| Cue | What it should be |
|---|---|
| **Metallic roar** | **Filled.** Not a throat. Something enormous and mechanical announcing itself — a horn, a klaxon, metal under load. It must not be mistakable for a Tank at any distance. |
| **Metallic wind** | **Filled.** **The charge tell.** Drills spinning up: a rising whine with a hard start. A player who hears this has about a second to leave the lane. |
| **Metallic pound wind** (`MetallicPoundWind`) | **Filled.** **The other tell.** The floor cracking under it, 0.7 s before the pound. Stone, where the charge's is metal: one means step out of its lane and the other means get away from its feet. |
| **Metallic vent** | **Filled.** **The window.** Pressure escaping — a long steam hiss with a metallic edge. This is "shoot it now" and it needs to cut through a firefight. |
| **Metallic charge** | The commit. Engine and drills at full speed, sustained, getting louder as it closes. |
| **Metallic slam** | **Filled.** Both drills into the ground. Concrete, not flesh. Should feel like it moved the floor. |
| **Metallic step** | Slower and heavier than the Tank's, with servo and metal in it. This is how you hear one coming through a wall. |

### Common infected
`Idle`, `Alert`, `Attack`, `Death` — **get many variants of each.** Idle (four),
Attack (three) and Death (four) are **filled**; Alert is still one recording. These play
forty times a minute. Idle should be a low background murmur of groaning; Alert is
the moment a crowd notices you and turns, and it should be a genuine *chorus*, not
one voice.

---

## TIER 3 — polish

**Surface impacts:** Concrete, Metal, Wood, Glass, Water, Dirt. Material variety is
most of what makes a firefight feel like it's happening in a *place* rather than in
a shooting gallery.

**Breaking:** `AudioConfig.Destruction` — Glass, Wood, Stone, Metal, Soft. A window
shattering, a crate splintering, masonry giving way, a sheet of metal tearing, and a
dull thud for everything else. Today all five are the impact samples above played
louder and lower; a real **glass shatter** is the one worth finding first, because a
window going is the break a team should hear over a firefight.

**Nailing boards up** (`AudioConfig.Boards`, Classic). All four are put together out of the impacts on wood and metal for now:

| Row | What it should be |
|---|---|
| `Hammer`, `Nail` | a hammer on a nail in wood: one blow, dry, 0.2 to 0.3 s, three takes |
| `Saw` | one stroke of a hand saw, about 0.4 s |
| `Down` | planks let go of, about 0.6 s |

**Survivor:** Hurt grunts, incap (a heavy fall plus pained breathing), death,
revived (a gasp — relief), medkit use, pills, **looped labored breathing** that
fades in below the hurt threshold, footsteps.

**Using a medkit** (`AudioConfig.Survivor`), heard while the hands do it. Two
stand-ins today, both quiet, because somebody who is healing is listening for footsteps:

| Row | Today | What it should be |
|---|---|---|
| `KitOpen` | a panel's switch | a plastic case being opened: two latches and the lid, about 0.4 s |
| `BandageTurn` | the bandage sound, short and quick | one pull of gauze off a roll, about 0.4 s, dry and soft; three or four of them, it plays four times in two seconds |
| `HealSelf` | the bandage | the end pressed down and smoothed, about 0.8 s: it plays as the heal is done, for everybody near |
| `PillsUse` | a pill bottle | two shakes and a swallow, 0.6 s, to go with the hand |
| `AdrenalineUse` | **filled**: syringe injection | a click and a short hiss, then the breath, 0.6 s |

**UI:** Pickup, prompt appear, objective change, **wave cleared** (a short release
sting — this is the reward for surviving 90 seconds of pressure, make it land),
hitmarker tick, and a **distinct headshot hitmarker tick**. Those two little ticks
are a surprisingly large share of why shooting feels good.

**Wally the Night-Light:** `AudioConfig.Wally.MusicBox` — a short, tinny
music-box tune that **loops cleanly** (8–15 s). It plays from Wally wherever he
is, on the floor or in a survivor's hands, and it is how a team finds him by ear,
so it should be quiet but unmistakable at 30–60 studs. **Filled**, so the
stand-in chime (`AudioConfig.Wally.Chime`) no longer plays; clear the id and it
comes back.

---

## UI motion pass — two stand-ins left (the other eleven are filled)

The interface learned to move (see `docs/UI_MOTION.md`), and its new moments have
cues. Eleven of them have recordings of their own now, ten of those the owner's of
25 December 2026. **BossBarCrack** and **InLight** still **borrow a sample the bank
already has**, pitched onto a band no other cue on that sample uses. They all live
in `AudioConfig.UI`, under "THE MOTION PASS".

Each filled row keeps its old stand-in behind it (`instead`), for a place that
Roblox refuses the recording, and is cut short (`trimmed`): most of these fire
several times a second (a strike ticks three times in 0.18 s, a rolling number up
to twelve times a second), and a tail turns them into a smear. If the first tick of
a recording comes later than the cut, nothing is heard: then the number to change
is the first of the two in `trimmed`. `studio-scripts/CheckSounds.lua` says how long
each of them is.

| Cue | Plays when | What it is today | What it should be |
|---|---|---|---|
| **BossArrive** — **filled** | A boss's name card lands | Its own braam now (it was the gate opening, pitched far down) | A low **braam**: one deep, dark brass-and-sub hit with a short tail. Today it is a gate sample slowed to 0.55 and sounds exactly like that. Must never resemble the boss-kill sting. |
| **TubeStrike** — **filled** | Anything switching on: the wave pips, the boss bar, LIGHT on the title and in the finale, the finale's row of pips re-striking (climbing its band as it runs), the results light, the winning map | Fluorescent light, its first 0.28 s | A **fluorescent tube's starter tick** — the dry electrical tick of a tube trying to catch. Under 0.1 s, no ring. |
| **Stamp** — **filled** | CLEARED, NO ONE DOWN, the results badges, LEVEL, YOURS in the shop, a boss card's ×2, and LIGHT TOWER n LIT on the Campaign card | Rubber stamp | A **rubber stamp** hitting paper on a desk: a soft, flat thud. |
| **Slam** — **filled** | The results outcome word, FADING on the title, the lobby reaching zero | Paper slam | A **poster slammed** flat onto a wall or a table: big, flat, papery. No metal, no reverb. |
| **CountTick** — **filled** | The payout, XP and the cleared tally rolling up | Counter tick, its first 0.14 s (climbing as it counts) | A **soft counter tick** — a tally counter's wheel. Tiny; it is heard up to twelve times a second. |
| **ClockTick** — **filled** | The lobby clock, ten down to four | Clock tick | A **clock tick**: a wall clock's escapement, dry. |
| **ClockTickFinal** — **filled** | Three, two, one | Clock tock | The **same clock, heavier** — a deeper tock with more body, so the last three are felt. |
| **LevelUp** — **filled** | The LEVEL stamp on the award card | Level up | A **short level-up chime**, half a second to a second. Warm and bright, never arcade or casino. |
| **BossBarCrack** | The boss bar crossing 75 %, 50 % and 25 % | A metal impact, pitched down | A **metal crack** — a plate splitting, short. |
| **TeammateDown** — **filled** | A teammate goes down or is left hanging from a ledge (not for a pin, unless it ends in a down); at most once every 1.5 s. Also LIGHT TOWER n LOST on the Campaign card | Radio beep, at most 0.9 s | **Two radio pips** — a short two-tone squelch alert. |
| **Saved** — **filled** | The SAVED stamp after a rescue: a revive, a defib, or a kill that frees a pinned teammate; and RADIO MAST LIVE (or SIGNAL SENT) on the Campaign card | Soft chime | A **warm, low chime**: relief rather than victory. |
| **InLight** | Stepping into the extraction light, or into a light tower's ring in Campaign | The generator's solved chime, pitched up | A bright **relay chime** — a relay closing with a clean ping, the sound of lights coming on. |
| **PullChain** — **filled** | Releasing PLAY on the title screen, and the lamp over the shop and over the gunsmith's bench | Lamp switch | A **pull-chain clack** — the chain on a bare bulb's switch. |

Two more, just above that block, have recordings of their own as well: a teammate
pinging something, and a line off their message wheel. Both are heard over a fight and
several times a minute, so they must be short, and unlike each other.

| Cue | Plays when | What it is today | What it should be |
|---|---|---|---|
| **Ping** — **filled** | A teammate marks something, and when you do | Ping | A **single soft radio blip**, a quarter of a second at most. |
| **Callout** — **filled** | A teammate says a line off the wheel, and when you do (and half as loud what they say by themselves) | Walkie-talkie click | A **radio key clicking open**: a dry click and a breath of static. |

Creator Store terms that tend to find these: `fluorescent flicker`, `light
switch`, `pull chain`, `rubber stamp`, `paper slam`, `clock tick`, `counter
click`, `radio beep`, `metal crack`, `braam`, `trailer hit`, `level up chime`.

---

## Menu outside — nine stand-ins

What the safe room hears through its walls while the menu sits idle
(`AudioConfig.MenuOutside`; UI/MenuOutside plays them, UI/MenuCinema captions
them): one far-off sound about once a minute, and the generator once a session,
just before the lights come on. Each borrows a sample the bank already has, on a
pitch band clear of the cues it borrows from. Replace the `id` in that row's `cue`;
`length` and `fadeOut` trim it, so a longer recording is fine. Keep them quiet,
mono and heard through a wall.

| Row | Stand-in today | What it should be |
|---|---|---|
| **Groan** | The Common's four groans, pitched down | Good as it is: real recordings |
| **Door** | A wood impact, twice | Two or three muffled knocks, then a handle rattle: 1.5–2.5 s, low-passed around 2 kHz, peak −12 dBFS, no tail over 0.4 s. Then take `again` out of the row and set the pitch to 0.97–1.03 |
| **Horde** | The horde's roar, pitched down, first 6 s | A crowd of groans several streets away: 4–6 s, low-passed around 1 kHz, a slow swell and fall, no single voice, −16 dBFS |
| **Overhead** | The Tank's footsteps, first 4 s | Three or four slow, heavy thuds through a ceiling with a little debris after the last: 2–3 s, low-passed around 1.5 kHz, −12 dBFS. The bulb dips at 0.25 s and 0.47 s: put the first two thuds there, or move `UITheme.Outbreak.Dips` |
| **Glass** | A glass impact, pitched far down | Good as it is: a real recording |
| **Crying** | The Witch's crying, first 6 s | Good as it is: a real recording |
| **RadioIndoors**, **RadioInfected** | The objective-change blip, pitched up | A squelch, then band-limited static (300 Hz–3 kHz) fading out: 1.2–2 s, no voice, −14 dBFS |
| **Generator** | The generator start-up, pitched down, first 3.5 s | One failed pull, then a second that catches and settles by 2.5 s: 3–4 s, −10 dBFS |

---

## Campaign — nine stand-ins (the helicopter and three more are filled)

Campaign, the third mode, has its own cues in `AudioConfig.Campaign`: the light
towers and their puzzles, the radio mast and the helicopter. The rows without **filled**
**borrow a sample the bank already has** — the puzzle generator's start-up and
hum, the generator panel's fault and solved sounds, a metal
and a glass impact, the Tesla rifle's hum — pitched away from the cue each
one borrows from, so they all play and none of those is right. All thirteen cues are live
in Campaign rounds (on the menu since alpha52): `TowerThreat` and `TowerBlown` only
when a boss or a crowd goes for a lit tower, the three `Puzzle` cues and the two
`Fuse` cues at a light tower's junction box, and `RotorLoop` in the escape and in the
cutscene preview. The Campaign card also borrows four cues from the UI motion
pass above: `Stamp`, `TeammateDown`, `Saved` and `InLight`. How a round plays:
`docs/CAMPAIGN.md`.

Replace the `id` in that row. The four loops (`TowerRun`, `FuseHum`, `MastHum`,
`RotorLoop`) must **loop seamlessly**, with no fade at either end; the rest are
one-shots. Each tower and the mast play from where they stand, so a team hears
a tower start up streets away.

| Cue | Plays when | Stand-in today | Length | What it should be |
|---|---|---|---|---|
| **TowerStart** | The team steps into a light tower's ring and its bar starts to fill; carries 260 studs, and the horde nearby comes for it | The generator start-up, pitched up | 2–3 s | A **light tower cranking up**: a small diesel turning over and catching, rising as it takes. Loud on purpose. |
| **TowerRun** | Loops at a lit tower for as long as it stays lit | The generator hum, pitched up | 2–4 s loop | The **hum of the lights**: a steady generator under a faint electric buzz from four floodlights. Quiet and short-range; five can run at once. |
| **TowerLit** — **filled** | A tower's lamps blaze on | Breaker switch | 1–2 s | A **"lights on" clunk**: a heavy contactor slamming in as four floodlights strike, with the ballast's whine rising under it. |
| **TowerThreat** — **filled** | A Tank (or a Metallic, or the Bacteria Monster) is standing on a lit tower and about to knock it out | Metal clang | under 1 s | A **metal clang**: something huge hitting the trailer's steel. It has to cut through a Tank fight. |
| **TowerBlown** | A tower is knocked out or overrun and goes dark | A glass impact, pitched down | 1–2 s | A **sputter and pop**: the generator coughing out and a lamp bursting, then nothing. |
| **PuzzleClunk** | A fuse fitted in a light tower's junction box, or its switches set; from the box, heard 90 studs out | A metal impact, pitched well down | under 1 s | A **heavy electrical clunk**: a fuse or a big switch going home. Short. |
| **PuzzleFault** | A wrong code, a wrong switch order or a generator panel's FAULT at a light tower's junction box; heard 60 studs out | The generator panel's fault, pitched a little down | under 1 s | A **short electrical buzz**: a refusal heard only near the box. |
| **PuzzleReady** | Any light tower's puzzle done: the box reads READY and its lamp turns green; heard 140 studs out | The generator panel's solved chime, pitched down | 1–2 s | A **relay closing**: a contactor's thunk with a hum rising under it, the tower ready to light. |
| **FuseSpark** — **filled** | The wires behind a light tower's fuse joined up (CONNECT THE FUSE), as the box turns READY; from the fuse, heard 70 studs out | Electric spark | under 1 s | A **spark catching**: one crack of electricity across a gap, and gone. |
| **FuseHum** | Loops at that junction box from then on, only for somebody close to it | The Tesla rifle's idle hum, pitched down and quiet | 2–4 s loop | A **small live hum**: current in an old fuse, just heard from beside the box. |
| **MastPowerOn** | POWER ON at the radio mast: the finale starts; carries 420 studs | The generator start-up, pitched far down | 3–5 s | The **radio mast powering on**: a heavy breaker slam, then a rising transformer hum. Heavy, low and far-carrying. |
| **MastHum** | Loops at the radio mast through the finale | The generator hum, pitched far down | 3–6 s loop | A **transformer hum**: low mains hum with a little crackle in it, heard from 160 studs. |
| **RotorLoop** — **filled** | The helicopter in the escape cutscene, from the helicopter itself | Its own recording now | 3–6 s loop | A **helicopter rotor**: the heavy beat of the blades over a turbine's whine, close enough to feel. |

Creator Store terms that tend to find these: `generator start`, `diesel engine
start`, `engine idle loop`, `light switch clunk`, `breaker switch`, `power on`,
`electrical hum`, `transformer hum`, `metal clang`, `light bulb pop`, `power
down`, `helicopter loop`, `rotor loop`, `fuse box`, `electrical buzz`, `relay
click`, `contactor`, `electric spark`.

One more plays on the screen alone, in `AudioConfig.Generator`: **Current**, a tick
for each tile the current gets into on the fuse's board, rising from the fuse to the
lamp. It is the generator panel's press today, pitched well up. Wanted: a **tiny
electric tick**, under 0.1 s, clean enough to hear ten times in a second.

---

## The gunsmith's workbench — two stand-ins left

The other sounds at the bench are something the game had already. They work, but these would make it a
workshop. Short and close to the microphone, one sound each, nothing behind it:

| Recording | When it is heard | What is there now |
|---|---|---|
| a wooden drawer pulled out, and pushed in, about 0.5 s each | every drawer | **filled**: drawer open, and quicker for the way back in |
| a spray can: its ball rattling, then one long hiss, about 1.5 s | paint | **filled**: spray paint. (The rattle before it is the counter tick of the rolling numbers, higher) |
| a hex key or a ratchet, two or three clicks | a part goes on or comes off | **filled**: wrench |
| a label maker's punch, one letter | each letter of a gun's name | **filled**: typewriter key, harder and lower than while one types |
| a brass cartridge pushed into wood | a level's cartridge in the block | a shell going into a shotgun |
| a gun part set down on rubber | a gun is taken to pieces on the mat, or put together | a gun being cocked |

Send the asset ids with the name of the row, as with the others.

---

## The Lamplighter and the Fourth of July — ten stand-ins

The two weapons that are game passes (`docs/SPECIAL_WEAPONS.md`). All ten are sounds the game had already, played higher, lower or
shorter. One sound each, close, with nothing behind it:

| Name in `AudioConfig` | Recording | When it is heard | What is there now |
|---|---|---|---|
| `LampToss` | a soft puff of gas that catches, about 0.4 s | every flame that is tossed, up to 150 a minute: short and not sharp | the flamethrower, higher |
| `LampStick` | a small flame that takes hold of wood, about 0.4 s | a flame sticks to something | the flamethrower, lower |
| `LampBottle` | a metal bottle on a brass thread: unscrewed, and screwed in, about 0.5 s | reloading | a wrench |
| `LampGas` | a short hiss from a valve, about 0.5 s | the wheel is opened. Also the click of an empty one | steam |
| `LampLit` | a gas lamp that lights, a soft whoomp, about 0.5 s | the lantern comes back on | the flamethrower |
| `LampOut` | a flame that goes out with a small hiss, about 0.4 s | a flame has burned down, or fell into water | steam, higher |
| `RocketLaunch` | a firework that leaves a tube, a hollow thump, about 1.5 s | the shot | the RPG-7, higher |
| `RocketWhistle` | a firework's whistle that rises, about 1.4 s | the rocket flies | a drill that spins up |
| `FireworkBurst` | a firework that opens, a wide crack, about 1.4 s | the burst, over the blast every explosion has | an explosion, higher |
| `FireworkCrackle` | the crackle of a golden firework, about 0.5 s | the golden one that crackles | an electric spark |

How an id goes in, and which numbers go back to 1 with it: `docs/SPECIAL_WEAPONS.md`, "How a better sound goes in".

---

## The film before a Campaign round — filled where it is loudest

`src/client/Effects/Intro/Sounds.lua` makes the sounds of THE LAST QUIET NIGHT. Four have a recording of their
own, in `AudioConfig.Film`, and the rain has the game's. The rest is what is in the bank, at another pitch and
cut short; its two tables have the ids. These recordings would do the most for it:

| Recording | Where in the film | What is there now |
|---|---|---|
| two hands slapping a window, hard, the glass holding | 43.3, the one bang of it, and twice more, softer (43.85, 44.2) | **filled**: window banging, over a low thump and a crack |
| a car hitting something at speed, close, one crash and then parts falling | 38.0 | **filled**: car crash |
| a police siren coming nearer, about 8 s, that breaks off | 30.5 to 38.1 | **filled**: police siren, looped |
| a fist on a wooden door, three separate hits | 45.5, 46.2, 46.9 | **filled**: door pounding, the first 0.3 s of it each time, over a low thump |
| a news jingle, four notes, 2 s, nobody's own | 12.9 | the generator's chime, low, three times |
| TV static, a loop | the dead channels | the rain at double speed |
| a wall clock's tick | under the first 8 s | **filled**: clock tick and clock tock, in turn, softer than in the lobby |
| a front door breaking open | 53.4 | a wood impact at half speed |
| a light bulb's filament dying, a falling hum, 2 s | 47.9 to 50 | a generator, slowed to nothing |

### The people on the TV, said by real people

**Nothing is needed here.** All of these lines are recorded already, in one file, `sounds/FilmVoices-3.ogg`: upload it and
put the sound into **ReplicatedStorage → Assets** as **News Voices** (`docs/CAMPAIGN.md`, "The voices"). Without it Roblox's
own speech says them.

What follows is for when you want somebody of your own to say a line: a recording of one line comes before the one
file, and the others go on out of that. Any phone will do: the game makes it sound like a TV. One recording for each
line, close to the mouth, in a quiet room, with nothing done to it. Upload it, allow it for this experience, and put
its id in `AudioConfig.IntroVoice` behind the line's name. A line with an id is played from it; the others go on as
they are, one by one. One voice of yours between two of the file's for the same person will be heard, so do all of the
newsreader's or all of Dana's.

Two people are enough: a man for the newsreader and a woman for Dana. The film stops each line where its time is
over. Shorter than its time is fine, except for the lines that break off (`back`, `outside`, `backWayOut`,
`outsideWayOut`). Say those to their end, as if nobody would stop you, and not faster than it says here: they must
still be going when their time is over, or nothing breaks them off. The captions of those end where the voice does.

A recording that does not load after five seconds (it is not allowed for this experience, or it was taken down) is
named in the Output, and its line comes out of the one file after all, or is said by Roblox's speech where there is none.

| Name | Who | How long | Words | How |
|---|---|---|---|---|
| `advert` | an announcer | at most 3.2 s | "Wally the Night-Light! When it gets dark, he stays on!" | far too cheerful, smiling |
| `news` | newsreader | at most 2.7 s | "Okay, uh... this just came in." | he has just been handed the paper and has not read it to the end, and he is shaken already. Not a newsreader's voice: how he would tell it to a friend. (No town's name: one recording is for every map, and the caption says the same.) |
| `inside` | newsreader | at most 5 s | "Police say stay inside, lock your doors. We've got Dana out there. Dana?" | afraid, and it shows: quick, short of breath, the voice thin. He knows her. A breath before "Dana?", and he says it to the screen beside him |
| `sick` | Dana | at most 4.6 s | "I don't know what this is. They look sick, and they... they just don't stop." | she is terrified and still tries to report. High, quick, shaking, a catch of breath between the sentences. She looks for the word after "they" |
| `back` | Dana | at least 1.8 s | "No! No, please! Get back! Get back!" | not to us any more. She is not angry, she begs: her voice breaks on "please". Really cry it out, away from the microphone. The film stops her after 1.5 s, at the first "Get" |
| `dana` | newsreader | at most 0.7 s | "Dana?" | he calls her, high and scared, and then he waits. The film plays it twice, the second time lower and softer, unless the second is recorded (in the one file it is) |
| `danaAgain` | newsreader | at most 0.6 s | "Dana?" | only if you want the second one said by itself: not a question any more, to himself, hardly a voice |
| `outside` | newsreader | at least 3.2 s | "Listen to me, please. If it knocks, do not open the door." | close, to one person, and he pleads. Quiet, and shaking. Only the last words hurry. The film stops him after 2.8 s, so "door" has to come later than that |

And four that replace theirs on the Backrooms, where people open a door at home and are gone:

| Name | Who | At most | Words | How |
|---|---|---|---|---|
| `insideWayOut` | newsreader | at most 5 s | "People are just gone, right out of their own homes. Dana's in one now. Dana?" | he hears himself say the first sentence, does not believe it, and is afraid for her |
| `sickWayOut` | Dana | at most 4.6 s | "So they opened this door, and... they were gone. This should be a closet." | almost a whisper that shakes, looking at it, not at us. The last words very plain |
| `backWayOut` | Dana | at least 1.8 s | "Wait. The lights are going out." | low and breathless, and not to us: she has forgotten that she is on TV. She is gone after 1.1 s, at "lights" |
| `outsideWayOut` | newsreader | at least 3.2 s | "Listen to me, please. If it knocks, don't open the door." | as `outside` |

**Without any recording**, the machine's voices can at least be the best of them: while the game plays in Studio,
`workspace:SetAttribute("FL_DebugTest", "Voices")` in the Command Bar plays the newsreader's line in five voices, Dana's
in four and the advert in three, as the film would, with the number on the screen. The three that sound most like people go into `IntroConfig.Voices`, a
different one for each.

## MUSIC

All looped and cross-faded by the Director, never cut. Each cue gets faded in and
out repeatedly, so **avoid strong intros** — anything with a big downbeat at bar 1
will sound wrong every time it fades up mid-round.

| Cue | When | Character |
|---|---|---|
| **Ambient** | During a breather | Barely music. Sparse drones, distant sirens, wind. Texture that makes the silence uncomfortable. |
| **Buildup** — **filled** | Last 8s of a breather | A pulse enters. Low, insistent, accelerating. Something is coming and everyone knows it. |
| **Horde** | Wave active | Full percussion-led drive. Relentless rather than melodic — this plays for two minutes at a time and a tune would wear out. |
| **Tank theme** | Tank alive | The big one. Heavy, brass-and-drums, unmistakable. Everything else ducks under it automatically. |
| **Witch theme** | Near the Witch | Strings, detuned, wrong-sounding. Quiet. It should make players uneasy rather than aggressive. |
| **Wave cleared** | Wave survived | 3–4 second release sting. Resolution. |
| **Defeat** | Team wiped | One-shot. Low, final, no hope in it. |
| **Victory** | Survived 15:00 | One-shot. Earned, exhausted, not triumphant — you survived, you didn't win. |

---

## Filling them in

```lua
[Enums.Weapon.M1911A1] = {
    id = "rbxassetid://0000000000",   -- replace the zeros with the id, digits only
    volume = 0.7,
    ...
}
```

If you're sourcing a few at a time, the order that buys the most feel per sound:
**weapon fire → flesh/bone impact → gore → special infected calls → everything else.**

---

# Roblox Creator Store — search terms

Go to **Creator Store → Audio** (or the Toolbox → Audio tab in Studio). Filter to
**Sound Effects** or **Music** as appropriate. Audio search there matches titles
and tags, so short generic terms work far better than descriptive phrases.

Two things to check on every result before you commit to it:
- **Length.** Sound effects should be under ~2s. Anything longer is usually a
  loop or a compilation.
- **Preview it in context.** A gunshot that sounds great solo often disappears
  when forty zombies are groaning over it. Prefer samples with a strong transient
  at the very front.

## Weapons

| Want | Search |
|---|---|
| Pistol (M1911) | `pistol shot`, `handgun fire`, `45 pistol`, `9mm gunshot` |
| Magnum revolver | `revolver shot`, `magnum gunshot`, `357 revolver`, `desert eagle` |
| Shotgun blast | `shotgun blast`, `shotgun fire`, `12 gauge` |
| Shotgun pump | `shotgun pump`, `shotgun cock`, `shotgun rack` |
| SMG (MP7, Vector, PPSh) | `smg fire`, `smg shot`, `submachine gun`, `uzi fire`, `mp5 shot` |
| AK family | `ak47 shot`, `ak fire`, `assault rifle shot` |
| M4 / HK416 / Mk18 | `m4 shot`, `m4a1 fire`, `ar15 shot`, `rifle shot` |
| M1A EBR / marksman | `sniper shot`, `battle rifle`, `dmr shot`, `762 rifle` |
| Machete swing | `sword swing`, `whoosh`, `blade swing`, `knife swoosh` |
| Tesla Rifle arc | `taser`, `stun gun`, `electric zap`, `tesla coil`, `arc weld`, `static discharge` |
| Reload | `gun reload`, `magazine reload`, `mag out`, `bolt pull`, `weapon reload` |
| Shell insert | `shotgun shell load`, `shell insert` |
| Dry fire | `dry fire`, `gun click`, `empty gun click` |

> **Tip:** search for the same term several times and grab 3–5 *different*
> results. That's your variation set — the engine pitch-shifts them for you.

> **On the Tesla Rifle:** all six of its cues are filled in. It is the one weapon
> that does not share the common reload bank, because none of that bank is true
> of it — it has no magazine to drop, no bolt to release and no round to fail to
> chamber, and played those it sounds like a rifle pretending. `AudioConfig.
> WeaponVoice` is where its own set lives, and the rule there is that a voice
> REPLACES the bank rather than patching it: keys it does not name are silent,
> not inherited, so a weapon with no magazine cannot end up dropping one because
> somebody forgot a key.
>
> If you replace any of the six, the one number worth checking is the **arc**:
> at 2.75 shots a second a sample over ~0.6s overlaps itself and turns the rifle
> into a drone. And if the **recharge** sample is not about 3.6 seconds long,
> say how long it actually is — `reloadTime` should be moved to match the sound
> rather than the sound left to end in silence or be cut off.

## Flesh, bone and gore

| Want | Search |
|---|---|
| Body-shot impact | `flesh impact`, `bullet flesh`, `meat impact`, `flesh hit` |
| **Headshot** | `bone crack`, `skull crack`, `bone break`, `head shot` |
| Dismember | `flesh tear`, `rip flesh`, `gore rip`, `limb tear` |
| Gib | `gore splat`, `blood splat`, `body explode`, `meat splat`, `squish` |
| Body fall | `body fall`, `body drop`, `corpse fall` |
| Blood | `blood squirt`, `blood splatter`, `squelch` |

## Infected

| Want | Search |
|---|---|
| Common idle | `zombie groan`, `zombie moan`, `zombie idle`, `undead groan` |
| Common alert | `zombie scream`, `zombie horde`, `zombie alert`, `crowd scream` |
| Common attack | `zombie attack`, `zombie growl`, `monster attack` |
| Common death | `zombie death`, `monster death`, `creature die` |
| **Hunter** growl | `creature growl`, `monster growl low`, `predator growl`, `beast snarl` |
| **Hunter** pounce | `monster scream`, `creature shriek`, `beast attack` |
| **Jockey** | `insane laugh`, `creepy laugh`, `evil giggle`, `maniacal laugh` |
| **Charger** | `heavy breathing monster`, `creature pant`, `monster bellow`, `beast roar` |
| **Boomer** gurgle | `monster gurgle`, `stomach gurgle`, `wet breathing monster` |
| **Boomer** heave | `retch`, `gagging`, `monster vomit` |
| **Spitter** hiss | `creature hiss`, `snake hiss`, `reptile hiss` |
| **Witch** cry | `woman crying`, `girl sobbing`, `creepy crying`, `female weeping` |
| **Witch** scream | `woman scream`, `female shriek`, `horror scream` |
| **Tank** roar | `monster roar`, `giant roar`, `beast roar deep`, `demon roar` |
| **Tank** footstep | `heavy footstep`, `giant footstep`, `stomp`, `earth thud` |
| **Tank** swing | `monster grunt`, `heavy effort grunt`, `beast snort` |
| **Adrenaline** shot | `syringe injection`, `injector click`, `epipen`, `needle stab` |
| **Metallic** roar | `mech roar`, `robot roar`, `industrial horn`, `metal groan large` |
| **Metallic** wind | `drill spin up`, `motor whine rising`, `machine spool up` |
| **Metallic** pound wind | `concrete crack`, `stone cracking`, `rock splitting` |
| **Metallic** vent | `steam release`, `pressure hiss`, `air valve burst` |
| **Metallic** charge | `heavy machinery loop`, `engine roar`, `drill running` |
| **Metallic** slam | `heavy metal impact concrete`, `pile driver`, `industrial slam` |
| **Metallic** step | `mech footstep`, `robot step heavy`, `servo stomp` |

## Survivor and UI

| Want | Search |
|---|---|
| Pain grunt | `male grunt`, `male pain`, `hurt grunt`, `player hurt` |
| Incap / death | `male scream`, `death grunt`, `dying groan` |
| Revived gasp | `gasp`, `breath in`, `wake up gasp` |
| Labored breathing | `heavy breathing`, `exhausted breathing`, `panting` |
| Heartbeat (low health) | `heartbeat`, `heart beat slow` |
| Healing | `bandage`, `medkit`, `first aid`, `pill bottle` |
| Hitmarker | `ui click`, `hitmarker`, `tick`, `click soft` |
| Headshot marker | `ding`, `bell ding`, `notification ding` |
| Pickup | `item pickup`, `ui pickup`, `collect` |
| Wave cleared | `success sting`, `achievement`, `level complete` |

## Surface impacts

`bullet impact concrete` · `bullet ricochet` · `metal impact` · `wood impact` ·
`glass break` · `water splash` · `dirt impact`

## Music (filter to **Music**, not Sound Effects)

| Cue | Search |
|---|---|
| Ambient / breather | `horror ambient loop`, `dark drone`, `tension ambient`, `apocalypse ambience` |
| Buildup | `tension riser`, `suspense build`, `pulse loop` |
| Horde / wave active | `action drums loop`, `intense percussion`, `battle loop`, `industrial drums` |
| Tank theme | `boss battle music`, `epic drums`, `heavy orchestral action` |
| Witch theme | `creepy strings`, `horror violin`, `unsettling music box`, `dissonant strings` |
| Wave cleared | `success sting`, `victory short` |
| Defeat | `failure sting`, `game over`, `dark ending` |
| Victory | `victory music`, `triumphant short` |
| Gunsmith's bench — **filled** (the owner's, 27 December) | |

Add `loop` to any music search — you specifically want seamless loops, and
tracks tagged that way are far more likely to fade in and out cleanly.
