--!strict
--[[
	ImportedSmith — the gunsmith's workbench, the parts that go on guns, the charms and the coats of paint,
	laid ready for everybody who needs them (Shared/Util/SmithPieces).

	Two files out of models/, each imported once: Gunsmith-1.glb with the bench and everything on it, and
	Paint-1.glb and Paint-2.glb with a coat for every gun and pattern. How the first is found and
	what is done with it: ImportedSet. What is not there, or did not come in well, is built out of blocks
	(Shared/Util/PartBlocks and BenchBlocks), so that every part can be bought, fitted and seen in a place
	where nobody has imported anything.

	Every piece gets its frame back: its pivot is the 0, 0, 0 it was modeled round, whichever way its mesh
	lies, and the points in it are attachments.

	A coat is a mesh nobody ever sees. What it is for is the SurfaceAppearance on it, which no script can
	make and any script can copy (Shared/Util/GunPaint).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local SmithPieces = require(Shared.Util.SmithPieces)

local Util = Shared:WaitForChild("Util")

local ImportedPlacing = require(script.Parent.ImportedPlacing)
local ImportedSet = require(script.Parent.ImportedSet)
local ImportedSmithPieces = require(script.Parent.ImportedSmithPieces)

local fold = ImportedPlacing.fold

local PIECES: { [string]: any } = ImportedSmithPieces.Pieces
local POINTS = table.freeze({
	SmithPieces.Line,
	SmithPieces.Lens,
	SmithPieces.Glow,
	SmithPieces.Hold,
	"Foot",
	"Neck",
})
-- What is built where no mesh is. Each has `names` and `build(name)`.
local BLOCKS = table.freeze({ "PartBlocks", "BenchBlocks" })

local ImportedSmith = {}

--[[ ImportedSet has stood the mesh where it is in its own frame, that frame at the origin of the world. So
     the pivot is whatever leads back there. ]]
local function dress(part: BasePart, piece: any)
	part.PivotOffset = part.CFrame:Inverse()
	for _, name in POINTS do
		local at = piece[name]
		if at then
			local point = Instance.new("Attachment")
			point.Name = name
			point.CFrame = part.CFrame:ToObjectSpace(CFrame.new(at))
			point.Parent = part
		end
	end
end

-- A mesh the importer cut in several is one piece all the same.
local function gather(folder: Instance)
	local seen: { [string]: { Instance } } = {}
	for _, child in folder:GetChildren() do
		seen[child.Name] = seen[child.Name] or {}
		table.insert(seen[child.Name], child)
	end
	for name, parts in seen do
		if #parts > 1 then
			local model = SmithPieces.model(name)
			for _, part in parts do
				part.Parent = model
			end
			model.Parent = folder
		end
	end
end

local function fill(folder: Instance): number
	local built = 0
	for _, called in BLOCKS do
		local module = Util:FindFirstChild(called)
		if not module then
			continue
		end
		local blocks = require(module) :: any
		for _, name in blocks.names do
			if not folder:FindFirstChild(name) then
				local piece = blocks.build(name)
				if piece then
					piece.Name = name
					piece.Parent = folder
					built += 1
				end
			end
		end
	end
	return built
end

-- ── the coats ───────────────────────────────────────────────────────────────

-- So many names in a line of the Output.
local NAMED = 6

local PATTERNS = {}
for _, paint in GunsmithConfig.Paints do
	PATTERNS[fold(paint.pattern)] = paint.pattern
end

--[[ PT_M4A1_Blotch, whatever the importer hung on it. A pair has two coats of each: L and R behind the
     gun's id. ]]
local function coatOf(name: string): string?
	local gun, rest = string.match(name, "^" .. SmithPieces.Coat .. "(%w+)_(%w+)")
	if not gun then
		return nil
	end
	local id = string.match(gun, "^(%w+)[LR]$")
	if not GunsmithConfig.takes(gun) and not (id and GunsmithConfig.takes(id)) then
		return nil
	end
	local said = fold(rest)
	for folded, pattern in PATTERNS do
		if string.sub(said, 1, #folded) == folded then
			return SmithPieces.Coat .. gun .. "_" .. pattern
		end
	end
	return nil
end

--[[ Said when some guns have coats and others have not: one of the two files is not there, or not whole. `with`
     has every gun a coat came for. "" when none is without. ]]
local function without(with: { [string]: boolean }): string
	local names: { string } = {}
	for id in GunsmithConfig.Guns do
		if not with[id] and not (with[id .. "L"] and with[id .. "R"]) then
			table.insert(names, id)
		end
	end
	if #names == 0 then
		return ""
	end
	table.sort(names)
	return string.format(
		" %d %s none and %s painted plain (%s%s): import Paint-1.glb and Paint-2.glb, both.",
		#names,
		if #names == 1 then "gun has" else "guns have",
		if #names == 1 then "is" else "are",
		table.concat(names, ", ", 1, math.min(#names, NAMED)),
		if #names > NAMED then " and others" else ""
	)
end

local function coats(): { string }
	local folder = Instance.new("Folder")
	folder.Name = SmithPieces.Coats
	local found, plain = 0, 0
	local guns: { [string]: boolean } = {}
	local came: { [Instance]: boolean } = {}
	for _, place in ImportedSet.places() do
		for _, part in place:GetDescendants() do
			if not part:IsA("BasePart") then
				continue
			end
			local name = coatOf(part.Name) or (part.Parent and coatOf(part.Parent.Name))
			if not name then
				continue
			end
			came[part.Parent :: Instance] = true
			local look = part:FindFirstChildWhichIsA("SurfaceAppearance")
			if not look then
				plain += 1
				part:Destroy()
				continue
			end
			if folder:FindFirstChild(name) then
				part:Destroy()
				continue
			end
			-- Where a coat is clear the second color comes through from under it.
			pcall(function()
				look.AlphaMode = Enum.AlphaMode.Overlay
			end)
			part.Name = name
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Parent = folder
			found += 1
			guns[string.match(name, "^" .. SmithPieces.Coat .. "(%w+)_") :: string] = true
		end
	end
	-- What they came in, when nothing is left in it.
	for from in came do
		local at: Instance? = from
		while at and at:IsA("Model") and #at:GetChildren() == 0 do
			local up = at.Parent
			at:Destroy()
			at = up
		end
	end
	folder.Parent = ReplicatedStorage
	if found == 0 then
		return if plain > 0
			then {
				"the coats of paint out of Paint-1.glb and Paint-2.glb came without their textures, so guns are "
					.. "painted plain. Import the two again with the importer's own settings: docs/GUNSMITH.md.",
			}
			else {}
	end
	-- (A pair has two coats of each pattern, and is one gun.)
	local count = 0
	for id in GunsmithConfig.Guns do
		if guns[id] or guns[id .. "L"] or guns[id .. "R"] then
			count += 1
		end
	end
	return {
		string.format("the coats of paint are in: %d coats for %d guns.%s", found, count, without(guns)),
		--[[ Whether a picture came with the clear places in it no script can ask, and only this paint shows it
		     at a glance: a light pattern on a dark ground. ]]
		"to see that the paint came in whole, look at WALLY NIGHT on the workbench: the Wallys on the gun have "
			.. "to be light. If they are dark, the import lost a part of the pictures.",
	}
end

--[[ Lays everything out. Answers what there is to tell the place's owner: a line for each file that is
     there, and none for one that is not. ]]
function ImportedSmith.settle(): { string }
	local lines = ImportedSet.settle({
		pieces = PIECES,
		file = ImportedSmithPieces.File,
		starts = { SmithPieces.Bench, SmithPieces.Part, SmithPieces.Charm },
		folder = SmithPieces.Folder,
		dress = dress,
		called = "the gunsmith's workbench",
		short = "the workbench",
		without = "the game builds its own out of blocks",
		others = "These did not come in, so import the file again",
		doc = "docs/GUNSMITH.md",
	})
	local folder = ReplicatedStorage:FindFirstChild(SmithPieces.Folder)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = SmithPieces.Folder
	end
	gather(folder :: Instance)
	fill(folder :: Instance)
	-- Only now: whoever waits for it finds all of it.
	folder.Parent = ReplicatedStorage
	for _, line in coats() do
		table.insert(lines, line)
	end
	return lines
end

return ImportedSmith
