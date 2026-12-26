--!nonstrict
--[[
	CheckPictures — which pictures in this place does Roblox refuse, and what wears them?

	Do NOT press Play. Paste this into the COMMAND BAR and press Enter. It goes over everything in the
	place (parts, decals, skies, clothes, screens, particles), asks Roblox for every picture once, and
	prints a line for each one that does not come: its number, on how many things it is, and the full
	name of one of them, so that you can click your way to it in the Explorer. A minute or two is
	normal in a big place.

	  REFUSED    Roblox does not give it to this game: it belongs to somebody else and is not shared,
	             or it was taken down. Whatever wears it is blank. Behind it stands what Roblox says
	             the number is, and whose.
	  NO ANSWER  it did not come in time. Run this again before you believe it.

	A number that is a Decal's and not an Image's can be among the ones that load, and still show
	nothing. So for the numbers in FIND, and for the game's own stand-ins, it says what each is.

	To have another picture in place of a refused one, on everything that wears it, write both numbers
	into src/shared/Config/PictureConfig.lua. (Not on a SurfaceAppearance, a MaterialVariant, a
	TerrainDetail or a CharacterMesh: those are changed here in Studio, by hand.)

	FIND is a list of numbers you want to find, whether they load or not. For each of those it names
	the things that wear it, up to NAMES of them, and it looks further than pictures: at meshes, sounds
	and animations, and into the text of the scripts. One that is nowhere in the place comes from
	outside it, mostly on the clothes or the avatar of somebody who plays.

	One warning: Roblox answers for YOU here. A picture that only you may see loads in Studio and is
	refused to the others, so the Output of a published game (F9) has the last word.

	It changes nothing. (Red lines of Roblox's own about a picture that failed to load are this script
	asking for it.)
]]
local FIND = {
	12750808378,
	9154646695,
	9059621289,
	8541928197,
	6531112916,
	1694129859,
	122022304,
	32979317,
	71391765427627,
}
local ALL = false -- true: a line for every picture, also for the ones that load
local NAMES = 5 -- how many things are named for a number in FIND
local GROUP = 20 -- pictures asked for at the same time
local WAIT = 12 -- seconds, at most, for one group
local LIMIT = 300 -- seconds, at most, for all of the asking

local ContentProvider = game:GetService("ContentProvider")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PLACES = {
	"Workspace",
	"ReplicatedStorage",
	"ServerStorage",
	"Lighting",
	"MaterialService",
	"StarterGui",
	"StarterPack",
	"StarterPlayer",
	"ReplicatedFirst",
	"ServerScriptService",
	"SoundService",
}

