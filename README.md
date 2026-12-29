# Fading Light

A Left 4 Dead 2-inspired co-op zombie shooter for Roblox.

Built quality-first: a small number of systems done properly, rather than a broad
shallow framework. The killing is the product — hit registration, gore, feedback
and pacing get the attention, and everything else serves them.

**Four ways to play.** *Campaign*: work together to light the towers and escape in a helicopter.
*Classic*: survive to the last wave and loot the loot rooms, in fifteen minutes and fifteen
waves. *Every Man for Themselves* is Classic, but you also have to survive the other
players. *Versus* splits the
server in half and lets the other side play the special infected.

---

## What's in here

| System | What it does |
|---|---|
| **AI Director** | Watches how hard the team is being pressed and deliberately backs off, so the next horde lands on a team that just had time to breathe. Pacing, population, special scheduling, boss placement and item placement all flow from it. |
| **Ballistics** | Hitscan with per-region damage (2.5× for the head, half for an arm), penetration, distance falloff, per-shot bloom and deterministic shotgun spread that guarantees tracers land where pellets land. |
| **Gore** | Bodies that fall away from the shot, lose the limb that was hit, or burst into their own pieces, and stay where they land; three-layer blood, wall decals, and hit-stop on kills. The published game shows less: bodies stay whole and there is little blood (`GoreConfig.Ceiling`). |
| **Survivors** | The full L4D health model: temp health that decays, incapacitation, bleed-out, revives, black-and-white, ledge hangs, friendly fire. |
| **Infected** | A common horde built from 13 rig variants, plus the Hunter (pounces and pins), Jockey (rides you and steers), Charger (charges in a straight line you can dodge), Witch (summons the horde and hunts you) and Tank. |
| **Atmosphere** | The round opens at dusk and is pitch dark by wave 7, driven off the round clock rather than a free-running timer — so the light level always reads as how far through the round you are. The title is meant literally. |
| **Gunsmith** | A workbench, in the menu and one in every map: 20 parts for Dollars, paint and charms for Scrip, a name of your own, and a level for every gun that opens the next thing. What is put on a gun is on it everywhere. [`docs/GUNSMITH.md`](docs/GUNSMITH.md) |
| **Inventory** | Everything you own in one place, under the menu's light: the three kits, weapons, cosmetics, name cards, badges and records, with what is new marked once. [`docs/INVENTORY.md`](docs/INVENTORY.md) |
| **A Classic round** | Six parts with a name each, boards to nail up in doorways, jobs the radio asks for, a golden gun some nights, and it gets light when you hold out. [`docs/CLASSIC.md`](docs/CLASSIC.md) |
| **The Long Night** | A season: a dark street with thirty lamps, and a gift under every one that your rounds light. The first one runs until February 21, 2027. [`docs/SEASON.md`](docs/SEASON.md) |
| **Alone** | Wally the Night-Light gets you up when you go down: twice on EASY, once on MEDIUM and HARD, never on DEVIL. Keep him whole. New players press PLAY NOW once and are in a round. [`docs/SOLO.md`](docs/SOLO.md) |
| **What players say** | HOW WAS THAT ROUND? after a few rounds, a note to the maker of the game at any time, and a page only the owner has to read them on. [`docs/FEEDBACK.md`](docs/FEEDBACK.md) |
| **Fair play** | The server counts what looks like cheating, which a bad connection can do too, and never punishes by itself. The owner of the game has REMOVE and BAN on every name in WHO IS HERE. [`docs/FAIR_PLAY.md`](docs/FAIR_PLAY.md) |
| **On the way to Beta** | What the owner presses, and when: [`docs/CREATOR_HUB.md`](docs/CREATOR_HUB.md), an evening of eighteen checks with friends ([`docs/TEST_EVENING.md`](docs/TEST_EVENING.md)), and the day itself ([`docs/BETA_DAY.md`](docs/BETA_DAY.md)). |
| **UI** | A Left 4 Dead HUD in black, white and orange — survivor bars bottom-left, ammo bottom-right, teammate silhouettes through walls, a wave clock up top, and almost nothing else. |

> **Running a playtest?** Start at [`docs/PLAYTEST_ALPHA_80D.md`](docs/PLAYTEST_ALPHA_80D.md):
> everything new, in the order worth trying it. Playing with somebody on another
> device is [`docs/PLAYING_WITH_A_FRIEND.md`](docs/PLAYING_WITH_A_FRIEND.md), from the
> invitation to what to do when one of you drops out.

---

## Getting it running

### 1. Install the toolchain

