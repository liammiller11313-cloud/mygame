# Alpha 80b: IMPROVE CLASSIC MODE

Read in the tree `alpha80` (79z plus the common ground of 80a, commit 0a46521). Line numbers are from there. 80a changes some of the same files while this is written, so find the place by the function's name when a number is off.

---

# 1. For the owner: what this is

Classic stays what it is: survive to the last wave and loot the loot room. Fifteen minutes, fifteen waves. What is missing is **things to do besides shooting and looting**, and a round that feels like a story with parts. A lot of your list is in the game already; this is what is new:

**Boards.** At the workbench there is a stack of planks. Hold USE and you have boards on your back, up to three sets. Go to a doorway, a gap between two walls or an alley, hold USE, and they go up plank by plank with a hammer. The zombies come, get their fingers behind the wood and **tear it off, plank by plank**, with a move of their own. A Tank goes through in one blow. You can shoot through the gaps between the planks. You can take your own boards down again, so nobody is ever locked in or out.

**They tear at your maps' wood too.** A loose wooden door or fence board that stands between them and you can be torn down. Never walls, floors, the loot room, crates or anything of a puzzle, never in the Backrooms (its whole maze is wood), and all of it is back in the next round. It starts switched off until you have seen it on your own maps.

**The radio has work for you.** Three times a round, always in the quiet stretch between two bosses, a voice asks for something:
- *THE SIGNAL:* stand in a circle for 20 seconds while they come. When it is done, a supply drop lands right there.
- *THE POWER:* a generator with floodlights stands on the map from the start. It dies, and it gets darker. Somebody has to get to it and hold USE until it runs. Then the light is back and everybody near it has full ammo.
- *THE NEST:* some of them are asleep near by. Get rid of them.

Not doing it costs nothing. Doing it pays money, XP and supplies.

**The round has six parts you can feel.** PREPARATION, ESCALATION, PRESSURE, SURVIVAL, FINAL STRETCH, FINAL STAND: the name stands on the card when a part begins, the music gets heavier with them, getting to the end of a part pays a little XP and always puts new supplies out. And in the break somebody says what is coming, in words and without giving it away: "The ground is shaking."

**The gold gun.** In one round out of four a golden gun lies somewhere on the map with a boss's magic on it. The radio says so, and everybody reads who got it.

**The morning.** When you make it, the sky gets light. The game has said "15 minutes until the lights come back on" since the beginning; now it is true.

**Runs and records.** At 25 and 50 kills in a row your survivor shouts it. The game remembers your longest run and your most kills in a round, and the card at the end says when you beat them.

## Your list, point by point

