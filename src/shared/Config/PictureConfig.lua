--!strict
--[[
	PictureConfig — the pictures in the place that Roblox will not give to this game, and what is
	shown in place of each.

	A model out of the toolbox often wears a picture that belongs to somebody else. Roblox can refuse
	such a picture to this game ("Asset is not approved for the requester"), and then whatever wears
	it is blank. The picture's number is not in any script, only on the models in the place, and there
	it can be on dozens of them.

	So write the number down here, once, with the number of the picture that is to stand in for it.
	Before the first map is put out the server gives every thing in the place that wears the refused
	one the other (Server/Assets/PictureStandIns). The place itself stays as it is.

	── HOW TO WRITE ONE ────────────────────────────────────────────────────────
	["the refused number"] = "the new number"

	The new one may be a number, its digits, or rbxassetid:// and its digits. Empty means that there
	is none yet, and nothing is touched. It has to be an IMAGE's id and not a Decal's (a Decal shows
	nothing here), uploaded by the account this game belongs to, or allowed for this game: any other
	is refused as well.

	studio-scripts/CheckPictures.lua finds the refused ones, says what wears them, and says whether
	the stand-ins written here load.
]]

local PictureConfig = {}

PictureConfig.Refused = {
	-- The label of the pain pills, on the part "Paint" of every bottle on every map.
	["71391765427627"] = "",
} :: { [any]: any }

--[[ The digits of a picture's id, however it is written: a number, its digits, rbxassetid:// and its
     digits, or the web address that older models still have. Nil when it is none of those. ]]
function PictureConfig.numberOf(id: any): string?
	if typeof(id) == "number" then
		return if id >= 1 and id % 1 == 0 then string.format("%d", id) else nil
	elseif typeof(id) ~= "string" then
		return nil
	end
	local text = string.lower(id)
	return string.match(text, "^%s*(%d+)%s*$")
		or string.match(text, "^%s*rbxassetid://%s*(%d+)%s*$")
		or string.match(text, "^%s*https?://[^%s]-[?&]id=(%d+)")
end

--[[ What is to be done: the refused number, and the id that goes in its place. Without the ones that
     have no stand-in yet. The second answer is a line for each that nobody can read. ]]
function PictureConfig.standIns(): ({ [string]: string }, { string })
	local all: { [string]: string } = {}
	local lines: { string } = {}
	for refused, standIn in PictureConfig.Refused do
		if typeof(standIn) == "string" and not string.find(standIn, "%S") then
			continue
		end
		local from, to = PictureConfig.numberOf(refused), PictureConfig.numberOf(standIn)
		if not from or not to then
			table.insert(
				lines,
				string.format(
					'PictureConfig: "%s" = "%s" is not two picture numbers, so nothing is done about it.',
					tostring(refused),
					tostring(standIn)
				)
			)
		elseif from ~= to then
			all[from] = "rbxassetid://" .. to
		end
	end
	return all, lines
end

return PictureConfig
