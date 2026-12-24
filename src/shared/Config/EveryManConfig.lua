--!strict
--[[ EveryManConfig — EVERY MAN FOR THEMSELVES in numbers. The rules are Round/EveryManService and Util/Rivals. ]]
local Enums = require(script.Parent.Parent.Enums)

local EveryManConfig = {}

EveryManConfig.CalmSeconds = 15 -- nobody can hurt anybody, and no zombies
EveryManConfig.SmallField = 3 -- with this many or fewer at the start, the `full` stages are left out

--[[ The stages, in the wave table's shape (GameModeConfig.WaveDefinition), so RoundService._enterWave plays them as it plays a wave. No
     breathers. `full`: only for a bigger field. `closing`: the light starts here. `last`: from here a death is final.
     With all of them: 15 + 315 + 270 = 600 seconds. ]]
EveryManConfig.Stages = {
	{
		name = "Every man for themselves",
		duration = 60,
		populationScale = 0.55,
		spawnRateScale = 0.8,
		maxSpecialsAlive = 0,
		specialInterval = 0,
		bosses = {},
		announcement = "FIGHT",
	},
	{
		full = true,
		name = "Company",
		duration = 95,
		populationScale = 0.75,
		spawnRateScale = 0.9,
		maxSpecialsAlive = 2,
		specialInterval = 34,
		bosses = {},
		announcement = "THEY SMELL ALL OF YOU",
	},
	{
		full = true,
		name = "Heavy",
		duration = 80,
		populationScale = 0.8,
		spawnRateScale = 1.0,
		maxSpecialsAlive = 2,
		specialInterval = 32,
		bosses = { Enums.Infected.Tank },
		announcement = "SOMETHING BIG IS COMING",
	},
	{
		name = "Fading",
		duration = 80,
		populationScale = 0.9,
		spawnRateScale = 1.0,
		maxSpecialsAlive = 2,
		specialInterval = 30,
		bosses = {},
		announcement = "THE LIGHT WILL NOT LAST",
	},
	{
		closing = true,
		name = "Closing",
		duration = 90,
		populationScale = 0.8,
		spawnRateScale = 1.0,
		maxSpecialsAlive = 2,
		specialInterval = 30,
		bosses = {},
		announcement = "THE LIGHT IS CLOSING",
	},
	{
		name = "Closer",
		duration = 120,
		populationScale = 0.7,
		spawnRateScale = 1.0,
		maxSpecialsAlive = 1,
		specialInterval = 34,
		bosses = {},
		announcement = "GET TO THE LIGHT",
	},
	{
		last = true,
		name = "Last light",
		duration = 60,
		populationScale = 0.45,
		spawnRateScale = 0.8,
		maxSpecialsAlive = 0,
		specialInterval = 0,
		bosses = {},
		announcement = "NO MORE LIVES",
	},
}

--[[ The light, in seconds after the `closing` stage begins. `share` is of its first radius; `least` keeps a small map's steps playable. The last
     step leaves nothing, 45 s into the last stage: that is why there is always one winner. `hurt` is health a second outside, from `at` on. ]]
EveryManConfig.Light = {
	FirstMin = 130,
	FirstMax = 420,
	FirstSpare = 25,
	Steps = {
		{ at = 20, over = 40, share = 0.60, least = 85, hurt = 3 },
		{ at = 90, over = 35, share = 0.34, least = 60, hurt = 5 },
		{ at = 150, over = 30, share = 0.17, least = 40, hurt = 8 },
		{ at = 205, over = 25, share = 0, least = 22, hurt = 12 },
		{ at = 240, over = 15, share = 0, least = 0, hurt = 20 },
	},
	TickSeconds = 1,
	Label = "LIGHT",
}

