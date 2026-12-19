--!strict
--[[
	TowerCode — the code a Campaign light tower's junction box wants, and the
	note it is printed on (CampaignConfig.TowerPuzzles: CodeDigits, Note and
	Lines). The answer, the way it is said and both renderings of the note
	all come out of one roll, so the note can never disagree with the box.

	Server only, like every template here. The code is never sent anywhere:
	what replicates is the note's text, the words a player reads off the
	paper.

	── THIS IS THE STUB ────────────────────────────────────────────────────────
	Every function Campaign/TowerPuzzles calls is here with the signature it
	keeps, and each answers with nothing: an empty roll, an empty code, an
	empty note. The real module, from the tower puzzles' placement lane
	(Lane 2), replaces this file wholesale.
]]

local TowerCode = {}

-- Light tower `index`'s roll: the digits, the phrasing, the technician, the date and the line.
function TowerCode.generate(_random: Random, _index: number): any
	return {}
end

-- The code as the keypad wants it: "417".
function TowerCode.answer(_values: any): string
	return ""
end

-- The code as it is said and printed: "4 1 7".
function TowerCode.spoken(_values: any): string
	return ""
end

-- The note twice: the short print on the paper, then the whole page a reader opens (FL_ClueText).
function TowerCode.surfaces(_values: any): (string, string)
	return "", ""
end

return TowerCode
