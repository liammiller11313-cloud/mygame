--!strict
--[[
	PictureConfig — the pictures in the place that Roblox will not give to this game, or that may not
	be in it, and what is shown in place of each.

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

	── AND PICTURES THAT MAY NOT BE SHOWN AS THEY ARE ──────────────────────────
	The red cross is an emblem the law protects, and it may not be in a game (Server/Level/RedCross
	says why). Out of parts the game finds one by itself. In a picture nobody can by script, so those
	are written down here: Emblems for what the models in the place wear, and Covers for the pictures
	in the menu.
]]

local PictureConfig = {}

PictureConfig.Refused = {
	-- The label of the pain pills, on the part "Paint" of every bottle on every map.
	["71391765427627"] = "rbxassetid://113992219153076",
} :: { [any]: any }

--[[
	Pictures on the place's models that have a red cross in them, written like the ones above. Empty
	means here that the picture goes, and what wore it shows its own color. Found with
	studio-scripts/CheckCrosses.lua, which lists the ones a person ought to look at. None so far.

	["the picture's number"] = "a new number, or empty"
]]
PictureConfig.Emblems = {} :: { [any]: any }

--[[
	Small patches over the pictures of the menu, each in the color of what is beside it, so that a red
	cross in one is not seen (UI/PicturePatches lays them on). For the time until there is a picture
	without one: that has another number, is not in this list, and nothing is drawn over it.

	By the picture's number: how many times as wide as high it is, and its patches. Where a patch has
	its middle and how large it is are shares of the whole picture, `turn` is in degrees, clockwise,
	and the color is the one in the picture itself, before the menu tints it.
]]
export type Patch = {
	x: number,
	y: number,
	wide: number,
	high: number,
	turn: number?,
	color: Color3,
}
export type Cover = { aspect: number, patches: { Patch } }

PictureConfig.Covers = {
	-- Zombieville's card. The cross lies on the near slope of the army tent, right under its ridge.
	["133615664807337"] = {
		aspect = 1280 / 584,
		patches = {
			{ x = 0.6598, y = 0.5812, wide = 0.0625, high = 0.0735, color = Color3.fromRGB(199, 208, 171) },
		},
	},
	-- Its backdrop, from the air: one on each slope of the same tent, each a slanted fleck.
	["78058733807837"] = {
		aspect = 1.7685,
		patches = {
			{
				x = 0.5727,
				y = 0.5761,
				wide = 0.0185,
				high = 0.013,
				turn = -27,
				color = Color3.fromRGB(188, 199, 156),
			},
			{
				x = 0.6058,
				y = 0.5799,
				wide = 0.0198,
				high = 0.0165,
				turn = 36,
				color = Color3.fromRGB(197, 208, 165),
			},
		},
	},
} :: { [string]: Cover }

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

-- The patches for a picture, by its id in any of those ways. Nil for one that needs none.
function PictureConfig.coverOf(id: any): Cover?
	local number = PictureConfig.numberOf(id)
	return if number then PictureConfig.Covers[number] else nil
end

--[[ What is to be done: the number of the picture that goes, and the id that takes its place, empty
     for a red cross that nothing takes the place of. Without the refused ones that have no stand-in
     yet. The second answer is a line for each that nobody can read. ]]
function PictureConfig.standIns(): ({ [string]: string }, { string })
	local all: { [string]: string } = {}
	local lines: { string } = {}
	local function read(list: string, picture: any, standIn: any)
		local empty = typeof(standIn) == "string" and not string.find(standIn, "%S")
		if empty and list == "Refused" then
			return
		end
		local from, to = PictureConfig.numberOf(picture), PictureConfig.numberOf(standIn)
		if not from or not (to or empty) then
			table.insert(
				lines,
				string.format(
					'PictureConfig.%s: "%s" = "%s" is not two picture numbers, so nothing is done about it.',
					list,
					tostring(picture),
					tostring(standIn)
				)
			)
		elseif not to then
			all[from] = ""
		elseif from ~= to then
			all[from] = "rbxassetid://" .. to
		end
	end
	for picture, standIn in PictureConfig.Refused do
		read("Refused", picture, standIn)
	end
	for picture, standIn in PictureConfig.Emblems do
		read("Emblems", picture, standIn)
	end
	return all, lines
end

return PictureConfig
