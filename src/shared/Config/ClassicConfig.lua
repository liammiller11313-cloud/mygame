--!strict
--[[
	ClassicConfig — what there is to do in a Classic round besides shooting and looting: the six parts of it, what the
	radio asks for, boards to nail up, a golden gun, and the morning at the end.

	Classic stays what it is: fifteen waves in fifteen minutes (GameModeConfig.Waves) and a loot room. Everything in here
	is laid over that, each part with a switch of its own, and all of it is Classic's alone: VERSUS measures two teams
	against the same waves, Campaign has its towers, and in EVERY MAN nobody nails up a door for somebody else. So every
	service asks isOn(part) and does nothing where that says no.

	Nothing in here is about how hard a night is. The wave budget and the damage know that already (HardnessConfig).
]]

local Workspace = game:GetService("Workspace")

local ClassicConfig = {}

-- The whole of it.
ClassicConfig.Enabled = true

export type Stage = { from: number, to: number, name: string }

--[[ The six parts of a round. The name stands on the card of the wave a part begins with; at its end everybody who is
     not dead gets `Xp` and the break puts supplies out for certain. `Tease` is what somebody says in the break about
     the wave that comes, by its number: never what it is, because the finale may send another boss than the table. ]]
ClassicConfig.Stages = table.freeze({
	Enabled = true,
	Xp = 30,
	List = table.freeze({
		table.freeze({ from = 1, to = 3, name = "PREPARATION" }),
		table.freeze({ from = 4, to = 6, name = "ESCALATION" }),
		table.freeze({ from = 7, to = 9, name = "PRESSURE" }),
		table.freeze({ from = 10, to = 12, name = "SURVIVAL" }),
		table.freeze({ from = 13, to = 14, name = "FINAL STRETCH" }),
		table.freeze({ from = 15, to = 15, name = "FINAL STAND" }),
	}) :: { Stage },
	Tease = table.freeze({
		[2] = "More of them have heard you.",
		[3] = "Something faster is with them.",
		[4] = "Watch your backs.",
		[5] = "The ground is shaking.",
		[6] = "They are not getting tired.",
		[7] = "Two groups. No break between them.",
		[8] = "Something big is out there.",
		[9] = "They come from everywhere now.",
		[10] = "It will be quiet first. Do not trust it.",
		[11] = "Heavy steps. Get ready.",
		[12] = "There is no end to them.",
		[13] = "Check your flashlights.",
		[14] = "That is all of them.",
		[15] = "This is the last one. Hold on.",
	}) :: { [number]: string },
})

--[[ Kills in a row. `Window` is UITheme.KillFeedback.StreakWindow, the one the count beside the crosshair goes by; the
     two belong together. ]]
ClassicConfig.Runs = table.freeze({
	Enabled = true,
	Window = 2.5,
	Shout = table.freeze({ 25, 50 }),
})

--[[ Who took the loot room's gun is told to everybody, and in one round out of four a golden gun lies somewhere on the
     map after wave 6 (after 9 if there was no place) with one of the bosses' enchantments on it. It is the round's and
     never gets into a profile. ]]
ClassicConfig.Finds = table.freeze({
	Enabled = true,
	GoldChance = 0.25,
	GoldAfter = table.freeze({ 6, 9 }),
	Guns = table.freeze({ "M4A1", "AKM", "HK416D", "M24" }),
	Near = 40,
	Far = 160,
	-- Whoever dies with the golden one, or leaves, leaves it there for the others. Off, it goes with them.
	Stays = true,
})

-- How loud the drums are in each part, and from which wave on there is no soft bed under a wave any more.
ClassicConfig.Music = table.freeze({
	Enabled = true,
	Drums = table.freeze({ 0.8, 0.9, 1, 1.05, 1.1, 1.15 }),
	NoCalmFrom = 13,
})

-- After a won round the sky gets light, over so many seconds, and stays so until the lobby.
ClassicConfig.Morning = table.freeze({ Enabled = true, Seconds = 7 })

