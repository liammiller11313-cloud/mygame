# Maps, Items and Ammo Crates

## Where the maps go

```
ServerStorage/
└── Maps/
    ├── Zombieville
    └── Clinton
```

**Not Workspace.** Only the map being played is in the world at any moment —
that's what makes swapping between rounds fast, because the replacement is
already assembled in memory and loading it is a reparent rather than a rebuild.

The model name must match exactly: `Zombieville` and `Clinton`, matching the ids
in `src/shared/Config/MapConfig.lua`.

> If you leave a map in `Workspace.Maps`, the game moves it to `ServerStorage.Maps`
> for you on startup and prints a line saying so. That's a convenience for a map
> you're mid-way through building, not the intended home — leaving it there would
> mean the world contains two of every map.

### Adding a third map later

One entry in `MapConfig.Maps` and a model in `ServerStorage.Maps`. No code. It
joins the vote automatically.

### Tagging a map

**Run `studio-scripts/TagMap.lua` in the Studio command bar. That is the whole
job.** It reads the geometry and writes every tag the level system needs.

Until a map is tagged, the game runs entirely on fallbacks: the Director cannot
tell what is ahead of the team so it spawns purely by distance from whoever it
can see, items scatter instead of stocking the route, and survivors start in a
ring wherever the fallback picks rather than where a round should begin. It is
playable and it is noticeably worse.

What the script does: it casts a downward ray over a grid across the map, keeps
the cells with standing room, finds the largest connected walkable region, and
measures the longest route across it. On a street map that route lands on the
street, because the buildings were never walkable cells. Everything else is
placed relative to that route.

| Tag | Where it puts them |
|---|---|
| `FL_FlowNode` | along the route, ~42 studs apart, numbered with `FL_Order` |
| `FL_SurvivorSpawn` | four spots at one end of it |
| `FL_SpawnNode` | 22–110 studs off the route, evenly along it — alleys, side streets, back rooms |
| `FL_ItemSpawn` | four round the survivor spawns, 12–45 studs out, then 18 evenly along the whole route, 6–55 studs off it; their tops flush with the floor |

All of it goes on ground somebody can walk to from the route, so never on a roof
or a treetop. The Output says how it came out: how many item pads are near the
start, and the longest piece of the route with none.

> **A map under one big ceiling (the Backrooms).** The largest open floor on a map
> like that is the *top* of its ceiling, and before alpha62 that is where every
> tag went. The script now looks underneath anything named `Ceiling`, `Roof` or
> `Wall` (*Naming a surface nothing may spawn on*, below; the one-E `Celing`
> counts), and in there it keeps to its own side of the walls. A ceiling with any
> other name it cannot tell from a floor. It then warns in yellow, as long as the
> map has SpawnLocations to compare with: name the part, or the model it is in, and
> run it again.

Everything it creates goes in one `FL_Nodes` folder inside the map. Re-running
deletes the previous folder first, so it is safe to run twice, and deleting that
folder undoes it completely. It never touches, moves or modifies a part of your
build.

**Which end the round starts at** is the one thing the geometry cannot tell it.
It pins the start to the end of the route nearest the world origin and prints
both endpoints when it runs — so if the team spawns at the wrong end of the
street, set `REVERSE_ROUTE = true` at the top of the script and run it again.
The same map gets the same tags every time you run it.

> **If you tagged a map before alpha62.** The item pads and the infected nodes
> were picked in whatever order the script's table handed the cells over, which
> has nothing to do with where they are. They came out in clumps with long
> stretches of bare route between them, one in ten or so landed on a roof or a
> treetop, and nothing aimed any of them at the start: Zombieville's first item
> pad is 468 studs along. Running it again fixes all of that. It is worth a look
> first at what you would lose: a run replaces the whole `FL_Nodes` folder, nodes
> you dragged by hand included, and the old script did not always measure the
> route from the same place either, so the first new run can put the start at a
> different end. You do not have to: the game now lays its own pads near a spawn
> that has too few (*Pads near the spawn*, below), and with those there are more
> items out than after another run (*What to expect*).

Treat it as a first pass, not a level designer. Open `FL_Nodes/Flow`, look at
where the chain went, and drag nodes that landed somewhere silly — the order
comes from `FL_Order`, not from position, so moving one can never break the
chain. Same for the spawn nodes: the script only knows "off the route", it does
not know that one of those alleys is visible from the whole street.

`FL_BossZone` and `FL_PanicTrigger` are not written automatically. Both are
authored decisions — where the Witch should be, which doorway starts a panic
event — so tag those two by hand when you want them.

### Restock sections

The `FL_ItemSpawn` pads are what the Director restocks: once at prep, after a
wave when that wave's item roll comes up, when somebody buys an Airdrop, and
when a map's puzzle is solved (Clinton's vault, Zombieville's grid, the
Backrooms fuses, the Crossroads beacons). A restock puts 2–5 items (nearer 5
for a hurt team) on the empty pads of each **section** near the team. If no
section is near enough, the nearest one gets them.

