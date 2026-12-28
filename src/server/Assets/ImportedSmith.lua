--!strict
--[[
	ImportedSmith — the gunsmith's workbench, the parts that go on guns, the charms and the coats of paint,
	laid ready for everybody who needs them (Shared/Util/SmithPieces).

	Six files out of models/, each imported once: Gunsmith-1.glb with the bench and everything on it,
	Paint-1.glb and Paint-2.glb with a coat for every gun and pattern, Gold-1.glb with every gun's coat of
	gold, Paint-3.glb with the six patterns of THE LONG NIGHT, and Paint-4.glb with all of that for the five guns
	that came in Guns-6.glb. How the first is found and what is done with
	it: ImportedSet. What is not there, or did not come in well, is built out of blocks (Shared/Util/PartBlocks
	and BenchBlocks), so that every part can be bought, fitted and seen in a place where nobody has imported
	anything.

	Every piece gets its frame back: its pivot is the 0, 0, 0 it was modeled round, whichever way its mesh
	lies, and the points in it are attachments.

	A coat is a mesh nobody ever sees. What it is for is the SurfaceAppearance on it, which no script can
	make and any script can copy (Shared/Util/GunPaint). The gold came later than the others and in a file of its
	own. A place without that file has nothing wrong with it: gold is plain metal there, as it was. The same
	goes for Paint-3: without it the six wear the patterns that are there (GunPaint.worn), and one line says so.
	And for Paint-4: without it those five are painted in one plain color.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local GunPaint = require(Shared.Util.GunPaint)
local NewGuns = require(Shared.Util.NewGuns)
local SeasonConfig = require(Shared.Config.SeasonConfig)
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

local PATTERNS = { [fold(GunPaint.Gilt)] = GunPaint.Gilt }
-- Those that came later, with the paints of THE LONG NIGHT, and how many they are.
local LATER: { [string]: boolean } = {}
-- Of the guns that came with Guns-6.glb: how many coats each has, and how many came without a picture.
local ofNew = { guns = {} :: { [string]: number }, gray = 0 }
local laterOnes = 0
for _, paint in GunsmithConfig.Paints do
	PATTERNS[fold(paint.pattern)] = paint.pattern
	if paint.like and not LATER[paint.pattern] then
		LATER[paint.pattern] = true
		laterOnes += 1
	end
end

--[[ PT_M4A1_Blotch, whatever the importer hung on it. A pair has two coats of each: L and R behind the
     gun's id. ]]
local function coatOf(name: string): string?
	local gun, rest = string.match(name, "^" .. SmithPieces.Coat .. "(%w+)_(%w+)")
	if not gun then
		return nil
	end
	local id = string.match(gun, "^(%w+)[LR]$")
	-- (Of all guns there can be: which of the new ones are in is not known yet, ImportedModels comes after this.)
	if not GunsmithConfig.Guns[gun] and not (id and GunsmithConfig.Guns[id]) then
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

--[[ Where a coat may lie: wherever anything imported may. And the gold when it was let go beside Assets and not in
     it, which ImportedSet does not know by its file's name. ]]
local function places(): { Instance }
	local list = ImportedSet.places()
	for _, root in { ReplicatedStorage, ServerStorage } :: { Instance } do
		for _, child in root:GetChildren() do
			if child:IsA("Model") and string.find(child.Name, "^Gold%-%d") then
				table.insert(list, child)
			end
		end
	end
	return list
end

--[[ How many guns of the bench have a coat, and which have none, in words for the Output. `with` has every gun
     a coat came for. (A pair has two coats of each pattern, and is one gun.) ]]
local function counted(with: { [string]: boolean }): (number, number, string)
	local names: { string } = {}
	local have = 0
	for id in GunsmithConfig.guns() do
		if with[id] or (with[id .. "L"] and with[id .. "R"]) then
			have += 1
		else
			table.insert(names, id)
		end
	end
	table.sort(names)
	return have,
		#names,
		table.concat(names, ", ", 1, math.min(#names, NAMED))
			.. (if #names > NAMED then " and others" else "")
end

--[[ Said when some guns have coats and others have not: one of the two files is not there, or not whole.
     "" when none is without. ]]
local function without(with: { [string]: boolean }): string
	local _, lost, names = counted(with)
	if lost == 0 then
		return ""
	end
	return string.format(
		" %d %s none and %s painted plain (%s): import Paint-1.glb and Paint-2.glb, both.",
		lost,
		if lost == 1 then "gun has" else "guns have",
		if lost == 1 then "is" else "are",
		names
	)
end

--[[ How it is with the gold, in one sentence. `gilt` has every gun its coat came for, and `gray` is how many
     came without a picture. No Gold-1 at all is no mistake, and is said as what it is. ]]
local function gold(gilt: { [string]: boolean }, gray: number): string
	local have, lost, names = counted(gilt)
	if have > 0 and lost == 0 then
		return string.format("The gold is in, for %d guns.", have)
	elseif have > 0 then
		return string.format(
			"The gold is in for %d of %d guns, and not for %s: import Gold-1.glb again.",
			have,
			have + lost,
			names
		)
	elseif gray > 0 then
		return "The gold came without its textures, so a golden gun is plain metal. Import Gold-1.glb again with "
			.. "the importer's own settings: docs/GUNSMITH.md."
	end
	return "The gold is not: a golden gun is plain metal until Gold-1.glb is imported."
end

--[[ How it is with the patterns of THE LONG NIGHT. `with` has every gun and how many of them came for it, and
     `gray` is how many came without a picture. That the file is not there is no fault, and does not sound like one. ]]
local function later(with: { [string]: number }, gray: number): string
	local whole: { [string]: boolean } = {}
	local any = false
	for gun, many in with do
		any = true
		whole[gun] = many >= laterOnes
	end
	local have, lost, names = counted(whole)
	if any and lost == 0 then
		return string.format("the %d paints of THE LONG NIGHT are in, for %d guns.", laterOnes, have)
	elseif any then
		return string.format(
			"the paints of THE LONG NIGHT are in for %d of %d guns. The others wear older patterns (%s): import "
				.. "Paint-3.glb again.",
			have,
			have + lost,
			names
		)
	elseif gray > 0 then
		return "the paints of THE LONG NIGHT came without their textures, so they wear older patterns. Import "
			.. "Paint-3.glb again with the importer's own settings: docs/GUNSMITH.md."
	end
	return "the paints of THE LONG NIGHT wear older patterns until Paint-3.glb is imported. Nothing is broken."
end

local function coats(): { string }
	local folder = Instance.new("Folder")
	folder.Name = SmithPieces.Coats
	-- Of the paint and of the gold: how many are good, how many came without a picture, and for which guns.
	local paint = { found = 0, gray = 0, guns = {} :: { [string]: boolean } }
	local gilt = { found = 0, gray = 0, guns = {} :: { [string]: boolean } }
	-- Of the later patterns it is counted how many each gun has: one is not all six.
	local night = { found = 0, gray = 0, guns = {} :: { [string]: boolean } }
	local each: { [string]: number } = {}
	local came: { [Instance]: boolean } = {}
	ofNew.guns, ofNew.gray = {}, 0
	for _, place in places() do
		for _, part in place:GetDescendants() do
			if not part:IsA("BasePart") then
				continue
			end
			local name = coatOf(part.Name) or (part.Parent and coatOf(part.Parent.Name))
			if not name then
				continue
			end
			came[part.Parent :: Instance] = true
			local gun, pattern = string.match(name, "^" .. SmithPieces.Coat .. "(%w+)_(%w+)$")
			local of = if pattern == GunPaint.Gilt
				then gilt
				elseif LATER[pattern :: string] then night
				else paint
			-- (The files for the older guns are whole or not without those, and these have a line of their own.)
			local new = NewGuns.isNew(gun)
			local look = part:FindFirstChildWhichIsA("SurfaceAppearance")
			if not look then
				if new then
					ofNew.gray += 1
				else
					of.gray += 1
				end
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
			if new then
				ofNew.guns[gun :: string] = (ofNew.guns[gun :: string] or 0) + 1
				continue
			end
			of.found += 1
			of.guns[gun :: string] = true
			if of == night then
				each[gun :: string] = (each[gun :: string] or 0) + 1
			end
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

	local ofGold = gold(gilt.guns, gilt.gray)
	-- (Nobody is told of a file that nothing needs: with the season switched off there is no way to these paints.)
	local ofNight = if SeasonConfig.Enabled or night.found + night.gray > 0
		then later(each, night.gray)
		else ""
	if paint.found > 0 then
		local said = {
			string.format(
				"the coats of paint are in: %d coats for %d guns.%s %s",
				paint.found,
				(counted(paint.guns)),
				without(paint.guns),
				ofGold
			),
			--[[ Whether a picture came with the clear places in it no script can ask, and only this paint shows it
			     at a glance: a light pattern on a dark ground. ]]
			"to see that the paint came in whole, look at WALLY NIGHT on the workbench: the Wallys on the gun have "
				.. "to be light. If they are dark, the import lost a part of the pictures.",
		}
		if ofNight ~= "" then
			table.insert(said, ofNight)
		end
		return said
	end
	local lines = {}
	if paint.gray > 0 then
		table.insert(
			lines,
			"the coats of paint out of Paint-1.glb and Paint-2.glb came without their textures, so guns are "
				.. "painted plain. Import the two again with the importer's own settings: docs/GUNSMITH.md."
		)
	end
	-- The gold alone is something to tell as well. (A line begins small.)
	if gilt.found > 0 or gilt.gray > 0 then
		table.insert(lines, string.lower(string.sub(ofGold, 1, 1)) .. string.sub(ofGold, 2))
	end
	if night.found > 0 or night.gray > 0 then
		table.insert(lines, ofNight)
	end
	return lines
end

--[[ Lays everything out. Answers what there is to tell the place's owner: a line for each file that is
     there, and none for one that is not. (Only of the gold the paint's line says that it is not there.) ]]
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

--[[ How it is with the paint of the guns out of Guns-6.glb, once ImportedModels has said which of them are in. Nothing
     when none is: then nobody needs Paint-4.glb. ]]
function ImportedSmith.settleNew(): { string }
	local wanted = 0
	for _ in PATTERNS do
		wanted += 1
	end
	local have, lost = 0, {} :: { string }
	for _, id in NewGuns.Ids do
		if not NewGuns.isIn(id) or not GunsmithConfig.Guns[id] then
			-- (Or one nobody can paint: a weapon out of a game pass has its own look.)
			continue
		elseif (ofNew.guns[id] or 0) >= wanted then
			have += 1
		else
			table.insert(lost, id)
		end
	end
	if #lost == 0 then
		return if have > 0
			then { string.format("the paint and the gold of the new guns are in, for %d of them.", have) }
			else {}
	elseif ofNew.gray > 0 then
		return {
			"the paint of the new guns came without its textures, so they are painted plain. Import Paint-4.glb again "
				.. "with the importer's own settings: docs/GUNSMITH.md.",
		}
	end
	return {
		string.format(
			"%s painted in one plain color until Paint-4.glb is imported. Nothing is broken.",
			table.concat(lost, ", ") .. (if #lost == 1 then " is" else " are")
		),
	}
end

return ImportedSmith