--[[ What the radio asks for: three times a round, in the break after these waves, which are the long quiet stretches
     between two bosses. `Most` is how long there is for each, and none runs into the next boss (`Before`, seconds). Not
     doing one costs nothing. ]]
ClassicConfig.Jobs = table.freeze({
	Enabled = true,
	After = table.freeze({ 2, 5, 8 }),
	Most = table.freeze({ 90, 100, 110 }),
	Before = 6,
	Dollars = 60,
	Near = 50,
	Far = 160,
	-- Stand in the circle until the signal is through, and the drop lands there.
	Signal = table.freeze({ Enabled = true, Seconds = 20, Alone = 14, Radius = 6, More = 1.5 }),
	-- Get the generator running again. Two who hold it are faster.
	Power = table.freeze({ Enabled = true, Seconds = 8, Each = 0.6, Fastest = 2.2, Light = 45, Ammo = 25 }),
	-- Clear out a sleeping nest.
	Nest = table.freeze({ Enabled = true, Alone = 4, Team = 6, Big = 8, BigFrom = 5, Near = 60, Far = 120 }),
})

--[[ Boards: taken at the workbench while it is quiet, nailed across an opening plank by plank, torn off plank by plank.
     A set holds six Commons for about six seconds and one for half a minute; a Tank goes through it in one blow. ]]
ClassicConfig.Boards = table.freeze({
	Enabled = true,
	Most = 3,
	Take = 2,
	TakeSeconds = 1.5,
	NailSeconds = 2.4,
	DownSeconds = 1.2,
	Planks = 4,
	Health = 100,
	Standing = 6,
	StandingEach = 2, -- for each player over four
	Narrowest = 3,
	Widest = 10,
	Reach = 6,
	-- What a detour is worth to a zombie against going through one (PathfindingModifier).
	Cost = 5,
	-- One blow that takes this much off a plank takes the whole set with it: a Tank, a Charger, an explosion.
	Blow = 40,
	-- Nobody is ever shut in for good: a set comes loose by itself after so many seconds.
	Lasts = 240,
	-- How far a set stays from things, in studs: where the team starts, whatever has to do with an objective, the
	-- gate of a loot room, a job's circle, the workbench, and another set.
	FromStart = 10,
	FromGoal = 7,
	FromGate = 12,
	FromJob = 16,
	FromBench = 7,
	Between = 4,
})

--[[ A Common at a piece of wood tears at it with both hands, and no more than so many at one plank and at one set.
     `Haul` is how long one has its hands on the wood before it gives, in seconds. What a haul takes off the wood is a
     claw's (BarricadeConfig.InfectedDamageScale), and one comes as often as a claw does. ]]
ClassicConfig.Tear = table.freeze({ Enabled = true, AtPlank = 3, AtSet = 5, Haul = 0.62 })

--[[ The maps' own loose wood: one door or fence board is made breakable at the moment a zombie is stuck at it. OFF until
     the owner has seen, for each map, what that would be (studio-scripts/MapAudit.lua lists it). ]]
ClassicConfig.Wild = table.freeze({
	Enabled = false,
	Most = 8,
	SkipMaps = table.freeze({ Backrooms = true }) :: { [string]: boolean },
	KeepTag = "FL_Keep",
	-- What counts as loose, in studs: a door leaf is 14 studs cubed, a fence panel 20, a house wall 200 and more.
	MinVolume = 3,
	MaxVolume = 60,
	Thickest = 1.2,
	Longest = 9,
})

function ClassicConfig.isClassic(): boolean
	return Workspace:GetAttribute("FL_Mode") == "Classic"
end

-- Whether a part of this is there in the round that is on.
function ClassicConfig.isOn(part: string): boolean
	local entry = (ClassicConfig :: any)[part]
	return ClassicConfig.Enabled
		and typeof(entry) == "table"
		and entry.Enabled == true
		and ClassicConfig.isClassic()
end

function ClassicConfig.stageOf(wave: number): number
	for index, stage in ClassicConfig.Stages.List do
		if wave >= stage.from and wave <= stage.to then
			return index
		end
	end
	return 0
end

return ClassicConfig