A section is one top-level model or folder of the map that has pads in it, so
on a hand-built map one area (a shop, a yard, a stretch of street) is one
section. The pads the game lays itself near a bare spawn are one more (*Pads
near the spawn*, below). **A container whose pads run along more than about 240
studs of the route, and that holds more than five of them, is cut into stretches
of about 160 studs**, each its own section
(`DirectorConfig.ItemPlacement.ItemSectionSpan`).
Five or fewer stay one section however the route bends through them, because
one restock can fill them all (`MaxItemsPerSection`). TagMap's `FL_Nodes`
folder is cut on any map with a route longer than that: on an 812-stud route
18 pads restock as about five sections, and the Output says so under the
line that counts them when the map loads, with that map's own numbers:

```
[LevelService] "FL_Nodes" holds 18 item pads along 767 studs of the route, so it restocks as 5 sections of about 153 studs (DirectorConfig.ItemPlacement.ItemSectionSpan is 160)
```

What counts as near the team depends on the kind of section:

- **A whole container** is stocked when the survivor furthest along the route
  has reached it, or is within 240 studs of reaching it. Everything behind that
  survivor counts, so a team spread along the whole of a hand-built map sees
  most of it restocked at once.
- **A stretch** is stocked when any survivor is in it or in the stretch next
  to it along the route, ahead or behind: the stretch each survivor is in and
  one either side. A team at the start of the route (where every round begins)
  gets the first two stretches; a team further along gets three. A survivor
  short of the first pad **on the whole map** counts as in the first stretch
  however far off it is, and one past the last pad on the map as in the last:
  there is nothing else for them to be near. A container in the middle of the
  map reaches only 240 studs past either end of itself, because it may be cut
  too: a team at the spawn is nowhere near a hand-built street of six pads along
  300 studs, halfway along the route. Not everything behind the furthest
  survivor, because a route can double back on itself. Crossroads' starts by the
  Tower and ends by Black Rock, about 160 studs apart, so one survivor who walks
  over to Black Rock is near the end of the route: they get the last two
  stretches, the team at spawn gets the first two, and the stretches in between
  wait until somebody is near them.

A section whose pads are all claimed for the round is left out. Wally's pad,
and in Campaign the pads under each light tower and at its puzzle spot, are
claimed at prep, and Wally and the first tower both stand within about 160
studs of the start, so they can take every pad of the team's own stretch. When
that leaves nothing near the team, the nearest section that can take
something gets the items instead.

#### Pads near the spawn

**A map with fewer than two item pads the team can use near where it starts gets
four of the game's own**, laid as the map loads (`Level/StartPads.lua`). So every
round starts with something in reach, and a survivor who died and comes back at
the spawn has something there too. The numbers are
`DirectorConfig.ItemPlacement.SpawnPads`'.

- **Near** is within 160 studs of the first survivor's spawn, along the route and
  in a straight line, whichever is longer: one stretch, and as far out as Wally or
  the first light tower can be.
- **Two**, because Wally sits on a pad near the start every round and nothing else
  is ever put on it. A map with one there opened three rounds in four with nothing
  in reach.
- **A pad the team can use** is one it can get at. A pad more than 8 studs over the
  floor the team starts on, or over the route beside it, does not count, and nor
  does one lying on a part named `Ceiling`, `Roof` or `Wall`. It is still a pad:
  a restock near it still puts something up there.

They go 12 to 45 studs from the spawn, at least 16 apart, on level open floor that
is reached on foot from the spawn, round things and through gates and doors but
never over a wall: never on a spot a survivor spawns on, in a doorway or on its
threshold, under water, on or inside a prop, or up on a roof, and in sight of the
spawn where there is room. A corridor will do when there is nothing wider. The
same map gets the same ones every time. A tight start gets fewer.

**Where a start has no floor like that, it gets the best there is.** Crossroads
got none up to alpha63. The game now looks again, less strictly each time, until it
has at least two:

1. as a survivor's legs go, up a jump and down as much, on floor that is not
   anchored, not level, overgrown, in shallow water or under a low beam. A model
   called `Wall`, `Roof` or `Ceiling` counts as floor when the team itself starts
   on it;
2. closer in, down to 4 studs from where somebody spawns: round the edge of a
   tower top, in the corners of a closet;
3. and on the ground below, when each spawn is up on a stand with room for nobody
   else.

It never puts one where a survivor cannot get through to, nor on a spot somebody
spawns on. A team with no floor under it, or with no room on it for anything else,
gets none, and the Output then asks you to place some.

They are one more section, so every restock tops them up with its own 2–5 items,
on top of what the map's own pads get. Nothing else ever uses them: Wally, the
light towers and their puzzles look only for `FL_ItemSpawn`. If one of those (or
a turret) ends up standing on a pad anyway, that pad stays empty until it has
gone.

