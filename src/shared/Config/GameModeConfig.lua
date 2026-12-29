--!strict
--[[
	GameModeConfig — the round structure.

	Fading Light is not a campaign game. There are no safe rooms and no chapters.
	A round is a fixed 15 minutes of holding out against fifteen escalating waves,
	and the only question is whether the team is still standing at the end.

	That changes what the AI Director is for. In Left 4 Dead the Director decides
	WHEN pressure happens; here the wave schedule decides when, and the Director
	decides WHAT and HOW MUCH inside each wave. It still reads team intensity, it
	still refuses to spawn in someone's field of view, it still places items based
	on how badly the team is hurting — but it works inside a wave's budget rather
	than inventing its own pacing from nothing.

	The breather between waves is not dead time. It is the whole reason the next
	wave lands: a team that never gets to heal, reload and regroup stops being
	scared and starts being numb.
]]

local Enums = require(script.Parent.Parent.Enums)

local GameModeConfig = {}

GameModeConfig.Modes = table.freeze({
	Classic = "Classic",
	Versus = "Versus",
	Campaign = "Campaign",
	EveryMan = "EveryMan",
})

GameModeConfig.DefaultMode = GameModeConfig.Modes.Classic

--[[ The modes played against other players. Whoever is in one has picked it: neither a vote for a map nor
     staying on after a round puts anybody into it (MatchmakingService, MapVoteService). ]]
GameModeConfig.AgainstPlayers = table.freeze({ Versus = true, EveryMan = true })

--[[ What makes one wave unlike the others, where it has something: laid over DirectorConfig.WaveShape, field by
     field, by Director/WaveShape. In Classic and Campaign only. ]]
export type WaveShape = {
	from: string?, -- "behind": the wall comes from where nobody is looking
	stalk: number?, -- seconds of silence it opens with, and nobody walking about in it
	walls: number?,
	surge: number?, -- the longest a wall goes on coming
	clear: number?, -- the longest it is waited for
	lull: number?, -- seconds between two walls, and `again` of a second quiet, none if it is not given
	again: number?,
	room: number?, -- how far over the wave's own number of bodies a wall may go
	bodies: number?, -- how much of the bodies a wave like it is worth: less, where a boss is the fight
}

