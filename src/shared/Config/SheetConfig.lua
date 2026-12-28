--!strict
--[[
	SheetConfig — a mission sheet for every map: eight stamps for eight ways to play it, each once.

	A reason to go back to a map one knows. None of them needs a friend and none is about being fast. What each asks for
	is decided by the server (Economy/SheetService); `how` is what a player reads, so the two have to say the same.
	A stamp pays watts while there is a season (SeasonConfig.Watts.Stamp) and Scrip always.
]]

local SheetConfig = {}

SheetConfig.Enabled = true

export type Stamp = {
	id: string,
	name: string,
	how: string,
	mode: string,
}

local function stamp(id: string, name: string, mode: string, how: string): Stamp
	return table.freeze({ id = id, name = name, mode = mode, how = how })
end

SheetConfig.Stamps = table.freeze({
	stamp("Out", "ESCAPED", "Campaign", "Escape."),
	stamp("Clean", "NEVER DOWN", "Campaign", "Escape without going down once."),
	stamp("Alone", "ALL BY YOURSELF", "Campaign", "Escape with nobody else in the round."),
	stamp("Wally", "WALLY CAME TOO", "Campaign", "Escape with Wally in one piece."),
	stamp("Hard", "HARD OR DEVIL", "Campaign", "Escape on HARD or on DEVIL."),
	stamp("Held", "ALL 15 WAVES", "Classic", "Hold out to the last wave."),
	stamp("Room", "THE LOOT ROOM", "Classic", "Be there when the loot room opens."),
	stamp(
		"Quiet",
		"PISTOLS AND BLADES",
		"Classic",
		"Reach wave 8 with 40 kills, all of them with pistols and blades."
	),
}) :: { Stamp }

SheetConfig.Maps = table.freeze({ "Zombieville", "Clinton", "Crossroads", "Backrooms" })

-- Scrip for a stamp, and once for a full sheet.
SheetConfig.Scrip = 10
SheetConfig.Full = 60

-- For PISTOLS AND BLADES.
SheetConfig.Quiet = table.freeze({ Wave = 8, Kills = 40 })

local byId: { [string]: Stamp } = {}
for _, entry in SheetConfig.Stamps do
	byId[entry.id] = entry
end

function SheetConfig.get(id: any): Stamp?
	return if typeof(id) == "string" then byId[id] else nil
end

function SheetConfig.isMap(id: any): boolean
	return typeof(id) == "string" and table.find(SheetConfig.Maps, id) ~= nil
end

return table.freeze(SheetConfig)