When it happens the Output has one line for it:

```
[LevelService] Zombieville: its nearest item pad is 468 studs from where the team starts, so the game laid 4 automatic pads round the spawn, up to 25 studs out (FL_SpawnPads). That does the job. To choose the spots yourself instead, ...
```

When the strict search could not lay all four, the same line says what it turned
down, counted, and what the team starts on:

```
... That does the job. There was no open, level, anchored floor for them, so they are on the best there is (177 places looked at: 155 not anchored, 22 too near a spawn; the team starts on Tower/Part, which is not anchored). To choose the spots yourself instead, ...
```

| It says | It means |
|---|---|
| not anchored | the floor is a part with Anchored off, whether or not it is joined to something |
| over a drop, up a step too high | more than 4 studs down, more than 2.5 up |
| behind something | a wall or a prop stands between it and the spawn, at knee or chest height |
| called Roof, Wall or Ceiling | see *Naming a surface nothing may spawn on* |
| not level | the floor two studs out is more than 0.75 studs higher or lower |
| taken up by something | a prop, a bush or one of the map's items is there |
| too low to stand in | something solid less than 7.5 studs over the floor |
| against a wall, in a doorway, boxed in | no room for an item, or it would be in the way |
| too near a spawn | within 12 studs of a spot somebody spawns on |

**There is nothing to fix.** To choose the spots yourself all the same, tag two or
more flat parts `FL_ItemSpawn` within 160 studs of the spawn, along the route, and
the game lays none. Running `TagMap.lua` again puts four there too, but it replaces
`FL_Nodes`, and the map then has fewer items out than with the game's own pads: its
four share the route's first stretch, where the game's are an area of their own.
`studio-scripts/MapAudit.lua` says which maps this happens on, and what part the
team starts on there, without pressing Play. Never tag anything `FL_SpawnPad`
yourself: that one is the game's own. To switch it off for every map, set
`SpawnPads.Enabled = false`.

#### How it got here

Before alpha59 the whole folder was one section, so a restock put 2–5 items on
pads anywhere along the route, mostly far from the team. Now the stretches near
the survivors get 2–5 each, as many as each has free pads for (a TagMap
stretch holds about three or four).

Up to alpha60 a stretch was stocked when a survivor stood within 240 studs of
the *average* of its pads' places along the route. That reaches one stretch
either side of a survivor in the middle of one, but the team starts every
round at the very start of the route, short of the first pad, where the second
stretch's average is about 250 studs away. So most prep restocks, and every
breather restock for a team holding near the spawn, stocked the first stretch
alone, which is also where Wally's pad and the first light tower's are
claimed. In a playtest, Crossroads began a Campaign round with 1 item on its
18 pads and Zombieville still had 3 at Classic wave 4. Counting stretches
instead of studs fixed it. With the team at the spawn, about 5 to 6 items go
out at prep instead of about 3, and a breather that restocks after the team
has emptied the shelves puts about 5 back (about 8 for a team further along
the route, where three stretches are near it).

In alpha61 that worked on Crossroads and not on Zombieville, which still had 3
at Classic wave 4. Its first pad is 468 studs along the route, and a survivor
more than 240 short of a container's first pad was near none of its stretches,
so every restock fell back to the nearest section, the first stretch, alone.
The ends of the map have no such limit now, and the spawn gets pads of its own.

#### What to expect

With the team at the spawn, worked out by running the real restock code, with
the pads Wally and Campaign's towers claim, on made-up maps tagged by the real
`TagMap.lua`. A round opens on what prep put out: nothing restocks between prep
and wave 1.

| | Prep and wave 1 | Classic wave 4, nothing taken | A restock with the shelves emptied |
|---|---|---|---|
| **Zombieville as it is tagged now** (18 pads, the first 468 studs along) | about 8 to 11 items, 3 or 4 of them round the spawn (was 3, the nearest 468 studs off) | about 10 to 12, all 4 spawn pads full (was 3) | about 8 to 11 |
| **Crossroads as it is tagged now** (18 pads, five stretches, fewer than two near the start) | about 8 to 10 items, 3 or 4 of them round the spawn where there is room for all four pads (4 to 6 up to alpha63, when it got none) | about 9 to 12 | about 8 to 10 |
| **Any map run through TagMap again** (22 pads, four of them at the start) | about 5 to 7, two or three of them round the spawn | about 7 or 8, 3 or 4 of them round the spawn | about 5 to 7 |

A map tagged like Crossroads whose Output has no line about automatic pads puts out
3 or 4 items fewer than that row, and none of them has to be near the spawn. Campaign
puts out within an item of Classic's prep on every row. These are what most rounds
land on, not limits: a section rolls 2 to 5, and a hurt team rolls nearer 5.

