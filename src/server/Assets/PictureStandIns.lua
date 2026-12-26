--!strict
--[[
	PictureStandIns — gives whatever in the place wears a picture that Roblox refuses the picture that
	is to stand in for it, and takes off the ones with a red cross in them. Which ones those are is
	written down in Shared/Config/PictureConfig.

	Once, by the server, before anything else has looked at the place (init.server.lua). Every map,
	gun and rig in the game is a copy of one that lies there, so a copy made later has the new picture
	by itself: the bottles of a map, the one in a hand, the one on the floor and the picture of it on a
	hotbar tile. Nothing in this game fetches models from Roblox while it runs. Everybody who joins is
	sent what the server has by then, and somebody who was there already is sent the change.

	A running game is a copy of the place, so the models in the place keep the picture they have.

	With no stand-in written down it does not even look.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PictureConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.PictureConfig)

local PictureStandIns = {}

--[[ Where the place's own things lie. Skies are in Lighting, and screens the owner made in
     StarterGui. ]]
local ROOTS = {
	"Workspace",
	"ReplicatedStorage",
	"ServerStorage",
	"Lighting",
	"StarterGui",
	"StarterPack",
	"StarterPlayer",
	"ReplicatedFirst",
}

--[[ What wears a picture, by its exact class, and in which properties. By ClassName and not by IsA:
     a place has a hundred thousand things in it, and this is one question for each and not ten. ]]
local WEARS: { [string]: { string } } = {
	MeshPart = { "TextureID" },
	SpecialMesh = { "TextureId" },
	FileMesh = { "TextureId" },
	Decal = { "Texture" },
	Texture = { "Texture" },
	ImageLabel = { "Image" },
	ImageButton = { "Image", "HoverImage", "PressedImage" },
	ScrollingFrame = { "TopImage", "MidImage", "BottomImage" },
	Sky = {
		"SkyboxBk",
		"SkyboxDn",
		"SkyboxFt",
		"SkyboxLf",
		"SkyboxRt",
		"SkyboxUp",
		"SunTextureId",
		"MoonTextureId",
	},
	ParticleEmitter = { "Texture" },
	Beam = { "Texture" },
	Trail = { "Texture" },
	Tool = { "TextureId" },
	Shirt = { "ShirtTemplate" },
	Pants = { "PantsTemplate" },
	ShirtGraphic = { "Graphic" },
	ClickDetector = { "CursorIcon" },
}

--[[ A SurfaceAppearance's maps. A script may read them, under these names, and may not write them:
     only Studio can. It may take the whole thing off, and that is what happens to one with a red
     cross: its mesh shows its own picture or color then. ]]
local MAPS = { "ColorMapContent", "NormalMapContent", "MetalnessMapContent", "RoughnessMapContent" }

--[[
	Puts every stand-in in its place, and answers the lines for the Output: one with how many it was,
	and none when there was nothing to do. Something that cannot be written is left as it is.
]]
function PictureStandIns.settle(): { string }
	local standIns, lines = PictureConfig.standIns()
	if next(standIns) == nil then
		return lines
	end
	local began = os.clock()

	--[[ What each id that turns up is worth, so that it is taken apart once and not on every one of
	     the thousand parts that wear it: its stand-in, or false. ]]
	local known: { [string]: string | false } = {}
	local function standInFor(held: string): string | false
		local answer = known[held]
		if answer == nil then
			local number = PictureConfig.numberOf(held)
			answer = number and standIns[number] or false
			known[held] = answer
		end
		return answer
	end

	local emblems: { [string]: boolean } = {}
	for picture in PictureConfig.Emblems do
		local number = PictureConfig.numberOf(picture)
		if number then
			emblems[number] = true
		end
	end

	local changed, stuck = 0, 0
	local firstMap: string? = nil
	local maps = 0

	local function lookAtMaps(thing: Instance)
		local emblem = false
		for _, name in MAPS do
			-- An engine that does not have the name yet throws.
			local ok, address = pcall(function()
				return (thing :: any)[name].Uri
			end)
			if ok and typeof(address) == "string" and standInFor(address) then
				if emblems[PictureConfig.numberOf(address) or ""] then
					emblem = true
					continue
				end
				maps += 1
				firstMap = firstMap
					or string.format(
						"%s (%s, %s)",
						thing:GetFullName(),
						string.gsub(name, "Content$", ""),
						address
					)
			end
		end
		if emblem then
			thing:Destroy()
			changed += 1
		end
	end

	local function goOver(root: Instance)
		for _, thing in root:GetDescendants() do
			local class = thing.ClassName
			local names = WEARS[class]
			if names then
				for _, name in names do
					local standIn = standInFor((thing :: any)[name])
					if standIn then
						local ok = pcall(function()
							(thing :: any)[name] = standIn
						end)
						if ok then
							changed += 1
						else
							stuck += 1
						end
					end
				end
			elseif class == "SurfaceAppearance" then
				lookAtMaps(thing)
			end
		end
	end

	for _, name in ROOTS do
		-- One at a time: whatever might go wrong in one of them, the others are gone over.
		local ok, why = pcall(function()
			goOver(game:GetService(name :: any))
		end)
		if not ok then
			table.insert(lines, string.format("the pictures in %s: %s", name, tostring(why)))
		end
	end

	if changed + stuck > 0 then
		table.insert(
			lines,
			string.format(
				"%d picture(s) that Roblox refuses%s have their stand-in%s (Shared/Config/PictureConfig, %.0f ms)",
				changed,
				if next(emblems) then ", or with a red cross in them," else "",
				if stuck > 0 then string.format(", and %d could not be changed", stuck) else "",
				(os.clock() - began) * 1000
			)
		)
	end
	if firstMap then
		table.insert(
			lines,
			string.format(
				"%s is a picture Roblox refuses, and no script may change a SurfaceAppearance: put the new one "
					.. "in by hand, in Studio.%s",
				firstMap,
				if maps > 1 then string.format(" There are %d like it.", maps) else ""
			)
		)
	end
	return lines
end

return PictureStandIns