| Your point | Today | What 80b does |
|---|---|---|
| Six stages in 15 minutes | **There already, but nobody is told.** The waves are cut exactly like your plan (`GameModeConfig.Waves`, since 79y) | The names on the cards, a milestone at each end, music (packages 1, 4) |
| Wave countdown | **There already** (the big number between waves, with BRACE) | Nothing |
| Zombie kill streaks | **Half there** (the count beside the crosshair, colors at 10, 25 and 50, the money) | Shout, record (2, 3) |
| Loot discovery notifications | **Half there** (clues, generators, LOOT ROOM OPEN are told to all) | Who took the loot room's gun (2) |
| Rare item announcements | **New** | The gold gun (2) |
| Teammate revive bonuses | **There already** ($25, 40 XP and the SAVED stamp) | Nothing |
| Survival milestones | **New** | The end of each part (1) |
| Dynamic music | **Half there** (quiet, pulse, drums, Tank, Witch, following the wave) | Heavier from part to part (4) |
| End-of-round statistics | **There already** (kills, saves, badges, records) | Two new records, one team line (3) |
| Radio transmissions with small jobs | **Half there** (a radio talks once a round, and a BONUS counts kills) | Three jobs (5, 6, 7) |
| Barricades crafted at the workbench | **New** (the workbench is there) | Boards (8, 9) |
| Power restoration | **New.** The power can fail today, but only where a map has lamps: Zombieville and Crossroads have none, so there it never happens. And nobody can mend it | The game brings its own generator (6) |
| Zombies break barricades, own animation | **Half there** (they can, but no map has any, and it looks like an ordinary claw) | Tearing (10) |
| Zombies break wooden parts of the map | **Half there** (built, switched off because it armed the Backrooms' whole maze) | A careful version (11) |
| "Boring, specials have low hp and never attack" | **Done in 79y** (more health with more players, they aim where you are going, the Witch more often) | Nothing now. Ask the testers first |
| 15 minutes instead of 17 | **Done** | |

## What I advise against
- **Boarding up windows.** In this game nobody can climb through a broken window (`DestructionConfig.Glass.KeepsBodiesOut`), so boards there would do nothing. Doorways, gaps and alleys only.
- **"Kits"** (another thing to craft and carry): medkits, pills, throwables, abilities and turrets are enough things in the hands.
- **"Stir" and a special sky for the Witch:** the wave shapes already make waves different, and the sky already turns cold for a Witch as for a Tank (`AtmosphereService`, `detectBoss`).
- **More big words in the middle of the screen.** The wave card and the countdown own it. Everything new speaks through the captions, the banner under the clock or a survivor's own chip.
- **Classic's jobs in Campaign:** it has its own towers and puzzles.

---

# 2. What everybody who builds this has to know

## The clock of a round (from the wave table)

| Break after wave | begins at | next boss wave starts at |
|---|---|---|
| 2 | 1:28 | wave 5 at 3:11 |
| 5 | 3:57 | wave 8 at 5:50 |
| 8 | 6:36 | wave 11 at 8:39 |
| 11 | 9:37 | wave 13 (the dark) at 10:47, wave 15 at 12:50 |

Between two bosses there are 103, 113 and 123 seconds. **That is where the three jobs go.** The breaks themselves are only 8 to 12 seconds: nothing may be planned that has to be finished inside one.

## One mouth at a time: it exists, use it
- Middle of the screen: `UI/Stage.lua` (tickets with a priority). **No package of this plan asks for a ticket.** `UITheme.Moment.Priority` stays as it is.
- Under the clock: `UI/TopStack.lua`. The jobs use the slot `Event`, which `EventController` owns. No new slot.
- Captions: `RoundService:announce` (line 2626) is the only way in; `quietFor()` and `captionLeft()` say whether it is quiet.
- Survivors' own words: `VoiceService` with `CalloutConfig.Auto` (rank, waiting, how many a minute).
- The team arrow (`GA.WaypointPosition`) belongs to the loot room and to EVAC. **Jobs never write it.** They use the sign over things (`UI/Signpost.lua`), which draws a `Step` from a guide.

## Rules of the house that bite here
- Classic only: `ClassicConfig.isOn()` asks the switch and `GA.Mode == "Classic"`. Versus measures two teams against the same waves; every service of this plan has to be dead there, and in Campaign and EVERY MAN.
- A solo pause stops time (`GA.Paused`, `RoundService:setClockPaused`). Every new timer counts `dt` while not paused, like `Events/DarkWave.lua` does, and never compares `os.clock()` stamps.
- Things put into the world go straight under `Workspace` in one folder `FL_Classic`, never into the map: the join handshake counts a map's parts (`GunBench.putUp`, line 260, says why).
- 185 top-level locals at most in a file. `InfectedBrain`, `SurvivorService`, `PromptController` and `WaveController` are near it: new logic goes into new files, a call goes into the old ones.
- MEDIUM is the game the numbers are for. Nothing here reads `HardnessConfig`: the wave budget and the damage already do.

## New files at a glance

| File | Package |
|---|---|
| `Shared/Config/ClassicConfig.lua` | 0 |
| `server/Round/WorkHolds.lua` (plain module) | 0 |
| `server/Round/StageService.lua` | 1 |
| `server/Round/FindService.lua` | 2 |
| `server/Events/JobService.lua`, `client/UI/JobGuide.lua` | 5 |
| `server/Events/Jobs/Signal.lua` | 5 |
| `server/Events/Jobs/Power.lua`, `server/Assets/StationModel.lua` | 6 |
| `server/Events/Jobs/Nest.lua` | 7 |
| `Shared/Util/Openings.lua` | 8 |
| `server/Level/BoardService.lua`, `server/Assets/BoardModel.lua` | 8 |
| `client/UI/BoardsController.lua` | 9 |
| `server/Level/WildWood.lua` (plain module) | 11 |

---

# 3. The packages

## Package 0. Common ground (2 hours, FIRST, one builder, everybody waits for it)

**What it is.** Everything two packages would both have to touch, once, so that the rest can be built side by side.

**`Shared/Config/ClassicConfig.lua`:** `Enabled` (the whole update), one frozen table with its own `Enabled` for each part (`Stages`, `Runs`, `Finds`, `Morning`, `Music`, `Jobs`, `Boards`, `Tear`, `Wild`), all numbers of the packages below, `isOn(part)`. `Wild.Enabled = false` at first.

**Holds without another branch in `SurvivorService`.** That file has nine kinds of hold, each with branches in `_classify`, `_beginInteract`, `_stepInteraction` and `_completeInteraction`. Packages 6, 8 and 9 need four more. So one new kind, `INTERACT.Work`, and a registry `Round/WorkHolds.lua`:

```lua
WorkHolds.offer(tag: string, {
    can = function(player, target): number?   -- seconds the hold takes, nil: not now
    share = function(player, target): number  -- 0 to 1, how much of it is done already
    step = function(player, target, share)    -- while it runs, 10 times a second
    done = function(player, target)
    stopped = function(player, target, share) -- let go of, hit, or walked off
    verb: string,
})
WorkHolds.offerSelf({ ...the same, target is the player's own character... })
```

- `_classify` (line 3282): after the ammo crate, before `return nil`: a target with a tag from the registry. `target == record.player.Character` goes to `offerSelf`. `resolvePlayerTarget` gives back the player themselves there; the code above it already ignores that case.
- `_beginInteract` (3362): `elapsed` starts from `share` (as `Pour` does, about line 3480). The distance check uses `pivotOf(target)`: with their own character as target that is 0, so `offerSelf`'s `can` has to check distances itself, and `_stepInteraction` (3762) has to ask `can` again every step and cancel on nil.
- A hit cancels, as with every hold but a revive (`_shakeInteractionsInvolving`, 3651). That is wanted: working under claws must not work.
- Everything a module does is called through `pcall`.

**The prompt.** `PromptController.classifyInstance` (808): before `BODY_TAG`, a node with the attribute `FL_WorkVerb` gives back `node, verb, FL_WorkSubject, holdable = true, Accent, FL_WorkNote`. With `FL_WorkWaits` it is only words, like the shut workbench (`WAIT`). In `scan` (1146), at the very end when there is nothing else: `BoardsController:offer()` if it is there (a verb and a subject, target = own character). Until package 9 exists that is nil.

**`EventController`'s counter for more than the bonus.** `readBonus` (421), `setBonus` (518), `stepBonus` (475) and the two places that compare with `ID.BonusObjective` (757, 864): when `GA.JobId` is not empty the same counter shows `GA.JobName`, `JobCount / JobTarget JobNoun` and `JobEndsAt`. A job goes before the bonus; the two never run together (package 5).

**Attributes:** `Game.JobId, JobName, JobNoun, JobCount, JobTarget, JobEndsAt, Stage`; `Player.Boards` (number); `Infected.Tear` (number, counted up like `Claw`); `Attributes.Work` (`Verb, Subject, Note, Waits`); tags `FL_BoardStack`, `FL_Boards`, `FL_JobStation`, `FL_JobGoal`.
**Remotes:** none. Everything here is a hold, an attribute, a caption or `Notice`.
**Boot lists:** `StageService`, `FindService`, `JobService`, `BoardService` after `Round/GunBench` in `init.server.lua` (346); `UI/BoardsController` after `UI/PromptController` in `init.client.lua`. Put in empty services that register, so that the packages only fill files.
**TestSwitches:** `Job:Signal|Power|Nest`, `Boards:<n>`, `Stage:<n>`, `Gold`, `Morning`: rows that call the service if it is there.

**Tested by:** scenario `classic80_holds.luau`: a dummy tag with a 2-second hold is finished, broken off by a hit, broken off by walking away, picked up again from its share; a client that sends BeginInteract with a foreign instance, with somebody else's character and 50 times a second gets nothing. `server.py . all` and `screens.py . touch all` as before.
**Risk:** `SurvivorService` and `PromptController` are the two files a mistake costs the whole game. Nothing else goes into them after this package.

---

## Package 1. The six parts of the round (2 hours)

**The player sees and hears.**
- On the card of waves 1, 4, 7, 10 and 13, in the small line under the title, the part's name before the wave: `ESCALATION · WAVE 4 OF 15`. Waves in between are as today. Wave 15 has its own logo card and stays untouched.
- In the break the caption says what is coming: `Wave 4 down. The ground is shaking. 12 seconds.`
- At the end of a part (breaks after 3, 6, 9, 12 and 14) everybody who is not dead gets +30 XP, the caption begins with it (`Escalation is over. +30 XP.`), and supplies are put out for certain.

**Where.**
- `GameModeConfig.Waves`: two optional fields, at the end of the type after `shape` (scripts/economy.py reads by the first of each name): `tease: string?` (says what THIS wave brings) and nothing else. The parts are in `ClassicConfig.Stages`: `{ from = 1, to = 3, name = "PREPARATION" }`, 4-6 ESCALATION, 7-9 PRESSURE, 10-12 SURVIVAL, 13-14 FINAL STRETCH, 15 FINAL STAND.
- `RoundService:_announceWave` (855): `payload.stage` = the name when the wave is a part's first. `WaveController.onWaveChanged` (925): the subtitle's `string.format("WAVE %d OF %d — %s")`; for a part's first wave the wave's own name gives way, or it is too long for a phone.
- `RoundService:_enterBreather` (1225), the Classic branch only: one line with the tease of `following.wave`.
- `RoundService:_restock` (1246): `if StageService:isEnd(wave.index)` the roll counts as won. `ModifierConfig.blocksRestock` (NO AMMO DROPS) still blocks it.
- `StageService`: listens to `RoundService.phaseChanged`, writes `GA.Stage`, credits `StatsService:credit(player, "stages", 1)`. `StatsService.blank` (88) gets `stages = 0`; `ProgressionConfig.Xp.Stage = 30` goes into `fieldXp` beside `Bonus`.

**The words.** Nothing that names the boss: wave 8 and 11 may send another one than the table says, and the table's own comment calls that the point.

| Next wave | Tease |
|---|---|
| 2 | More of them have heard you. |
| 3 | Something faster is with them. |
| 4 | Watch your backs. |
| 5 | The ground is shaking. |
| 6 | They are not getting tired. |
| 7 | Two groups. No break between them. |
| 8 | Something big is out there. |
| 9 | They come from everywhere now. |
| 10 | It will be quiet first. Do not trust it. |
| 11 | Heavy steps. Get ready. |
| 12 | There is no end to them. |
| 13 | Check your flashlights. |
| 14 | That is all of them. |
| 15 | This is the last one. Hold on. |

**Numbers.** 30 XP times 5 is 150 in a won round of about 3,000: enough to be read, too little to farm. Dead players get nothing for that part (they are back in the same break and get the next).
**Switch:** `Stages.Enabled`. Off: no field in the payload, the old caption.
**Needs:** 0. Joins after 80a's `hardpage`, which changed `WaveController.refresh` (the prep line); not the same lines.
**Tested by:** `classic80_stages.luau`: `S.round` with short waves through 15 waves: five credits, five sure restocks, each tease once, none in Versus and Campaign; the XP in the round's pay. Scene `classic80_stage_card` on iphone14, e17, up17, ipad9: the longest line (`FINAL STRETCH · WAVE 13 OF 15`) inside the tape.
**What can go wrong.** *Phone:* the caption is longer, three seconds in a break of eight; `SAY_ANNOUNCE` stays 3.2, and "Supplies are out there" comes behind it: leave that line out when the part's own line has said it. *Speed, cheats:* nothing new. *Alone:* the same.

---

## Package 2. Runs, finds and the gold gun (3 hours)

**The player sees and hears.**
- At 25 and at 50 kills in a row the survivor says it: a chip over the head, the caption, the click: "Twenty-five! Who is counting?" The rail beside the crosshair stays exactly as it is.
- Whoever takes the loot room's gun is told to all: `NICK HAS THE TESLA RIFLE`.
- In one Classic round out of four, in the break after wave 6 (after 9 if the first place was not free), the radio says: "Somebody left something gold out there." On a free item pad 40 to 160 studs from the team lies a gun in GOLD with a soft gleam. First to press has it, with a full reserve and one of the bosses' enchantments on it. `NICK FOUND THE GOLD M4A1` for everybody, with the soft chime.

**Where.**
- The run on the server: `StatsService.start`, in the `infected.died` handler (516): two fields per player outside the row (`run`, `lastKill`), window `UITheme.KillFeedback.StreakWindow` (2.5 s, taken over as a number into `ClassicConfig.Runs.Window` with a comment that the two belong together), `row.bestRun = max(...)`. Counted in every mode; only Classic shouts.
- The shout: `CalloutConfig.Auto` gets a row `Run` (rank 1, self 60, team 20, stale 3), `VoiceService:note` is called by `StatsService` at 25 and 50. Not at 10: with the horde of a late wave that is every wall.
- `FindService`: listens to `InventoryService.pickedUp(player, slot, itemId, model)` (fired at 1250, the model is still there). A `PuzzleConfig` prize that was no drop: announce once a round. A model with `FL_Gold`: announce, then `EnchantService:apply(player, slot, id)` (192; it answers false when it cannot, and then the gun is simply gold), then the attribute goes, so a dropped one is not announced again.
- The gun itself: `ItemPlacer:spawnPickup(slot, id, position)` (350), then `Pickup.Build = GunBuild.encode(id, build)` with the paint `Gold` (`GunsmithConfig`, line 392), full `Ammo` and `Reserve`. `ItemPlacer:reservePad` while it lies there, released when it is taken or the round ends. The gold coat is a picture for the M4A1 and plain gold metal for the others; both look right.
- Which guns: `ClassicConfig.Finds.Guns = { "M4A1", "AKM", "HK416D", "M24" }` (check the ids in `Enums.Weapon`). All of the owner's own regular guns, none of the two pass weapons.

**Numbers.** One in four: about once an evening, so it is told and not expected. Rarer than one in six nobody on a server has ever seen it (the wave table argues the same for its rare finale). Its worth is the enchantment, which a boss drops anyway, so nothing new gets into the balance.
**The gun is the round's:** it never gets into a profile. `GunBuild` on a picked up gun is already treated like that.
**Switch:** `Runs.Enabled`, `Finds.Enabled`, `Finds.GoldChance = 0.25`.
**Needs:** 0.
**Tested by:** `classic80_finds.luau`: chance forced to 1: lies there, is taken, announced once, dropped and taken again without a word; the pad is free afterwards; no pad free: nothing said, nothing broken; two players press in the same tick: one has it. Run: 25 kills in 2.4-second steps give one line, 2.6-second steps none.
**What can go wrong.** *Phone:* the line is a `Notice` and moves into the strip there by itself. *Cheats:* pickup range is the server's own (`PICKUP_RANGE`). Teleporting to it is possible, as to every item. *Speed:* one model. *Alone:* 25 in a row alone is rare with a horde of five; the shout then belongs to somebody who earned it. A turret's or a fire's kills count, as they do on the rail.

---

## Package 3. Records and the team's line at the end (1 to 2 hours, after 80a is joined)

**The player sees.** The award card already names every record that was beaten (`RecordConfig.beaten`). Two more: `LONGEST RUN 41` and `MOST KILLS 212`, also on the record page in CAREER. On the results of a Classic round with two or more, one line under the table: `THE TEAM: 812 KILLS · 6 SAVES · 2 OF 3 JOBS`.

**Where.** `LeaderboardConfig.blankLifetime` (185): `bestRun = 0, bestKills = 0`. `RecordConfig.Bests` (507): two rows. `ProgressionService` (661): `kept.bestRun`, `kept.bestKills` from the row; that is under the condition "not Versus" already. `ProfileService` folds a best by `LeaderboardConfig.isBest` (1993) and fills missing fields with the blank row. The team line: `RoundService:endRound` adds `jobs = JobService:tally()` to `RoundEnded`; `ResultsReveal` writes it only when its layout has 20 points to spare, else not at all.
**Switch:** `Runs.Enabled` for the records, `Jobs.Enabled` for the last part of the line.
**Needs:** 2 for `bestRun`; the join of 80a (`hardpage` has changed `ResultsReveal` and `AwardController`, `saving` `ProfileService`).
**Tested by:** `classic80_records.luau`: an old profile without the fields loads and gets them; first round no shout (that is `beaten`'s own rule), second and better one yes; a degraded profile writes nothing. Scenes on all nine devices: the results with the line fall into nobody's button.
**What can go wrong.** *Saving is the one place in this plan that can hurt somebody for good.* No migration, no renamed field, only two numbers with a default. *Phone:* the results are full on an iPhone; there the line stays away.

---

## Package 4. Music and the morning (2 to 3 hours, two small halves)

**Music.** There are nine cues and no new ones to be had, so it is about when and how loud.
- `MusicController` (568 `resolveCue`, 352 `applyVolume`): the drums (`Horde`) get a volume by part: 0.8, 0.9, 1, 1.05, 1.1, 1.15 of what they are. Today every wave sounds the same.
- From wave 13 on there is no soft bed inside a wave any more: where `resolveCue` says `Ambient` in an Active phase it says `Buildup`. Except in a hush (`HushUntil`) and for the first `stalk` seconds of wave 13: the silence there is the fright.
- When the flare of Last Light is up: `TankTheme` (the boss track) for the last 40 seconds, even without a boss, unless the map has its own music (`mapOwnsMusic`).

**The morning.** On a Victory in Classic the night goes to a gray and then golden dawn over 7 seconds behind the results, with one quiet `SoftChime` and the caption "That's it. We held. It's getting light."
- Today `AtmosphereService:_step` calls `_restore()` (1253) in the moment the round is over, so the night jumps to whatever light the place is saved with. That is a fault that was always there; this replaces it.
- A new `MODE.Morning`: from the look it has to a sixth keyframe `DAWN` (clock 6.1, warm low sun, fog far out, `outdoor` about 150,140,130), eased by its own clock, held until `RoundState` is `Lobby`, then `_restore()`. On a wipe everything as today.
- In the last 12 seconds before the bell a hint: `outdoor` and `atmColor` go a tenth of the way. Not more: EVAC's red pillar and searchlight need the dark.

**Switches:** `Music.Enabled`, `Morning.Enabled`.
**Needs:** 1 for `GA.Stage` (until then it reads `GA.WaveIndex` itself).
**Tested by:** `classic80_morning.luau`: `EndRound:win` in Classic: the sky's values move without a jump, hold through the vote, and are the place's own again in the lobby, bit for bit; the same in Campaign and on a wipe is untouched; a new round that starts straight after begins at dusk. Music: a table of (part, state) to cue, run against `resolveCue`.
**What can go wrong.** *Indoor map (Backrooms):* no sky to see, `Ambient` still rises; keep it to half there. *Phone:* one server-side tween at the Atmosphere's own tick, no cost. *Players with MUSIC off* hear nothing new.
**Honest:** the music part is small and only heard by those who play often. If time is short it is the first of the two to go.

---

## Package 5. The radio's jobs, and the first one: THE SIGNAL (3 hours)

**The player sees and hears.** In the break after wave 2, 5 or 8, three seconds in: a walkie-talkie click, the caption `RADIO: We can hear you, but only just. Get the signal through from the yard.` and the banner under the clock with a count that stays: `SIGNAL  0 / 20 SECONDS  1:28`. A sign stands over the place with the way there (the same sign the loot room's clues have). On the ground there is an amber circle, 12 studs, with a small antenna in it. While somebody stands in it the count goes up; with two or more half as fast again. The horde hears it: one more wall comes toward it at the half. Done: `SIGNAL DONE`, $60 and 75 XP for everybody in the round, and the supply drop lands in the circle. Not done in time: `RADIO: We lost you. We will try again later.` and nothing more.

**Where.**
- `JobService` (server/Events): one job at a time. State `none, soon, on, ended`. Listens to `phaseChanged` for the breaks after `Jobs.After = { 2, 5, 8 }`. Which job: the first of a shuffled list of `Signal, Power, Nest` that has a place now; never the same twice in a round while another fits. **No place for any: no job**, and `RandomEventDirector:forceEvent("BonusObjective")` (736) with the next wave, if none has run: the kill goal needs no place, so every map and every round has something.
- Its end: `min(Jobs.Most[slot], start of the next boss wave - 6)`. With the table above 90, 100 and 110 seconds.
- A job module has the shape of an event module (`supported, start, update, stop`), so whoever knows `Events/Events/BonusObjective.lua` can write one.
- **Next to the random events, not instead of them.** `RandomEventDirector` runs one event at a time; if a job were one, a round would lose its frights. So `EventConfig` rows get `besideJob: boolean?`, true for rain, fog, storm, the caller, the knocking, the car alarm and the lamps, and `eligible` (229) refuses the others while `JobService:isOn()`: the bonus, the drop, the broadcast, the surge and the two blackouts. If one of those runs already when a job is due, the job waits up to 15 seconds and then skips this slot.
- Places: `OpenGround.reached(50, 160)` (289; ready since the prep because Last Light asks for them) for maps with a sky. For maps with a roof: a free item pad 40 to 140 studs away, `ItemPlacer:isPadFree` and `reservePad`, asked for a path as `OpenGround`'s own `walk` does (make that function public). Keep off the workbench (`GunBench:isNear`), Wally, a flare and the boards.
- `Jobs/Signal.lua`: `LightMarks.ring` (144) and `word`, an antenna out of eight parts, the count by `dt`; `DirectorService:callSurge()` (2178) at half; at the end `SupplyDrop.start({ state = {}, marker = part, quiet = true })`, exactly as `EveryManService.makeDrop` does (615), taken away 60 seconds later.
- `JobGuide.lua` (client): gives a `CampaignGuide.Step` from `FL_JobGoal` and the attributes. `Signpost.step` (575): `CampaignGuide.read() or JobGuide.read() or ClueGuide.read()`. The clue's card on the left stays, so nobody loses the loot room.
- Pay: `EconomyService:award(player, 60)` for those taking part (`BonusObjective.isTakingPart`, moved into `Support`), `StatsService:credit(player, "bonus", 1)`, which already is 75 XP.

**Numbers.** 20 seconds: longer than a break, so it is always done under pressure, and short enough for somebody alone; alone 14. $60 a job is about a fortieth of a won round. The words are neutral about help: the radio never says that somebody is coming or that nobody is (the rule from Campaign, kept here).
**Switch:** `Jobs.Enabled`, `Jobs.Signal.Enabled`.
**Needs:** 0.
**Tested by:** `classic80_jobs.luau` with 1, 4 and 8 players on all four maps: three jobs, all over before the boss wave, no event with a banner beside one, frights still drawn (count over 20 rounds with and without); done, not done, everybody dead in the middle, a pause in the middle, the map voted again. Scene `classic80_job_banner` on phones: banner, sign, countdown and boss bar.
**What can go wrong.** *Phone:* the counter does not stay up there but comes at the start, at each quarter and for the last ten seconds, which is `EventController`'s own rule: fine, the sign stays. *Speed:* one circle, one distance check per player ten times a second, one path at most per slot. *Cheats:* standing in the circle is the server's own measuring; a teleporter wins 20 seconds of standing. *Alone:* walking 100 studs away from a good corner is the hard part: not in the wave of a boss, and the wall at half is a player's own size already (`BatchAlone`).

---

## Package 6. THE POWER (3 hours)

**The player sees and hears.** From the prep on a yellow generator with two floodlights on a mast stands somewhere on the map, humming, and lights up 45 studs round it. It is the first place strangers will walk to at night, and that is meant. When the job comes the hum chokes, the lights flicker and are out, with the sound a lamp makes. On maps with lamps those within 160 studs go too. `RADIO: The generator is down. Somebody get it running before they find you in the dark.` Banner: `POWER  0 / 1  1:30`. At the generator: HOLD USE, `START THE GENERATOR`, 8 seconds; two who hold it are faster; let go of, the rest stays done. It coughs at every quarter and the lamps try. Then it catches, the lights strike on, and everybody within 25 studs has full ammunition. $60 and 75 XP for all.

If nobody does it: it stays dark until the next job slot or wave 13, then it comes back by itself with a cough. Not doing it is dark and nothing worse.

**Where.**
- `StationModel.lua`: the lamp mast from `Assets/WorkLightModel.build()` (its lights are built off; four lenses, two SpotLights, one PointLight), beside it an engine block of about fifteen parts in the same paint. If the owner's own `Generator 1` stands on the map it is **not** used: those are the loot room's.
- `Jobs/Power.lua`: `prep` puts it up (place as in package 5, 60 to 140 studs from the start, only when `Power` can be drawn this round), `start` puts it out, `Support.mains()` and `Events/Blackout`'s own way of switching for the map's lamps (`{ light, wasOn }`, put back exactly, a broken lamp left alone). **Do not start the event Blackout**: its end wakes every sleeping nest (`SleeperService.onEvent`).
- `AtmosphereService:setWeather("Blackout")` while it is out, if no weather is on.
- The hold: `WorkHolds.offer("FL_JobStation", ...)`, the share kept on the station and shared by all; with n holding each second counts `min(1 + 0.6 (n - 1), 2.2)`.
- Sounds: `Generator.Run` as hum, `Event.LampOut`, `TowerBoard.Cough` at the quarters, `Generator.Start`, `LootRoom.TubeStrike`.
- Ammo: `InventoryService:restock(player, slot)` for both gun slots, once.

**Numbers.** 8 seconds alone is as long as reading this line under fire; a revive is 5. Two people 5 seconds.
**Why a hold and not one of the eight generator puzzles:** a board covers the screen while they come, on a phone all of it, and Zombieville's loot room already asks for five of them. If the owner wants a puzzle here later, `GeneratorController:openFor` and `Generators/Crank.lua` are ready.
**Switch:** `Jobs.Power.Enabled`. Off: no station at all.
**Needs:** 0 and 5.
**Tested by:** `classic80_power.luau`: on a map with and without lamps every light is after the round exactly what it was before (compare all of them); a lamp shot out in the dark stays out and is whole in the next round; station taken away with the round; two holding; a hit breaks it off and the share stays.
**What can go wrong.** *Phone and speed:* one more shadow light for the whole round: SpotLights without shadows, PointLight range 45; two of the three off below graphics level 4 is not something a script can see, so keep it at three lights. *Alone:* one hit starts the hold again from where it was, so it can be done in pieces. *Griefing:* nobody can put it out.

---

## Package 7. THE NEST (1 to 2 hours, only if 5 and 6 are done)

A nest is laid 60 to 120 studs away and the radio says it: "Something is asleep near you. Do it now, before they wake up." Banner `NEST 0 / 6`. Killing all of them counts, whether they woke or not; quietly pays the same.
**Where:** `SleeperService.layNest` gives back the nest but only `forceNest` is public (849, answers a boolean): add `layFor(count, near, far): Nest?` and a signal `nestMember` when one of it dies. Everything else (breathing, waking, giving up) is there.
**Numbers:** 4 alone, 6 for a team, 8 from five players on; inside `DirectorConfig.Sleepers`' own ceilings.
**Tested by:** `classic80_nest.luau`: laid, counted down, woken by a shot, given up by time, the round's end takes it along.
**Risk:** the sixty Commons at once are a ceiling: with eight players in wave 9 there may be no room. Then `supported` says no and another job is drawn.

---

## Package 8. Boards: the server's half (3 hours)

**The player sees and hears** (with package 9). Planks lean at one end of the workbench. While it is quiet: HOLD USE, `TAKE BOARDS`, 1.5 seconds with a saw stroke, and there are two sets more on your back, three at most. Then in front of an opening: HOLD USE, `BOARD UP`, 2.4 seconds. Four planks go up one after another, each with two hammer blows; let go of, what is up stays, and the next hold goes on from there. Damaged boards: the same hold mends them for one set. Any survivor: HOLD USE on a finished one, `TAKE DOWN`, 1.2 seconds; the set is back on their back if there is room.

**Finding an opening: `Shared/Util/Openings.lua`,** one pure function for both sides, so prompt and server can never disagree:
1. Look from the root part along the body's flat LookVector (not the camera's: the server has no camera). For 2 to 6 studs ahead, in steps of 1, from a point that can be reached in a straight line: a ray to the left and one to the right at chest height, 7 studs each, against anchored, solid parts that are no character, no infected, no pickup.
2. Good: both hit, width together 3 to 10 studs, the two faces look at each other (normals' dot under -0.85), and the same at knee height. The narrowest step wins.
3. Floor under the middle, no more than a kerb higher or lower than the player's.
4. Refuse, each with a word for the prompt: a survivor or infected in the box (`SOMEBODY IS IN THE WAY`), boards there already within 4 studs, nearer than 10 studs to a spawn place (`LevelService:getStarts`), 6 to the workbench, 6 to Wally, 6 to a puzzle's doorway or a gate that is still shut (`PuzzleConfig.DoorwayTag`, `DestructionService:isProtectedByName` for either side), 16 to a flare or a job's circle.
An alley or the gap between two cars is an opening too. That is wanted: some maps have few doors one can walk through.

**`BoardService`.**
- `Player.Boards` is only ever written here; everybody starts a round with 0, death and a wipe take them, a dropped connection too.
- The stack: a child model of the bench with the tag `FL_BoardStack`, put up when `GunBench` has put up its own (a new signal there, `GunBench.stood`). `classifyInstance` walks up from the part that is looked at and meets the stack before the bench. `can` asks `GunBench:isOpen()`.
- A set: a folder of four planks (0.35 thick, 0.9 high, gaps of 0.45 so that one can shoot and see through, 0.6 over the floor, top at 5.6, each 0.5 longer than the opening on both sides and turned up to 3 degrees by its own seed). Anchored, solid, group Default, material WoodPlanks, `CanQuery` on.
- They are barricades: new `BarricadeService:add(part, health, onBroken)` and `:remove(part)`, which put a part into the same lists `arm` fills (420 to 450). `arm` runs at `Starting`, before anybody can carry a board, so its `restore` never finds one; `BoardService` clears its own at `Starting` and `Lobby`.
- **The way through.** A solid board shuts the navigation mesh, and a horde without a path walks straight at the wall and stops. So each plank gets a `PathfindingModifier` with `PassThrough = true` and `Label = "FL_Boards"`, and round the set stands one invisible part without collision and query, as wide as the opening and 8 studs deep, with the same label. `InfectedBrain` (589) and `WaveShape` (252) give `Costs = { FL_Boards = 5 }`. So a detour of up to about 30 studs is taken, and otherwise they come through the boards.
- Two parts of a set down is a hole: the last two still stand and still have to go. When all four are gone the folder goes after 3 seconds (the planks that fly are the client's, by `WorldBroken`, as for every barricade).

**Numbers and why**

| | first number | because |
|---|---|---|
| health of a plank | 100, four are 400 | Clinton's own kind of door is 350 (docs/BARRICADES.md). Six Commons do 64 a second: a set holds 6 seconds against six, 37 against one |
| Tank, Metallic, Charger in full run | the whole set in one blow | the owner's Tank is not held up by a plank |
| carried | 3 | one way to the bench for a whole corner |
| taken at once | 2 | prep has 15 to 60 seconds: 3 seconds of holding for a full back |
| standing at once, the team | 6, and 2 more for each player over four | about fifty parts at the most |
| alone | the same | he needs them more: five zombies are his horde |
| price | nothing | the time and the walk are the price. Dollars here would be a tax on strangers who play for the team |

**Switch:** `Boards.Enabled`. Off: no stack, no prompt.
**Needs:** 0. Touches `BarricadeService` (package 10 as well, other functions), `GunBench.putUp` one line.
**Tested by:** `classic80_boards.luau`: craft, limit, nail, mend, take down; the opening's rules one by one on the rig's plain map with walls set by hand; a client that sends the hold with no boards, across the map, 20 times a second, with NaN in its position; the round ends in the middle of a hold; replay of the same map leaves no part behind; the count of parts in the map is unchanged. Bots behind boards: how long does a set hold.
**What can go wrong.**
- *In real Roblox first of all:* `PassThrough` with labels and costs is how Roblox describes it, but nobody has tried it in this game. **The first hour of package 10 is a test place with one wall, one door and one board.** Without it: `CanCollide` goes through a group that only survivors and infected meet and the board is left out of the mesh by `PassThrough` alone; if even that fails the horde walks straight, which it does today at every barricade, and only the detours are lost.
- *Cheats:* what counts is the server's own position and look; nothing is sent but "I hold USE on myself". Speed: one set in 2.4 seconds, twenty at most.
- *Griefing:* anybody can take anything down, and nothing goes near the start or the loot room's gate.
- *Everybody in one shut room:* they come through every board at once, the Spitter's pool and the Boomer reach over it, and the last wave's flare is outside. If the bots' balance run shows it is too good: health down, not a new rule.
- *Speed:* the mesh is made anew round each board; not more than two a second for the whole team.

---

## Package 9. Boards: the player's half (2 hours)

- `BoardsController`: `offer()` for the prompt, ten times a second and only while `Boards > 0` or a set is in reach: `Openings.at(root.CFrame)` from the client's own body; then verb and subject, or the words why not. At most 24 rays a scan.
- While an opening is offered: a pale outline of the four planks in it (`SelectionBox`-thin parts, one set, kept), so it is clear where they will go. Not in REDUCE MOTION's way: it does not move.
- The count: a small plank with `x2` beside the hotbar, by the rule of `BackpackController`; on phones over the ability cards by `TouchLayout`. Only while there are any.
- On the back: `CarryVisualService` shows two crossed planks, as it does a medkit.
- The hold's bar, the button for a thumb and the words are `PromptController`'s own and need nothing.
- A tip in `LessonConfig` (rank 45, once): `BOARDS` / `HOLD USE IN A DOORWAY`, the first time one has some. Wally's tour is not changed.
- Sounds: hammer = `Impact.Wood` at 1.25 with a quiet `Impact.Metal`, saw = `Barricade.Hit` slow. A recording of a hammer goes on the list in docs/AUDIO_NEEDED.md.
**Switch:** with 8. **Needs:** 0, 8's `Openings.lua` (that file first, it is one hour).
**Tested by:** scene `classic80_boards_hud` on iphone14, e17, up17, ipad9, ipad10 with real touch, and pcpad: the prompt appears, holds, is let go of; nothing under it; the count is not on the pad.
**What can go wrong.** *Phone:* the prompt is the only button in the middle and it must not come for boards while a medkit or a friend is there: it is the last thing asked. *Speed:* measure the scan with the profiler numbers of the rig; it is skipped in the frame when the ray under the crosshair has found something.

---

## Package 10. They tear it down (3 hours)

**The player sees and hears.** A Common at a board does not claw at the air. Both hands go up onto a plank, it leans back and hauls, twice, three times, the head shaking, and the plank comes off with a crack and flies at you. Two or three work side by side, the others press behind them. From inside one sees the hands come through the gaps.

**Where.**
- `InfectedBrain`, three things:
  1. *They have to see it.* `_blockingBarricade` (1904) is only asked in the direction of the victim (1518). A door round a corner is in the way of the PATH and not on the line to the victim, so a body stands before it and pushes. Ask it for the next waypoint as well (`self.waypoints[self.waypointIndex]`), and while it wanders to a lure.
  2. `_beginSwing` (1566) and `_poseArms` (2032): for wood a Common counts `Attributes.Infected.Tear` instead of `Claw`, and the rig's own attack clip (R15 has one) is not played.
  3. Not more than three at one plank and five at a set: the rest keep their distance by `_takePlace`'s rule, or fifteen bodies stand in one another. A count per part in `BarricadeService`, given back when the swing ends.
- `InfectedMotion.tear(motion, count)` beside `claw` (463), with its own table: up to 100 degrees in 0.12 s, grip, chest in 12 degrees, then the haul: chest back 15 (`MOST`, line 149, caps everything at 18), hands down to 60, head shaking plus and minus 8 degrees, 0.45 s in all. A step for a body further off than `MOTION_DISTANCE` is left out as for the claw. `InfectedPoseController.stepMotion` (866): the third attribute next to `Claw` and `Shoved`.
- Specials keep the claw they have in `InfectedPoses`; the Tank's own swing calls `BarricadeService:damage` with the whole set's health.
- `BarricadeService.breakDown` (564): a fault to mend here. It hides the part's Transparency only. A Decal, Texture or SurfaceGui on a map's barricade stays hanging in the air. `DestructionService` does it right (`collectLooks`, 892; `hidePart`, 961): use that.
- Sounds: `Barricade.Hit` and `Break` exist; a plank coming off is `Break` at 1.2.

**The numbers** stay `BarricadeConfig`'s: a claw of 4 times 3 every 1.12 seconds is 10.7 a second.
**Switch:** `Tear.Enabled`: off, it is the claw of today; the waypoint question stays in any case, it is a fault.
**Needs:** 0; the test with real boards needs 8.
**Tested by:** `classic80_tear.luau`: one body, a wall with a boarded door, the victim round the corner: it reaches the board, brings it down and comes through, in a time near 37 seconds; with an open door 25 studs further it takes that one; five at most swing; a shove and a stagger break it off; a dead one gives its place back. The rig's `server/path.luau` does not know `PassThrough` and needs it (about fifteen lines, in the open test between two cells). `pose_previz.py`-like pictures of the haul for R6 and R15.
**What can go wrong.** *Headshots:* the server judges by its own copy, which does none of this: the head must not go further than the claw takes it (`MOST` in that file caps it). *Speed:* one more block cast per body and swing window, only when there are any barricades (`#armed == 0` answers at once). Measure with 60 bodies and 10 sets.

---

## Package 11. The maps' own wood (2 hours, off until the owner has seen it)

**The player sees.** One stands behind a wooden door or a fence of the map; they tear a board out of it and come through. It is whole again in the next round.

**How it differs from `ArmByMaterial`,** which stays off: that one arms every wooden part of a map as the round begins, 144 in the Backrooms, Clinton's house walls, beds and shelves. `Level/WildWood.lua` arms **one part at the moment a body stands before it and cannot get on**, and only if all of this is true:
- the map is not in `Wild.SkipMaps` (`Backrooms`) nor in `MapConfig.Indestructible`;
- material Wood or WoodPlanks, anchored, solid, visible; volume 3 to 60 studs cubed, thinnest side at most 1.2, longest at most 9 (a door leaf is 14, a fence panel 20, a house wall 200 and more), standing upright (`isFloorLike` says no);
- `claimedBy(part) == nil`: nothing of a puzzle, the loot room, crates, pads, lamps, and nothing the owner tagged as breakable;
- behind it there is floor within 3 studs of this side's, and room for a body: most houses are empty shells, and a hole into nothing would swallow the horde;
- fewer than `Wild.Most = 8` this round.
Then `BarricadeService:add(part, healthFor(part))`. Hidden, not destroyed; put back by the same `restore`.

**Fallback without anything in the place:** nothing has to be changed there. Whoever wants certain parts to break can have the folder `Barricades` as before; whoever wants a part to stay gives it the tag `FL_Keep` (a word in the docs, not needed).
**For the owner's eyes before it goes on:** `studio-scripts/MapAudit.lua` gets a line "wood the horde could tear: N" with the ten largest groups, the way it lists what `ArmByMaterial` would arm. The tester runs it on the four maps and sends the lines.
**Switch:** `Wild.Enabled = false`.
**Needs:** 10.
**Tested by:** `classic80_wild.luau` on a plain map with a door, a wall, a floor, a bed, a crate, a loot room gate and a door to nowhere: only the door goes. Next round: every property of every part as before.
**What can go wrong.** This is the one package that touches the owner's own building. If one door too many falls it looks like a broken map to a stranger from the ads. Hence off, the audit, and eight.

---

## Package 12. Joining, balance, words (3 hours, last)

- All switches on (Wild off), all scenarios of 80a and 80b, then whole Classic rounds with bots: 1, 2, 4 and 8 players, EASY to DEVIL, with bots that do jobs and nail boards and bots that do not. What to look at: the share of won rounds may go up by at most ten points against 80a, and a round without a single job or board must be exactly as hard as in 80a.
- `scripts/economy.py`: the new Dollars and XP ($180, 225 and 150 XP a won round at most) stay inside its bounds.
- Server time with 60 bodies, 10 sets and a job: not more than 0.5 ms over 80a.
- Docs: ARCHITECTURE (the four services), BARRICADES (boards, tearing, wild), RANDOM_EVENTS (what may run beside a job), a page for the testers with what to try first in real Roblox: **a board in a door and a horde behind it.**
- The mode card and HOW TO PLAY may get one line about boards. Nothing else on screen promises anything.

---

# 4. The order

| When | At the same time | Why it does not collide |
|---|---|---|
| First | **0** | everybody waits for it |
| Then | **1** (RoundService, WaveController, StageService) · **2** (StatsService, FindService, CalloutConfig) · **5** (JobService, RandomEventDirector, Signpost) · **8** (BoardService, Openings, BarricadeService: `add`, `remove`) · **10** (InfectedBrain, InfectedMotion, BarricadeService: `breakDown`) | the only shared file is BarricadeService, in functions far apart |
| Then | **6** (after 5) · **9** (after `Openings.lua`) · **4** (AtmosphereService, MusicController) · **3** (after 80a's join, after 2) | |
| Then | **7** · **11** (after 10) | |
| Last | **12** | |

The longest chain is 0, 8, 9, 12 and beside it 0, 5, 6, 12: about eleven hours of builders' work one after the other, 28 to 32 in all, with five at a time.

**Before package 8 is begun:** somebody with Studio tries one board with `PathfindingModifier.PassThrough` in a test place (ten minutes). If nobody can, build it as written and make it the testers' first point.

# 5. If time is short, drop in this order

1. **7** the nest (the radio then has two jobs and the kill goal)
2. **4**, the music half
3. **11** the maps' own wood (it is off anyway; the owner should be told that it waits for his look at the list)
4. **2**, the gold gun (runs and finds are an hour without it)
5. **3** the records
6. **6** the power, only if really nothing else goes. The owner asked for it by name.

**Not to be dropped:** 0, 1, 5, 8, 9, 10. Those are the owner's "ENSURE WE GOT THESE". If even that is too much for one evening, publish in two steps: 0, 1, 2, 4, 5, 6 is whole without a single board; 8 to 11 come after.

# 6. What was looked up and is assumed

- **Known from the code:** all line numbers, the wave clock, the health and damage figures, which maps have lamps (docs/RANDOM_EVENTS.md, line 99 on), that windows keep bodies out, that no map has a `Barricades` folder (docs/BARRICADES.md).
- **Not known here:** how many doorways and alleys one can walk through there are on the owner's four maps (they are only in the place), and how `PathfindingModifier` behaves with this horde in real Roblox.
- **From measurements of others, not repeated:** the bots win 0 of 16 rounds on MEDIUM in 79y. 80a works on that. Boards and jobs make a round easier for whoever uses them, so the balance of 80a has to be done first and package 12 measured against it.
- **The earlier plan is lost.** Its parts Stages, Tease, Music, Streaks, Shouts, GoldGun, Compare, Radio, Drop, Power, Boards, Wild and Morning are in here in this form; WitchSky, Stir, Kits and a turn system of its own are not, because the game has them or does not need them; Drop is the Signal's reward instead of a thing to carry.