A breather restocks only when its wave's item roll comes up (`itemDropChance` in `GameModeConfig`,
50 to 90% by the wave). In Classic the breaks after waves 3, 6, 9, 12 and 14 end a part of the round
and always restock, unless the night's modifier has no restock at all. A restock never takes anything away: it puts its
roll on the free pads near the team, so shelves nobody empties fill up to
their last free pad and then get nothing new. To see what a restock does on a
real map, section by section, use the `Restock` test switch
(docs/RANDOM_EVENTS.md, *Studio test switches*).

A map with no route (no `FL_FlowNode` parts) is never cut: every container is
one section and every restock reaches all of them.

---

## A map with its own music

Drop a `Sound` into the map model and it is adopted on load: looped, moved into
`SoundService`, played, and scaled by the map's `musicVolume` if it declares one.
By default it is a **bed** — it plays *under* the wave soundtrack, and the two
are mixed.

On one map that is wrong. The Backrooms is a place whose whole character is a
room tone nobody wrote a melody over, and a horde cue rising through it turns it
into a level in an action game. So its definition sets:

```lua
replacesMusic = true,
```

and the round soundtrack stands down for it.

| | On a normal map | With `replacesMusic` |
|---|---|---|
| Ambient / Buildup / Horde | plays | **silent** |
| A panic event's override | plays | **silent** |
| Tank & Witch themes | plays | **plays**, and the map's Sound ducks under it |
| Victory / Defeat stings | plays | **plays** |

What is kept is the point: a boss arriving is the one thing the music says that a
player cannot see coming, and the end of a round is a moment rather than a mood.
The Backrooms' own finale — the Bacteria Monster — is in
`InfectedConfig.PeakBosses`, so it raises the boss theme like a Tank does.

The map's Sound is ducked under a boss theme by the same amount the wave beds
already were (`AudioConfig.Mix.DuckMusicOnTank`), and follows the player's music
slider — on a map where this Sound *is* the music, somebody who turned the music
down and still heard it has been ignored.

A `Sound` on a **part** is a different thing, and is left where it is: it is what
that place sounds like, and it plays from there. The game does not start or loop
it, so it needs `Playing` and `Looped` on. It follows AMBIENCE in SETTINGS, unless
you gave it a `SoundGroup` of your own, which is then the only thing that turns it.


## Naming a surface nothing may spawn on

A raycast cannot tell a floor from a ceiling. Both are flat, both have an upward
normal from the side you hit them, and **the top of a wall is the best-looking
floor in any map** — which is how a Tank ended up standing on the roof of the
Backrooms.

The Director has geometric guards for this (a height band, an overhead-cover
test, a check that the floor belongs to the loaded map) and every one of them is
an *inference*. Naming the thing is the answer that cannot be fooled.

**Name a part, or any model it sits inside, one of these and nothing will ever be
spawned on it:**

| Name | Also matches |
|---|---|
| `Ceiling` | `ceilings`, `CEILING`, `Ceiling_01` |
| `Celing` | the one-E spelling, because a real map in this game uses it |
| `Roof` | `roofs`, `Roof 2` |
| `Wall` | `Walls`, `wall`, `WALLS` |

Case, spaces, punctuation and a single trailing `s` are all folded away first —
the same rule item folders are matched by.

### It checks the ancestors, which is the part that matters

A building's roof is usually a model called **`Roof`** full of parts named whatever
the artist felt like. Testing the part alone would answer nothing. Testing the part
*and the models above it* answers all of them from the one name, so you do not have
to rename anything inside it.

**A folder or model straight under the map is the exception.** Its name says how you
file the level, not what every face in it is. The Backrooms keeps its geometry in one
called `Walls`, and when that counted, the map had no floor anywhere and not one
zombie on it. So name the models *inside* a container like that, or the parts. The
Campaign's own search for floor (`ModelKit.blockedSurface`) makes the same exception on
the Backrooms, or not one light would find a place there.

```
Backrooms
  Floor              <- bodies stand here
  Celing             <- nothing is spawned on top of this part
  Walls              <- how the level is filed: says nothing about what is in it
    section
    sections
  wall, wall, wall   <- nor on top of any of these parts
```

`TagMap.lua` and the game's own item pads read the names the same way, except that
`TagMap.lua` takes a `Roof` or `Ceiling` straight under the map at its word too.
Campaign's towers, landing and puzzles still count every level, so on a map Campaign
plays keep the floor out of a top-level `Walls`, `Roof` or `Ceiling`.

### What it does not do

It does not change collision and it does not stop a survivor **walking** onto
something they can reach. It answers one question — *may a spawn be placed
here* — which was previously being answered by guessing. Make `Floor` collidable
and both zombies and survivors will stand on it; that half is Roblox's, not the
game's.

A map that names nothing still works. It gets the geometric guards and nothing
worse.

## No red cross in a map

