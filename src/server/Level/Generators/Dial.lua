--!strict
--[[
	Dial — a radio, a round knob, and a station somewhere on it to be found.

	The one for the hand and the eye. Away from a station there is snow; the nearer the
	knob is to one, the cleaner the wave on the small screen gets, and on it LOCK is
	pressed. One to three stations, one after another, and at the later levels a false
	one between them: a wave that is plain to see, of another shape, with MUSIC on it.

	── WHERE THEY ARE IS PUBLIC ────────────────────────────────────────────────
	The client draws the wave, so it knows how far off the knob is. What it sends is
	where the knob stood at every LOCK that counted, and the last number is how many did
	not (`clean`). The check is whether each one stood on its own station.

	── NEVER ALREADY ON IT ─────────────────────────────────────────────────────
	The knob starts at `start`, and the first station lies at least a good turn from
	there, as each one does from the one before it: a board where nothing has to be
	turned is a board that looks broken. The false one stands clear of all of them.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GeneratorConfig = require(Shared.Config.GeneratorConfig)

local Dial = {}

Dial.Kind = GeneratorConfig.Kind.Dial

-- Places on the band, as whole numbers: they cross a remote (GeneratorConfig.GaugeSpan).
local SPAN = GeneratorConfig.GaugeSpan
-- How far from either end of it a station may be, and from the knob's place before it, and from the false one.
local EDGE = 70
local AWAY = 260
local CLEAR = 170
-- How far off its station a wave can first be made out.
local REACH = 150
-- Where a station lands on the band is rolled this often before it is put where there is room for certain.
local TRIES = 40

--[[ By level: how far to either side of each station LOCK still takes it, and whether
     there is a false one. The narrowest is four steps of an arrow button wide. ]]
local LEVELS = table.freeze({
	table.freeze({ halves = table.freeze({ 24 }), decoy = false }),
	table.freeze({ halves = table.freeze({ 22, 19 }), decoy = false }),
	table.freeze({ halves = table.freeze({ 20, 17 }), decoy = true }),
	table.freeze({ halves = table.freeze({ 18, 16, 14 }), decoy = true }),
	table.freeze({ halves = table.freeze({ 16, 13, 11 }), decoy = true }),
})

type Station = { at: number, half: number }
export type Deal = { kind: string, challenge: { [string]: any }, solution: { Station } }

--[[ A place at least `away` from `from`, and `clear` from everything in `others`. When
     the band has none left by chance, the place furthest from them all. ]]
local function place(random: Random, from: number, away: number, others: { number }, clear: number): number
	local function room(at: number): number
		local least = math.abs(at - from) - away
		for _, other in others do
			least = math.min(least, math.abs(at - other) - clear)
		end
		return least
	end
	for _ = 1, TRIES do
		local at = random:NextInteger(EDGE, SPAN - EDGE)
		if room(at) >= 0 then
			return at
		end
	end
	local best, most = EDGE, -math.huge
	for at = EDGE, SPAN - EDGE do
		local has = room(at)
		if has > most then
			best, most = at, has
		end
	end
	return best
end

function Dial.deal(random: Random, level: number?): Deal
	local rules = LEVELS[level or 1]
	local start = random:NextInteger(EDGE, SPAN - EDGE)
	--[[ The false one first, so that every station keeps clear of it. It is no nearer to
	     the start than they are: the first thing anybody finds should not be it. ]]
	local decoy: number? = if rules.decoy then place(random, start, AWAY, {}, 0) else nil
	local others = if decoy then { decoy } else {}

	local stations: { Station } = {}
	local before = start
	for index, half in rules.halves do
		local at = place(random, before, AWAY, others, CLEAR)
		stations[index] = { at = at, half = half }
		before = at
	end

	return {
		kind = Dial.Kind,
		challenge = {
			level = level,
			stamp = random:NextInteger(1, GeneratorConfig.MaxStamp),
			span = SPAN,
			start = start,
			reach = REACH,
			stations = stations,
			decoy = decoy,
		},
		solution = stations,
	}
end

function Dial.check(deal: Deal, answer: { number }): boolean
	if #answer ~= #deal.solution + 1 then
		return false
	end
	for index, station in deal.solution do
		if math.abs(answer[index] - station.at) > station.half then
			return false
		end
	end
	return answer[#answer] >= 0
end

function Dial.clean(_deal: Deal, answer: { number }): boolean
	return answer[#answer] == 0
end

return Dial
