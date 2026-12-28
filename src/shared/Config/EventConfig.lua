--!strict
--[[
	EventConfig — the random event catalogue, and every number the director reads.

	── WHAT A RANDOM EVENT IS, AND WHAT IT IS NOT ──────────────────────────────
	This game now has four things that change a round and they are deliberately
	not the same thing. Keeping them apart is why this file exists separately
	from the other three:

	  MODIFIER      rolled ONCE at the top of a round and true for all of it.
	                It changes what the round IS. ModifierConfig.
	  REQUISITION   bought with Scrip at a breather, chosen by the team, lasts
	                the rest of the round. RequisitionConfig.
	  ABILITY       a permanent unlock, equipped before a match, pressed during
	                one. AbilityConfig.
	  RANDOM EVENT  nobody chooses it, nobody buys it, it arrives at a time
	                nobody can predict, it lasts a minute or two and then it is
	                over. This file.

	A round can be under FAST ZOMBIES, holding INCENDIARY ROUNDS, with a player
	pressing TURRET, in the middle of a BLACKOUT. None of the four knows the
	others exist.

	── THE GAME IS THE DIRECTOR ────────────────────────────────────────────────
	The map does not decide when an event happens or which one. The game does.
	A map only provides the OBJECTS an event needs — the lights a blackout turns
	off, the places a supply drop can land — and an event with no objects to work
	with on the current map simply is not offered. See `MapFolders` below and
	docs/RANDOM_EVENTS.md.

	That split is the whole architecture. Adding a map costs nothing here.
	Adding an event costs a row here and a module under server/Events/Events; the
	director itself never changes.

	── WHY WEIGHTS RATHER THAN AN EQUAL ROLL ───────────────────────────────────
	Because these are not equally good. Weather is the texture of the mode and
	should be common; a surge is a real difficulty spike and should not be. An
	equal roll over all of them would land the two aggressive ones more than a
	fifth of the time, which is a different game.

	── AND WHY EVERY EVENT HAS A WINDOW ────────────────────────────────────────
	`minTime`/`minWave` keep the opening minutes clean. A blackout in wave 1,
	before anybody has found a gun, is not tension — it is the game taking the
	round away before the player has been given it. `maxTime` keeps the last
	stretch clean for the opposite reason: the finale is already the hardest part
	of the round and does not need help.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)

export type EventDefinition = {
	id: string,
	displayName: string, -- what the banner says
	--[[ The line the team hears. Written as a broadcast rather than as a UI
	     string, because it is read out over the top of a fight and the player is
	     not looking at it. ]]
	announcement: string,
	--[[ Said instead of `announcement` when the map has no emergency lights
	     to come on. Power Failure's line promises them, and a map with no
	     Events/EmergencyLights (every map using the game's own lamp search)
	     has none; Blackout.start picks the line that is true. ]]
	announcementNoEmergency: string?,
	--[[ Relative likelihood among everything eligible at that moment. Not a
	     percentage: the pool changes every time, so the same weight is worth
	     more in a round where fewer events qualify. ]]
	weight: number,
	duration: number, -- seconds it runs for
	--[[ Seconds before this specific event may be chosen AGAIN. Separate from
	     the director's own gap, which governs how often ANY event happens. ]]
	cooldown: number,
	minTime: number, -- seconds into the round, inclusive
	maxTime: number, -- and the last moment it may START
	minWave: number,
	maxWave: number,
	--[[ Whether a round may see it more than once at all. The broadcast is
	     once-only because its whole value is that it is a surprise, and a second
	     one is a radio station. The bonus is because it pays. ]]
	repeatable: boolean,
	-- And how often at most, for one that is. Nil: as often as the gaps and its cooldown allow.
	most: number?,
	--[[ Ids that may not be running at the same time as this. Symmetric by
	     convention and checked both ways by the director anyway, so a one-sided
	     entry still works. ]]
	conflicts: { string },
	--[[ 0-1, roughly how much harder this makes the next minute. Read by the
	     director's own pacing guard rather than by any event: two heavy events
	     back to back is a spike nobody asked for, whatever the dice said. ]]
	intensity: number,
	--[[ No banner, no siren and no line, on any screen: what happens says it. For the ones that are
	     over before a banner is read, or that a banner would give away. ]]
	quiet: boolean?,
	--[[ May begin while the radio has a job for the team in Classic (server/Events/JobService): what is only in the
	     air, and what asks nothing of anybody. The others wait until it is over. ]]
	besideJob: boolean?,
}

local EventConfig = {}

--[[ The whole system, off in one place, for a playtest that wants a quiet
     round. ]]
EventConfig.Enabled = true

--[[
	How long the director waits before it considers anything, and between events.

	The first window opens later than the gap on purpose: the opening of a round is
	a loadout screen, a ready gate and a wave the team is still finding its feet
	in, and an event landing on top of that is noise rather than a surprise.

	Shorter than they were (150 to 330, and 120 to 360), because seven rounds in ten
	had nothing in them but weather, a radio and the bonus. A full Classic round has
	about four events now. Most of the new ones say nothing on any screen, so there
	is no more talk than before.

	These are the ONLY timing numbers in the system. Everything else about when
	an event happens falls out of them, the per-event windows, and a uniform roll
	— which is what makes the answer to "when is the next one" genuinely nobody's
	to know, the server included, until it rolls.
]]
EventConfig.FirstDelayMin = 100
EventConfig.FirstDelayMax = 210
EventConfig.GapMin = 50
EventConfig.GapMax = 130

-- The wave that is called THE LIGHTS ARE GOING (GameModeConfig.Waves), whose lamps are promised (server/Events/DarkWave).
EventConfig.DarkWave = 13

--[[
	The frights: what comes at the team, as against what is only in the air.

	An event of `Intensity` or more is one. None is drawn while somebody is down, soon
	after a boss, or within `Apart` seconds of the last one. The ones that need a
	moment of their own (the surge, the knocking, the one that does not turn) are kept
	until the wave has it (server/Events/Moment), for at most `Wait` seconds.
]]
EventConfig.Frights = table.freeze({
	Intensity = 0.4,
	Apart = 60,
	AfterBoss = 20,
	AfterWitch = 60, -- she is one herself
	Wait = 90, -- longer than any wave and its breather
	Again = 15, -- seconds until the next draw, after one whose moment never came or that nobody was fit for
})

--[[ Nothing starts inside the last stretch of a round: this is when the last wave does. The finale is
     the hardest part of the mode already; an event landing in the middle of it either does nothing
     worth noticing or decides the round, and neither is good. ]]
EventConfig.NoStartAfter = 770

--[[
	Back-to-back heavy events are blocked even when the dice allow them.

	Two 0.8-intensity events in a row is a difficulty spike that no configuration
	asked for and that reads, correctly, as the game piling on. If the last event
	was at or above this, the next roll drops everything at or above it from the
	pool — once. The weather is always still there to be chosen.
]]
--[[ 0.5, so Blackout, Power Failure and the Surge guard each other. At 0.6
     only the Surge was "heavy", and its own cooldown already kept it from
     following itself: lights out straight into a Surge was never blocked. ]]
EventConfig.HeavyIntensity = 0.5

--[[
	Where a map keeps the things events need.

	Names, not references. A designer makes a folder, drops parts in it, and the
	event finds them — the same contract the medkits, the ammo crates, the vault
	props and the barricades all use, matched through MapConfig.folderMatches so
	case, spacing, punctuation and a trailing plural are all folded away.

	    Clinton
	      Events
	        Lights            every light a blackout may take
	        EmergencyLights   the few that come ON when it does
	        SupplyDrops       parts marking where a drop can land

	A map with no Events folder is not broken. It just never sees the events that
	need one — see each module's `supported`. That is the point of the split: the
	global system is the same everywhere and the map says what it can host.
]]
EventConfig.MapFolders = table.freeze({
	Root = "Events",
	Lights = "Lights",
	EmergencyLights = "EmergencyLights",
	SupplyDrops = "SupplyDrops",
})

--[[ Ids. A table rather than bare strings for the same reason Enums exists: a
     typo in a conflicts list should be a nil index at load, not an event that
     quietly never conflicts with anything. ]]
EventConfig.Id = table.freeze({
	HeavyRain = "HeavyRain",
	DenseFog = "DenseFog",
	Blackout = "Blackout",
	Thunderstorm = "Thunderstorm",
	PowerFailure = "PowerFailure",
	ZombieSurge = "ZombieSurge",
	Caller = "Caller",
	Knocking = "Knocking",
	SupplyDrop = "SupplyDrop",
	EmergencyBroadcast = "EmergencyBroadcast",
	BonusObjective = "BonusObjective",
	LightsWalk = "LightsWalk",
	CarAlarm = "CarAlarm",
})

local ID = EventConfig.Id

--[[ The events that put the lights out. SleeperService wakes its nests when
     one ENDS, and the director keeps them out of Classic's final wave: a
     dark event may start only if its whole run ends before that wave does
     (RandomEventDirector's darkIntoFinalWave, from the wave table). ]]
EventConfig.DarkEvents = table.freeze({
	[ID.Blackout] = true,
	[ID.PowerFailure] = true,
})

--[[
	The lights a blackout takes on a map whose Events folder has none.

	An authored Events/Lights holding at least one Light still wins, exactly
	as it always has; this is only for a map without one, which is every map
	in the place today. The search takes the Light objects (PointLight,
	SpotLight, SurfaceLight) in the live map's parts and attachments, and
	never:
	  * anything inside a "Finale Beacon" (the radio mast), in every mode, so
	    its red aviation lights neither go dark in Classic nor count as lamps;
	  * anything tagged with DestructionConfig.ProtectedTags (puzzle props,
	    pickups, ammo crates, Campaign's props...), FL_LightTower,
	    FL_CampaignBeacon, FL_CampaignRedLight, or FL_KeepLit;
	  * anything inside an Events folder, outside the map, or in
	    Workspace.FL_Campaign;
	  * a light already off, one in a part that is broken, or one named FL_
	    (the game's own);
	  * a fire: the light's own part holds a Fire, Smoke or ParticleEmitter
	    or is named for one, or its nearest Model is no bigger than
	    FireModelSize and holds one or is named for one. Named for one: one of
	    FireWords as a whole word ("Barrel Fire", "Wall Torch 2"; not
	    "Firestone", and not "Fire Station": a word in NotFireAfter right
	    after it means it is not a fire). A building-sized model's name never
	    counts, so a lamp in a "Fire Dept" goes dark.
	To keep one fixture lit, give it the FL_KeepLit tag in Studio (Tag
	Editor, or the Properties panel's Tags): the light, its part or any model
	above it. No code change.

	The list of candidates is built once per map at the round's prep, a few
	hundred instances a frame, and each draw filters it again (tags and
	parents can change: Campaign tags its mast at prep). Until it is built,
	these two events are not offered.
]]
EventConfig.Fallback = table.freeze({
	--[[ false = exactly the old behaviour: only an authored Events/Lights,
	     and the Events folder looked up afresh on every draw. ]]
	Enabled = true,
	-- Fewer lamps than this after the skips and the events are not offered:
	-- a map with one street lamp and a radio mast has nothing to black out.
	MinLamps = 8,
	-- Versus keeps only authored Events/Lights.
	Versus = false,
	-- Map ids that never use the search, e.g. { "Backrooms" }.
	SkipMaps = table.freeze({}),
	--[[ Power Failure's opening flicker, on the searched lamps: only those
	     within FlickerRadius studs of the team stutter, nearest first, at
	     most FlickerMax of them; the rest simply go dark when it fails. A
	     flicker is five on/off pairs, so 400 lamps would be 4,000 writes. ]]
	FlickerRadius = 160,
	FlickerMax = 80,
	-- Instances the list build walks per frame.
	SliceSize = 300,
	-- A Model at most this many studs on its longest side counts as a fire
	-- when it holds a Fire, Smoke or ParticleEmitter or is named for one (a
	-- campfire, a brazier); a bigger one is a building, and only the light's
	-- own part is looked at.
	FireModelSize = 24,
	FireWords = table.freeze({ "fire", "flame", "torch", "candle", "campfire", "bonfire", "brazier" }),
	NotFireAfter = table.freeze({
		"station",
		"escape",
		"exit",
		"alarm",
		"hydrant",
		"extinguisher",
		"truck",
		"engine",
		"department",
		"door",
		"sign",
		"hose",
		"hall",
		"house",
	}),
})

--[[
	Supply drops: where a drop may land, and what the radio says.

	The pile lands on a part in Events/SupplyDrops, or, on a map with none, on
	open ground the game found itself (server/Events/OpenGround), never within
	TowerMargin + the pile's spread + a light tower's ring radius
	(CampaignConfig.Towers.Radius) of a light tower or any other Campaign
	prop's bounding box, or of Last Light's flare while it burns: a tower and a
	flare can stand on the same pad. A part whose name
	says nothing (every word in GenericWords, or a bare number: "Part",
	"Pad 3", "SupplyDrop") gets a line by distance instead of "near the
	Part": CloseBy and FarOut studs from the team are the bands.
]]
EventConfig.Drops = table.freeze({
	TowerMargin = 4,
	CloseBy = 80,
	FarOut = 200,
	GenericWords = table.freeze({
		"part",
		"mesh",
		"union",
		"operation",
		"model",
		"block",
		"wedge",
		"supply",
		"drop",
		"pad",
		"point",
		"spot",
		"site",
		"zone",
		"marker",
		"spawn",
		"item",
		"node",
		"flow",
		"location",
		-- The same run together, for a name in capitals ("SUPPLYDROP").
		"supplydrop",
		"droppoint",
		"meshpart",
		"unionoperation",
		"itemspawn",
	}),
})

export type BonusGoal = {
	-- The StatsService counter the team has to move.
	stat: string,
	-- What a full team of four has to put on it in the event's `duration`.
	full: number,
	-- The word after the count on the banner: 12 / 19 INFECTED.
	noun: string,
	-- What the announcement asks for, with the number in it.
	ask: string,
}

--[[
	The bonus objective: a short goal the whole team counts toward, met by
	fighting where they already are.

	A round draws one of `Goals`. `full` is what four players are asked for, and
	any other number is asked for its share of it, by the same headcount scale the
	horde itself is sized with (GameModeConfig.Headcount's population): 11, 19,
	31 or 41 Infected, and 4, 6, 10 or 14 headshots, for one, two, three and four,
	up to 92 and 31 for eight. Against the kills scripts/economy.py has a team making, that is a
	little over half of what it would have put down in the time anyway: worth
	hurrying for, and never a reason to go looking for trouble.

	HEADSHOTS is the poster's own number, kills by a shot to the head, so the
	announcement says kills.

	`DoneHold` is how long the finished count stays up before the event ends, so
	the last one is seen landing.
]]
EventConfig.Bonus = table.freeze({
	Goals = table.freeze({
		table.freeze({ stat = "kills", full = 60, noun = "INFECTED", ask = "PUT DOWN %d INFECTED" }),
		table.freeze({ stat = "headshots", full = 20, noun = "HEADSHOTS", ask = "GET %d HEADSHOT KILLS" }),
	}) :: { BonusGoal },
	DoneHold = 2,
})

--[[
	THE WEIGHTS TOGETHER. Rain 12, fog 10, storm 8, radio 18, bonus 24, drop 8 and an armed car 14 (which
	does nothing until somebody shoots it) are the quiet half. The one that does not turn 16, the knocking 30
	and the surge 18 are the frights every map has: the last two are in the pool only when this wave or the next
	has a place for them (Moment.isSoon), so they weigh about half of that. The lamps that go out one by one
	18, blackout 10 and power failure 8 come on top where there are lamps. And every event that was no fright
	makes the next one likelier to be one (RandomEventDirector's weightOf). How many rounds that leaves without a
	fright is in docs/RANDOM_EVENTS.md; it was seven in ten, and five in ten with lamps. Moving one of these
	moves all of them.
]]
local DEFINITIONS: { EventDefinition } = {
	--[[ The common one, and the one that is nearly all texture. Rain is what
	     makes the other events feel like weather rather than like scripting. ]]
	table.freeze({
		id = ID.HeavyRain,
		displayName = "HEAVY RAIN",
		announcement = "WEATHER WARNING: HEAVY RAIN",
		weight = 12,
		duration = 120,
		cooldown = 300,
		minTime = 60,
		maxTime = 770,
		minWave = 1,
		maxWave = 99,
		repeatable = true,
		--[[ Not the thunderstorm, which is rain with the volume up: both at once
		     is one storm described twice. ]]
		conflicts = { ID.Thunderstorm },
		intensity = 0.2,
		besideJob = true,
	}),
	table.freeze({
		id = ID.DenseFog,
		displayName = "DENSE FOG",
		announcement = "VISIBILITY DROPPING — FOG ROLLING IN",
		weight = 10,
		duration = 105,
		cooldown = 300,
		--[[ Not before wave 2. Fog is the one event that takes information away
		     rather than adding pressure, and taking sight lines off a team that
		     has not found its second gun yet is the version of this that is not
		     fair. ]]
		minTime = 120,
		maxTime = 770,
		minWave = 2,
		maxWave = 99,
		repeatable = true,
		conflicts = {},
		intensity = 0.35,
		besideJob = true,
	}),
	table.freeze({
		id = ID.Blackout,
		displayName = "BLACKOUT",
		announcement = "WARNING: POWER FAILURE — LIGHTS OUT",
		weight = 10,
		duration = 90,
		cooldown = 420,
		minTime = 180,
		maxTime = 770,
		minWave = 3,
		maxWave = 99,
		repeatable = true,
		conflicts = { ID.PowerFailure },
		intensity = 0.5,
	}),
	table.freeze({
		id = ID.Thunderstorm,
		displayName = "THUNDERSTORM",
		announcement = "SEVERE WEATHER WARNING: ELECTRICAL STORM",
		weight = 8,
		duration = 135,
		cooldown = 420,
		minTime = 180,
		maxTime = 770,
		minWave = 3,
		maxWave = 99,
		repeatable = true,
		conflicts = { ID.HeavyRain },
		intensity = 0.35,
		besideJob = true,
	}),
	--[[ The blackout's louder sibling: the lights go out in stages, the emergency
	     set comes on, and it takes longer to come back. Rarer for the same
	     reason it is longer. ]]
	table.freeze({
		id = ID.PowerFailure,
		displayName = "POWER FAILURE",
		announcement = "GRID FAILURE — EMERGENCY LIGHTING ONLY",
		announcementNoEmergency = "GRID FAILURE — NO EMERGENCY LIGHTING",
		weight = 8,
		duration = 120,
		cooldown = 480,
		minTime = 300,
		maxTime = 770,
		minWave = 4,
		maxWave = 99,
		repeatable = true,
		conflicts = { ID.Blackout },
		intensity = 0.55,
	}),
	--[[ The one that is genuinely harder rather than darker. Weighted low and
	     gated late, and the director's heavy guard keeps it away from the other
	     aggressive ones. Its banner comes with the howl, six silent seconds after
	     it began, and the howl is its siren (Events/ZombieSurge). ]]
	table.freeze({
		id = ID.ZombieSurge,
		displayName = "ZOMBIE SURGE",
		announcement = "WARNING: LARGE GROUP INBOUND",
		weight = 18,
		duration = 60,
		cooldown = 420,
		minTime = 240,
		maxTime = 755,
		minWave = 3,
		maxWave = 99,
		repeatable = true,
		conflicts = {},
		intensity = 0.85,
	}),
	--[[ One infected alone in the open, with its back to you. Killed in one go it was nothing; woken, it
	     screams and a crowd comes. Nobody is told. ]]
	table.freeze({
		id = ID.Caller,
		displayName = "THE ONE THAT DOES NOT TURN",
		announcement = "",
		weight = 16,
		duration = 60,
		cooldown = 200,
		minTime = 120,
		maxTime = 755,
		minWave = 3,
		maxWave = 99,
		repeatable = true,
		most = 2,
		conflicts = {},
		intensity = 0.4,
		quiet = true,
		besideJob = true,
	}),
	--[[ Three heavy blows from close by, three more, and then a few come out of there. ]]
	table.freeze({
		id = ID.Knocking,
		displayName = "SOMETHING IS KNOCKING",
		announcement = "",
		weight = 30,
		duration = 14,
		cooldown = 0,
		minTime = 150,
		maxTime = 755,
		minWave = 3,
		maxWave = 99,
		repeatable = false,
		conflicts = {},
		intensity = 0.4,
		quiet = true,
		besideJob = true,
	}),
	table.freeze({
		id = ID.SupplyDrop,
		displayName = "SUPPLY DROP",
		announcement = "SUPPLY DROP DETECTED — GRID REFERENCE INCOMING",
		weight = 8,
		--[[ Long, because the whole event is a decision about whether to go and
		     get it. A drop that expires before a pinned team can move is a
		     punishment dressed as a reward. ]]
		duration = 150,
		cooldown = 420,
		minTime = 180,
		maxTime = 735,
		minWave = 2,
		maxWave = 99,
		repeatable = true,
		conflicts = {},
		intensity = 0.1,
	}),
	--[[ Once a round. Half the time it does nothing at all, and it is here because a
	     world that occasionally talks to you is a world. The other half, the voice
	     is not the radio's, and it is talking about you (EventConfig.Watcher). ]]
	table.freeze({
		id = ID.EmergencyBroadcast,
		displayName = "EMERGENCY BROADCAST",
		announcement = "INCOMING RADIO TRANSMISSION",
		weight = 18,
		duration = 30,
		cooldown = 0,
		minTime = 90,
		maxTime = 770,
		minWave = 1,
		maxWave = 99,
		repeatable = false,
		conflicts = {},
		intensity = 0,
	}),
	--[[ The one that asks for something, and pays for it: the same XP to everybody
	     in the round (ProgressionConfig.Xp.Bonus) if the team gets there in time,
	     and nothing lost if it does not. Once a round, because it pays. Weighted
	     to turn up in about four in ten of the rounds that run their full length
	     (docs/RANDOM_EVENTS.md has the numbers). See EventConfig.Bonus. ]]
	table.freeze({
		id = ID.BonusObjective,
		displayName = "BONUS",
		-- Its module always says something better: how many, of what, and how long.
		announcement = "BONUS: BEAT THE CLOCK",
		weight = 24,
		duration = 90,
		cooldown = 0,
		minTime = 150,
		maxTime = 735,
		minWave = 3,
		maxWave = 99,
		repeatable = false,
		conflicts = {},
		intensity = 0.1,
	}),
	--[[ The lamps go out one by one, toward the team. Only where there are lamps, once a round by the
	     draw, and once more for certain in wave 13 (Events/DarkWave). Not one of DarkEvents: the
	     sleepers would all wake as the lamps come back. Weighted for a round in four on a map that has
	     lamps, by RandomEventDirector's own rules. `duration` is the walk itself; its module moves the end
	     when it has to wait for a moment. ]]
	table.freeze({
		id = ID.LightsWalk,
		displayName = "THE LIGHTS",
		announcement = "",
		weight = 18,
		duration = 26,
		cooldown = 0,
		minTime = 180,
		maxTime = 735,
		minWave = 4,
		maxWave = 99,
		repeatable = false,
		conflicts = { ID.Blackout, ID.PowerFailure },
		intensity = 0.4,
		quiet = true,
		besideJob = true,
	}),
	--[[ A parked car near the team gets an alarm, and a small red light on its dash. The draw only arms
	     it; a shot sets it off, any time later in the round (Level/AlarmService, at most two a round). ]]
	table.freeze({
		id = ID.CarAlarm,
		displayName = "CAR ALARM",
		announcement = "",
		weight = 14,
		duration = 4,
		cooldown = 120,
		minTime = 120,
		maxTime = 755,
		minWave = 2,
		maxWave = 99,
		repeatable = true,
		conflicts = {},
		intensity = 0.1,
		quiet = true,
		besideJob = true,
	}),
}

EventConfig.Definitions = table.freeze(DEFINITIONS) :: { EventDefinition }

local BY_ID: { [string]: EventDefinition } = {}
for _, entry in DEFINITIONS do
	BY_ID[entry.id] = entry
end

function EventConfig.get(id: any): EventDefinition?
	return if typeof(id) == "string" then BY_ID[id] else nil
end

--[[ Whether two events may be up at once. Asked in both directions so a
     one-sided conflicts list still works — a definition that names the other
     one is enough, and neither has to remember to name it back. ]]
function EventConfig.conflict(a: EventDefinition, b: EventDefinition): boolean
	for _, id in a.conflicts do
		if id == b.id then
			return true
		end
	end
	for _, id in b.conflicts do
		if id == a.id then
			return true
		end
	end
	return false
end

--[[
	The lines the emergency broadcast can play, and nothing reads them but that
	event.

	Deliberately unresolved. None of these answers anything, because the moment
	one of them does the event becomes a hint system and every player who hears a
	different line feels they got the wrong one. They are a world talking past
	you, which is the only thing a radio in an empty city can honestly be.

	`deniesTransport` marks a script that says nobody is coming. Campaign never
	plays one (EmergencyBroadcast.start): a chopper does come there, and the
	radio would be lying in the one mode it is the team's way out.
]]
EventConfig.Broadcasts = table.freeze({
	table.freeze({
		speaker = "RADIO",
		deniesTransport = true,
		lines = table.freeze({
			"Attention. Anyone still receiving this transmission.",
			"Evacuation corridors are no longer being maintained.",
			"Do not wait for transport. There is no transport.",
		}),
	}),
	table.freeze({
		speaker = "RADIO",
		deniesTransport = false,
		lines = table.freeze({
			"...repeating. The relief point at the Fried Chicken is not staffed.",
			"Anyone holding there should not expect a resupply.",
			"We are sorry. Good luck.",
		}),
	}),
	table.freeze({
		speaker = "RADIO",
		deniesTransport = false,
		lines = table.freeze({
			"If you are hearing this, you are further out than we thought.",
			"Stay off the main roads after dark. They move differently at night.",
			"...that is all we know. That is all anyone knows.",
		}),
	}),
	table.freeze({
		speaker = "RADIO",
		deniesTransport = false,
		lines = table.freeze({
			"Day forty-one. Still broadcasting on the emergency band.",
			"Nobody has answered in eleven days.",
			"I will keep the transmitter running as long as the generator holds.",
		}),
	}),
})

--[[
	The other voice on that band. It comes up like any broadcast, and then it says what is true at the
	moment it says it: how many of you there are, whether one of you is far from the rest, what is near.

	Never "RADIO", which is somebody on your side, and never a name: it is nobody's fault. `Apart` is how
	far from the nearest of the others counts as alone, and it is the last line that says so. Whoever is
	still alone `Grace` seconds later meets a Hunter. When everybody is together it says so too, and nothing
	comes. For one player it has lines of its own and no Hunter: he is not away from anybody.

	Each `Count` line is for that many alive, from one to eight.
]]
EventConfig.Watcher = table.freeze({
	Share = 0.5, -- of the rounds that get a broadcast at all
	Speaker = "???",
	Apart = 60,
	Near = 60,
	Grace = 12,
	Quiet = 6, -- seconds nobody else has spoken for, before it says its next line
	Count = table.freeze({
		"There is one of you.",
		"There are two of you.",
		"There are three of you.",
		"There are four of you.",
		"There are five of you.",
		"There are six of you.",
		"There are seven of you.",
		"There are eight of you.",
	}),
	Alone = "You are alone.",
	Far = "One of you is a long way from the others.",
	FarOfTwo = "You are a long way from each other.",
	Asleep = "Some of them are asleep. Walk softly.",
	Crying = "Can you hear her?",
	Close = "They are close to you now.",
	Clear = "Nothing is near you. Not yet.",
	Turn = "Turn around.",
	Together = "Good. Stay together.",
	Moving = "Good. Keep moving.",
})

--[[ Enums is required for the round-state comparison the director makes, and
     naming it here keeps that comparison spelled the same way in both files. ]]
EventConfig.RunningState = Enums.RoundState.InProgress

return table.freeze(EventConfig)