A red cross on white, or on anything light, is not a sign for medicine. It is the
emblem of the Red Cross. The law of nearly every country keeps it for ambulances and
field hospitals in a war, so that nobody shoots at them, and that is why it may not
be in a game or in its ads: other games had to take it out again. The same goes for a
red crescent. A white cross on red is no way out, because those are the arms of
Switzerland. **A white cross on green is the sign for first aid, and everybody may
use it.** So are a plain white or amber cross on something dark, and the words FIRST
AID or MEDIC.

So the server looks a map over as it goes up, before anybody sees it
(`src/server/Level/RedCross.lua`). Red parts that together are a plus standing
upright are painted: **white** where what is behind them is dark, **green** where it
is light. It goes by the shape alone: two bars, five squares, one union or mesh, on a
wall, a slope or a flat roof. The map in ServerStorage keeps its colors, and the
Output says what was painted:

    [RedCross] 2 red cross(es) in Zombieville painted over, for this game only: Workspace.CurrentMap.Zombieville.Tent.Cross and 1 more part(s) (green), ...

What stays red: an X on a door (its arms do not run upright), beams, stripes, window
frames, lattices, roofs, a T or an L, a cross with one long arm. On a floor or a flat
roof there is no upright, so a red X lying there counts as a cross.

Two things it cannot see:

- **A union or mesh whose CollisionFidelity is Box or Hull.** Its shape is hidden even
  from the game's rays. Give it `Cross` for a name, or set it to Default.
- **A picture**: a decal, or the texture of a mesh. Write its number into
  `PictureConfig.Emblems` (`src/shared/Config/PictureConfig.lua`), with the number of a
  clean one beside it, or with nothing to have it taken off.

`studio-scripts/CheckCrosses.lua`, pasted into the command bar while not playing, goes
over the maps and Assets and lists the crosses, what may be one, and the pictures
worth looking at. It changes nothing.

## Items in the map

Five folders inside **each** map, one per item:

```
Zombieville/
    Medkits/
        Medkit 1 ... Medkit 11
    Pain Pills/
        Pain Pills 1 ... Pain Pills 9
    Adrenaline Shots/
        Adrenaline Shot 1 ... Adrenaline Shot 7
    Molotovs/
        Molotov 1 ... Molotov 6
    Pipe Bombs/
        Pipe Bomb 1 ... Pipe Bomb 7
    Hazardous Wastes/
        Hazardous Waste 1 ... Hazardous Waste 7
```

**You don't tag anything.** Same rule as the crates — the game finds each folder
by name when the map loads and does the rest. Naming is forgiving: `Medkit 3`,
`Medkit3` and `medkit 3` all work, and `Pain Pills`, `pain pills` and `PainPill`
all find the same folder. The counts above are what you have; nothing enforces
one, and a model with no number on the end just keeps its place in the folder.

**They glow through walls when you are near one.** Every pickup carries the
`FL_Pickup` tag and the client outlines the nearest few in item colour — which
matters most for the small ones, since a pill bottle on a dark floor has no light
of its own. (Until 2026-09-05 this only worked for items the Director dropped:
the scan looked at the top of `Workspace` and a map's items are three levels down
inside the map model, so the ones placed by hand were the only ones in the game
with no outline on them.) Your models are filled with that colour as well. The ones
the game builds itself get only a light wash of it, as the enchantment books do, so
their own colours show: `LIGHT_FILL` in `Effects/OutlineController`.

**Your models are the game's models.** These folders are not only *where* the
items are — they are what the items *look like*, everywhere. When the Director
drops pills on an item pad partway through a wave, it copies the model standing
in your map rather than building its own. A molotov in a hand, lying on a pad,
and turning over in the air is the same object all three times. Change the prop
in the map and the whole game changes with it; there is no second copy to keep
in sync.

> If a folder is missing or misnamed, the server says so by name at boot and
> lists what folders the map *does* have. Pills and adrenaline fall back to a
> built-in model so the Director's item flow keeps working; a **medkit does
> not** — no map kit means no kit, because your model is the only medkit the
> game has.

> **A model with no parts in it is skipped**, with one warning a server naming
> it: `Medkits/Medkit 1 in Zombieville has no parts in it, so there is nothing
> there to take and the game leaves it out.` The other medkits work and nothing
> breaks: there is one fewer on the map. To clear the line, stop the game, find
> the model under `ServerStorage > Maps > Zombieville > Medkits` and delete it, or
> copy the parts of another medkit into it and move them to where it should stand.
> An empty model is never used as the item's look; the first one that does have
> parts is. Until alpha59 an empty first model was, and since the game cannot
> build a medkit out of nothing, no medkit appeared on any item pad, supply drop
> or tower cache on that map.
>
> If the model does have parts in Studio, check their **Archivable** box: the
> game plays a copy of the map, and a copy leaves out every part with
> Archivable off, so a model whose parts all have it off arrives empty and
> gets the warning above. A model whose own Archivable is off is left out of
> the copy altogether: it is simply missing in the game, with no warning, and
> the `[MapItemService] N spawn point(s)` line counts one fewer.

