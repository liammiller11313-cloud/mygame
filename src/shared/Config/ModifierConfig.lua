--!strict
--[[
	ModifierConfig — the one condition a round is fought under.

	A round is fifteen waves on a fixed schedule against a roster whose numbers
	do not move. That is a good round and it is the SAME round, and the tenth
	time a player reaches wave 11 they are reaching a wave 11 they have already
	solved. A modifier is the answer to that: one named rule, rolled at the top
	of the round, announced, and true for the whole fifteen minutes.

	── ONE, NOT A STACK ────────────────────────────────────────────────────────
	Exactly one per round. Not because two could not be interesting but because
	two cannot be REASONED about: Fast Zombies and Double Spawn together is a
	round nobody finishes, and a player who loses to a combination they were
	handed learns nothing from it. One rule is a rule you can plan around, and
	planning around it is the entire point.

	── AND ONLY IN CLASSIC ─────────────────────────────────────────────────────
	Versus gets none, and that is a fairness rule rather than an oversight. The
	whole reason that mode works is that both halves face the same fifteen waves
	— see VersusService — and a modifier rolled per half would measure two teams
	against two different games. A per-MATCH roll that survived the swap would be
	the way to have them there, and it is not what this does.

	── WHAT A MODIFIER IS ALLOWED TO TOUCH ─────────────────────────────────────
	Anything about the infected, the light, the supply of ammunition, and how
	much of all of it arrives. Nothing about the SURVIVOR: no modifier moves
	health, speed, damage or reload, because those are the numbers every other
	system is balanced against and because a round that nerfs the player is not a
	condition, it is a punishment. The team's answer to a modifier should be
	playing differently, not being smaller.

	ARMORED is the one that comes near it. It gives the horde half again its health,
	which every gun feels and nobody has to be told how to answer: the head is still
	the quickest way, and it is quicker by more.
]]

local Attributes = require(script.Parent.Parent.Net.Attributes)
local Enums = require(script.Parent.Parent.Enums)

export type Modifier = {
	id: string,
	displayName: string,
	blurb: string, -- one line, shown on the prep card and in the HUD

	--[[ Every field below is optional and defaults to "no change". A modifier
	     lists only what it moves, so reading one tells you the whole of what it
	     does — and adding a knob to the type does not silently change six
	     existing modifiers. ]]
	commonSpeedScale: number?, -- multiplier on Common walk and run speed
	commonSprintChance: number?, -- replaces the definition's, 0-1
	commonHealthScale: number?, -- multiplier on Common health
	populationScale: number?, -- multiplier on every wave's horde target
	spawnRateScale: number?, -- multiplier on how fast they arrive
	atmosphereFloor: number?, -- 0-1, how far into nightfall the round STARTS
	eliteBosses: boolean?, -- every boss arrives as an Apex
	forTeams: boolean?, -- never drawn for somebody who plays alone
	blocksRestock: boolean?, -- breathers stop restocking the map
	blocksCrateRespawn: boolean?, -- a spent ammo crate stays spent
	specialWeights: { [string]: number }?, -- multipliers on the Director's pick
	specialCaps: { [string]: number }?, -- multipliers on a kind's maxAlive

	--[[
		The requisition that best answers this modifier, and one line on why.

		Advice, not a rule. Nothing reads these to change a price or a chance —
		they are shown in the pre-round window so a team choosing what to buy is
		choosing against the round they are actually about to play rather than
		against rounds in general. A modifier the player only learns about by
		being caught by it was already called out as a bug in this file; a
		modifier they are told about and cannot act on is the smaller version of
		the same problem.

		Every one of them is a real interaction, checked against what the
		requisition actually does and WHEN this is read. NO AMMO DROPS points at
		SURPLUS, not AIRDROP: an airdrop brings the spent ammo crates back, and
		before wave 1 there are none.
	]]
	counter: string?, -- a RequisitionConfig id
	counterLine: string?, -- one line, read under a clock
}

local ModifierConfig = {}

--[[ The odds a round gets one at all. 1.0 — every Classic round is fought under
     something, because a system that fires four times in five reads as broken
     the fifth time rather than as variety. Turn it down to see the tuned
     baseline more often. ]]
ModifierConfig.Chance = 1.0

