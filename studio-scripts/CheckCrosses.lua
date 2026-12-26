--!nonstrict
--[[
	CheckCrosses — is there a red cross anywhere in this place?

	A red cross on white or on anything light is the emblem of the Red Cross. The law keeps it for
	ambulances and field hospitals in a war, so it may not be in a game or in its ads. A white cross on
	green is the sign for first aid, and everybody may use that one.

	Do NOT press Play. Paste this into the COMMAND BAR and press Enter. It goes over the maps
	(ServerStorage.Maps), the models (ReplicatedStorage.Assets) and the Workspace, and prints three lists:

	  CROSS    red parts that are a cross together. It is sure of those. On a map the running game
	           paints them over by itself, white or green (src/server/Level/RedCross.lua); in Assets
	           nobody does, so change those by hand.
	  MAYBE    one red union or mesh, flat and about as wide as high. Its shape cannot be seen from
	           here. Click it in the Explorer and look. On a map the game finds out by itself, unless
	           its CollisionFidelity is Box or Hull: then give it "Cross" for a name, and it is painted.
	  PICTURE  a picture on something that is called medic, medkit, first aid, hospital, ambulance,
	           clinic, tent, aid, cross or red, or is in something called that. What is in a picture no
	           script can see. Look at each once. If there is a red cross in it, write its number into
	           PictureConfig.Emblems (src/shared/Config/PictureConfig.lua): the game takes it off, or
	           puts the one you write beside it in its place.

	The same thing on many parts is one line with how many there are, and the full name of one of them.
	Rojo has to be connected, or the game's scripts in the place already: it asks the game's own eye.

	It changes nothing.
]]
local LINES = 60 -- of each list, at most

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

-- Anywhere in a name, and as a word of its own: "Shredder" has no red in it, and "Content" no tent.
local ANYWHERE = { "medic", "medkit", "firstaid", "hospital", "ambulance", "clinic" }
local WORDS = { med = true, tent = true, tents = true, aid = true, cross = true, crosses = true, red = true }

local PICTURES = {
	MeshPart = { "TextureID" },
	SpecialMesh = { "TextureId" },
	FileMesh = { "TextureId" },
	Decal = { "Texture" },
	Texture = { "Texture" },
	SurfaceAppearance = { "ColorMap" },
	ImageLabel = { "Image" },
	ImageButton = { "Image" },
}

local function speaks(name)
	-- "RedCross_2" is red, cross.
	local spaced = string.gsub(name, "(%l)(%u)", "%1 %2")
	local plain = string.gsub(string.lower(name), "[%s_%-]", "")
	for _, word in ANYWHERE do
		if string.find(plain, word, 1, true) then
			return true
		end
	end
	for word in string.gmatch(string.lower(spaced), "%a+") do
		if WORDS[word] then
			return true
		end
	end
	return false
end

-- Asked of the thing and of everything it is in, and remembered: a tent has a hundred parts.
local spoken = {}
local function named(thing, root)
	local answer = spoken[thing]
	if answer == nil then
		answer = speaks(thing.Name)
			or (thing ~= root and thing.Parent ~= nil and thing.Parent ~= root and named(thing.Parent, root))
		spoken[thing] = answer
	end
	return answer
end

local function numberOf(value)
	if typeof(value) ~= "string" then
		local ok, address = pcall(function()
			return value.Uri
		end)
		value = if ok and typeof(address) == "string" then address else ""
	end
	value = string.lower(value)
	return string.match(value, "^%s*rbxassetid://%s*(%d+)")
		or string.match(value, "^%s*https?://[^%s]-[?&]id=(%d+)")
		or string.match(value, "^%s*(%d+)%s*$")
end

local function sizeOf(thing)
	local part = if thing:IsA("BasePart") then thing else thing:FindFirstAncestorWhichIsA("BasePart")
	if not part then
		return "no part", "-"
	end
	local size, color = part.Size, part.Color
	return string.format("%.1f x %.1f x %.1f", size.X, size.Y, size.Z),
		string.format("%d,%d,%d", color.R * 255 + 0.5, color.G * 255 + 0.5, color.B * 255 + 0.5)
end

-- A list that says the same thing once, and how often.
local function newList(word)
	return { word = word, order = {}, by = {}, count = 0 }
end
local function note(list, key, thing, more)
	list.count += 1
	local entry = list.by[key]
	if entry then
		entry.count += 1
		return
	end
	local size, color = sizeOf(thing)
	entry = {
		count = 1,
		text = string.format(
			"%s (%s, %s, color %s)%s",
			thing:GetFullName(),
			thing.ClassName,
			size,
			color,
			more
		),
	}
	list.by[key] = entry
	table.insert(list.order, entry)
end
local function show(list)
	for index, entry in list.order do
		if index > LINES then
			print(string.format("[CheckCrosses] %-8s and %d more like these", list.word, #list.order - LINES))
			break
		end
		print(
			string.format(
				"[CheckCrosses] %-8s %s%s",
				list.word,
				if entry.count > 1 then string.format("%d x  ", entry.count) else "",
				entry.text
			)
		)
	end
end

local RedCross = nil
do
	-- Out of a copy, for Studio remembers a module as it first was.
	local module = ServerScriptService:FindFirstChild("RedCross", true)
	local ok, answer = pcall(function()
		return require(module:Clone())
	end)
	if ok then
		RedCross = answer
	else
		warn(
			"[CheckCrosses] The game's own RedCross module is not in ServerScriptService, so only pictures are "
				.. "listed. Connect Rojo and run this again."
		)
	end
end

local crosses, maybes, pictures = newList("CROSS"), newList("MAYBE"), newList("PICTURE")

local ROOTS = {
	ServerStorage:FindFirstChild("Maps"),
	ReplicatedStorage:FindFirstChild("Assets") or false,
	ServerStorage:FindFirstChild("Assets") or false,
	workspace,
}
for _, root in ROOTS do
	if not root then
		continue
	end
	if RedCross then
		local found, unsure, texts = RedCross.look(root)
		for _, cross in found do
			local part = cross.parts[1]
			note(
				crosses,
				part,
				part,
				if #cross.parts > 1
					then string.format(", %d parts together", #cross.parts)
					else ", called a cross"
			)
		end
		for _, label in texts do
			note(crosses, label, label, ", a red + as a text")
		end
		for _, part in unsure do
			local size = sizeOf(part)
			note(maybes, part.Name .. size, part, "")
		end
	end
	for _, thing in root:GetDescendants() do
		local properties = PICTURES[thing.ClassName]
		if not properties or not named(thing, root) then
			continue
		end
		for _, property in properties do
			local ok, value = pcall(function()
				return thing[property]
			end)
			local number = if ok then numberOf(value) else nil
			if number then
				note(pictures, number, thing, "  " .. property .. " " .. number)
			end
		end
	end
end

print("[CheckCrosses] ── red crosses, and what may be one ──")
show(crosses)
show(maybes)
show(pictures)
print(
	string.format(
		"[CheckCrosses] %d red cross(es) out of parts, %d red union(s) or mesh(es) to look at (%d kinds), "
			.. "%d different picture(s) to look at.",
		crosses.count,
		maybes.count,
		#maybes.order,
		#pictures.order
	)
)
