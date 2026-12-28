--!strict
--[[
	TowerOrder — the order a Campaign light tower's switches are thrown in,
	and the tag it is printed on (CampaignConfig.TowerPuzzles: SwitchCount,
	Tag and Lines; the colours are GeneratorConfig.Wires). The bank, the
	order, the way it is said and both renderings of the tag all come out of
	one roll, so the tag can never disagree with the box.

	Server only, like every template here. The order is never sent anywhere:
	what replicates is the tag's text, the words a player reads off it, and
	the bank's colours, which the box shows anyway.

	── THE BANK AND THE ORDER ──────────────────────────────────────────────────
	The bank is SwitchCount different Wires colours (more, up the ladder), left to
	right as the junction box and the switch panel show them. The order is a permutation
	of the bank's positions, Fisher-Yates from the Random handed in, rolled
	again whole while it is the identity: left to right is never the answer,
	and every order that is not is as likely as any other. The tag prints the
	colour NAMES in throw order ("BLUE, RED, YELLOW, GREEN"), never a
	position, so the colours are the only way in; the names are on every
	switch as well as the colours, for players who cannot tell two hues apart.

	`answer` ("3142") and `spoken` both read the same `order` and `bank` the
	tag is printed from, as NumberInvestigation's rule wants.

	scripts/campaign_puzzles.py ports every function here line for line, runs
	the port over 5,000 rolls (every colour of the bank named once in each
	text, in an order that maps back through the bank to the answer; never
	the identity; the print short enough for the tag) and holds each function
	to the exact Luau it was ported from.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local GeneratorConfig = require(Shared.Config.GeneratorConfig)
local PuzzleConfig = require(Shared.Config.PuzzleConfig)

local PUZZLES = CampaignConfig.TowerPuzzles
local TAG = PUZZLES.Tag

local TowerOrder = {}

export type Values = {
	tower: number, -- the light tower's number, as the tag names it
	bank: { string }, -- Wires names, left to right, none twice
	order: { number }, -- bank positions in throw order, never 1, 2, 3...
	variant: number, -- which of Tag.texts is the page
	tech: string, -- "STEVIE ABARA": who left the tag
	date: string, -- "03/14": flavour
	line: string, -- one of Lines
}

-- Written the way somebody dates a tag: flavour only.
local function rollDate(random: Random): string
	return string.format("%02d/%02d", random:NextInteger(1, 12), random:NextInteger(1, 28))
end

-- 1..count, Fisher-Yates walked downwards from the Random handed in (FuseSequence's shuffle).
local function shuffled(random: Random, count: number): { number }
	local out = {}
	for index = 1, count do
		out[index] = index
	end
	for index = count, 2, -1 do
		local swap = random:NextInteger(1, index)
		out[index], out[swap] = out[swap], out[index]
	end
	return out
end

-- Whether every position is in its own place: left to right.
local function inPlace(order: { number }): boolean
	for index, position in order do
		if position ~= index then
			return false
		end
	end
	return true
end

--[[ Light tower `index`'s roll: the bank (SwitchCount colours from a
     shuffled palette), the order (never left to right; a bank of one, which
     the config check refuses, has no other), the phrasing, the technician,
     the date and the line, every one from the Random handed in. `count` is how
     many switches, SwitchCount without it. ]]
function TowerOrder.generate(random: Random, index: number, count: number?): Values
	local palette = shuffled(random, #GeneratorConfig.Wires)
	local bank = {}
	for slot = 1, math.min(count or PUZZLES.SwitchCount, #palette) do
		bank[slot] = GeneratorConfig.Wires[palette[slot]].name
	end
	local order
	repeat
		order = shuffled(random, #bank)
	until #bank < 2 or not inPlace(order)
	local tech = PuzzleConfig.Technicians[random:NextInteger(1, #PuzzleConfig.Technicians)]
	return {
		tower = index,
		bank = bank,
		order = order,
		variant = random:NextInteger(1, #TAG.texts),
		tech = string.format("%s %s", tech.first, tech.last),
		date = rollDate(random),
		line = PUZZLES.Lines[random:NextInteger(1, #PUZZLES.Lines)],
	}
end

--[[ The bank positions in throw order, as a copy: { 3, 1, 4, 2 }. A copy,
     so nobody holding it can move the goalposts mid-round. ]]
function TowerOrder.order(values: Values): { number }
	return table.clone(values.order)
end

--[[ Those positions as one string: "3142". Empty when a position is
     missing or off the bank, so a broken roll is never matched. ]]
function TowerOrder.answer(values: Values): string
	local parts = {}
	for slot = 1, #values.bank do
		local position = values.order[slot]
		if typeof(position) ~= "number" or values.bank[position] == nil then
			return ""
		end
		table.insert(parts, tostring(position))
	end
	return table.concat(parts)
end

-- The bank's colour names, left to right as the box shows them, as a copy.
function TowerOrder.colours(values: Values): { string }
	return table.clone(values.bank)
end

--[[ The order as it is said and printed: the bank's names in throw order,
     "BLUE, RED, YELLOW, GREEN", read off the same order as the answer. ]]
function TowerOrder.spoken(values: Values): string
	local names = {}
	for _, position in values.order do
		table.insert(names, values.bank[position] or "?")
	end
	return table.concat(names, ", ")
end

--[[ The tag twice, from one table: the short print on it, then the whole
     page a reader opens (FL_ClueText). {sequence} is `spoken`. ]]
function TowerOrder.surfaces(values: Values): (string, string)
	local fill = {
		tower = values.tower,
		sequence = TowerOrder.spoken(values),
		tech = values.tech,
		date = values.date,
		line = values.line,
	}
	local page = TAG.texts[values.variant] or TAG.texts[1]
	return PuzzleConfig.fill(TAG.print, fill), PuzzleConfig.fill(page, fill)
end

return TowerOrder
