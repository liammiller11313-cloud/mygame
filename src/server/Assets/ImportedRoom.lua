--!strict
--[[
	ImportedRoom — the living room modeled in Blender for the film a Campaign round opens with
	(THE LAST QUIET NIGHT, Shared/Config/IntroConfig), once it is in the place.

	── HOW IT GETS THERE ───────────────────────────────────────────────────────
	As the guns do (ImportedModels): models/LivingRoom-1.glb is imported once in Studio and what comes out
	is put into Assets. Into it, or into any folder of it: beside the guns is fine. If nobody moves it, it
	is still in the Workspace, where the importer puts what it makes, and is found there too. Until then
	the film builds its room out of parts.

	── WHAT IS DONE WITH IT ────────────────────────────────────────────────────
	It is known by the names of its meshes, and nothing else about it is believed: how big it came in,
	turned which way and where, is taken back from where the middles of the pieces lie to each other
	(ImportedPlacing). Each piece is then looked at by itself. One that is missing, was moved, or came
	without its pictures is left out, and the film builds that one thing out of parts.
	What is good is stood at its place in the room's own frame, made so that nothing can touch it, and laid
	into a folder in ReplicatedStorage (Shared/Util/RoomPieces), where the film on each screen finds it.
	What it came in is taken away: it is never seen in the map, and no list of the owner's models has it.

	── WHEN ────────────────────────────────────────────────────────────────────
	Once, by the server, before anything looks for models: init.server.lua, before ImportedModels. On the
	running game only, which is a copy: the place keeps the model as it was imported.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local RoomPieces = require(ReplicatedStorage:WaitForChild("Shared").Util.RoomPieces)

local ImportedPlacing = require(script.Parent.ImportedPlacing)
local ImportedRoomPieces = require(script.Parent.ImportedRoomPieces)

local PIECES = ImportedRoomPieces.Pieces
local FILE = ImportedRoomPieces.File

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

-- Every piece by its folded name, the longest first: "LR_Wally" is how "LR_WallyBelly" begins as well.
local KNOWN: { { any } } = {}
local TOTAL = 0
for name in PIECES do
	table.insert(KNOWN, { fold(name), name })
	TOTAL += 1
end
table.sort(KNOWN, function(a, b)
	return if #a[1] == #b[1] then a[1] < b[1] else #a[1] > #b[1]
end)
local START = fold(RoomPieces.Prefix)

type Parts = { BasePart }
type Import = {
	from: Instance, -- what the pieces are in
	place: Instance, -- where that was found
	pieces: { [string]: Parts },
	all: Parts,
	rounds: { [Instance]: boolean }, -- the models round the single ones
}

local ImportedRoom = {}

-- ── finding it ──────────────────────────────────────────────────────────────

--[[ Which piece a part is of. An importer hangs a number on a name, or puts the mesh in a model that has
     it, so what counts is how a name begins: the part's own, and then those of the two round it. ]]
local function pieceOf(part: BasePart, place: Instance): string?
	local at: Instance? = part
	for _ = 1, 3 do
		if not at or at == place then
			return nil
		end
		local said = fold(at.Name)
		if string.sub(said, 1, #START) == START then
			for _, row in KNOWN do
				if string.sub(said, 1, #row[1]) == row[1] then
					return row[2]
				end
			end
		end
		at = at.Parent
	end
	return nil
end

--[[ The import with the most pieces in `place`, of the parts that no other import has yet (`taken`).
     It is what the pieces are in together: a model, the one round that, or the folder itself. ]]
local function look(place: Instance, taken: { [BasePart]: boolean }): Import?
	local parts: { [BasePart]: string } = {}
	local kinds: { [Instance]: { [string]: boolean } } = {}
	local count: { [Instance]: number } = {}
	for _, part in place:GetDescendants() do
		if not part:IsA("BasePart") or taken[part] then
			continue
		end
		local name = pieceOf(part, place)
		if not name then
			continue
		end
		parts[part] = name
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
	local import: Import = { from = from, place = place, pieces = {}, all = {}, rounds = {} }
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

local function places(): { Instance }
	local list: { Instance } = {}
	for _, root in { ReplicatedStorage, ServerStorage } :: { Instance } do
		local assets = root:FindFirstChild("Assets")
		if assets then
			table.insert(list, assets)
		end
	end
	table.insert(list, Workspace)
	return list
end

local function findAll(): { Import }
	local list: { Import } = {}
	for _, place in places() do
		local taken: { [BasePart]: boolean } = {}
		while true do
			local import = look(place, taken)
			if not import then
				break
			end
			table.insert(list, import)
		end
	end
	return list
end

-- ── how it lies ─────────────────────────────────────────────────────────────

--[[ The frame and the scale most pieces agree on. Three pieces say how the whole lies (ImportedPlacing), and somebody
     may have moved one of them: so some that are far apart are taken, every three of those are asked, and the three
     that most of the others agree with are believed. ]]
local function placing(import: Import): (CFrame?, number)
	local meant: { [string]: Vector3 } = {}
	local stands: { [string]: Vector3 } = {}
	local names: { string } = {}
	local function take(most: number)
		for name, parts in import.pieces do
			if #parts <= most and not meant[name] then
				meant[name], stands[name] = PIECES[name].center, parts[1].Position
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
local function whole(parts: Parts, piece: ImportedRoomPieces.Piece, back: CFrame, scale: number): Parts?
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

local function dress(part: BasePart, name: string, back: CFrame, scale: number)
	local piece = PIECES[name]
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
	part:SetAttribute(RoomPieces.Rest, piece.rest)
	part:SetAttribute(RoomPieces.Hinge, piece.hinge)
	part:SetAttribute(RoomPieces.Axis, piece.axis)
	part:SetAttribute(RoomPieces.Grip, piece.grip)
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
		import.from:Destroy()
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
end

--[[
	The room, if it was imported: made ready, and laid where the film looks for it. Answers what there is to tell its
	owner: one line, or none when there is no such import.
]]
function ImportedRoom.settle(): { string }
	local imports = findAll()
	if #imports == 0 then
		return {}
	end
	-- Whoever imports it again may leave the first one lying there: the one with the most good pieces is used.
	local good: { [string]: Parts } = {}
	local count = -1
	local used = imports[1]
	local plain, frame, scale = 0, nil :: CFrame?, 1
	for _, import in imports do
		local at, size = placing(import)
		local fine: { [string]: Parts } = {}
		local found, gray = 0, 0
		if at then
			local back = at:Inverse()
			for name, parts in import.pieces do
				local own = whole(parts, PIECES[name], back, size)
				if own and hasPicture(own) then
					fine[name] = own
					found += 1
				elseif own then
					gray += 1
				end
			end
		end
		if found > count then
			good, count, used, plain, frame, scale = fine, found, import, gray, at, size
		end
	end

	local folder = Instance.new("Folder")
	folder.Name = RoomPieces.Folder
	if frame then
		local back = frame:Inverse()
		for name, parts in good do
			for _, part in parts do
				dress(part, name, back, scale)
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
				"the living room out of %s %s, so the Campaign's film builds its own. Import the file again with "
					.. "the importer's own settings: docs/CAMPAIGN.md.",
				FILE,
				if plain > 0
					then "came without its textures"
					else "has its pieces in other places than the file has"
			),
		}
	end
	folder.Parent = ReplicatedStorage

	local missing: { string } = {}
	for name in PIECES do
		if not good[name] then
			table.insert(missing, name)
		end
	end
	table.sort(missing)
	local lost = ""
	if #missing > 0 then
		local more = #missing - NAMED
		lost = string.format(
			" The film builds the others itself: %s%s.",
			table.concat(missing, ", ", 1, math.min(#missing, NAMED)),
			if more > 0 then string.format(" and %d more", more) else ""
		)
	end
	return {
		string.format(
			"the living room of the Campaign's film is the one out of %s: %s pieces.%s%s",
			FILE,
			if #missing == 0 then "all " .. TOTAL else string.format("%d of its %d", count, TOTAL),
			lost,
			if used.place == Workspace
				then " It lies in the Workspace, where it is used all the same: move it into Assets."
				else ""
		),
	}
end

return ImportedRoom
