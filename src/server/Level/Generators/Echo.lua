--!strict
--[[
	Echo — four lamps light up one after another, and are pressed in the same order.

	The one for the memory, and the one everybody has played before. A board is a few
	rounds of one row: the first round is its first few lamps, each round after that is
	the same row with one more on its end, and the last is the whole of it. So what has
	been learned is never thrown away, and the row to be sent is the longest one.

	── THE ROW IS PUBLIC ───────────────────────────────────────────────────────
	It has to be: the board shows it. The rounds before the last are played on the
	client alone, like the sweep of PressureValve's needle, and for the reason
	GeneratorConfig's header gives. What comes up is the last round as it was pressed,
	and behind it how many times a wrong lamp was, which only the bonus asks about
	(`clean`).

	── NOT EVERY ROW IS A FAIR ONE ─────────────────────────────────────────────
	Never the same lamp three times running, because the third blink of one lamp looks
	like the second, and never a row that knows fewer than three of the four lamps.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GeneratorConfig = require(Shared.Config.GeneratorConfig)

local Echo = {}

Echo.Kind = GeneratorConfig.Kind.Echo

local LAMPS = 4
local LEAST_LAMPS = 3
local MOST_ALIKE = 2

--[[ How long the row is in each round, by level, and how long a lamp is lit and dark
     in it. The last levels show it a little faster, never so fast that somebody who
     is looking misses one. ]]
local LEVELS = table.freeze({
	table.freeze({ rounds = table.freeze({ 3 }), lit = 0.46, dark = 0.16 }),
	table.freeze({ rounds = table.freeze({ 3, 4 }), lit = 0.44, dark = 0.16 }),
	table.freeze({ rounds = table.freeze({ 4, 5 }), lit = 0.42, dark = 0.15 }),
	table.freeze({ rounds = table.freeze({ 4, 5, 6 }), lit = 0.4, dark = 0.14 }),
	table.freeze({ rounds = table.freeze({ 5, 6, 7 }), lit = 0.38, dark = 0.13 }),
})

export type Deal = { kind: string, challenge: { [string]: any }, solution: { number } }

-- Whether `lamp` may come next: not after two of itself.
local function mayFollow(row: { number }, lamp: number): boolean
	for back = 0, MOST_ALIKE - 1 do
		if row[#row - back] ~= lamp then
			return true
		end
	end
	return false
end

function Echo.deal(random: Random, level: number?): Deal
	local rules = LEVELS[level or 1]
	local rounds = rules.rounds

	--[[ The first round's lamps are three different ones, drawn as WireMatch draws its
	     colors; whatever comes after that is any that may follow. So the shortest row
	     is worth remembering, and no row needs a second try. ]]
	local lamps = {}
	for lamp = 1, LAMPS do
		lamps[lamp] = lamp
	end
	for index = #lamps, 2, -1 do
		local swap = random:NextInteger(1, index)
		lamps[index], lamps[swap] = lamps[swap], lamps[index]
	end
	local row: { number } = {}
	for place = 1, LEAST_LAMPS do
		row[place] = lamps[place]
	end
	while #row < rounds[#rounds] do
		local lamp = random:NextInteger(1, LAMPS)
		if not mayFollow(row, lamp) then
			lamp = lamp % LAMPS + 1
		end
		table.insert(row, lamp)
	end

	return {
		kind = Echo.Kind,
		challenge = {
			level = level,
			stamp = random:NextInteger(1, GeneratorConfig.MaxStamp),
			row = row,
			rounds = table.clone(rounds),
			lit = rules.lit,
			dark = rules.dark,
		},
		solution = table.clone(row),
	}
end

-- The whole row in its order, and then the count of wrong lamps, which decides nothing here.
function Echo.check(deal: Deal, answer: { number }): boolean
	local row = deal.solution
	if #answer ~= #row + 1 then
		return false
	end
	for place, lamp in row do
		if answer[place] ~= lamp then
			return false
		end
	end
	return answer[#answer] >= 0
end

function Echo.clean(_deal: Deal, answer: { number }): boolean
	return answer[#answer] == 0
end

return Echo