local CATALOGUE: { Modifier } = {
	table.freeze({
		id = "Fast",
		counter = "Drill",
		counterLine = "They are on you before a normal reload finishes. Cut the window.",
		displayName = "FAST ZOMBIES",
		blurb = "Every one of them sprints, and they are almost as fast as you.",
		--[[ 21 becomes 25.2 against a survivor's SprintSpeed of 26. Deliberately
		     just under: a horde you cannot outrun at all is a horde you can only
		     answer by killing, which deletes movement as a tool. Under by less
		     than a stud means running still works and costs you every scrap of
		     stamina you have, which is the version worth playing. ]]
		commonSpeedScale = 1.2,
		-- And all of them, rather than three in four.
		commonSprintChance = 1.0,
	}),
	table.freeze({
		id = "Armored",
		counter = "Incendiary",
		counterLine = "Half again the health per body. Fire keeps working after the magazine stops.",
		displayName = "ARMORED ZOMBIES",
		blurb = "Tougher bodies. The head is still the quickest way.",
		--[[ 50 health becomes 75, so an M4A1 goes from four to the chest to five and an
		     M16A4 from one to the head to two. It was 2.2 while any headshot killed
		     anything: with heads that count what the gun does, that would have been eight
		     and three. ]]
		commonHealthScale = 1.5,
	}),
	table.freeze({
		id = "DoubleSpawn",
		counter = "Surplus",
		counterLine = "Twice the bodies is twice the ammunition, and the boxes do not keep up.",
		displayName = "DOUBLE SPAWN",
		blurb = "Twice the horde, arriving twice as fast.",
		--[[ Honest about its own ceiling: InfectedConfig caps Commons at 60
		     alive and the Director clamps to that, so the last few waves were
		     already saturated and this cannot make them denser. What it changes
		     is everything before them — wave 3 arrives like wave 12 — and that
		     is a bigger difference than doubling a number that was already
		     hitting the roof. The cap is not raised: the brain's own header
		     budgets for a few dozen bodies at once, and a modifier that quietly
		     doubles the server's frame cost is a modifier that ends the round
		     for reasons nobody can see. ]]
		populationScale = 2.0,
		--[[ 1.6 rather than a matching 2.0. The population TARGET is what makes a
		     street feel full; the rate only decides how fast the map refills once
		     you have cleared it, and doubling both is how a team ends up unable
		     to reload between bodies rather than merely surrounded. ]]
		spawnRateScale = 1.6,
	}),
	table.freeze({
		id = "Darkness",
		counter = "Spotter",
		counterLine = "If you cannot see them coming, be told where they are.",
		displayName = "DARKNESS",
		blurb = "The sun is already gone. You have a torch and that is all.",
		--[[ The round's light ramp normally runs a full evening into night over
		     fifteen minutes. This starts it two thirds of the way down, so
		     wave 1 opens at the look wave 9 usually has and the finale is darker
		     still — the ramp is preserved rather than flattened, because a round
		     that is uniformly black has no arc and stops being frightening about
		     four minutes in. ]]
		atmosphereFloor = 0.66,
	}),
	table.freeze({
		id = "Elite",
		counter = "Drill",
		counterLine = "Three times the boss health is a longer fight, and a longer fight is more reloads. Incendiary will not help — an Apex is too big to light.",
		displayName = "ELITE WAVE",
		blurb = "Every Tank this round is an Apex.",
		--[[ Waves 5 and 11 get what wave 15 already had (the Witch is never
		     promoted: a tiered swing two-shots a survivor). It is the harshest
		     modifier in the list by some distance — three times the health on
		     four separate encounters — and it is the one a team can most
		     directly answer, because a Tank is a movement problem and the answer
		     to a bigger one is the same answer for longer. ]]
		eliteBosses = true,
		-- Three times a boss with nobody else to look at is no harder round, it is a lost one.
		forTeams = true,
	}),
	table.freeze({
		id = "NoAmmo",
		--[[ SURPLUS, not AIRDROP. The advice is shown before wave 1, when every
		     crate is full and an airdrop has none to bring back. Between waves,
		     with crates spent, an airdrop does bring them all back, this modifier
		     or not. Surplus raises the cap and fills every reserve to it now,
		     which is the answer to running dry. ]]
		counter = "Surplus",
		counterLine = "Half again the reserve you can carry, and a full top-up now. Each crate works once.",
		displayName = "NO AMMO DROPS",
		--[[ Says only what it blocks. The breather still hands everyone a full
		     load (GameModeConfig.Classic.BreatherRestocksAmmo); the crates and
		     the map's own restock are what stop. ]]
		blurb = "Spent ammo crates stay spent, and the map stops restocking.",
		--[[ The breather stops resupplying the map's ammo and a spent ammo crate
		     stays spent. A rule with no counter is a rule that only takes things
		     away, which is why the counter above exists. ]]
		blocksRestock = true,
		blocksCrateRespawn = true,
	}),
	table.freeze({
		id = "Exploders",
		counter = "Spotter",
		counterLine = "Know which one is a Boomer before you put a shell into it at arm's length.",
		displayName = "EXPLODER INVASION",
		blurb = "Boomers, everywhere. Watch what you shoot.",
		--[[ The Director picks specials weighted by the inverse of spawnCost;
		     this multiplies the Boomer's share by six and lets five be alive at
		     once instead of two. It is the one modifier that makes the game
		     EASIER if you play it right and much harder if you do not: a Boomer
		     is three damage and a burst you caused, so a team that keeps its
		     discipline is fighting the cheapest special in the game five at a
		     time, and a team that panic-sprays is permanently blind. ]]
		specialWeights = { [Enums.Infected.Boomer] = 6 },
		specialCaps = { [Enums.Infected.Boomer] = 2.5 },
	}),
}

ModifierConfig.Catalogue = table.freeze(CATALOGUE) :: { Modifier }

local BY_ID: { [string]: Modifier } = {}
for _, entry in CATALOGUE do
	BY_ID[entry.id] = entry
end

--[[ The attribute the round's choice rides on. Workspace rather than a remote,
     for the reason every other piece of round state is: it replicates to
     everybody for free, and the six places that read it are spread across the
     server and the client. ]]
ModifierConfig.Attribute = Attributes.Game.Modifier

function ModifierConfig.get(id: any): Modifier?
	if typeof(id) ~= "string" or id == "" then
		return nil
	end
	return BY_ID[id]
end

--[[
	The modifier in force, or nil.

	Takes the root rather than reaching for `workspace`, the same as
	RequisitionConfig does and for the same reason: this module is required from
	both sides and from other configs, and a global lookup inside a shared module
	works right up until something requires it from a context without one.
]]
function ModifierConfig.active(root: Instance): Modifier?
	return ModifierConfig.get(root:GetAttribute(ModifierConfig.Attribute))
end

--[[ Picks one at random, or nil when the roll says none. Handed a Random so a
     caller that needs a reproducible round can supply its own. Somebody who plays
     `alone` is drawn another in place of one that is for teams. ]]
function ModifierConfig.roll(random: Random, alone: boolean?): Modifier?
	if #CATALOGUE == 0 then
		return nil
	end
	if random:NextNumber() >= ModifierConfig.Chance then
		return nil
	end
	local drawn = CATALOGUE[random:NextInteger(1, #CATALOGUE)]
	while alone and drawn.forTeams do
		drawn = CATALOGUE[random:NextInteger(1, #CATALOGUE)]
	end
	return drawn
end

-- ── the readers ─────────────────────────────────────────────────────────────
-- One per thing a modifier can move, so a call site asks a question rather than
-- testing an id. Adding a modifier never touches a call site.

local function scalar(root: Instance, field: string, default: number): number
	local entry = ModifierConfig.active(root)
	if not entry then
		return default
	end
	local value = (entry :: any)[field]
	return if typeof(value) == "number" then value else default
end

local function flag(root: Instance, field: string): boolean
	local entry = ModifierConfig.active(root)
	if not entry then
		return false
	end
	return (entry :: any)[field] == true
end

function ModifierConfig.commonSpeedScale(root: Instance): number
	return scalar(root, "commonSpeedScale", 1)
end

--[[ The odds a Common sprints. Takes the definition's own value, because a
     modifier that does not mention sprinting must not flatten the mix of
     shamblers and runners that makes a horde read as a crowd. ]]
function ModifierConfig.sprintChance(root: Instance, base: number): number
	return scalar(root, "commonSprintChance", base)
end

function ModifierConfig.commonHealthScale(root: Instance): number
	return scalar(root, "commonHealthScale", 1)
end

function ModifierConfig.populationScale(root: Instance): number
	return scalar(root, "populationScale", 1)
end

function ModifierConfig.spawnRateScale(root: Instance): number
	return scalar(root, "spawnRateScale", 1)
end

--[[ How far into the round's light ramp it STARTS, 0 for normal. See the
     Darkness entry: this raises the floor rather than replacing the curve. ]]
function ModifierConfig.atmosphereFloor(root: Instance): number
	return scalar(root, "atmosphereFloor", 0)
end

function ModifierConfig.eliteBosses(root: Instance): boolean
	return flag(root, "eliteBosses")
end

function ModifierConfig.blocksRestock(root: Instance): boolean
	return flag(root, "blocksRestock")
end

function ModifierConfig.blocksCrateRespawn(root: Instance): boolean
	return flag(root, "blocksCrateRespawn")
end

function ModifierConfig.specialWeightScale(root: Instance, kind: string): number
	local entry = ModifierConfig.active(root)
	if not entry or not entry.specialWeights then
		return 1
	end
	return entry.specialWeights[kind] or 1
end

--[[ How many of a kind may be alive, given the roster's own ceiling. Rounded
     rather than floored so a x2.5 on a cap of 2 is five and not four. ]]
function ModifierConfig.maxAliveFor(root: Instance, kind: string, base: number): number
	local entry = ModifierConfig.active(root)
	if not entry or not entry.specialCaps then
		return base
	end
	local scale = entry.specialCaps[kind]
	if not scale then
		return base
	end
	return math.max(math.floor(base * scale + 0.5), base)
end

return ModifierConfig
