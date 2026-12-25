--!nonstrict
--[[
	ImportedPieces — what was modeled in Blender for the Campaign's films, as meshes, where the place has them.

	The server has laid each set ready in a folder in ReplicatedStorage, every piece in its own frame
	(Assets/ImportedSet, and Shared/Util/FilmPieces for the names and for what is written on them). This asks for
	the meshes and their pictures while there is still time, and hands them to whoever builds the thing: a mesh
	takes the place of the parts that would have been built. A piece that is not there, or whose shape and pictures
	did not come in time, is not in the list, and that one is built out of parts. So nothing changes on the screen
	later.
	Used by the living room and the street of the first film (Intro/RoomImported) and by the helicopter of the
	second (CutsceneHelicopter).

	── WHAT GLOWS ──────────────────────────────────────────────────────────────
	A mesh with its pictures on cannot shine by itself. So what glows is there twice (`glow`): a bare one in Neon,
	whose color is the light's, and over that, a hair larger and half clear, the one with the pictures, through
	which it shines.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FilmPieces = require(Shared.Util.FilmPieces)

-- How much of a glow comes through the pictures over it, and how much larger they are.
local THROUGH, OVER = 0.55, 1.012

local ImportedPieces = {}
ImportedPieces.__index = ImportedPieces

--[[ One piece. `parts` are the server's own and are only copied: `at` is each one's place in the piece's frame, which
     is its set's, or for what is held or can stand anywhere its own. ]]
local Piece = {}
Piece.__index = Piece

local function copy(piece, row, frame: CFrame, parent: Instance): BasePart
	local part = row.part:Clone()
	part.Name = piece.name
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = piece.shadow
	part.CFrame = frame * row.at
	part.Parent = parent
	return part
end

--[[ A copy of it with its frame at `frame`. Answers its parts, each with its place in that frame: { part, offset }. ]]
function Piece:put(frame: CFrame, parent: Instance): { any }
	local list = {}
	for _, row in self.parts do
		table.insert(list, { part = copy(self, row, frame, parent), offset = row.at })
	end
	return list
end

-- And where it belongs while nobody holds or moves it, in a set whose own frame is at `home`.
function Piece:stand(home: CFrame, parent: Instance): { any }
	return self:put(if self.rest then home * self.rest else home, parent)
end

-- Takes a copy's pictures off, for what is to be of one color or of one of Roblox's own materials.
local function bare(part: BasePart, material: Enum.Material, color: Color3)
	for _, child in part:GetChildren() do
		child:Destroy()
	end
	if part:IsA("MeshPart") then
		part.TextureID = ""
	end
	part.Material = material
	part.Color = color
end

--[[ A copy of it without its pictures, at `frame`: glass, or a lamp of one color. Answers its parts as `put` does. ]]
function Piece:plain(frame: CFrame, parent: Instance, material: Enum.Material, color: Color3): { any }
	local list = self:put(frame, parent)
	for _, each in list do
		bare(each.part, material, color)
	end
	return list
end

--[[ One that glows: answers the bare ones, whose color is the glow's. ]]
function Piece:glow(home: CFrame, parent: Instance, color: Color3): { BasePart }
	local under = {}
	for _, each in self:stand(home, parent) do
		bare(each.part, Enum.Material.Neon, color)
		table.insert(under, each.part)
	end
	for _, each in self:stand(home, parent) do
		each.part.Size *= OVER
		each.part.Transparency = THROUGH
	end
	return under
end

export type Wanted = {
	set: FilmPieces.Set,
	flat: { [string]: boolean }?, -- what throws no shadow, by its name without the set's prefix
	off: { [string]: Vector3 }?, -- what is moved by so much from where it was modeled
	far: boolean?, -- it is seen from far off, through a long lens
}

--[[ Roblox draws a mesh the more simply the further off it is, from 250 studs and again from 500, and goes by the
     distance and not by how large it is on the screen. Through a long lens that would show. ]]
local function wholeFromAfar(part: BasePart)
	if part:IsA("MeshPart") then
		pcall(function()
			part.RenderFidelity = Enum.RenderFidelity.Precise
		end)
	end
end

--[[ Asks for the meshes of these sets, and does not wait for them. Answers something that `ready` can be asked of.
     A piece is called there what it is without its set's prefix, so no two sets asked for together may have one of
     the same name. ]]
function ImportedPieces.load(wanted: { Wanted })
	local self = setmetatable({
		began = os.clock(),
		wanted = wanted,
		known = {},
		pieces = {},
		asking = {},
		waiting = 0,
		done = false,
	}, ImportedPieces)
	self:ask()
	return self
end

--[[ Asks for what is not there yet and not on its way: all of it the first time. Again later, when some time has gone
     by since, it is for what did not come, and for what the server laid down in the meantime. ]]
function ImportedPieces:ask()
	local found = {}
	for _, one in self.wanted do
		local folder = ReplicatedStorage:FindFirstChild(one.set.Folder)
		local flat, off = one.flat or {}, one.off or {}
		for _, part in if folder then folder:GetChildren() else {} do
			if not part:IsA("BasePart") then
				continue
			end
			local name = string.sub(part.Name, #one.set.Prefix + 1)
			local piece = found[name]
			if not piece then
				piece = setmetatable({ name = name, parts = {}, shadow = not flat[name] }, Piece)
				piece.rest = part:GetAttribute(FilmPieces.Rest)
				piece.hinge = part:GetAttribute(FilmPieces.Hinge)
				piece.axis = part:GetAttribute(FilmPieces.Axis)
				piece.grip = part:GetAttribute(FilmPieces.Grip)
				found[name] = piece
			end
			if one.far then
				wholeFromAfar(part)
			end
			table.insert(piece.parts, { part = part, at = part.CFrame + (off[name] or Vector3.zero) })
		end
	end
	for name, piece in found do
		self.known[name] = true
		local had = self.pieces[name] or self.asking[name]
		if had and #had.parts == #piece.parts then
			continue
		end
		-- (One of which only a part was there: the whole of it is asked for, and what comes of the other is too little.)
		self.pieces[name] = nil
		self.asking[name] = piece
		self.waiting += 1
		task.spawn(function()
			local contents = {}
			for _, row in piece.parts do
				table.insert(contents, row.part)
				for _, picture in row.part:GetChildren() do
					table.insert(contents, picture)
				end
			end
			local came = true
			local ok = pcall(function()
				ContentProvider:PreloadAsync(
					contents,
					function(_content: string, status: Enum.AssetFetchStatus)
						if
							status == Enum.AssetFetchStatus.Failure
							or status == Enum.AssetFetchStatus.TimedOut
						then
							came = false
						end
					end
				)
			end)
			if self.done then
				return
			end
			self.waiting -= 1
			if self.asking[name] ~= piece then
				return
			end
			self.asking[name] = nil
			if ok and came then
				self.pieces[name] = piece
			end
		end)
	end
end

--[[ Waits for them until `seconds` after they were asked for, or after `since` where somebody asked long before they
     were needed, and answers what is there by then, by name. `breathe` is called in between: it throws when nobody is
     waiting for the film any more. What comes later is too late. ]]
function ImportedPieces:ready(seconds: number, breathe: () -> (), since: number?): { [string]: any }
	while self.waiting > 0 and os.clock() - (since or self.began) < seconds do
		task.wait()
		breathe()
	end
	return table.clone(self.pieces)
end

-- Whether that one was asked for, and nobody knows yet whether it comes.
function ImportedPieces:awaits(name: string): boolean
	return self.asking[name] ~= nil
end

--[[ How many of these pieces the place has, and the names of those that are not here: for the Output. On the screen
     nobody can tell one that did not come from one that was never imported. ]]
function ImportedPieces:short(): (number, { string })
	local total, short = 0, {}
	for name in self.known do
		total += 1
		if not self.pieces[name] then
			table.insert(short, name)
		end
	end
	table.sort(short)
	return total, short
end

function ImportedPieces:destroy()
	self.done = true
	table.clear(self.pieces)
	table.clear(self.asking)
end

return ImportedPieces
