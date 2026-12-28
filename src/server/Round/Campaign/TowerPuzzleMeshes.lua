--!nonstrict
--[[
	TowerPuzzleMeshes — the towers' puzzle things as they were modeled in Blender, where the place has them
	(Assets/ImportedPuzzle): the can of fuel, the key, the fuse, its case and the junction box.

	TowerPuzzleThings and TowerPuzzleModels ask here first (`lay`) and lay a thing out of its parts when the answer is
	nil: the file is not imported, or not every piece of that thing is good. So a thing is all of the one or all of the
	other. The junction box is put together out of several of them, so its owner asks for all of those at once (`has`).

	What comes out is what the parts would be to everybody else: in the same frame, at the same size, touched by
	nothing and no shadow. The game knows a piece by the name its part has (`as`), and what glows there
	glows here, in the same color. A mesh with its pictures on cannot shine, so a piece with a `glow` has none and
	is plain Neon; what is printed or worn on it belongs to the piece beside it. One that is `clear` is plain Glass.

	One more thing is one more entry in THINGS, and one more line in GROUPS of models/pack_puzzle.py.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ImportedPuzzle = require(script.Parent.Parent.Parent.Assets.ImportedPuzzle)

-- By thing, each of its pieces: what it is called in the file and in the game, and the color of what glows or is glass.
local THINGS: { [string]: { { piece: string, as: string, glow: Color3?, clear: Color3? } } } = {
	Can = {
		{ piece = "PZ_Can", as = "Can" },
		{ piece = "PZ_CanCap", as = "Can Cap" },
		{ piece = "PZ_CanBand", as = "Can Band", glow = Color3.fromRGB(255, 170, 60) },
	},
	Key = {
		{ piece = "PZ_Key", as = "Key Bow" },
		{ piece = "PZ_KeyRing", as = "Key Ring" },
		{ piece = "PZ_KeyPrint", as = "Key Print" },
		{ piece = "PZ_KeyTag", as = "Key Tag", glow = Color3.fromRGB(255, 122, 36) },
	},
	Fuse = {
		{ piece = "PZ_Fuse", as = "Cap" },
		{ piece = "PZ_FuseGlass", as = "Cartridge", clear = Color3.fromRGB(214, 158, 74) },
		{ piece = "PZ_FuseWire", as = "Window", glow = Color3.fromRGB(255, 170, 60) },
	},
	Case = {
		{ piece = "PZ_Case", as = "Case" },
		{ piece = "PZ_CaseLid", as = "Lid" },
	},
	-- The junction box: the cabinet, the two plates on its lower cover, the door, the conduit and the stand. The door
	-- and the conduit are there for either side, "Left" and "Right" as the box's own -X and +X.
	Box = { { piece = "PZ_Box", as = "Cabinet" } },
	BoxSigns = { { piece = "PZ_BoxSigns", as = "Signs" } },
	BoxDoorRight = {
		{ piece = "PZ_BoxDoorR", as = "Door" },
		{ piece = "PZ_BoxPapersR", as = "Door Papers" },
	},
	BoxDoorLeft = {
		{ piece = "PZ_BoxDoorL", as = "Door" },
		{ piece = "PZ_BoxPapersL", as = "Door Papers" },
	},
	BoxPipeRight = { { piece = "PZ_BoxPipeR", as = "Conduit" } },
	BoxPipeLeft = { { piece = "PZ_BoxPipeL", as = "Conduit" } },
	BoxStand = { { piece = "PZ_BoxStand", as = "Stand" } },
}

local TowerPuzzleMeshes = {}

-- The good pieces of the import, by name. One the importer cut in several is several parts of one name.
local function ready(): { [string]: { BasePart } }
	local folder = ReplicatedStorage:FindFirstChild(ImportedPuzzle.Folder)
	local found = {}
	for _, part in if folder then folder:GetChildren() else {} do
		if part:IsA("BasePart") then
			found[part.Name] = found[part.Name] or {}
			table.insert(found[part.Name], part)
		end
	end
	return found
end

-- One color and nothing on it: `material` is what the piece is there for.
local function plain(part: BasePart, color: Color3, material: Enum.Material)
	for _, picture in part:GetChildren() do
		picture:Destroy()
	end
	if part:IsA("MeshPart") then
		part.TextureID = ""
	end
	part.Material = material
	part.Color = color
end

-- Whether every piece of all of these things is here.
function TowerPuzzleMeshes.has(things: { string }): boolean
	local found = ready()
	for _, what in things do
		for _, row in THINGS[what] do
			if not found[row.piece] then
				return false
			end
		end
	end
	return true
end

--[[ The meshes of `what` in `model`, its middle at `frame`, `k` times its size. Answers the first part of each
     name, as TowerPuzzleModels.lay does, or nil, with nothing built. ]]
function TowerPuzzleMeshes.lay(model: Model, frame: CFrame, what: string, k: number?): { [string]: BasePart }?
	local rows = THINGS[what]
	if not rows then
		return nil
	end
	local found = ready()
	for _, row in rows do
		if not found[row.piece] then
			return nil
		end
	end
	local size = k or 1
	local made = {}
	for _, row in rows do
		for _, own in found[row.piece] do
			local part = own:Clone()
			part.Name = row.as
			part.Size = own.Size * size
			part.CFrame = frame * CFrame.new(own.Position * size) * own.CFrame.Rotation
			part.CastShadow = false
			if row.glow then
				plain(part, row.glow, Enum.Material.Neon)
			elseif row.clear then
				plain(part, row.clear, Enum.Material.Glass)
				part.Transparency = 0.5
			end
			part.Parent = model
			made[row.as] = made[row.as] or part
		end
	end
	return made
end

return TowerPuzzleMeshes