The whole contract lives in `MapConfig.MapItems`, one entry per family, if you
want a fourth.

### How throwables behave

Molotovs and pipe bombs are placed in the level rather than handed out by the
Director, and that is the point: a throwable on a shelf is a reason to go and
look at the shelf. It is the cheapest thing a level can do to make its own rooms
worth walking into.

- **Walk up and take it.** It fills your Throwable slot and you can see it in
  your hand — yours and everyone else's.
- **Swap freely.** Picking up a pipe bomb while carrying a molotov drops the
  molotov where you are standing, as your own model, for somebody else to find.
- **Throw it** on your normal throw input. The object turning over in the air is
  the same model.
- **The spawn point refills after it is thrown** — not after it is picked up.
  Forty seconds for molotovs and pipe bombs, sixty for hazardous waste. Faster
  than a medkit and there are more of them, because throwables are meant to be
  *spent*: one somebody is saving for later is one doing nothing.

### The three of them do different jobs

| | |
|---|---|
| **Pipe bomb** | draws the horde to it, then kills what came |
| **Molotov** | denies a place with fire |
| **Hazardous waste** | draws the horde to a place and *holds* it there |

The waste is the one you throw **before** the wave rather than at it. Its leak
runs for fifty seconds, so it is still pulling when the thing you put it down
for arrives: bait a corridor you are not defending, buy a route to the safe
room, or feed a crowd into a molotov you already threw. It coats nobody,
deliberately — a leak that turned the nearest survivor into the target would be
doing the Boomer's job, and worse than the Boomer does it.

Sixty seconds to respawn rather than forty, because a fifty-second zone on a
forty-second clock is one player keeping a permanent leak running somewhere on
the map.

> **The bile jar is gone.** The waste replaced it rather than joining it: both
> put a puddle on the floor that the horde walks to, and two items that do that
> are one item and a copy of it. Its other half — coating a survivor so the
> horde comes for the *person* — belongs to the Boomer, which still does it.

> `Assets/Throwables` still works as a fallback for a throwable no map places.
> Every throwable has a map folder today, so nothing uses it and the game
> creates no empty folders in there. With no model in either place, the game's own
> pipe bomb, molotov or drum is used, on the pad, in the hand and in the air.

### How medkits behave

- **Walk up and take it.** Instant, like any other pickup — no hold. It lands in
  your Health slot and shows in the hotbar.
- **It rides on your back**, visible to the whole team. That is the point: in
  Left 4 Dead the most useful thing you know about a teammate is whether they
  still have a kit, and you learn it by looking at them.
- **Use it** (H on desktop, or press the medkit slot again on a controller or
  phone) for a five-second heal worth 80% of the health you are missing — so the
  kit is worth most to whoever is worst off.
- **The spawn point refills thirty seconds after the kit is spent**, not thirty
  seconds after it is taken. Carrying an unused kit does not quietly restock the
  map behind you. A faint ghost is left where it was, so a player who has learned
  the map can plan around a kit that is not there yet.
- If the person carrying it **disconnects**, the spawn point refills on the same
  clock rather than the map being one medkit poorer for the rest of the round.

The prop on the back is scaled down from your own model, and anything larger than
`MapConfig.Medkits.CarryMaxSize` is scaled to fit rather than by the fixed factor
— the supplied models are built to be read on the floor, not worn, and a big one
would otherwise become a wardrobe on somebody's shoulder. `CarryOffset` in
`MapConfig` moves it if it sits wrong on your rig.

Only the medkit and the defibrillator ride on a back. A pill bottle on someone's
shoulder would be three pixels, and the point of carrying a kit visibly is that the
team can read it across a room. The defibrillator is the game's own model, orange
with a green heart trace, so nobody takes it for a medkit.

### How pills and adrenaline behave

Both go in the **Pills** slot — you can carry one, alongside a medkit — and both
are taken instantly and used with the same button.

**Pain pills** are a buffer: 50 temporary health that drains slowly. It is time,
not healing, and it is what a hurt team takes when there is no kit.

**Adrenaline is not a smaller pill bottle.** It is 25 temporary health that
drains almost three times as fast, and the health is the least of it — see
`docs/ADRENALINE.md`. Everything else it does is about the next fifteen seconds.

They refill on a slower clock than a medkit (45 and 55 seconds against 30) and
only once the item is actually **used**. Dropping or swapping one leaves it lying
in the world, so refilling on those would print bottles.

---

## Ledges you can survive

Tag a Part **`FL_LedgeCatch`** and lay it along the lip of a drop. A survivor who
falls through it grabs the edge instead of dying.

```
Zombieville/
    <a part tagged FL_LedgeCatch, along the balcony edge>
```

