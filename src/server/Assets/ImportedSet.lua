--!strict
--[[
	ImportedSet — a set of things modeled in Blender and imported once: the living room of the Campaign's film
	(ImportedRoom), its street and the helicopter of the escape (ImportedCutscenes: two sets in one file), the
	workbench with everything on it (ImportedSmith), what the light towers' puzzles ask for (ImportedPuzzle).

	── HOW IT GETS THERE ───────────────────────────────────────────────────────
	As the guns do (ImportedModels): the file out of models/ is imported once in Studio and what comes out
	is put into Assets. Into it, or into any folder of it: beside the guns is fine. If nobody moves it, it
	is still in the Workspace, where the importer puts what it makes, and is found there too.

	── WHAT IS DONE WITH IT ────────────────────────────────────────────────────
	It is known by the names of its meshes, and nothing else about it is believed: how big it came in,
	turned which way and where, is taken back from where the middles of the pieces lie to each other
	(ImportedPlacing). Each piece is then looked at by itself. One that is missing, was moved, or came
	without its pictures is left out, and whoever wanted it builds that one thing out of parts.
	What is good is stood at the origin of its own frame, made so that nothing can touch it, and laid into a
	folder in ReplicatedStorage. What it came in is taken away: it is never seen in the map, and no list of
	the owner's models has it.
	A file whose pictures were changed comes out again under the next number, and its owner may import that and
	leave the old one lying there. The pieces with another picture have letters behind their names in the new
	file (`called`), by which the two are told apart, and the newer one is used.

	── WHEN ────────────────────────────────────────────────────────────────────
	Once, by the server, before anything looks for models: init.server.lua, before ImportedModels. On the
	running game only, which is a copy: the place keeps the model as it was imported.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local ImportedPlacing = require(script.Parent.ImportedPlacing)

local fold = ImportedPlacing.fold

-- How far a piece's middle may be from its place, and its sides from their size, in studs of the room.
local NEAR = 0.15
-- So many different pieces, or it is somebody's own thing with a name like one of ours.
local FEWEST = 3
local FEWEST_IN_WORKSPACE = 6
-- So many pieces are asked how the whole lies.
local ASKED = 10
-- So many names in a line of the Output.
local NAMED = 8

--[[ What models/pack_*.py write down of a piece: the middle of its box and its size as they lie in the file,
     where the 0, 0, 0 of its own frame is in it when it has one, and what its mesh is called there when that is
     more than its name. ]]
export type Piece = { center: Vector3, size: Vector3, origin: Vector3?, called: string? }

export type Spec = {
	pieces: { [string]: any },
	file: string,
	starts: { string }, -- how the names of its meshes begin
	folder: string, -- where the pieces go, in ReplicatedStorage
	-- What else is written on a mesh that lies ready. `now`: it has the picture it is to have, and not an older one.
	dress: ((part: BasePart, piece: any, now: boolean) -> ())?,
	-- For the Output: what it is, in full and in short, who does without it, and where to read on.
	called: string,
	short: string,
	without: string,
	others: string,
	doc: string,
}

type Parts = { BasePart }
type Known = { rows: { { any } }, starts: { string }, total: number }
type Import = {
	from: Instance, -- what the pieces are in
	place: Instance, -- where that was found
	pieces: { [string]: Parts },
	now: { [BasePart]: boolean }, -- what has the picture it is to have
	all: Parts,
	rounds: { [Instance]: boolean }, -- the models round the single ones
}

local ImportedSet = {}

-- Every piece by its folded name, the longest first: "LR_Wally" is how "LR_WallyBelly" begins as well.
local function known(spec: Spec): Known
	local rows: { { any } } = {}
	for name in spec.pieces do
		local called = spec.pieces[name].called
		table.insert(rows, { fold(name), name, if called then fold(called) else "" })
	end
	table.sort(rows, function(a, b)
		return if #a[1] == #b[1] then a[1] < b[1] else #a[1] > #b[1]
	end)
	local starts = {}
	for _, start in spec.starts do
		table.insert(starts, fold(start))
	end
	return { rows = rows, starts = starts, total = #rows }
end

-- ── finding it ──────────────────────────────────────────────────────────────

--[[ Which piece a part is of. An importer hangs a number on a name, or puts the mesh in a model that has
     it, so what counts is how a name begins: the part's own, and then those of the two round it. And whether it is
     called what it is in the file of today. ]]
local function pieceOf(part: BasePart, place: Instance, of: Known): (string?, boolean)
	local at: Instance? = part
	for _ = 1, 3 do
		if not at or at == place then
			return nil, false
		end
		local said = fold(at.Name)
		for _, start in of.starts do
			if string.sub(said, 1, #start) == start then
				for _, row in of.rows do
					if string.sub(said, 1, #row[1]) == row[1] then
						return row[2], string.sub(said, 1, #row[3]) == row[3]
					end
				end
			end
		end
		at = at.Parent
	end
	return nil, false
end

--[[ The import with the most pieces in `place`, of the parts that no other import has yet (`taken`).
     It is what the pieces are in together: a model, the one round that, or the folder itself. ]]
local function look(place: Instance, taken: { [BasePart]: boolean }, of: Known): Import?
	local parts: { [BasePart]: string } = {}
	local now: { [BasePart]: boolean } = {}
	local kinds: { [Instance]: { [string]: boolean } } = {}
	local count: { [Instance]: number } = {}
	for _, part in place:GetDescendants() do
		if not part:IsA("BasePart") or taken[part] then
			continue
		end
		local name, today = pieceOf(part, place, of)
		if not name then
			continue
		end
		parts[part], now[part] = name, today
		local at: Instance? = part.Parent
		while at do
			kinds[at] = kinds[at] or {}
			if not kinds[at][name] then
				kinds[at][name] = true
				count[at] = (count[at] or 0) + 1
			end
			if at == place then
				break
			end
			at = at.Parent
		end
	end
	local from = place
	if (count[from] or 0) < (if place == Workspace then FEWEST_IN_WORKSPACE else FEWEST) then
		return nil
	end
	while true do
		local best: Instance? = nil
		local most, sum = 0, 0
		for _, child in from:GetChildren() do
			local has = count[child] or 0
			sum += has
			if has > most then
				best, most = child, has
			end
		end
		-- Further in while one of them has all there is, or while they have the same things twice: it was
		-- imported more than once.
		if best and (most == count[from] or sum > count[from] * 1.4) then
			from = best
		else
			break
		end
	end
	local import: Import = { from = from, place = place, pieces = {}, now = now, all = {}, rounds = {} }
	for _, part in from:GetDescendants() do
		local name = if part:IsA("BasePart") then parts[part] else nil
		if name then
			import.pieces[name] = import.pieces[name] or {}
			table.insert(import.pieces[name], part :: BasePart)
			table.insert(import.all, part :: BasePart)
			import.rounds[part.Parent :: Instance] = true
			taken[part :: BasePart] = true
		end
	end
	return import
end

-- How the model is called that the importer makes of one of these files.
local FILES =
	table.freeze({ "^Gunsmith%-%d", "^Paint%-%d", "^LivingRoom%-%d", "^Cutscenes%-%d", "^Puzzle%-%d" })

--[[ Where an import may lie: the owner's Assets, wherever they keep them, and the Workspace. And beside Assets
     instead of in it, which is one slip of the mouse: there only a model called like the file, because a
     storage can have whole maps in it. ]]
function ImportedSet.places(): { Instance }
	local list: { Instance } = {}
	for _, root in { ReplicatedStorage, ServerStorage } :: { Instance } do
		local assets = root:FindFirstChild("Assets")
		if assets then
			table.insert(list, assets)
		end
		for _, child in root:GetChildren() do
			for _, called in if child:IsA("Model") then FILES else {} do
				if string.find(child.Name, called) then
					table.insert(list, child)
				end
			end
		end
	end
	table.insert(list, Workspace)
	return list
end

local function findAll(of: Known): { Import }
	local list: { Import } = {}
	for _, place in ImportedSet.places() do
		local taken: { [BasePart]: boolean } = {}
		while true do
			local import = look(place, taken, of)
			if not import then
				break
			end
			table.insert(list, import)
		end
	end
	return list
end

--[[ What the file is called that an import came out of, and its number. The importer calls the model it makes like the
     file, and one from before may still be there; under any other name it is taken for the file of today. ]]
local function fileOf(import: Import, file: string): (string, number)
	local stem, today = string.match(file, "^(.*%-)(%d+)%.glb$")
	local at: Instance? = import.from
	while stem and at and at ~= game do
		local number = if string.sub(at.Name, 1, #stem) == stem
			then string.match(at.Name, "^%d+", #stem + 1)
			else nil
		if number then
			return stem .. number .. ".glb", tonumber(number) :: number
		end
		at = at.Parent
	end
	return file, tonumber(today) or 0
end

-- ── how it lies ─────────────────────────────────────────────────────────────

--[[ The frame and the scale most pieces agree on. Three pieces say how the whole lies (ImportedPlacing), and somebody
     may have moved one of them: so some that are far apart are taken, every three of those are asked, and the three
     that most of the others agree with are believed. ]]
local function placing(import: Import, pieces: { [string]: Piece }): (CFrame?, number)
	local meant: { [string]: Vector3 } = {}
	local stands: { [string]: Vector3 } = {}
	local names: { string } = {}
	local function take(most: number)
		for name, parts in import.pieces do
			if #parts <= most and not meant[name] then
				meant[name], stands[name] = pieces[name].center, parts[1].Position
				table.insert(names, name)
			end
		end
	end
	-- (The middle of a mesh that was cut in two is not the middle of the piece.)
	take(1)
	if #names < FEWEST then
		take(math.huge)
	end
	-- By their names, so that the same ones are asked every time.
	table.sort(names)
	local asked: { string } = { names[1] }
	while #asked < math.min(ASKED, #names) do
		local next_, far = nil :: string?, -1
		for _, name in names do
			local near = math.huge
			for _, other in asked do
				near = math.min(near, (meant[name] - meant[other]).Magnitude)
			end
			if near > far then
				next_, far = name, near
			end
		end
		table.insert(asked, next_ :: string)
	end
	local best: CFrame? = nil
	local size, most, least = 1, 0, math.huge
	for a = 1, #asked - 2 do
		for b = a + 1, #asked - 1 do
			for c = b + 1, #asked do
				local three = {
					[asked[a]] = meant[asked[a]],
					[asked[b]] = meant[asked[b]],
					[asked[c]] = meant[asked[c]],
				}
				local frame, scale = ImportedPlacing.of(stands, three)
				if not frame then
					continue
				end
				local fit, sum = 0, 0
				for _, name in names do
					local away = (frame * (meant[name] * scale) - stands[name]).Magnitude / scale
					if away <= NEAR then
						fit += 1
						sum += away
					end
				end
				if fit > most or (fit == most and sum < least) then
					best, size, most, least = frame, scale, fit, sum
				end
			end
		end
	end
	if most < FEWEST or most * 2 < #names then
		return nil, 1
	end
	return best, size
end

-- The box round some parts, in the frame `back` leads to: its middle and its size.
local function boxOf(parts: Parts, back: CFrame): (Vector3, Vector3)
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, part in parts do
		local at = back * part.CFrame
		local half = part.Size / 2
		local reach = at.XVector:Abs() * half.X + at.YVector:Abs() * half.Y + at.ZVector:Abs() * half.Z
		low, high = low:Min(at.Position - reach), high:Max(at.Position + reach)
	end
	return (low + high) / 2, high - low
end

--[[ Those of `parts` that make up the piece: all of them, for one that was cut in several, or the first that is it
     by itself, for one that is there twice. ]]
local function whole(parts: Parts, piece: Piece, back: CFrame, scale: number): Parts?
	local function fits(some: Parts): boolean
		local middle, size = boxOf(some, back)
		local off = (middle / scale - piece.center):Abs():Max((size / scale - piece.size):Abs())
		return math.max(off.X, off.Y, off.Z) <= NEAR
	end
	if fits(parts) then
		return parts
	end
	for _, part in if #parts > 1 then parts else {} do
		if fits({ part }) then
			return { part }
		end
	end
	return nil
end

-- A mesh without its picture is plain gray. What a SurfaceAppearance has in it a script may not read.
local function hasPicture(parts: Parts): boolean
	for _, part in parts do
		if
			not part:FindFirstChildWhichIsA("SurfaceAppearance")
			and not (part:IsA("MeshPart") and part.TextureID ~= "")
		then
			return false
		end
	end
	return true
end

-- ── making it ready ─────────────────────────────────────────────────────────

local function dress(part: BasePart, name: string, piece: Piece, back: CFrame, scale: number)
	local at = back * part.CFrame
	local middle, size, turn = at.Position / scale, part.Size / scale, at.Rotation
	if
		(middle - piece.center).Magnitude <= NEAR
		and (size - piece.size).Magnitude <= NEAR * 2
		and turn.XVector.X > 0.999
		and turn.YVector.Y > 0.999
	then
		-- As it is in the file, to the last digit: what came in very small was rounded.
		middle, size, turn = piece.center, piece.size, CFrame.identity
	end
	part.Name = name
	part.Size = size
	part.CFrame = CFrame.new(middle - (piece.origin or Vector3.zero)) * turn
	part.PivotOffset = CFrame.identity
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Locked = true
	-- Its pictures and nothing else: no script, no joint, nothing somebody has put on it.
	for _, child in part:GetChildren() do
		if not child:IsA("SurfaceAppearance") then
			child:Destroy()
		end
	end
end

--[[ Out of the running game: the model it came in, if hardly anything else is in that (a piece under a name nobody
     knows, a root the importer made), and its own parts otherwise. ]]
local function clear(import: Import, folder: Folder)
	local ours: { [Instance]: boolean } = {}
	for _, part in import.all do
		ours[part] = true
	end
	local others = 0
	for _, part in import.from:GetDescendants() do
		if part:IsA("BasePart") and not ours[part] then
			others += 1
		end
	end
	if import.from ~= import.place and import.from:IsA("Model") and others * 2 < #import.all then
		local round = import.from.Parent
		import.from:Destroy()
		-- And what was only there round it: the importer lays a file's own root into a model called like the file.
		while round and round ~= Workspace and round:IsA("Model") and #round:GetChildren() == 0 do
			local next_ = round.Parent
			round:Destroy()
			round = next_
		end
		return
	end
	for _, part in import.all do
		if part.Parent ~= folder then
			part:Destroy()
		end
	end
	-- And the models that were only there for one of them.
	for round in import.rounds do
		if round ~= import.from and round:IsA("Model") and #round:GetChildren() == 0 then
			round:Destroy()
		end
	end
	-- And the model itself, once nothing is left in it: one that lay beside Assets, or had another set in it too.
	if
		import.from ~= Workspace
		and import.from:IsA("Model")
		and not import.from:FindFirstChildWhichIsA("BasePart", true)
	then
		import.from:Destroy()
	end
end

--[[
	The set, if it was imported: made ready, and laid where it is looked for. Answers what there is to tell its
	owner (one line, or none when there is no such import), and the names of the pieces that are not there.
]]
function ImportedSet.settle(spec: Spec): ({ string }, { string })
	local pieces = spec.pieces
	local of = known(spec)
	local missing: { string } = {}
	local function allMissing(): { string }
		for name in pieces do
			table.insert(missing, name)
		end
		table.sort(missing)
		return missing
	end

	local imports = findAll(of)
	if #imports == 0 then
		return {}, allMissing()
	end
	-- Whoever imports it again may leave the first one lying there: the one with the most good pieces is used, of two
	-- that are as good the one with more of today's pictures, and then the one out of the later file.
	local good: { [string]: Parts } = {}
	local count, newest, latest = -1, -1, -1
	local file = spec.file
	local used = imports[1]
	local plain, frame, scale = 0, nil :: CFrame?, 1
	for _, import in imports do
		local at, size = placing(import, pieces)
		local fine: { [string]: Parts } = {}
		local found, gray, today = 0, 0, 0
		if at then
			local back = at:Inverse()
			for name, parts in import.pieces do
				local own = whole(parts, pieces[name], back, size)
				if own and hasPicture(own) then
					fine[name] = own
					found += 1
					if import.now[own[1]] then
						today += 1
					end
				elseif own then
					gray += 1
				end
			end
		end
		local called, number = fileOf(import, spec.file)
		if
			found > count
			or (found == count and today > newest)
			or (found == count and today == newest and number > latest)
		then
			good, count, used, plain, frame, scale = fine, found, import, gray, at, size
			newest, latest, file = today, number, called
		end
	end

	local folder = Instance.new("Folder")
	folder.Name = spec.folder
	if frame then
		local back = frame:Inverse()
		for name, parts in good do
			for _, part in parts do
				dress(part, name, pieces[name], back, scale)
				if spec.dress then
					spec.dress(part, pieces[name], used.now[part])
				end
				part.Parent = folder
			end
		end
	end
	for _, import in imports do
		clear(import, folder)
	end
	if count <= 0 then
		folder:Destroy()
		return {
			string.format(
				"%s out of %s %s, so %s. Import the file again with the importer's own settings: %s.",
				spec.short,
				file,
				if plain > 0
					then "came without its textures"
					else "has its pieces in other places than the file has",
				spec.without,
				spec.doc
			),
		},
			allMissing()
	end
	folder.Parent = ReplicatedStorage

	for name in pieces do
		if not good[name] then
			table.insert(missing, name)
		end
	end
	table.sort(missing)
	local lost = ""
	if #missing > 0 then
		local more = #missing - NAMED
		lost = string.format(
			" %s: %s%s.",
			spec.others,
			table.concat(missing, ", ", 1, math.min(#missing, NAMED)),
			if more > 0 then string.format(" and %d more", more) else ""
		)
	end
	local aside = if used.place == Workspace
		then "the Workspace"
		elseif used.place.Parent and used.place.Name ~= "Assets" then used.place.Parent.Name
		else nil
	return {
		string.format(
			"%s is the one out of %s: %s pieces.%s%s",
			spec.called,
			file,
			if #missing == 0 then "all " .. of.total else string.format("%d of its %d", count, of.total),
			lost,
			if aside
				then string.format(
					" It lies in %s, where it is used all the same: move it into Assets.",
					aside
				)
				else ""
		),
	},
		missing
end

return ImportedSet