The project syncs into Studio with [Rojo](https://rojo.space). The pinned tool
versions are in `rokit.toml`:

```bash
# Install Rokit (the toolchain manager), then:
rokit install
```

If you'd rather not use Rokit, install Rojo 7.5+ any way you like — the
[Rojo install docs](https://rojo.space/docs/v7/getting-started/installation/)
cover Aftman, Foreman, cargo and the standalone binaries.

You also want the **Rojo plugin for Roblox Studio**, which you can install from
Studio's plugin marketplace or with `rojo plugin install`.

### 2. Sync into Studio

```bash
./scripts/dev.sh
```

That starts `rojo serve` and, alongside it, watches `origin/<your branch>` and
fast-forwards as commits land. Open Roblox Studio, open (or create) a place,
click the Rojo plugin button, and hit **Connect**. The whole `src/` tree appears
under the right services and stays live-synced — both as you edit locally and as
work lands on the branch from elsewhere, with no reconnect either way.

`rojo serve` on its own is still fine if you are the only one changing files.
The script exists for the case where you are not: Rojo's sync is live, but only
from the DISK, and the disk only moves when something pulls. See
`./scripts/dev.sh --help`.

On macOS, `./scripts/autostart.sh install` makes that happen at login through a
launchd LaunchAgent, so there is no command to run at all. `docs/SETUP_MAC.md`
covers it.

To update Rojo later, `./scripts/update-rojo.sh` replaces the CLI, repins
`rokit.toml`, and installs the matching Studio plugin — the CLI and the plugin
speak a versioned protocol, so updating one without the other is what produces
"protocol version mismatch". `./scripts/rojo-doctor.sh` checks the CLI, the
running server and the plugin against each other when Studio will not connect,
and `./scripts/restart-rojo.sh` restarts the server however it is running.

To build a `.rbxl` without Studio in the loop:

```bash
rojo build -o FadingLight.rbxlx
```

### 3. Press play

The server bootstrap builds a grey-box test map, spawns you with a loadout, and
starts the Director. You should be able to shoot a zombie within a few seconds of
pressing Play. Use **Play Solo** for a quick look; use **Team Test** with 2–4
players to see the co-op systems (revives, silhouettes, the Director reacting to
the team) actually do their thing.

---

## Dropping in your own models

Everything ships with procedurally-built grey-box placeholders so the game is
playable today. Replacing them is deliberately a drop-in, not a refactor.

### Zombie models

Put rigs in `ReplicatedStorage.Assets.Infected.<Kind>/` — `Common`, `Hunter`,
`Jockey`, `Charger`, `Witch`, `Tank` (and the rest of `Enums.Infected`). Each is a **folder**, and if it holds several
rigs one is picked at random per spawn. That's why `Common/` holds thirteen
variants: it's what makes a horde read as a crowd instead of a clone army.

Each rig needs:

- Either R6 or R15 part naming — both work, and the supplied models mix them
- `Motor6D` joints between the parts — **this is what dismemberment cuts**, so a
  rig welded together instead of jointed won't come apart
- A `Humanoid` (any name — the Charger's is called `Zombie`) and a `HumanoidRootPart`

Stats, speeds and behaviour come from `src/shared/Config/InfectedConfig.lua`, not
from the model.

> Free-model rigs routinely ship with leftover scripts named after random
> usernames. Those are the classic shape of a Roblox backdoor. Run
> `studio-scripts/AuditModels.lua` in the command bar — it lists every script in
> your models and flags the `require(<id>)` / `HttpGet` / `loadstring` patterns.
> The game also strips every script from a rig before it enters the world.

### Weapon models

Put them in `ReplicatedStorage.Assets.Weapons.<name>` and the first-person version
in `ReplicatedStorage.Assets.Viewmodels.<name>`, where `<name>` matches the
`modelName` field in `src/shared/Config/WeaponConfig.lua`. That field exists
separately from the code identifier because `(71 Mag) PPSh-41` and `Mk 18 CQBR`
are real model names and aren't valid Luau identifiers. Each needs:

- A `Handle` part
- A `Muzzle` attachment at the barrel tip (muzzle flash and tracers originate here)

Adding a **new** weapon is: add a key to `Enums.Weapon`, add its stat block to
`WeaponConfig`, drop the model in. No new code.

### Maps

Build your level however you like, then tag it with `CollectionService`:

| Tag | Meaning |
|---|---|
| `FL_FlowNode` | Ordered by an `FL_Order` attribute. Defines the level's spline — this is how the Director knows what's "ahead of" the team. |
| `FL_SpawnNode` | A legal infected spawn point. Put these out of the main sightlines. |
| `FL_ItemSpawn` | A candidate pickup spot. Optional `FL_Slot` attribute to constrain what appears. |
| `FL_SurvivorSpawn` | Where survivors start the round. |
| `FL_PanicTrigger` | Touching it starts a panic event. |
| `FL_BossZone` | A Tank or Witch may be placed here. |

No hard-coded positions anywhere. A tagged map works with zero code changes. A
map with fewer than two `FL_ItemSpawn` pads the team can use within 160 studs of
where it starts gets up to four of the game's own there, so a round opens with
something in reach (docs/MAPS_AND_CRATES.md).

### Sounds

**Sound ids live in `src/shared/Config/AudioConfig.lua`, and a few are still empty on purpose.**
Audio asset ids are account-specific and can't be guessed — a made-up number
either fails to load or pulls in somebody else's unrelated audio. So a sound without
one is silent, with one warning per missing id. What is still wanted is in
[`docs/AUDIO_NEEDED.md`](docs/AUDIO_NEEDED.md).

Upload or pick your audio in Studio and paste the ids in. If you're doing it a
few at a time, this is the order that buys the most:

1. **Weapon fire** — by an enormous margin the sound you hear most
2. **Flesh impact** — the confirmation that you connected
3. **Gib / dismember** — the payoff
4. **Special infected calls** — in L4D these *are* the early-warning system
5. Everything else

---

## Tuning the game

Every balance number lives in `src/shared/Config/`, heavily commented with the
reasoning behind it. Nothing is hard-coded elsewhere.

| File | Governs |
|---|---|
| `GameModeConfig.lua` | The fifteen-wave schedule, Versus rules, matchmaking |
| `ClassicConfig.lua` | What a Classic round has beside its waves: the parts, the radio's jobs, boards, the golden gun, the morning, each with its own switch |
| `WeaponConfig.lua` | Damage, RPM, spread, recoil, reloads, falloff, gib bias |
| `InfectedConfig.lua` | Health, speeds, attacks, awareness, spawn cost, gore |
| `GameConfig.lua` | Survivor health model, hit regions, shove, hit validation |
| `DirectorConfig.lua` | Intensity, pacing, population, specials, bosses, difficulty |
| `GoreConfig.lua` | The gore scoring formula, dismemberment, what each kind of kill looks like, the blood's color, budgets by device |
| `UITheme.lua` | Every colour, font, size and timing in the interface |
| `AudioConfig.lua` | Sound ids and mixing |

A few worth knowing about:

- **`GameConfig.HitRegionMultipliers`** (head 2.5, chest 1, leg 0.6, arm 0.5) is what makes
  aiming the skill expression. One rifle round to the head drops a plain Common, and it
  takes three to the chest or five to an arm. Swings have their own table beside it.
- **`GameModeConfig.Waves`** is the shape of a whole round. It's validated at boot
  to total exactly `Classic.TotalDuration`, so if you change a wave's length you
  must change another to match — the timer and the waves can't drift apart.
- **`GameModeConfig.Matchmaking.LobbyCountdownDecided`** and **`LobbyCountdownAlone`** are the seconds to the next round
  once everything is voted for (8, and 5 alone). At 20 they do nothing.
- **`GameModeConfig.Versus.OwnLine`** is a zombie player's own health on the glass.
- **`GameConfig.Interaction`** keeps USE from reaching through walls (`WallsClient`, `WallsServer`) and has a press that did
  nothing say why (`SayWhy`).
- **`DirectorConfig.Pacing`** min/max dwell times control the rhythm inside a
  wave. Shortening `Relax` makes it relentless; lengthening it makes it tense.
- **`GoreConfig.Scoring`** decides when a body ragdolls, loses a limb, or comes
  apart entirely. `GibScore` is the dial for how visceral the game is. Two kills
  never burst it whatever it says, when the body is one that can lose a limb: a
  bullet through the head takes the head off, and no shotgun bursts it from past
  `ShotgunGibRange`. (The Boomer and the Bacteria Monster can only burst, and still do.)
- **`GoreConfig.Fall`, `.Tear` and `.Leaving`** are how a body falls, how its pieces
  fly, and how it goes. If bodies slide, raise `Fall.Friction`; if they turn over,
  lower `Fall.Spot`.
- **`GoreConfig.Budget`** ceilings are not optional — they're what keep a
  46-zombie horde from tanking the framerate.
- **`GoreConfig.BloodStyle`** is `"Red"` or `"Green"`, for every drop that comes out of a
  zombie. **`GoreConfig.Ceiling`** is the most gore this place allows, whatever a player
  picks in SETTINGS: `"Full"`, `"Toned"` or `"Clean"`.

---

## Development

```bash
./scripts/check.sh          # format, syntax-check, and cross-reference audit
./scripts/check.sh --check  # verify without writing
python3 scripts/audit.py    # the audit on its own
```

`check.sh` runs StyLua for formatting and parse errors, then `audit.py` for the
class of bug that only shows up at runtime: a remote that is not in the manifest,
an enum key that was renamed in one file and not another, an attribute or service
looked up under a name nothing registers, a Humanoid found by name rather than by
class. It also reports remotes that are fired with nothing listening, or listened
for with nothing firing.

Architecture, module contracts and the rules the codebase follows are in
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).