local MAPS = { "ColorMap", "NormalMap", "MetalnessMap", "RoughnessMap", "EmissiveMaskContent" }
local PICTURES = {
	MeshPart = { "TextureID" },
	SpecialMesh = { "TextureId" },
	FileMesh = { "TextureId" },
	CharacterMesh = { "BaseTextureId", "OverlayTextureId" },
	-- (A Decal's ColorMap is its Texture under another name.)
	Decal = { "Texture", "NormalMap", "MetalnessMap", "RoughnessMap" },
	Texture = { "Texture", "NormalMap", "MetalnessMap", "RoughnessMap" },
	SurfaceAppearance = MAPS,
	MaterialVariant = MAPS,
	TerrainDetail = MAPS,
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
-- Only for FIND: numbers that are on something, and are no picture there.
local OTHERS = {
	MeshPart = { "MeshId" },
	SpecialMesh = { "MeshId" },
	FileMesh = { "MeshId" },
	CharacterMesh = { "MeshId" },
	Sound = { "SoundId" },
	Animation = { "AnimationId" },
	StringValue = { "Value" },
}
local SCRIPTS = { Script = true, LocalScript = true, ModuleScript = true }
local KINDS = {
	[1] = "an Image",
	[2] = "a T-Shirt",
	[3] = "a sound",
	[4] = "a mesh",
	[11] = "a Shirt",
	[12] = "Pants",
	[13] = "a DECAL, so write down its Image's number and not this one",
	[24] = "an animation",
	[40] = "a mesh",
}

-- The digits of an id: rbxassetid://1, http://www.roblox.com/asset/?id=1, 1, or a Content with one in it.
local function numberOf(value)
	if typeof(value) == "number" then
		return if value >= 1 then string.format("%d", value) else nil
	elseif typeof(value) ~= "string" then
		local ok, address = pcall(function()
			return value.Uri
		end)
		value = if ok and typeof(address) == "string" then address else ""
	end
	value = string.lower(value)
	return string.match(value, "^%s*(%d+)%s*$")
		or string.match(value, "^%s*rbxassetid://%s*(%d+)")
		or string.match(value, "^%s*https?://[^%s]-[?&]id=(%d+)")
end

-- ── what is in the place ────────────────────────────────────────────────────

local wanted, wantedOrder = {}, {}
for _, id in FIND do
	local number = numberOf(id)
	if number and not wanted[number] then
		wanted[number] = {}
		table.insert(wantedOrder, number)
	end
end

local pictures, order = {}, {}
local worn = 0

local function note(thing, property, isPicture)
	-- A name this Studio does not have, or one it does not show, throws.
	local ok, value = pcall(function()
		return thing[property]
	end)
	local number = if ok then numberOf(value) else nil
	if not number then
		return
	end
	if isPicture then
		local entry = pictures[number]
		if not entry then
			entry = { number = number, count = 0, thing = thing, property = property }
			pictures[number] = entry
			table.insert(order, entry)
		end
		entry.count += 1
		worn += 1
	end
	if wanted[number] then
		table.insert(wanted[number], string.format("%s (%s)", thing:GetFullName(), property))
	end
end

-- Whether a script has this number in it, and not a longer one that begins or ends like it.
local function says(source, number)
	return string.find(source, number, 1, true) ~= nil
		and string.find(source, "%f[%d]" .. number .. "%f[%D]") ~= nil
end

for _, name in PLACES do
	local ok, place = pcall(game.GetService, game, name)
	if not ok then
		continue
	end
	for _, thing in place:GetDescendants() do
		local class = thing.ClassName
		for _, property in PICTURES[class] or {} do
			note(thing, property, true)
		end
		if #wantedOrder == 0 then
			continue
		end
		for _, property in OTHERS[class] or {} do
			note(thing, property, false)
		end
		if SCRIPTS[class] and thing.Name ~= "PictureConfig" then
			local readable, source = pcall(function()
				return thing.Source
			end)
			for _, number in if readable then wantedOrder else {} do
				if says(source, number) then
					table.insert(
						wanted[number],
						string.format("%s (in the script's text)", thing:GetFullName())
					)
				end
			end
		end
	end
end

-- The stand-ins of the game's own list. Out of a copy, for Studio remembers a module as it first was.
local standIns = {}
do
	local config = ReplicatedStorage:FindFirstChild("PictureConfig", true)
	local ok, module = pcall(function()
		return require(config:Clone())
	end)
	if ok then
		for refused, id in module.Refused do
			local from, to = numberOf(refused), numberOf(id)
			if from and to then
				standIns[from] = to
			end
		end
	end
end

-- ── asking Roblox ───────────────────────────────────────────────────────────

local answers = {} -- number -> Enum.AssetFetchStatus, once there is one
local began = os.clock()
local function late()
	return os.clock() - began > LIMIT
end

--[[ Through a label for each: a label says that the number is meant to be a picture, and a bare id
     does not, and gets the wrong answer. Never put anywhere, so nothing in the place changes. ]]
local function ask(numbers)
	for first = 1, #numbers, GROUP do
		if late() then
			return
		end
		local open = 0
		for index = first, math.min(first + GROUP - 1, #numbers) do
			local number = numbers[index]
			open += 1
			task.spawn(function()
				local label = Instance.new("ImageLabel")
				label.Image = "rbxassetid://" .. number
				pcall(function()
					ContentProvider:PreloadAsync({ label }, function(_content, status)
						answers[number] = status
					end)
				end)
				label:Destroy()
				open -= 1
			end)
		end
		local groupBegan = os.clock()
		while open > 0 and os.clock() - groupBegan < WAIT do
			task.wait(0.05)
		end
	end
end

local numbers, listed = {}, {}
local function list(number)
	if not listed[number] then
		listed[number] = true
		table.insert(numbers, number)
	end
end
for _, entry in order do
	list(entry.number)
end
for _, number in standIns do
	list(number)
end

print(
	string.format(
		"[CheckPictures] %d different pictures, on %d things. Asking Roblox for each of them...",
		#order,
		worn
	)
)
ask(numbers)
-- Once more for what did not come: a busy minute at Roblox looks just like a refusal.
local again = {}
for _, number in numbers do
	if answers[number] ~= Enum.AssetFetchStatus.Success then
		table.insert(again, number)
	end
end
ask(again)

local function wordFor(number)
	local status = answers[number]
	if status == Enum.AssetFetchStatus.Success then
		return "loads"
	end
	return if status == Enum.AssetFetchStatus.Failure then "REFUSED" else "NO ANSWER"
end

local PHRASES = { loads = "loads", REFUSED = "is refused", ["NO ANSWER"] = "did not answer" }

-- What Roblox says a number is, and whose. One request each, so not for every picture that loads.
local function about(number)
	if late() then
		return "no time left to ask what it is"
	end
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfo(tonumber(number), Enum.InfoType.Asset)
	end)
	if not ok or typeof(info) ~= "table" then
		return "Roblox says nothing about it"
	end
	return string.format(
		'"%s" by %s, %s',
		tostring(info.Name),
		tostring(info.Creator and info.Creator.Name),
		KINDS[info.AssetTypeId] or "asset type " .. tostring(info.AssetTypeId)
	)
end

-- ── the answers ─────────────────────────────────────────────────────────────

table.sort(order, function(a, b)
	if a.count ~= b.count then
		return a.count > b.count
	end
	return a.number < b.number
end)

local counts = { loads = 0, REFUSED = 0, ["NO ANSWER"] = 0 }
for _, entry in order do
	local word = wordFor(entry.number)
	counts[word] += 1
	if word == "loads" and not ALL then
		continue
	end
	local line = string.format(
		"[CheckPictures] %-9s  %-15s  on %-5d  %s (%s)",
		word,
		entry.number,
		entry.count,
		entry.thing:GetFullName(),
		entry.property
	)
	if word == "loads" then
		print(line)
	else
		warn(line .. "   " .. about(entry.number))
	end
end
print(
	string.format(
		"[CheckPictures] %d load, %d refused, %d without an answer.",
		counts.loads,
		counts.REFUSED,
		counts["NO ANSWER"]
	)
)

-- What each stand-in is as well: a Decal's number can load, and still show nothing.
for refused, standIn in standIns do
	print(
		string.format(
			"[CheckPictures] The game's stand-in for %s is %s, which %s: %s",
			refused,
			standIn,
			PHRASES[wordFor(standIn)],
			about(standIn)
		)
	)
end

if #wantedOrder > 0 then
	print("[CheckPictures] The numbers in FIND:")
end
for _, number in wantedOrder do
	local found = wanted[number]
	if #found == 0 then
		print(string.format("[CheckPictures]   %-15s  nowhere in this place", number))
		continue
	end
	print(
		string.format(
			"[CheckPictures]   %-15s  %d time(s)%s",
			number,
			#found,
			if pictures[number] then ", and it " .. PHRASES[wordFor(number)] .. ": " .. about(number) else ""
		)
	)
	for index = 1, math.min(#found, NAMES) do
		print("[CheckPictures]       " .. found[index])
	end
	if #found > NAMES then
		print(string.format("[CheckPictures]       and %d more", #found - NAMES))
	end
end