No attributes, no orientation to get right, no script. The game makes the part
invisible and completely inert on load — no collision, no queries — so a catch
volume can never block a shot, a shove or a prompt.

### Sizing it

**The top of the box is the lip.** Put it level with the floor you can walk off
and let it hang down over the edge. A survivor is only caught once they are
*below* that line, which is what stops the volume grabbing people who jump near
the edge — and they will, constantly, because the edge is where the fighting is.

**Reach out, not just down.** Depth costs nothing: the check samples the path a
body actually took, so even a shallow box catches a fall from any height. What a
shallow box misses is a fast one going *sideways*. Modelled against every way to
leave a ledge:

| Net reaches out… | stepped off | sprinted off | charged off at 44 | launched by a Tank |
|---|---|---|---|---|
| 6 studs | caught | caught | **missed** | **missed** |
| 16 studs | caught | caught | caught | caught |

**Cover the whole edge.** Length along the lip is the easy one to get right.

### What happens

- **They hang** just below the lip, facing back the way they came. They cannot
  move, shoot or be shot.
- **A teammate pulls them up** — a one-second hold, the same prompt shape as a
  revive. They land on the solid ground behind the lip.
- **Or they let go** after sixty seconds, or sooner if the slow bleed finishes
  them. That **incapacitates** rather than kills, and costs one of the three
  lives a round allows.
- Either way they end up **at the edge, not at the bottom**. Incapacitating
  someone mid-air over the drop they just fell down would be a body nobody can
  reach and a timer the team can only watch.

The numbers are `GameConfig.Survivor.LedgeHangTime`, `LedgeHangDamagePerSecond`
and `LedgePullTime`; the geometry is `MapConfig.Ledges`.

> Mark the ones you want to be a moment. A ledge somebody has to be pulled off
> only means something if most drops still simply kill you.

---

## Ammo crates

Inside **each** map, put a folder called `Ammo Crate`:

```
Zombieville/
└── Ammo Crate/
    ├── Ammo Crate 1
    ├── Ammo Crate 2
    ├── Ammo Crate 3
    ├── Ammo Crate 4
    ├── Ammo Crate 5
    └── Ammo Crate 6
```

Same again inside `Clinton`.

**You don't tag anything.** The game finds the folder by name when the map loads
and tags the crates itself. Naming is forgiving — `Ammo Crate 3`, `AmmoCrate3`
and `ammo crate 3` all work, and the number on the end becomes the crate's index.

Each crate can be a **Model** or a single **Part**. A lone part gets wrapped in a
Model automatically.

### How they behave

- **Short of ammo? Just walk up to it.** A survivor with a gun that has lost a
  quarter of its reserve takes the crate by coming within 4 studs of it, with
  nothing pressed. Running up with E already down is as quick: it is theirs when
  they get there. If two of you are there and short, the emptier one has it. A
  wall counts: a crate cannot be taken through one. What it stands on does not, up
  to 4 studs high, which is about a survivor's eyes; put one higher and it has to
  be held for.
- **Topping up early? Hold E.** Takes 2.5 seconds — long enough to be a real
  commitment in the middle of a fight, and any hit cancels it. A crate somebody
  is holding E on is left to them: nobody else gets it by walking up, unless they
  are short and hold E on it too.
- Refills the reserve of every gun that has one to run out of, magazine included,
  so you walk away full. A reload you were in the middle of is over. Pistols
  never run out, and a gun that never had a reserve (the Tesla Rifle) gets
  nothing.
- **Everybody within 18 studs of whoever opened it gets half a refill** into the reserve,
  and reads AMMO FROM NICK. It is never spent for theirs alone.
- Then it's **gone for 165 seconds**, leaving a translucent grey ghost behind so
  the spot still reads as a resupply point you can plan around. The others are
  told who took it, whoever was holding E on it included.
- A crate **refuses to be spent** if you're already full, and walking past one
  with a nearly full gun leaves it alone. Losing a resupply to a walk-past would
  be infuriating.
- All six reset between rounds, so a new round never opens with half its resupply
  still on cooldown. Buying an Airdrop brings every spent one back at once.
- Under **NO AMMO DROPS** a spent crate stays spent for the round, so there it is
  always the hold: nobody spends one by walking into it.

Placing them is a real design decision: six crates and a 165-second cooldown is
what stops a team camping one corner. Spread them so that holding any single
position runs you dry.

### Tuning

`MapConfig.AmmoCrates` — respawn time, hold duration, how much a crate gives,
whether it leaves a ghost, and the walking up: `AutoNeed` is how much of a
reserve has to be gone first (0.25, a quarter; 0 switches it off), `AutoReach`
how near is near enough. If footsteps keep eating crates that somebody was
saving, raise `AutoNeed` to 0.5.

---

## The workbench

In Classic and Campaign one workbench stands on every map, where a team changes
its guns between two waves (docs/GUNSMITH.md). **You don't have to build or place
anything.** The game stands it against a wall near where the team starts, and says
in the Output where:

