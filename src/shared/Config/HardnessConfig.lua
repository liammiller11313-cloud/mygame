--!strict
--[[
	HardnessConfig — EASY, MEDIUM, HARD and DEVIL: how hard a night is, and what it pays to live through one.

	Picked by a vote before the round (Round/DifficultyVoteService, UI/DifficultyPage), kept on Workspace for as long
	as it lasts (Attributes.Game.Difficulty), and asked for by everything that has to do with it through
	HardnessConfig.current(). In Campaign and in Classic. A VERSUS and an EVERY MAN are always MEDIUM: there the other
	players are how hard it is.

	── WHAT IT TOUCHES ─────────────────────────────────────────────────────────
	How many come, how fast, how often a special and how much it takes, what a hit costs, and how many of the things
	that help lie about. Not the guns, not the clock and not the puzzles: what somebody has learned on EASY is true on
	DEVIL.

	MEDIUM is 1 everywhere. It is the game the wave table was written for, so whoever tunes a wave tunes MEDIUM.

	── WHAT IT PAYS ────────────────────────────────────────────────────────────
	`win` multiplies what a won round pays on top (Dollars and XP) to everybody who is alive at its end, and `scrip` is
	Scrip on top of that. Kills pay the same everywhere: there are more of them on DEVIL anyway.
]]

local Workspace = game:GetService("Workspace")

local HardnessConfig = {}

-- Off, no vote is held and every round is MEDIUM.
HardnessConfig.Enabled = true

export type Hardness = {
	id: string,
	name: string,
	-- One line on its card.
	line: string,
	-- One to four claw marks.
	marks: number,

	-- What a hit from an infected or from the world costs.
	infectedDamage: number,
	-- What your own blast and fire cost you.
	friendlyFire: number,
	-- How many Commons want to be up, and what a wall is worth in bodies.
	populationScale: number,
	-- The seconds between two specials.
	specialInterval: number,
	-- How much a special can take, and how much a boss.
	specialHealth: number,
	bossHealth: number,
	-- How many medkits, pills and throwables are laid out.
	supplies: number,

	win: number,
	scrip: number,
}

local ROWS: { Hardness } = {
	{
		id = "Easy",
		name = "EASY",
		line = "Fewer of them, softer hits, more medkits.",
		marks = 1,
		infectedDamage = 0.55,
		friendlyFire = 0.25,
		populationScale = 0.7,
		specialInterval = 1.4,
		specialHealth = 0.8,
		bossHealth = 0.7,
		supplies = 1.35,
		win = 0.8,
		scrip = 0,
	},
	{
		id = "Medium",
		name = "MEDIUM",
		line = "The night as it was meant to be.",
		marks = 2,
		infectedDamage = 1,
		friendlyFire = 0.25,
		populationScale = 1,
		specialInterval = 1,
		specialHealth = 1,
		bossHealth = 1,
		supplies = 1,
		win = 1,
		scrip = 0,
	},
	{
		id = "Hard",
		name = "HARD",
		line = "More of them, and every hit hurts.",
		marks = 3,
		infectedDamage = 1.45,
		friendlyFire = 0.4,
		populationScale = 1.2,
		specialInterval = 0.85,
		specialHealth = 1.15,
		bossHealth = 1.2,
		supplies = 0.8,
		win = 1.5,
		scrip = 15,
	},
	{
		id = "Devil",
		name = "DEVIL",
		line = "Nobody is supposed to see the morning.",
		marks = 4,
		infectedDamage = 2.1,
		friendlyFire = 0.6,
		populationScale = 1.35,
		specialInterval = 0.7,
		specialHealth = 1.3,
		bossHealth = 1.45,
		supplies = 0.55,
		win = 2.25,
		scrip = 40,
	},
}

local byId: { [string]: Hardness } = {}
local order: { string } = {}
for index, row in ROWS do
	table.freeze(row)
	byId[row.id] = row
	order[index] = row.id
end

HardnessConfig.List = table.freeze(ROWS)
HardnessConfig.Order = table.freeze(order)
HardnessConfig.Default = "Medium"

--[[ What a round is when nobody has said anything: MEDIUM, and EASY for a team in which nobody has got past this
     level yet. ]]
HardnessConfig.Newcomers = 4

--[[ How much of a round somebody has to have been in, as a share of its waves, to be paid for how hard it was
     (server/Economy/NightPay). A late arrival still has all of an ordinary win. ]]
HardnessConfig.Stay = 0.5

-- The modes that ask.
HardnessConfig.Modes = table.freeze({ Classic = true, Campaign = true }) :: { [string]: boolean }

--[[ The vote. It opens when the map is known. `Alone` is for somebody by themselves, who has nobody to wait for: their
     first press settles it. `Settled` is what is left once no vote that is still out could change it, and `Show` how long the winner stands. ]]
HardnessConfig.Vote = table.freeze({ Seconds = 12, Settled = 2, Show = 1.6 })

--[[ On these a player's own PERSONAL DIFFICULTY (SettingsConfig) does not count: what is paid for living through DEVIL
     is not paid for living through half of it. ]]
HardnessConfig.NoPersonal = table.freeze({ Hard = true, Devil = true }) :: { [string]: boolean }

function HardnessConfig.get(id: any): Hardness?
	return if typeof(id) == "string" then byId[id] else nil
end

-- The one this round is on. The attribute is Attributes.Game.Difficulty, which the server writes.
function HardnessConfig.current(): Hardness
	return HardnessConfig.get(Workspace:GetAttribute("FL_Difficulty")) or byId[HardnessConfig.Default]
end

return table.freeze(HardnessConfig)
