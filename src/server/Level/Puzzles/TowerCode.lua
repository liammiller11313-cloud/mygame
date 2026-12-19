--!strict
--[[
	TowerCode — the code a Campaign light tower's junction box wants, and the
	note it is printed on (CampaignConfig.TowerPuzzles: CodeDigits, Note and
	Lines). The answer, the way it is said and both renderings of the note
	all come out of one roll, so the note can never disagree with the box.

	Server only, like every template here. The code is never sent anywhere:
	what replicates is the note's text, the words a player reads off the
	paper.

	── ONE ROLL, READ BACK ─────────────────────────────────────────────────────
	`generate` rolls the digits, and every other function reads them back out
	of the same table: `answer` joins them ("417"), `spoken` spaces them
	("4 1 7"), and `surfaces` prints the spoken form into the note through
	PuzzleConfig.fill. No branch here chooses a code and then writes a note to
	match it, which is NumberInvestigation's rule and the one rule a template
	must keep.

	── TWO RENDERINGS ──────────────────────────────────────────────────────────
	The paper is small, so what is drawn ON it is Note.print, three short lines
	scaled to fit (the tower, PANEL CODE and the code). The whole page, one of
	Note.texts in the technician's words, is what a player who presses READ
	opens (FL_ClueText). Both are filled from one table, so the code in the
	print and the code on the page are the same digits.

	scripts/campaign_puzzles.py ports every function here line for line, runs
	the port over 5,000 rolls (one spaced run of CodeDigits digits in each
	text, equal to the answer; no placeholder left; the print short enough for
	the paper) and holds each function to the exact Luau it was ported from.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local PuzzleConfig = require(Shared.Config.PuzzleConfig)

local PUZZLES = CampaignConfig.TowerPuzzles
local NOTE = PUZZLES.Note

local TowerCode = {}

export type Values = {
	tower: number, -- the light tower's number, as the note names it
	digits: { number }, -- CodeDigits digits 0-9, never all the same
	variant: number, -- which of Note.texts is the page
	tech: string, -- "STEVIE ABARA": who left the note
	date: string, -- "03/14": flavour, never a spaced run of digits
	line: string, -- one of Lines
}

-- Written the way somebody dates a note: flavour, and never digits a player could mistake for the code.
local function rollDate(random: Random): string
	return string.format("%02d/%02d", random:NextInteger(1, 12), random:NextInteger(1, 28))
end

-- Whether every digit is the first one: "777" is never a code.
local function allSame(digits: { number }): boolean
	for index = 2, #digits do
		if digits[index] ~= digits[1] then
			return false
		end
	end
	return true
end

--[[ Light tower `index`'s roll: the digits, the phrasing, the technician,
     the date and the line, every one from the Random handed in. The digits
     are rolled again whole while they are all the same, so every code that
     is not is as likely as any other (a one-digit code, which the config
     check refuses, is taken as it comes rather than rolled for ever). ]]
function TowerCode.generate(random: Random, index: number): Values
	local digits = {}
	repeat
		for slot = 1, PUZZLES.CodeDigits do
			digits[slot] = random:NextInteger(0, 9)
		end
	until PUZZLES.CodeDigits < 2 or not allSame(digits)
	local tech = PuzzleConfig.Technicians[random:NextInteger(1, #PuzzleConfig.Technicians)]
	return {
		tower = index,
		digits = digits,
		variant = random:NextInteger(1, #NOTE.texts),
		tech = string.format("%s %s", tech.first, tech.last),
		date = rollDate(random),
		line = PUZZLES.Lines[random:NextInteger(1, #PUZZLES.Lines)],
	}
end

--[[ The code as the keypad wants it: "417". Empty when a digit is missing
     or out of range, so a broken roll can never be matched by anything a
     player types. ]]
function TowerCode.answer(values: Values): string
	local parts = {}
	for slot = 1, PUZZLES.CodeDigits do
		local digit = values.digits[slot]
		if typeof(digit) ~= "number" or digit < 0 or digit > 9 or digit % 1 ~= 0 then
			return ""
		end
		table.insert(parts, tostring(digit))
	end
	return table.concat(parts)
end

-- The code as it is said and printed: "4 1 7", read off the same digits as the answer.
function TowerCode.spoken(values: Values): string
	local answer = TowerCode.answer(values)
	local parts = {}
	for slot = 1, #answer do
		table.insert(parts, string.sub(answer, slot, slot))
	end
	return table.concat(parts, " ")
end

--[[ The note twice, from one table: the short print on the paper, then the
     whole page a reader opens (FL_ClueText). {code} is `spoken`, so the
     digits a player reads are the digits the box checks. ]]
function TowerCode.surfaces(values: Values): (string, string)
	local fill = {
		tower = values.tower,
		code = TowerCode.spoken(values),
		tech = values.tech,
		date = values.date,
		line = values.line,
	}
	local page = NOTE.texts[values.variant] or NOTE.texts[1]
	return PuzzleConfig.fill(NOTE.print, fill), PuzzleConfig.fill(page, fill)
end

return TowerCode