EveryManConfig.Back = { After = 6, Safe = 3, SafeCap = 8, FarSight = 160 }
EveryManConfig.Away = 45 -- seconds a lost connection keeps its place; coming back costs a life
EveryManConfig.CreditSeconds = 10 -- who hurt you last gets it, if a zombie or the dark finishes you this soon after
EveryManConfig.Beat = { Heal = 25, Reserve = 0.35 }
EveryManConfig.StageReserve = 0.5 -- everybody's ammo at each new stage: there are no breathers to refill it

EveryManConfig.Drops = {
	At = { 45, 120, 195, 270 }, -- seconds after the round starts; one skips if the light is closing by then
	ClosingAfter = 60, -- and one at the middle of the light, this long after it starts
	StayFor = 70,
	Label = "DROP",
}

-- The kinds that hold somebody until a friend comes. Nobody would.
EveryManConfig.NoSpecials = table.freeze({
	[Enums.Infected.Hunter] = true,
	[Enums.Infected.Tongue] = true,
	[Enums.Infected.Jockey] = true,
	[Enums.Infected.Charger] = true,
})

--[[ What a gun does to a PLAYER, from its kind and its pace, never from its damage to zombies. `seconds` is how long good hits take to beat
     somebody at 100 health; `head` is what a head hit is worth. See hitDamage. ]]
EveryManConfig.Kinds = {
	Pistol = { seconds = 0.9, head = 1.5 },
	SMG = { seconds = 1.0, head = 1.4 },
	Rifle = { seconds = 1.1, head = 1.5 },
	LMG = { seconds = 1.2, head = 1.4 },
	Marksman = { seconds = 1.0, head = 1.7 },
	Shotgun = { seconds = 0.8, head = 1.2 },
	Special = { seconds = 1.1, head = 1.3 },
	Launcher = { seconds = 1.1, head = 1 },
	Melee = { seconds = 1.2, head = 1 },
}
EveryManConfig.Blast = 95 -- in the middle of an explosion, falling off to its rim
EveryManConfig.Fire = 0.7 -- of what a pool of fire does to its own thrower
EveryManConfig.Unknown = 8 -- the most any hit does that is none of these

--[[ One body hit with everything it has: 100 health over the number of hits that fit in `seconds` at this gun's pace. Never more hits than three
     quarters of a magazine (a revolver must be able to finish), never fewer than two. A blast is divided over its pellets as if three in
     four met. A gun of two shells needs a third: both barrels of the Sawn-Off were 0.27 seconds, and nobody has turned round by then. Now they
     leave somebody at 11, or finish it at the head. A blade takes two or three swings, a very quick one five. ]]
function EveryManConfig.hitDamage(definition: any): (number, number)
	local kind = (EveryManConfig.Kinds :: any)[definition.class] or EveryManConfig.Kinds.Special
	local hits = math.floor(1 + kind.seconds * definition.rpm / 60 + 0.5)
	if definition.class == "Melee" then
		hits = math.clamp(hits, 2, if definition.rpm > 200 then 5 else 3)
	else
		local magazine = if definition.magSize > 0 then math.floor(definition.magSize * 0.75) else hits
		hits = math.max(math.min(hits, math.max(magazine, 2)), if definition.magSize == 2 then 3 else 2)
	end
	local pellets = math.max(definition.pellets or 1, 1)
	return 100 / hits / (if pellets > 1 then pellets * 0.75 else 1), kind.head
end

--[[ Dollars by place, for a full field and a full round; EveryManService scales them by both. Never a cent for beating somebody. ]]
EveryManConfig.PlacePay = { 900, 500, 350, 250, 220, 200, 180, 160 }
EveryManConfig.FieldShare = { 0, 0.5, 0.7, 1, 1, 1, 1, 1 } -- by how many took part
EveryManConfig.FullPayAfter = 480
EveryManConfig.WinCountsAfter = 180 -- a shorter one is no win for XP

EveryManConfig.Debug = { Solo = false } -- Studio only: one player may start it and it does not end at once

return EveryManConfig
