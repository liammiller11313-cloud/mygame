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

	── THIS IS THE STUB ────────────────────────────────────────────────────────
	Every function Campaign/TowerPuzzles calls is here with the signature it
	keeps, and each answers with nothing: an empty roll, an empty order, an
	empty tag. The real module, from the tower puzzles' placement lane
	(Lane 2), replaces this file wholesale.
]]

local TowerOrder = {}

-- Light tower `index`'s roll: the bank, the order, the phrasing, the technician, the date and the line.
function TowerOrder.generate(_random: Random, _index: number): any
	return {}
end

-- The bank positions in throw order, as a copy: { 3, 1, 4, 2 }.
function TowerOrder.order(_values: any): { number }
	return {}
end

-- Those positions as one string: "3142".
function TowerOrder.answer(_values: any): string
	return ""
end

-- The bank's colour names, left to right as the box shows them.
function TowerOrder.colours(_values: any): { string }
	return {}
end

-- The order as it is said and printed: "BLUE, RED, YELLOW, GREEN".
function TowerOrder.spoken(_values: any): string
	return ""
end

-- The tag twice: the short print on it, then the whole page a reader opens (FL_ClueText).
function TowerOrder.surfaces(_values: any): (string, string)
	return "", ""
end

return TowerOrder
