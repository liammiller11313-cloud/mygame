--!strict
--[[
	Crank — a generator with a cord to pull, and a needle that says when to let it go.

	The one for the reflexes. While the cord is held a needle swings over a gauge, and it
	is let go while the needle is in the green. Every good pull turns the engine over a
	little more, and the last one starts it. PressureValve is its older cousin, and this
	is what that one was not: nothing won is ever lost, and there is a slow way through.

	── THE SLOW WAY ────────────────────────────────────────────────────────────
	With Reduce Motion, and for anybody who has missed three times running, the needle
	goes in clear steps with time to look at each, and the green is wider. Which of the
	two somebody was given is not asked: every pull is dealt with both its greens, the
	narrow one (`low`, `high`) inside the wide one (`easyLow`, `easyHigh`), and the check
	takes the wide one. The needle is drawn on the client, so the honest player loses
	nothing by that, and the other kind never needed it (PressureValve's header).

	The answer is where the needle stood at each good pull, and last how many were
	missed, which only the bonus asks about (`clean`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GeneratorConfig = require(Shared.Config.GeneratorConfig)

local Crank = {}

Crank.Kind = GeneratorConfig.Kind.Crank

local SPAN = GeneratorConfig.GaugeSpan

--[[ How wide the green is at each pull, out of a thousand, by level, and how many times
     a second the needle crosses the gauge at the first and at the last of them. The
     quickest leaves about an eighth of a second in the green, which a pair of eyes that
     has watched the needle come back once can hit. ]]
local LEVELS = table.freeze({
	table.freeze({ greens = table.freeze({ 250, 220 }), slow = 0.5, fast = 0.55 }),
	table.freeze({ greens = table.freeze({ 230, 205, 180 }), slow = 0.55, fast = 0.65 }),
	table.freeze({ greens = table.freeze({ 215, 190, 165 }), slow = 0.6, fast = 0.72 }),
	table.freeze({ greens = table.freeze({ 200, 180, 160, 140 }), slow = 0.62, fast = 0.8 }),
	table.freeze({ greens = table.freeze({ 190, 170, 150, 135, 120 }), slow = 0.65, fast = 0.88 }),
})

--[[ The slow way's needle has this many places on the gauge, and the wide green takes in
     this many of them, whole. ]]
local STEPS = 10
local EASY_STEPS = 3
local STEP = SPAN // STEPS

--[[ A cord is let go at once now and then by somebody who takes it for a button, so no
     green begins before the needle has gone this far, and none ends at the turn. ]]
local FIRST = 230
local EDGE = 60
-- From one pull to the next the middle of the green moves by at least this much.
local MOVED = 160
local TRIES = 12

export type Pull = {
	low: number,
	high: number,
	easyLow: number,
	easyHigh: number,
	sweep: number,
}
export type Deal = { kind: string, challenge: { [string]: any }, solution: { Pull } }

function Crank.deal(random: Random, level: number?): Deal
	local rules = LEVELS[level or 1]
	local count = #rules.greens
	local pulls: { Pull } = {}
	local before = -SPAN
	for index, wide in rules.greens do
		local half = wide // 2
		local lowest, highest = FIRST + half, SPAN - EDGE - half
		local center = random:NextInteger(lowest, highest)
		for _ = 1, TRIES do
			if math.abs(center - before) >= MOVED then
				break
			end
			center = random:NextInteger(lowest, highest)
		end
		if math.abs(center - before) < MOVED then
			-- The end of the gauge that is further away: always far enough.
			center = if before > (lowest + highest) / 2 then lowest else highest
		end
		before = center

		-- The step the middle of the green is in, and as many on either side of it.
		local first = math.clamp(center // STEP - EASY_STEPS // 2, 1, STEPS - EASY_STEPS)
		pulls[index] = {
			low = center - half,
			high = center + half,
			easyLow = math.min(first * STEP, center - half),
			easyHigh = math.max((first + EASY_STEPS) * STEP, center + half),
			sweep = rules.slow + (rules.fast - rules.slow) * (index - 1) / math.max(count - 1, 1),
		}
	end

	return {
		kind = Crank.Kind,
		challenge = {
			level = level,
			stamp = random:NextInteger(1, GeneratorConfig.MaxStamp),
			span = SPAN,
			steps = STEPS,
			pulls = pulls,
		},
		solution = pulls,
	}
end

function Crank.check(deal: Deal, answer: { number }): boolean
	if #answer ~= #deal.solution + 1 then
		return false
	end
	for index, pull in deal.solution do
		if answer[index] < pull.easyLow or answer[index] > pull.easyHigh then
			return false
		end
	end
	return answer[#answer] >= 0
end

function Crank.clean(_deal: Deal, answer: { number }): boolean
	return answer[#answer] == 0
end

return Crank