export type WaveDefinition = {
	index: number,
	name: string,
	duration: number, -- seconds the wave stays active
	breather: number, -- seconds of calm after it, before the next one
	populationScale: number, -- multiplier on the Director's common-infected target
	spawnRateScale: number, -- multiplier on how fast they arrive
	maxSpecialsAlive: number,
	specialInterval: number, -- seconds between special spawns during this wave
	bosses: { string }, -- boss kinds released when the wave starts
	--[[ An InfectedConfig.EliteTiers id applied to every boss this wave releases,
	     or nil for ordinary ones. The finale's Tank is the only user. ]]
	bossTier: string?,
	--[[ What this wave MAY send instead of what `bosses` names, and how often it
	     does. Empty or nil means the wave always sends exactly what it declares.
	     See GameModeConfig.rollBosses — the roll happens once, at the top of the
	     wave, and the callout is spoken from its result. ]]
	bossPool: { string }?,
	bossPoolChance: number?,
	--[[ And how often a Witch is out there as well, whatever else the wave sends: put
	     down in the break before it, far off and crying. She was one wave in
	     fifteen, and most rounds never met her. ]]
	witchChance: number?,
	--[[ Whether a Tank this wave releases may bring company. Off unless a wave
	     says otherwise, because the wave that teaches the Tank must send exactly
	     one — see the pack notes below GameModeConfig.Waves. ]]
	bossPack: boolean?,
	itemDropChance: number, -- odds the breather after this wave restocks the map
	announcement: string,
	-- Last, because scripts/economy.py reads the numbers above by the first of each name.
	shape: WaveShape?,
}

--[[
	Fifteen waves totalling exactly 15:00 including the opening prep window.

	  prep 15s + waves 744s + breathers 141s = 900s

	(It was 17:00 until alpha 79y. Campaign has no end to its clock and keeps the longer waves of
	that time: CampaignConfig.Ladder.Longer.)

	── WHY FIFTEEN AND NOT SEVEN ───────────────────────────────────────────────
	The round used to be seven long waves. Same length, same total
	horde, but the shape was wrong for what this game actually is: a wave-defence
	round where the number on the screen IS the score. Seven of anything does not
	feel like an achievement to count through, and a 180-second wave is long
	enough that a team stops experiencing it as a wave at all — it becomes
	weather.

	Fifteen short waves fix both. A wave is now 30 to 58 seconds with an 8-to-12
	second breather behind it, so the cycle of "brace, fight, breathe, brace"
	runs fifteen times instead of seven and the count climbs fast enough to be
	worth watching. Nothing about the total pressure changed: the population
	curve is the same weighted average across the same seconds of fighting,
	so a round still cost the same ammunition and paid the same money. It is the
	same round with more punctuation.

	The breathers are shorter than they were, and that is the one real trade.
	Ten seconds is enough to reload, take pills and pick somebody up; it is not
	enough to walk somewhere else and heal. That is on purpose — the breather
	still exists to make the next wave land, and at fifteen waves it has to do
	that job without adding five minutes to the round.

	── THE SHAPE ───────────────────────────────────────────────────────────────
	The owner's own plan for the fifteen minutes (December), in waves:

	  1-3    PREPARATION. Few of them and long breaks: look round, loot, get
	         ready. Two breaks in three put things out again (`itemDropChance`),
	         and there is one special in the third.
	  4-6    ESCALATION. More of everything, a special at a time, the first
	         events. The fourth is the first that comes from behind; the fifth
	         brings the first Tank, and the first time the team has to move as a
	         unit.
	  7-9    PRESSURE. Two or three specials at a time and short breaks. Seven does not
	         let up, two walls, one on the heels of the other. Eight has the Witch
	         on top of a horde: something to fear that is not a bullet sponge.
	  10-12  SURVIVAL. Ten is one long silence and one huge wall, eleven the
	         second Tank, or a Metallic in his place. And after each of them there
	         is nearly always something to find.
	  13-14  THE FINAL STRETCH. Hardly a break. Thirteen is where the light
	         finally goes; fourteen lets four specials be up at once.
	  15     THE FINAL STAND. One Tank, but not one of THOSE Tanks: see
	         `bossTier` and InfectedConfig.EliteTiers. The longest wave in the
	         round by a factor of two, and the honest expectation is that most
	         teams die on it.

	Bosses land on 5, 8, 11 and 15, one every three waves, and those waves are
	longer than their neighbors: the fight is meant to end in the wave it began in.
]]
GameModeConfig.Waves = {
	{
		index = 1,
		name = "First Contact",
		duration = 30,
		breather = 11,
		populationScale = 0.46,
		spawnRateScale = 0.75,
		maxSpecialsAlive = 0,
		specialInterval = 0,
		bosses = {},
		itemDropChance = 0.65,
		announcement = "THEY'RE COMING",
	},
	{
		index = 2,
		name = "Stirring",
		duration = 32,
		breather = 11,
		populationScale = 0.54,
		spawnRateScale = 0.80,
		maxSpecialsAlive = 0,
		specialInterval = 0,
		bosses = {},
		itemDropChance = 0.65,
		announcement = "MORE OF THEM",
	},
	{
		index = 3,
		name = "Spreading",
		duration = 34,
		breather = 12,
		populationScale = 0.62,
		spawnRateScale = 0.85,
		maxSpecialsAlive = 1,
		specialInterval = 28,
		bosses = {},
		itemDropChance = 0.65,
		announcement = "THEY KNOW WHERE YOU ARE",
	},
	{
		index = 4,
		name = "Swarm",
		duration = 36,
		breather = 10,
		populationScale = 0.74,
		spawnRateScale = 0.90,
		maxSpecialsAlive = 1,
		specialInterval = 25,
		bosses = {},
		witchChance = 0.15,
		itemDropChance = 0.60,
		announcement = "HOLD THE LINE",
		-- And the line is behind them.
		shape = { from = "behind" },
	},
	{
		index = 5,
		name = "Heavy",
		duration = 46,
		breather = 12,
		populationScale = 0.82,
		spawnRateScale = 0.95,
		maxSpecialsAlive = 1,
		specialInterval = 25,
		bosses = { Enums.Infected.Tank },
		itemDropChance = 0.90,
		announcement = "TANK INBOUND",
		-- One wall and no more, and not a big one: the fight is with him.
		shape = { walls = 1, bodies = 0.6 },
	},
	{
		index = 6,
		name = "Aftermath",
		duration = 40,
		breather = 10,
		populationScale = 0.90,
		spawnRateScale = 1.00,
		maxSpecialsAlive = 2,
		specialInterval = 22,
		bosses = {},
		witchChance = 0.25,
		itemDropChance = 0.60,
		announcement = "KEEP MOVING",
	},
	{
		index = 7,
		name = "No Let Up",
		duration = 42,
		breather = 9,
		populationScale = 1.02,
		spawnRateScale = 1.05,
		maxSpecialsAlive = 2,
		specialInterval = 20,
		bosses = {},
		witchChance = 0.30,
		itemDropChance = 0.50,
		announcement = "NO LET UP",
		-- What it says: a second wall on the heels of the first.
		shape = { walls = 2, surge = 8, clear = 6, lull = 3 },
	},
	{
		index = 8,
		name = "The Crying",
		duration = 46,
		breather = 11,
		populationScale = 1.08,
		spawnRateScale = 1.08,
		maxSpecialsAlive = 2,
		specialInterval = 20,
		bosses = { Enums.Infected.Witch },
		--[[ She is out already when this begins: put down in the break before
		     it, where she can be heard (RoundService's _enterBreather). With a
		     Tank in her place there is no crying, and he comes with the wave.

		     The first wave that lies about itself. Announcing "SOMETHING IS
		     CALLING THEM" and then sending a Tank is the point: this is where a
		     team learns the callout is the truth and the schedule is not. ]]
		bossPool = { Enums.Infected.Tank },
		bossPoolChance = 0.30,
		bossPack = true,
		itemDropChance = 0.80,
		announcement = "SOMETHING IS CALLING THEM",
		shape = { walls = 1, bodies = 0.7 },
	},
	{
		index = 9,
		name = "Cornered",
		duration = 46,
		breather = 9,
		populationScale = 1.16,
		spawnRateScale = 1.12,
		maxSpecialsAlive = 3,
		specialInterval = 17,
		bosses = {},
		witchChance = 0.30,
		itemDropChance = 0.50,
		announcement = "THEY HAVE THE STREETS",
	},
	{
		index = 10,
		name = "Overrun",
		duration = 48,
		breather = 9,
		populationScale = 1.26,
		spawnRateScale = 1.16,
		maxSpecialsAlive = 3,
		specialInterval = 16,
		bosses = {},
		witchChance = 0.30,
		itemDropChance = 0.80,
		announcement = "OVERRUN",
		-- Nothing, for much too long. Then all of it at once.
		shape = { stalk = 16, walls = 1, surge = 18, room = 1.7 },
	},
	{
		index = 11,
		name = "Iron",
		duration = 58,
		breather = 11,
		populationScale = 1.32,
		spawnRateScale = 1.20,
		maxSpecialsAlive = 3,
		specialInterval = 17,
		bosses = { Enums.Infected.Tank },
		--[[ Three ways this wave can go, which is the most any wave gets. By
		     eleven the team has fought a Tank and a Witch and has a plan for
		     both; this is where the Metallic first turns up to spoil it. ]]
		bossPool = { Enums.Infected.Metallic, Enums.Infected.Witch },
		bossPoolChance = 0.40,
		bossPack = true,
		itemDropChance = 0.90,
		announcement = "ANOTHER ONE",
		shape = { bodies = 0.7 },
	},
	{
		index = 12,
		name = "Breaking",
		duration = 50,
		breather = 9,
		populationScale = 1.40,
		spawnRateScale = 1.24,
		maxSpecialsAlive = 4,
		specialInterval = 15,
		bosses = {},
		witchChance = 0.35,
		itemDropChance = 0.80,
		announcement = "IT IS NOT STOPPING",
	},
	{
		index = 13,
		name = "The Dark",
		duration = 52,
		breather = 8,
		populationScale = 1.50,
		spawnRateScale = 1.28,
		maxSpecialsAlive = 4,
		specialInterval = 14,
		--[[ No boss, deliberately. Bosses land on 5, 8, 11 and 15 — one every
		     three waves, which is a rhythm a team can feel coming — and thirteen
		     is where the map goes properly dark instead (see AtmosphereService).
		     The darkness is this wave's event; a Witch on top of it would be the
		     thing the team remembers and the dark would be scenery. ]]
		bosses = {},
		witchChance = 0.35,
		itemDropChance = 0.60,
		announcement = "THE LIGHTS ARE GOING",
		-- The longest silence of the round, for the lights to go out in.
		shape = { stalk = 19, walls = 1, surge = 16 },
	},
	{
		index = 14,
		name = "Everything",
		duration = 54,
		breather = 9,
		populationScale = 1.58,
		spawnRateScale = 1.32,
		maxSpecialsAlive = 4,
		specialInterval = 14,
		bosses = {},
		witchChance = 0.35,
		itemDropChance = 0.80,
		announcement = "EVERYTHING THEY HAVE LEFT",
	},
	{
		index = 15,
		name = "Last Light",
		duration = 130,
		breather = 0,
		populationScale = 1.70,
		spawnRateScale = 1.40,
		maxSpecialsAlive = 5,
		specialInterval = 13,
		bosses = { Enums.Infected.Tank },
		--[[ The wave the whole round is counting up to. Its Tank is spawned
		     through InfectedConfig.EliteTiers rather than as an ordinary one: same
		     creature, same tells, several times the health and the reach. ]]
		bossTier = "Apex",
		--[[ A coin flip for the last fight of the round. The substitute comes in
		     WITHOUT the Apex tier — see BossRelease — so the finale is either an
		     Apex Tank or a plain Metallic, and the two are meant to be about as
		     hard as each other by completely different routes. ]]
		bossPool = { Enums.Infected.Metallic },
		bossPoolChance = 0.50,
		itemDropChance = 0.00,
		announcement = "SURVIVE",
		shape = { walls = 5 },
	},
} :: { WaveDefinition }

--[[
	── WHAT ACTUALLY WALKS IN ──────────────────────────────────────────────────

	The table above is the round's SHAPE: a boss lands on 5, 8, 11 and 15, and
	that rhythm is deliberate and fixed. What it does not decide any more is
	WHICH boss, or how many of it.

	Two rolls sit between the schedule and the spawn.

	SUBSTITUTION. From wave 8 on, a wave can send something other than what it
	declares. A team that has played four rounds knows a Tank is coming on 11;
	it should not also know it is a Tank. Wave 5 is exempt on purpose — the
	first boss of a player's first round teaches the Tank, and a fight you have
	to learn cannot be the fight you might not get.

	THE PACK. A Tank can arrive with company, and only a Tank: two Witches is
	two ambushes that do not interact, and two Metallics is two charge lanes
	through the same corridor, which is not a fight so much as a coin flip. Two
	Tanks is the one doubling that stays a fight, because the counter to a Tank
	is the team moving as a unit and a second one is what tests that.

	The pack is scaled by how many people are actually holding guns, not by the
	wave. Below four survivors it never fires at all: a second Tank on a duo is
	not harder, it is over, and on three it was two minutes of nothing else. And
	it only fires on a wave that opted in with `bossPack`, which wave 5 does not:
	the first Tank of a player's first round is the one that teaches the fight,
	and you cannot learn it from two.
]]

--[[
	── THE RARE FINALE ─────────────────────────────────────────────────────────
	One round in six or so, what the last wave ends on comes at a tier above anything
	else in the game.

	── THE PROBLEM IT SOLVES ───────────────────────────────────────────────────
	Wave 15 has been the same coin flip since this table was written: an Apex
	Tank or a plain Metallic. Two fights, both good, and a team that has played
	six rounds has seen both several times. The finale is the moment the whole
	round has been counting toward and it is the most predictable thing in it.

	── WHY IT IS RARE AND NOT A THIRD OPTION ───────────────────────────────────
	Chance is deliberately low. At one in six a player sees one in an evening,
	tells somebody about it, and goes looking for it again — which is the entire
	mechanic. Raise it to one in three and it becomes the third face of the coin:
	something you plan for, which is exactly what wave 15 already suffers from.

	Lower than one in six and it stops existing socially. A thing nobody in the
	server has seen is not a rare event, it is a rumour, and a rumour cannot be
	the payoff for playing another round.

	── AND IT IS THIS MAP'S OWN BOSS ───────────────────────────────────────────
	It used to be a creature from somewhere else: the Backrooms' Bacteria Monster on
	the other three maps, and a Tank in his place in the Backrooms. The owner wants him
	in the Backrooms, at their end, and nowhere else, and so it is by his word (24
	December): no other map ever sends him, and the Backrooms never end on anybody else.
	What is rare now is the tier. The Backrooms get a Harbinger of him, and every other
	map a Harbinger Tank.

	Not a Metallic: rollBosses below already refuses to put the Apex tier on one, because
	tripling six thousand health is a fight no team finishes inside a wave, and this tier
	multiplies harder than Apex does. Nor a Witch: she is the one boss a team is meant to
	walk away from, and a finale that is solved by going round it is no finale. Her swing
	at this tier would also take a healthy survivor in two.

	── IT COMES IN AT A TIER ABOVE APEX ────────────────────────────────────────
	See InfectedConfig.EliteTiers.Harbinger, and it keeps that tier whatever else is
	going on. The ELITE WAVE modifier's Apex promotion does not touch it and cannot
	replace it: promotion exists to lift an ordinary boss into a finale, and this one
	arrived as one.
]]
GameModeConfig.RareFinale = table.freeze({
	Chance = 0.16,
	Tier = "Harbinger",
	-- On every map that has no finale of its own (MapConfig.finaleBoss).
	Kind = Enums.Infected.Tank,
})

export type BossRelease = {
	kind: string,
	--[[ An EliteTiers id or nil. Carried per release rather than per wave
	     because a SUBSTITUTE never inherits the wave's tier: the finale's Apex
	     multiplies health by three, which on a Tank is the finale and on a
	     Metallic is eighteen thousand health and a fight nobody finishes. The
	     bigger boss is already the escalation; it does not need the modifier
	     that exists to make the smaller one into one. ]]
	tier: string?,
}

--[[
	Turns a wave definition into the bosses this particular run of it releases.

	`promotion` is an EliteTiers id the caller wants applied to anything the wave
	has not already promoted — the ELITE WAVE modifier, in practice, and nil the
	rest of the time. It is taken as a parameter rather than applied to the result
	afterwards because the ORDER matters: a promoted boss does not get a pack, and
	a caller that promoted the list after this returned would hand a full team
	three Apex Tanks on one wave.

	`finale` is the map's own last-wave boss, or nil on every map but one. See
	inside: it applies to the final wave only, and it takes the pool and the tier
	with it.

	Pure apart from `rng`, which the caller supplies so a test can pin it. Never
	returns nil — a wave with no bosses returns an empty list — and never returns
	a kind the wave did not name, list in its pool, or that the map did not ask
	for by name.
]]
function GameModeConfig.rollBosses(
	wave: WaveDefinition,
	humans: number,
	rng: Random,
	promotion: string?,
	finale: string?,
	fixed: boolean?
): { BossRelease }
	local releases: { BossRelease } = {}
	if not wave or typeof(wave.bosses) ~= "table" then
		return releases
	end

	--[[ `fixed` is Versus. Both halves must face the same fifteen waves, and
	     every random part below (the substitution pool, the rare finale and the
	     Tank pack, which also reads the headcount) was rolled per half: one
	     side's wave 15 could be a plain Metallic and the other's an Apex Tank.
	     Fixed, a wave sends exactly what it declares. ]]
	local pool = if fixed then nil else wave.bossPool
	local poolChance = if fixed then 0 else (wave.bossPoolChance or 0)

	--[[
		A map that ends on something of its own.

		`finale` is MapConfig.finaleBoss, passed down by the caller rather than
		looked up here — this file requires Enums and nothing else on purpose,
		and a config that reaches sideways into another config to answer a
		question about the round's shape is a config that has stopped being the
		round's shape.

		It applies on the LAST wave only, which is what "finale" means. A map's
		exclusive boss showing up on wave 8 would be the same creature three
		times a round and none of them special.

		It also switches OFF the substitution pool for that wave. A boss
		exclusive to a map is not exclusive if a coin flip can replace it with a
		Metallic, and wave 15's pool is a 50/50 by design.
	]]
	local override = if typeof(finale) == "string"
			and finale ~= ""
			and wave.index >= #GameModeConfig.Waves
		then finale
		else nil
	if override then
		pool = nil
		poolChance = 0
	end

	--[[
		── AND THEN, RARELY, A TIER ABOVE ALL OF IT ────────────────────────────
		The rare finale. See GameModeConfig.RareFinale for why it exists and why
		the odds are what they are.

		ROLLED AFTER the map override, whose boss it keeps, and BEFORE the
		substitution pool, which is the ordinary variety it is meant to bypass
		entirely: it is never the pool's Metallic.

		The draw is short-circuited away on waves 1 to 14 and spent exactly once
		on wave 15, hit or miss. Nothing in the round follows it, so that costs
		nothing and needs no ordering argument — it is written this way because
		one condition reading "final wave, and the roll came up" is the sentence
		the feature actually is.
	]]
	local rare = GameModeConfig.RareFinale
	if not fixed and wave.index >= #GameModeConfig.Waves and rng:NextNumber() < rare.Chance then
		return { { kind = override or rare.Kind, tier = rare.Tier } }
	end

	for _, declared in wave.bosses do
		local kind = if override then override else declared
		--[[ And it drops the wave's tier, for exactly the reason a substitute
		     does: Apex triples health because that is what turns a Tank into a
		     finale, and a creature that was authored AS one does not need
		     tripling. See BossRelease. ]]
		local tier = if override then nil else wave.bossTier

		if pool and #pool > 0 and poolChance > 0 and rng:NextNumber() < poolChance then
			kind = pool[rng:NextInteger(1, #pool)]
			if kind ~= declared then
				tier = nil
			end
		end

		--[[ The caller's promotion fills in for a wave that asked for no tier of
		     its own. Never the Metallic: it is already three times a Tank's
		     health before any multiplier, and tripling that again is a fight no
		     team finishes inside a wave. ]]
		-- Nor the Witch: a tier's damage would put her swing over the
		-- two-shot line the rare finale keeps her untiered for.
		if tier == nil and promotion and kind ~= Enums.Infected.Metallic and kind ~= Enums.Infected.Witch then
			tier = promotion
		end

		table.insert(releases, { kind = kind, tier = tier })

		--[[ The pack, and only for a plain Tank. An Apex is already this wave's
		     escalation and two of them is the same wave twice as long. ]]
		if not fixed and not override and wave.bossPack and kind == Enums.Infected.Tank and tier == nil then
			local crew = GameModeConfig.headcountRow(humans)
			if rng:NextNumber() < crew.secondTank then
				table.insert(releases, { kind = kind, tier = nil })
				if rng:NextNumber() < crew.thirdTank then
					table.insert(releases, { kind = kind, tier = nil })
				end
			end
		end
	end

	-- She comes on top of the rest, and never twice.
	if not fixed and (wave.witchChance or 0) > 0 and rng:NextNumber() < (wave.witchChance :: number) then
		local out = false
		for _, release in releases do
			out = out or release.kind == Enums.Infected.Witch
		end
		if not out then
			table.insert(releases, { kind = Enums.Infected.Witch, tier = nil })
		end
	end

	return releases
end

-- Whether a wave can send any boss at all.
function GameModeConfig.mayRelease(wave: WaveDefinition): boolean
	return #wave.bosses > 0 or (wave.witchChance or 0) > 0
end

--[[
	── HOW MANY PEOPLE ARE ACTUALLY PLAYING ────────────────────────────────────
	Every number in the wave table above is tuned against a FULL team. Nothing
	anywhere scaled them by how many people turned up, so a solo player and a
	four-stack were handed the identical horde, the identical spawn rate and the
	identical five specials alive.

	That is not merely harder. It is a different game, and on the specials it is
	an unwinnable one: a Hunter, a Jockey, a Charger and a Tongue all end with a
	survivor pinned and needing a TEAMMATE to break it. Alone, the first pin of
	the round is the end of the round, and no amount of skill changes that —
	there is nobody to shoot it off you.

	── BELOW FOUR IT IS EASIER, ABOVE FOUR IT IS HARDER ────────────────────────
	Divide a number by the share of a full team's guns that crew has (players / 4)
	and you get what ONE player carries against one of four, who carries 1.00:

	    players   horde   how fast   specials   how often   boss health   2nd Tank
	       1       1.08     2.00       1.00*       1.32         0.80         never
	       2       0.92     1.28       0.80        1.12         0.86         never
	       3       1.03     1.19       0.99        1.15         1.01         never
	       4       1.00     1.00       1.00        1.00         1.00         35%
	       5       1.04     1.04       0.96        1.08         1.00         45%
	       6       1.07     1.07       0.93        1.10         1.00         55%
	       7       1.10     1.09       0.91        1.14         0.97         65%
	       8       1.12     1.10       0.90        1.15         0.95         75%

	* one alive at a time, in the last wave too, which is as few as a wave with
	  specials can send, and none that hold you before wave 8 (GameModeConfig.Alone
	  has the rest of what is different for one player).

	One alone still carries more than one of four, because a horde that fits in
	front of one person is already a small one; less would be an empty street. Two
	carry less than one of four: a special that holds one of them takes half the
	guns, and the other has to choose between the friend and the horde.

	Above four each player carries MORE than one of four, or a bigger team would
	only mean an easier night. The horde cannot simply go on growing: no more than
	sixty Commons are ever alive (InfectedConfig), for the sake of the server and
	the phones, and four players reach that by the late waves. So past there it is
	how fast the dead are replaced, how often a special comes, how many of them,
	how long a boss stands and how many Tanks walk in.

	`specials` is a little under what the guns would allow, because they are the
	bodies that come on top of the sixty; `specialPace` makes up for it.

	── ON THE ROSTER, NOT ON WHO IS STILL UP ───────────────────────────────────
	Read from the number of players IN the round rather than the number currently
	alive. Scaling on the living would make the round get easier the moment
	somebody went down, which pays a team for losing people and makes the last
	survivor's fight softer than the fight that killed the other three. The
	difficulty is a property of who showed up.
]]
export type HeadcountRow = {
	-- Multiplies how many Commons a wave wants alive, a panic's waves and a nest.
	population: number,
	-- Multiplies how fast they come.
	spawnRate: number,
	-- Multiplies how many specials may be alive; a wave that has any keeps one.
	specials: number,
	--[[ DIVIDES the seconds between specials, so under 1 they come less often.
	     Over 1 it shortens the Director's least gap between two of them as well,
	     which the late waves of a full team already sit on. ]]
	specialPace: number,
	--[[ Multiplier on a BOSS's health at spawn, and on what fire does to it.
	     Applied by InfectedService and nothing else; see the boss note below. ]]
	bossHealth: number,
	--[[ And the Tank's own, in place of that, for an ordinary one the team stands against together:
	     see GameModeConfig.bossScale, which is the one reader. ]]
	tankHealth: number,
	--[[ Where a wave can send a pack of Tanks: the chance of a second one, and of
	     a third GIVEN a second. Read with how many are on their feet
	     (RoundService's uprightCount says why), the only number here that is. ]]
	secondTank: number,
	thirdTank: number,
	--[[ The first wave that may send a special that HOLDS somebody (Hunter,
	     Jockey, Charger, Tongue). Only a teammate breaks a hold, so alone the
	     first one ended the round, from full health, as early as wave 3. ]]
	holdersFrom: number,
}

--[[
	── AND THE BOSS BAR ────────────────────────────────────────────────────────
	A median primary does about 90 damage a second, reloads and all
	(scripts/weapon_balance.py). Four survivors put the finale's 7,200 down in
	twenty seconds of that, which is the ninety-second fight the Apex was made to be
	once the dodging is added back. One survivor would need eighty seconds of PERFECT
	uptime while the thing chases them, and the finale wave is 130 seconds long: with
	a full bar it was not a hard fight alone, it could not be won.

	A boss fight alone is also worse than its bar: nobody else draws its attention
	and nobody picks you up. So alone an Apex has 1,080.
]]
-- Whether somebody who plays alone gets what GameModeConfig.Alone says, below, and never two specials at once.
local ALONE_FAIR = true

--[[
	── WHAT THE GUNS TAKE OUT OF IT ────────────────────────────────────────────
	The waves and the table below were written for guns that put any Common down with one
	round to the head. The ones the game has now need two or three times as many, so of
	everything that comes at the team, this much comes: how many are up, a panic's waves,
	a nest, the bonus goal (`population`).
	What a wave's walls are worth in bodies has the same share in it already
	(DirectorConfig.WaveShape.BodiesPerSecond).

	It is meant to be a harder night than it was, not the same one. When the guns lost another
	third (alpha 79y: they were "way too buffed") this went down by only a tenth, for with fewer
	zombies to go with it nobody had noticed the first time, and that tenth is for the specials,
	who do get hold of somebody now. How often a special comes had the same share in it for one
	version, and nobody met them any more: see SpecialHealth.

	BOSS_SHARE is the same for how much a boss has (`bossHealth`), so that a usual team has him
	down in about the time it did. The Tank's own column is not one of them: he is meant to stand
	longer.
]]
local SHARE = 0.68
local BOSS_SHARE = 0.6

local function row(
	population: number,
	spawnRate: number,
	specials: number,
	specialPace: number,
	bossHealth: number,
	tankHealth: number,
	secondTank: number,
	thirdTank: number,
	holdersFrom: number
): HeadcountRow
	return table.freeze({
		population = population * SHARE,
		spawnRate = spawnRate,
		specials = specials,
		specialPace = specialPace,
		bossHealth = bossHealth * BOSS_SHARE,
		tankHealth = tankHealth,
		secondTank = secondTank,
		thirdTank = thirdTank,
		holdersFrom = holdersFrom,
	})
end

GameModeConfig.Headcount = table.freeze({
	--  horde  speed  specials  pace  boss  Tank   2nd    3rd Tank  holders from
	--[[ (Specials: 0.34 until alpha 80, which let two of them be there in the last wave, and one who
	     holds you with another one beside him is the end of it. Below 0.25 it is one in any wave.) ]]
	row(0.27, 0.50, if ALONE_FAIR then 0.24 else 0.34, 0.32, 0.15, 0.12, 0.00, 0.00, 8),
	row(0.46, 0.64, 0.50, 0.62, 0.43, 0.28, 0.00, 0.00, 1),
	row(0.77, 0.89, 0.85, 0.88, 0.76, 0.62, 0.00, 0.00, 1),
	--[[ Four is 1.0 across the board by definition: it is the team the wave
	     table was written against, and a scale that touched it would be a
	     retune of every wave hiding in a lookup. The Tank's column is the one that
	     is not measured from there: it is set so that he stands for about a minute,
	     and a little less against somebody alone or two. ]]
	row(1.00, 1.00, 1.00, 1.00, 1.00, 0.74, 0.35, 0.00, 1),
	row(1.30, 1.30, 1.20, 1.35, 1.25, 0.92, 0.45, 0.22, 1),
	row(1.60, 1.60, 1.40, 1.65, 1.50, 1.10, 0.55, 0.25, 1),
	row(1.92, 1.90, 1.60, 2.00, 1.70, 1.25, 0.65, 0.30, 1),
	row(2.25, 2.20, 1.80, 2.30, 1.90, 1.42, 0.75, 0.35, 1),
}) :: { HeadcountRow }

--[[
	── AND THE SPECIALS ARE TOUGHER FOR A TEAM ─────────────────────────────────
	Alone, one of them is somebody's whole fight. Three who turn round and shoot at once had the same
	one down before he had done anything, and with that Classic was a queue of Commons ("special
	infected have low hp and they barely ever attack people"). So in Classic and in Campaign each has
	this many times his health by how many play. Not in VERSUS, where a player is in him, and not in
	EVERY MAN FOR THEMSELVES, where nobody shoots him with you.

	The other half of it is that whoever HOLDS somebody takes more from everything
	(GameConfig.HolderTakes): hard to stop on his way, quickly shot off a friend.
]]
GameModeConfig.SpecialHealth = table.freeze({ 1, 1.05, 1.15, 1.25, 1.35, 1.45, 1.55, 1.65 })

function GameModeConfig.specialHealth(players: number, mode: any): number
	if mode ~= GameModeConfig.Modes.Classic and mode ~= GameModeConfig.Modes.Campaign then
		return 1
	end
	local scales = GameModeConfig.SpecialHealth
	return scales[math.clamp(math.floor(tonumber(players) or 1), 1, #scales)]
end

--[[
	── ALONE ───────────────────────────────────────────────────────────────────
	Somebody by themselves in a round of Classic or Campaign has less of everything by the row above. That
	is not the same as a fair fight, because a team has things no share of a horde can stand for: somebody
	who looks the other way, somebody who shoots it off you, and ten seconds in which somebody else is shot
	at. These are for that, on every difficulty. They go by who is in the round (DirectorService:isAlone),
	so whoever is the last one up of a team is not meant.

	  Early        until this wave a wall and all of the wave with it comes from one side, and from in
	               front. No walkers out of another street, nobody left over from the wave before called
	               in from behind, and no fright (EventConfig.Frights) on top. Three waves, which is what
	               the schedule calls PREPARATION.
	  Behind       after that, how often a wall that the dice would have sent from behind really comes from
	               there. Half: it is good to be surprised, and nobody is there to have seen it.
	  MostBehind   and then no more than this many of it are up at once, where five are from in front.
	  Quiet        seconds of quiet on top at the head of a wave. A medkit takes five, and the break between
	               two waves is eight to twelve with a gun to load in it.
	  HurtAt       how hurt they have to be for a wall to wait for them, up to WaveShape.HoldMost seconds
	               (WaveShape.HurtAt is a team's, 0.8). 0.6 is 64 health and less, and with 0.8 it was 52.
	  HolderGap    seconds from the last special who holds people, gone or shot, to the next one who may be
	               sent. There was nothing of the kind: the next came as soon as the wave's clock said so.
	  TearAgain    seconds until they can tear themselves free again (GameConfig's TearFreeAgain, 90, is
	               for the last one up of a team). It has to be under HolderGap, so that a second one never
	               finds them with no way out, and it is under it by far because the first one lives: torn
	               off he comes again, and inside ninety seconds that was the end of the round, from full
	               health.
	  TearCost     the health it costs them (GameConfig's TearFreeCost, 25, is what the last one up of a team
	               pays). They pay it for every special who gets them, and there is nobody who could
	               have spared them one.
	  Medkit       whether a restock puts out a medkit first when there is none lying about. In a team one
	               of four has one, and gives it away.

	Off (ALONE_FAIR, over the table of headcounts), somebody alone has what they had in alpha 79z.
]]
GameModeConfig.Alone = table.freeze(if ALONE_FAIR
	then {
		Early = 3,
		Behind = 0.5,
		MostBehind = 3,
		Quiet = 2,
		HurtAt = 0.6,
		HolderGap = 45,
		TearAgain = 12,
		TearCost = 15,
		Medkit = true,
	}
	else {
		Early = 0,
		Behind = 1,
		MostBehind = 5,
		Quiet = 0,
		HurtAt = 0.8,
		HolderGap = 0,
		TearAgain = 90,
		TearCost = 25,
		Medkit = false,
	})

--[[ The row for a headcount, clamped into the table. The one reader of it: an
     empty server and a ninth player both get an answer rather than a nil index. ]]
function GameModeConfig.headcountRow(players: number): HeadcountRow
	local count = math.clamp(math.floor(tonumber(players) or 1), 1, #GameModeConfig.Headcount)
	return GameModeConfig.Headcount[count]
end

--[[
	What a boss's health is multiplied by, for so many players.

	An ordinary Tank has a number of his own (`tankHealth`), so that how long he stands can be set
	without the Metallic, the Witch and the Bacteria Monster getting longer with him. He keeps
	everybody's (`bossHealth`) where a longer fight would be the wrong one:

	  * with a tier. An Apex or a Harbinger has three times the health and more on top already, and
	    has to fall inside the last wave;
	  * in VERSUS, where a player may be in him, and in EVERY MAN FOR THEMSELVES, where nobody helps.

	And who comes while another one is still up (`alone` is false), the second and third of a pack,
	has PackTank of it: two of the long ones would be a wall and not a fight.

	`form` is how hard this team hits (server/Round/TeamForm): one for a usual one, more for a good one. Both
	columns are for a usual team, and where the team fights him together it is multiplied by that.
]]
GameModeConfig.PackTank = 0.4

function GameModeConfig.bossScale(
	kind: string,
	players: number,
	mode: any,
	tier: string?,
	alone: boolean,
	form: number?
): number
	local crew = GameModeConfig.headcountRow(players)
	if mode == GameModeConfig.Modes.Versus or mode == GameModeConfig.Modes.EveryMan then
		return crew.bossHealth
	end
	local scale = crew.bossHealth
	if kind == Enums.Infected.Tank and tier == nil then
		scale = if alone then crew.tankHealth else crew.tankHealth * GameModeConfig.PackTank
	end
	return scale * (form or 1)
end

--[[
	How a team is sized up for that. A usual player hits with `Hits` of their shots and has `Gun`, the one
	everybody starts with: that is a form of one. Two in three with a good rifle is about two.

	A blast that hits with one pellet counts as a hit, so a shotgun is taken for `Blast` of what it says.
	Fewer than `Shots` of them say nothing yet, and are taken for a usual player's.
]]
GameModeConfig.Form = table.freeze({
	Enabled = true,
	Hits = 0.45,
	Gun = Enums.Weapon.UMP45,
	Blast = 0.6,
	Shots = 40,
	Least = 0.65,
	Most = 2.25,
})

--[[
	The same number for the special infected, each of the three within these two. `Come`: the wait for the
	next is divided by it, so that a team that shoots badly has half as long again. `Alive`: how many of
	those a wave allows may be there at once. `Health`: how much one stands, over and above SpecialHealth.
	In Classic and in Campaign only.
]]
GameModeConfig.SpecialForm = table.freeze({
	Come = table.freeze({ 0.65, 1.05 }),
	Alive = table.freeze({ 0.6, 0.85 }),
	Health = table.freeze({ 0.85, 1.15 }),
}) :: { [string]: { number } }

GameModeConfig.Classic = table.freeze({
	PrepDuration = 15, -- the calm before wave 1: pick up a gun, find your team

	--[[
		How long wave 1 will wait for the team to ready up, before it stops
		waiting.

		The gate exists so the pre-round REQUISITION window is a decision rather
		than a scramble: five options to read, a shared currency to spend, and
		four people who have to agree who is paying. Fifteen seconds of prep is
		not enough time to have that conversation, and a countdown that runs out
		mid-argument turns a team choice into whoever clicked fastest.

		Capped, and the cap is the whole reason this is safe. One player who
		alt-tabbed cannot hold three others hostage — the round starts without
		them, exactly as it would have before the gate existed. Forty-five
		seconds is long enough to read five cards and argue about two of them,
		and short enough that waiting it out is worse than pressing the button.

		The clock the client counts down during the hold is this, not
		PrepDuration: readying early does not shorten the round, it just gets
		everyone to the same starting line sooner. Prep still runs its own
		fifteen seconds afterwards, so there is always a moment to find a gun
		between agreeing and being shot at.
	]]
	ReadyCap = 45,
	TotalDuration = 900, -- 15:00, the number the round timer counts down from
	MaxPlayers = 8,
	MinPlayersToStart = 1, -- solo is allowed; the Director scales down for it

	--[[ Reaching the end of wave 15 alive is a win, even at one survivor left.

	     NOT READ BY ANYTHING. RoundService's victory branch is unconditional and
	     matches what this says, so the behaviour is right and the flag is
	     decoration — flipping it to true would not make the game require all
	     four. Left in place rather than deleted because "all must survive" is a
	     real mode someone may want, and the wiring is one condition; but until
	     that exists this line describes an intention, not a switch. ]]
	VictoryRequiresAllAlive = false,
	--[[
		A team that cannot recover ends the round, rather than running the clock.

		"Cannot recover" is not "everybody dead" — see SurvivorService
		.canTeamRecover. A reviving, a pull-up and a defibrillator are all
		interactions that only an UPRIGHT survivor may begin, so the moment the
		last one goes down the outcome is already decided. Waiting for four
		incapacitated survivors to bleed out is a hundred and fifty seconds of a
		result that has happened, spent looking at the floor.
	]]
	EndOnTeamWipe = true,
	--[[ How long the team stays down before it counts. Not a chance to recover —
		 there is none — but the last survivor going down is a moment, and ending
		 the round on the same frame reads as the game cutting away from it. Long
		 enough to see the screen go grey and hear it land. ]]
	TeamWipeGrace = 3.0,

	-- Between waves the map restocks and downed players get a second chance.
	BreatherHealsIncapped = false,
	BreatherRestocksAmmo = true,
	BreatherRespawnsDead = true, -- dead players return during the breather
	--[[ Less than somebody a friend got up stands with (GameConfig.Survivor.ReviveHealth), and
	     with RespawnFalls against them. It was 50 and a clean sheet, which made leaving a
	     friend to die just before a breather the better thing to do for him. ]]
	RespawnHealth = 30,
	RespawnFalls = 1,
})

--[[
	Versus: the server splits as evenly as it can, half survivors and half special
	infected. Infected players respawn on a timer and pick from the specials that
	are not already alive, so the team has to coordinate rather than all pick Tank.

	Scoring is by progress, not kills: how many waves the survivor team cleared and
	how far into the next one they got. Then the teams swap and do it again, which
	is what makes the mode fair — you are always being measured against the same
	fifteen waves the other side just faced. Fifteen also makes the score itself
	more readable: "they got to 11, we got to 13" is a scoreline, where "they got
	to 5, we got to 6" was a coin toss.
]]
GameModeConfig.Versus = table.freeze({
	MaxPlayers = 8,
	MinPlayersToStart = 4,
	Halves = 2, -- each team plays survivor once
	SwapBetweenHalves = true,

	-- A zombie player's own health and what JUMP does (UI/PlayedInfected). Off: the glass is a survivor's, and empty.
	OwnLine = true,

	InfectedRespawnTime = 22,
	InfectedRespawnTimeFinale = 14,
	InfectedGhostTime = 4, -- seconds as an invisible ghost to pick a spot
	InfectedMaxSameKindAlive = 1,
	InfectedPlayableKinds = {
		Enums.Infected.Hunter,
		Enums.Infected.Jockey,
		Enums.Infected.Charger,
		Enums.Infected.Tank,
	},
	-- The Witch is a hazard, not a class. Nobody plays her; the Director places her.
	TankIsRotated = true, -- the Tank passes between infected players rather than being picked

	ScorePerWaveCleared = 1000,
	ScorePerSecondSurvived = 4,
	ScorePerSurvivorAlive = 500, -- awarded at the end, so protecting each other pays
})

--[[
	CAMPAIGN — light the towers, power the radio mast, survive the finale, leave on
	the helicopter. Everything that tunes it is in Shared/Config/CampaignConfig;
	only the headcount rules matchmaking reads live here, beside the other two.
	No duration, breather or population line belongs in this block: economy.py
	and audit rule 17 would read them as Classic waves.
]]
GameModeConfig.Campaign = table.freeze({
	MaxPlayers = 8,
	MinPlayersToStart = 1,
})

--[[ EVERY MAN FOR THEMSELVES — everybody against everybody and the horde, the last one
     standing wins. Only the headcount is here, for matchmaking; everything that tunes it
     is in Shared/Config/EveryManConfig. ]]
GameModeConfig.EveryMan = table.freeze({
	MaxPlayers = 8,
	MinPlayersToStart = 2,
})

-- What a mode is called on a screen, and shorter where there is no room.
local TITLES = table.freeze({
	EveryMan = table.freeze({ "EVERY MAN FOR THEMSELVES", "EVERY MAN" }),
})
function GameModeConfig.modeTitle(mode: string, short: boolean?): string
	local own = (TITLES :: any)[mode]
	return if own then own[if short then 2 else 1] else string.upper(mode)
end

--[[ Matchmaking. One place, one round per server. See MatchmakingService. ]]
--[[
	Somebody's very first round, when nobody else is in it (server/Round/FirstRound). They have watched a film a minute
	long and want to play, and what the round waits for before and after it is there for a team: time to agree on a map
	and on what to buy, time to find each other. Measured from PLAY NOW to a zombie within 40 studs
	(scenes/stairs_timeline), by somebody who presses nothing else, it was 165 seconds, and 63 of those are the film.

	All four only ever take time off, and only while they are alone. The moment a second one is there it is a
	team's, with a team's numbers. Off, everybody has the same.
]]
GameModeConfig.FirstRound = table.freeze({
	Enabled = true,
	--[[ How long the vote for the map is open and the lobby counts, in place of MapConfig.Vote.DurationSeconds and
	     Matchmaking.LobbyCountdown (both 20). They look at four places they have never seen, and have nobody to agree
	     with. Picking one ends it a moment later, as ever. Not while somebody else is on the server, in its menu too,
	     or on the way to it; and whoever comes while it runs brings the twenty seconds back. ]]
	Vote = 10,
	--[[ How long the round waits for their READY, in place of Classic.ReadyCap (45). What stands on the screen then is
	     TONIGHT'S JOB, three pictures with ten words under them. READY ends it at once, as ever. ]]
	ReadyCap = 25,
	--[[ And from there to wave 1, in place of Classic.PrepDuration (15). There is nobody to find, and the first tips,
	     how to walk and how to look round, go on into the quiet a wave begins with. ]]
	Prep = 8,
	--[[ That quiet, in the first wave, before the howl that says they are coming. It was 8 to 12: 6 to 10 of
	     DirectorConfig.WaveShape and 2 of Alone. From the howl to the first of them it is 3.5 seconds as always. ]]
	Quiet = 2,
})

--[[
	LAST LIGHT — the extraction at the end of the final wave. See
	Round/ExtractionService.

	FlareAt seconds before the round ends, a red flare goes up over one of the
	map's supply-drop pads at least MinDistance from the team, and the arrow
	reads EVAC. At LureAt the horde turns toward the light; at SearchlightAt a
	searchlight drops onto the pad. When the clock hits zero, every survivor on
	their feet or downed inside Radius of the pad is EXTRACTED; everybody else
	who held out HELD THE LINE. Victory itself is unchanged: extraction is a
	bonus (ProgressionConfig.Xp.Extraction), not a second way to lose. Off in
	Versus, where both halves must be measured against identical waves.
]]
GameModeConfig.Extraction = table.freeze({
	Enabled = true,
	FlareAt = 40,
	LureAt = 15,
	SearchlightAt = 10,
	Radius = 14, -- studs, horizontal, from the pad's centre
	RadiusHeight = 10, -- and within this much height of it
	MinDistance = 80, -- from the team's centre when the flare goes up
	MaxDistance = 320,
	--[[ On a map with no pads the way to the open ground is asked for this long before the flare, and
	     the flare may be this late while the answer is coming. See Events/OpenGround. ]]
	SearchLead = 10,
	SearchLate = 8,
	LureRadius = 220, -- Commons this close to the pad turn toward the light
	Label = "EVAC",
})

GameModeConfig.Matchmaking = table.freeze({
	-- A Versus half still accepts joiners this far in, L4D style. Past it you
	-- wait for the next match. Classic and Campaign have doors of their own
	-- (MatchmakingService's acceptsJoinInProgress and hasWayIn).
	JoinInProgressUntilWave = 4,
	LobbyCountdown = 20,
	LobbyCountdownWithFullServer = 8,
	--[[ What is left of it once nothing is open any more: the map and the difficulty are voted for, and everybody
	     here has picked (MatchmakingService's nothingOpen). Alone there is nobody to wait for at all. Both only ever
	     take time off. At LobbyCountdown they do nothing. ]]
	LobbyCountdownDecided = 8,
	LobbyCountdownAlone = 5,
	--[[
		The end of a round, in two acts.

		ResultsDuration is the win-or-wipeout screen ALONE. The map vote used to
		open on the same frame the round ended, on the reasoning that running it
		under the scoreboard costs no dead time — and it does not, but it also
		means the moment a team finds out whether they held is the moment a vote
		card lands on top of it. Whatever the round was worth is gone.

		So the result gets the screen to itself first, and the vote follows. Long
		enough to read the outcome and your own line on the scoreboard, short
		enough that nobody is waiting.

		PostRoundDuration covers BOTH plus the vote in between, so a server never
		returns to the lobby with a vote still open. Audited: it has to be at
		least ResultsDuration + MapConfig.Vote.DurationSeconds.

		The vote on the difficulty (Round/DifficultyVoteService) comes behind the
		map's and may run on into the lobby's countdown after this, which is long
		enough for it: 8 + 20 + 12 and its winner, against 30 + 20. Audited too.
		So nobody waits longer for the next round because of it.
	]]
	ResultsDuration = 8,
	--[[ And after a Campaign, which ends on a screen with the whole team on it (UI/TeamPoster):
	     long enough to look at everybody's card and take a picture. No vote follows, so it only
	     has to stay under PostRoundDuration. PLAY AGAIN and MAIN MENU are up after two seconds,
	     for whoever will not wait. ]]
	CampaignResultsDuration = 20,
	--[[ And after the last half of a VERSUS match that the survivors did not see the end of. The server says who has
	     won the match a moment after that poster is up, and nothing else says it. No vote follows this one either. ]]
	MatchResultsDuration = 14,
	PostRoundDuration = 30, -- results, then the vote, then back to the lobby

	MemoryStoreMapName = "FL_OpenRounds",
	MemoryStoreTtl = 90, -- seconds; a server must re-advertise inside this window
	AdvertiseInterval = 30,
	--[[ The list of servers somebody opens: how many pages of a hundred are read for it, so that
	     it is the best of all there are and not of the fullest two dozen, and how many of
	     them are shown. No pages is the list as it was: one read, of 24. ]]
	ListPages = 5,
	ListShown = 24,
	-- Whether somebody who has not picked a mode is a vote for the default while others have picked one.
	SilenceCounts = false,
	-- QUICK MATCH: how often somebody who waits looks at the other servers again, and after
	-- how long they are told that nobody is around. It goes on looking either way.
	SearchBrowseEvery = 6,
	SearchAloneAfter = 45,
	TeleportRetries = 3,

	--[[
		PRIVATE LOBBIES.

		A different thing from the browser above, and the difference is worth
		naming: the browser is how strangers end up in the same round, and these
		are how people who already know each other do. One is a sort, the other is
		a password.

		The code lives in its own MemoryStore hash map — code -> the reserved
		server's access code — rather than in the sorted map, which is keyed by
		JobId and ordered by player count and is the wrong shape for a lookup by
		a string somebody typed.
	]]
	LobbyMapName = "FL_Lobbies",

	--[[ Two hours. Long enough that a lobby made before dinner still works
	     after it, short enough that codes are recycled rather than accumulating
	     for the life of the game. A code outliving its server is harmless — the
	     join fails and says so — but a code that expires while its lobby is
	     still being played in is a group that cannot be rejoined. ]]
	LobbyTtl = 7200,

	--[[
		Six characters, from an alphabet with no O, 0, I, 1, S or 5.

		A lobby code gets read aloud, typed on a phone, and screenshotted. Every
		pair removed here is a pair somebody would otherwise mistype and blame the
		game for — and the cost is nothing, because 30^6 is 729 million codes
		against a collision check that already exists.
	]]
	LobbyCodeLength = 6,
	LobbyCodeAlphabet = "ABCDEFGHJKLMNPQRTUVWXYZ2346789",

	--[[ How many times a code is re-rolled before giving up. Each attempt is one
	     conditional write; three collisions in a row against 729 million codes
	     means the store is refusing writes, not that we were unlucky. ]]
	LobbyCodeAttempts = 3,

	--[[ How often one client may ask to create a lobby, find servers, or join a
	     code. All three are network calls to a rate-limited backend, and all
	     three are one button press — anything faster is not a person. ]]
	LobbyRequestCooldown = 2.0,
})

--[[ How long the results have the screen after a round of `mode`: when the server sends the
     team home or opens the vote, and what the poster's own clock counts to. `wiped`: the
     survivors did not make it, and nobody votes. ]]
function GameModeConfig.resultsTime(mode: string, wiped: boolean?): number
	local times = GameModeConfig.Matchmaking
	return if mode == GameModeConfig.Modes.Campaign
		then times.CampaignResultsDuration
		elseif mode == GameModeConfig.Modes.Versus and wiped then times.MatchResultsDuration
		else times.ResultsDuration
end

--[[ The wave at a given index, clamped so a bad index can never crash a round. ]]
function GameModeConfig.getWave(index: number): WaveDefinition
	local waves = GameModeConfig.Waves
	local clamped = math.clamp(index, 1, #waves)
	return waves[clamped]
end

function GameModeConfig.getWaveCount(): number
	return #GameModeConfig.Waves
end

--[[ Seconds from the start of the round to the start of a given wave. Used by the
     HUD to draw the wave pips and by the Director to schedule boss spawns. ]]
function GameModeConfig.getWaveStartTime(index: number): number
	local elapsed = GameModeConfig.Classic.PrepDuration
	for waveIndex = 1, math.min(index - 1, #GameModeConfig.Waves) do
		local wave = GameModeConfig.Waves[waveIndex]
		elapsed += wave.duration + wave.breather
	end
	return elapsed
end

--[[ Sanity check, run once at boot: the wave schedule must actually add up to the
     advertised round length, or the timer and the waves will drift apart. ]]
function GameModeConfig.validate(): (boolean, string?)
	local total = GameModeConfig.Classic.PrepDuration
	for _, wave in GameModeConfig.Waves do
		total += wave.duration + wave.breather
	end
	if total ~= GameModeConfig.Classic.TotalDuration then
		return false,
			string.format(
				"wave schedule totals %ds but Classic.TotalDuration is %ds — they must match",
				total,
				GameModeConfig.Classic.TotalDuration
			)
	end
	return true, nil
end

return GameModeConfig