```
[GunBench] Zombieville: in Classic and Campaign the workbench stands against a wall at (25, 1, -101), 29 studs on foot from the start. …
```

**To choose the place yourself**, put one Part named exactly `Gunsmith Bench` into
that map's own model, straight in it or in any folder of it:

```
Zombieville/
├── …
└── Gunsmith Bench
```

- The bench stands on the floor **under** the part, up to 24 studs down.
- It is worked at from the side the part's **front face** looks to. A Decal on the
  part's Front face shows you which side that is.
- It needs about 12 studs of width, 5 of depth, 5 studs of free floor in front and
  8 studs up to the ceiling. Push the part against the wall, or a little into it:
  the bench is moved out of the wall by itself.
- One a map. Of several, the one nearest to the start is taken.
- The part itself is never in a round: it is taken out of the running copy. So it
  may have any size and color, and does not have to be invisible.

Your part is trusted. Only a place where no bench can stand is passed over (no
floor under it, or it is inside something solid); the Output then says why, and the
game looks for a place itself, as on a map without the part.
`studio-scripts/MapAudit.lua` lists the part, and warns when there are two.

---

## The map vote

It appears at two moments.

**During the lobby's countdown** (the idle vote). The lobby waits for somebody
to choose a mode before it counts down, so a running countdown is a commitment
to going in, and the vote asks which map while it runs
(`MapConfig.Vote.OnFreshServer`). It covers the menu. The lobby clock's chip
steps aside while the vote is up, and the vote carries the lobby's own seconds
beside its fuse, through DECIDED and the result too, so exactly one countdown is
ever on screen.

**After a round**, over the scoreboard: the scoreboard is what you are reading
and the vote is a second thing to do while you read it. That is why the vote
sits above the menu in the display order.

Each map is a case file: the map's own card picture (`MapConfig` `image`), its
name, its one line of loot or finale (`UI/MapDossier`; none for Crossroads in a
Campaign vote, because its loot room stays shut there), tally marks for its
votes, and a share bar along its foot. Votes stay anonymous: one hand-cut mark
per vote, each leaning its own way like survivors counting on a wall, the fifth
a slash across the four. Behind the files, the focused map's own wide picture
(`MapConfig` `backdrop`) fills the screen, faint; a map without one lends its
card picture, fainter still. Both of Zombieville's pictures show a red cross on the
army tent, so a small patch in the color of its roof lies over each
(`UI/PicturePatches`, from `PictureConfig.Covers`). A picture that does not load leaves a dark block
with small corner marks on the card and the plain ground behind it, and
`ImageCheck` names the map in the output.

The files lay themselves out to the screen they are on (`UI/VoteBoardLayout`,
checked by `scripts/vote_board.py` over ten screens and two to six maps). They
use either a header and footer, or a column on the left with the focused map's
dossier slip, in however many rows give the pictures the most room. Nothing goes
under Roblox's top bar, and the vote lays itself out again when the window
resizes or the phone turns. On a desktop or tablet with four maps, the slip
carries an old dried-blood QUARANTINE stamp: every map is a sealed zone the team
is choosing to walk into. It never moves.

Vote by clicking or tapping a file, with keys **1**-**9** (a keycap on each file
says which), or with the pad's A. You can change your vote until the clock runs
out, and YOUR PICK moves with it. **HIDE** (or B on a controller, or Backspace)
puts the vote away without withdrawing your vote, until the next vote. While a
panel (the shop, the settings, the pause menu, any that fills the screen) is open
over the vote, B and Backspace close that first and leave the vote up, and a
controller stays in the panel until it goes. While Roblox's own menu is open they
are that menu's. **MAIN MENU** hides it and opens the menu. The turnout
line counts the players in the server, exactly what the early settle counts (3
OF 4 VOTED).

When nobody left could change the result, the server shortens the clock to
`SettledSeconds` and the vote says DECIDED. A tie breaks **away** from the map
you just played. When that map is on the vote it carries a PLAYED LAST tag and
the hint says TIES GO TO ANOTHER MAP: an even split that replays the same map
reads as a vote that was never counted. The first vote on a fresh server shows
neither, because the map the server loaded at boot (`MapConfig.DefaultMap`) has
not been played yet; the server still breaks a tie away from it. The winner is
announced in beats: NEXT: <MAP>, its NEXT stamp, the losers going dark. The slot
beside the fuse reads CLEARING and then LOADING only while the map really swaps.
The vote starts its 0.22 s fade 0.35 s after the map reports itself ready, so it
is gone about 0.57 s after that, or at eight seconds if no round starts.

The winner is cloned into storage the moment it's decided, so the swap itself is
nearly instant. The rules are tuned in `MapConfig.Vote`; the look and the fit in
`UITheme.VoteBoard`; the QUARANTINE stamp and the tallies' lean in
`UITheme.Outbreak`.
