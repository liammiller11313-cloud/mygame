--!strict
--[[
	ImportedModels — the guns modeled in Blender for this game, once they are in the
	place.

	── HOW ONE GETS THERE ──────────────────────────────────────────────────────
	Not through Rojo. Roblox only draws a mesh that was uploaded, and Studio's importer
	is what uploads one. So the file lies in the repository, under models/, somebody
	imports it once, and puts it in Assets.Weapons with every other gun of the place.
	The steps are in docs/WEAPON_MODELS.md. Until then the gun is the one WeaponModels
	builds out of parts, and a gun of that name that somebody else made still wins.

	── WHAT IT IS MISSING WHEN IT ARRIVES ──────────────────────────────────────
	Nothing in it says where the hand goes. PlaceholderFactory guesses that for a model
	it knows nothing about, and here it is known to the hundredth of a stud. And the
	importer has settings of its own for how big a unit is, which way is forward and
	where the pivot sits, so no number can be taken off the model as it stands.

	So each file is several meshes, each with a name of its own, and where their middles
	lie to each other says how the whole gun was put down: how big, turned which way, and
	where. That is taken back here, whatever it was. Then the gun has the points the game
	goes by, each an attachment of that name: Grip, Muzzle, Sight and Support, which
	WeaponModels explains. From there on it is a supplied model with a Grip, like any
	other, and nobody after this has to know better. Its meshes stay apart, and those that
	move by themselves are told what they are (Shared/Util/GunPieces): in first person the
	hammers fall and the barrels open.

	── WHEN ────────────────────────────────────────────────────────────────────
	Once, by the server, before anybody has looked a weapon up: init.server.lua, beside
	ModelNames. On the running game only, which is a copy: the place keeps the model as
	it was imported.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)
local GunPieces = require(Shared.Util.GunPieces)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local WeaponModels = require(script.Parent.WeaponModels)

local ImportedModels = {}

--[[ On a gun that was made ready here. ]]
ImportedModels.Attribute = "FL_FromBlender"

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

--[[
	`meshes`   every mesh of the file by its name there, and the middle of its box in the
	           gun's own space: studs, the barrel -Z, the top +Y, and (0, 0, 0) the middle
	           of the closed hand. models/README.md says how the numbers are made.
	`sides`    the two that lie right and left of each other, the right one first
	`along`    the two that lie one before the other, the one nearer the muzzle first
	`bulk`     what a gun on the floor answers the pick-up ray with: see WeaponModels.Detail
	`moves`    the meshes that move by themselves in first person: what each of them is
	           (Shared/Util/GunPieces), and the point on the axle it turns about
	`handle`   the part it is moved by, which nobody sees: its size and its middle

	The other four are the points, in the same space. ]]
type Recipe = {
	file: string,
	meshes: { [string]: Vector3 },
	sides: { string },
	along: { string },
	bulk: { [string]: boolean },
	moves: { [string]: { any } },
	handle: { Vector3 },
	muzzle: Vector3,
	sight: Vector3,
	support: Vector3?,
}

local RECIPES: { [string]: Recipe } = {
	[Enums.Weapon.SawnOff] = {
		file = "Sawn-Off.glb",
		-- (models/pack.py prints this table and the next.)
		meshes = {
			SawnOff_Gun = V(0, -0.045, -0.2554),
			SawnOff_Barrels = V(0, 0.3217, -1.7122),
			SawnOff_HammerR = V(0.178, 0.484, -0.531),
			SawnOff_HammerL = V(-0.178, 0.484, -0.531),
			SawnOff_Triggers = V(0, 0.0255, -0.6722),
		},
		moves = {
			SawnOff_Barrels = { GunPieces.Barrels, V(0, 0.197, -1.032) },
			SawnOff_HammerR = { GunPieces.HammerR, V(0.2045, 0.318, -0.582) },
			SawnOff_HammerL = { GunPieces.HammerL, V(-0.2045, 0.318, -0.582) },
			SawnOff_Triggers = { GunPieces.Triggers, V(0, 0.126, -0.634) },
		},
		sides = { "SawnOff_HammerR", "SawnOff_HammerL" },
		along = { "SawnOff_Barrels", "SawnOff_Gun" },
		bulk = { SawnOff_Gun = true, SawnOff_Barrels = true },
		handle = { V(0.4, 0.4, 0.4), V(0, 0.25, -0.39) },
		muzzle = V(0, 0.41, -2.69),
		sight = V(0, 0.72, 0),
		support = V(0, -0.04, -1.47),
	},
}

--[[ How far a mesh may lie from where the others say it should, as a share of the gun's
     length. A model that is further out was changed by somebody, and is not touched. ]]
local SLACK = 0.02

-- What is hung on the name of an import that is not the gun.
local UNUSED = " (from Blender, not used)"

local function fold(name: string): string
	return (string.gsub(string.lower(name), "[^%w]", ""))
end

--[[ The meshes of a recipe that are in `entry`. An importer hangs a number on a name, or
     puts the mesh in a model that has it, so what counts is how a name begins, the
     part's own first and then those of the models round it. And whether there is a part
     of anything else in it. ]]
local function meshesOf(entry: Instance, recipe: Recipe): ({ [string]: BasePart }, number, boolean)
	local found: { [string]: BasePart } = {}
	local count, mixed = 0, false
	for _, part in entry:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		local at: Instance? = part
		local called: string? = nil
		while at and at ~= entry and not called do
			local said = fold(at.Name)
			for name in recipe.meshes do
				if string.sub(said, 1, #fold(name)) == fold(name) then
					called = name
				end
			end
			at = at.Parent
		end
		if called and not found[called] then
			found[called] = part
			count += 1
		end
		-- (A root is the importer's own.)
		if not called and not string.find(fold(part.Name), "root", 1, true) then
			mixed = true
		end
	end
	return found, count, mixed
end

local function total(recipe: Recipe): number
	local count = 0
	for _ in recipe.meshes do
		count += 1
	end
	return count
end

--[[ The frame three of a gun's middles stand for: its right side out of the pair, its
     front as near as it can be to the line between the two others. ]]
local function frameOf(right: Vector3, left: Vector3, ahead: Vector3, behind: Vector3): CFrame?
	local x = right - left
	if x.Magnitude < 1e-4 then
		return nil
	end
	x = x.Unit
	local back = behind - ahead
	back -= x * back:Dot(x)
	if back.Magnitude < 1e-4 then
		return nil
	end
	local z = back.Unit
	return CFrame.fromMatrix((right + left) / 2, x, z:Cross(x), z)
end

--[[ How the gun was put down: `frame` takes a point of its own space, once that is
     multiplied by `scale`, to where it is in the model. Nil when the meshes do not lie as
     they do in the file. ]]
local function placing(found: { [string]: BasePart }, recipe: Recipe): (CFrame?, number)
	local sides, along = recipe.sides, recipe.along
	local function middle(name: string): Vector3
		return found[name].Position
	end
	local meant = frameOf(
		recipe.meshes[sides[1]],
		recipe.meshes[sides[2]],
		recipe.meshes[along[1]],
		recipe.meshes[along[2]]
	)
	local stands = frameOf(middle(sides[1]), middle(sides[2]), middle(along[1]), middle(along[2]))
	local reach = (recipe.meshes[along[1]] - recipe.meshes[along[2]]).Magnitude
	if not meant or not stands or reach < 1e-4 then
		return nil, 1
	end
	local scale = (middle(along[1]) - middle(along[2])).Magnitude / reach
	local turn = stands.Rotation * meant.Rotation:Inverse()
	local frame = CFrame.new(stands.Position - turn * (meant.Position * scale)) * turn
	for name, point in recipe.meshes do
		if (frame * (point * scale) - middle(name)).Magnitude > SLACK * scale * reach * 2 then
			return nil, 1
		end
	end
	return frame, scale
end

--[[ A mesh without its picture is a plain gray gun, and the one it would replace is
     better than that. What a SurfaceAppearance has in it a script may not read. ]]
local function hasPicture(part: BasePart): boolean
	return part:FindFirstChildWhichIsA("SurfaceAppearance") ~= nil
		or (part:IsA("MeshPart") and part.TextureID ~= "")
end

local function mark(name: string, host: BasePart, point: Vector3)
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.CFrame = host.CFrame:Inverse() * CFrame.new(point)
	attachment.Parent = host
end

--[[ Makes `entry` ready to be held. Answers what is wrong with it otherwise, in words
     for the person who imported it, and leaves it alone. ]]
function ImportedModels.dress(entry: Model, weaponId: string): string?
	local recipe = RECIPES[weaponId]
	if not recipe then
		return "is not a gun of this game's own"
	end
	local found, count = meshesOf(entry, recipe)
	if count < total(recipe) then
		return string.format("has %d of its %d meshes", count, total(recipe))
	end
	local frame, scale = placing(found, recipe)
	if not frame then
		return "has its meshes in other places than the file has"
	end
	for _, part in found do
		if not hasPicture(part) then
			return "came without its textures"
		end
	end

	local back = frame:Inverse()
	for name, part in found do
		local at = back * part.CFrame
		part.Size /= scale
		part.CFrame = CFrame.new(at.Position / scale) * at.Rotation
		part.Name = name
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.Locked = true
		if not recipe.bulk[name] then
			part:SetAttribute(WeaponModels.Detail, true)
		end
		local move = recipe.moves[name]
		if move then
			part:SetAttribute(GunPieces.Attribute, move[1])
			mark(GunPieces.Axle, part, move[2])
		end
		part.Parent = entry
	end
	-- Whatever else the importer made: the models the meshes came in, roots, animations.
	for _, child in entry:GetChildren() do
		if not (child:IsA("BasePart") and found[child.Name] == child) then
			child:Destroy()
		end
	end

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = recipe.handle[1]
	handle.CFrame = CFrame.new(recipe.handle[2])
	handle.Transparency = 1
	handle.Anchored = true
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CanQuery = false
	handle.CastShadow = false
	handle.Locked = true
	handle:SetAttribute(WeaponModels.Detail, true)
	mark("Grip", handle, Vector3.zero)
	mark("Muzzle", handle, recipe.muzzle)
	mark("Sight", handle, recipe.sight)
	if recipe.support then
		mark("Support", handle, recipe.support)
	end
	handle.Parent = entry
	entry.PrimaryPart = handle
	entry:SetAttribute(ImportedModels.Attribute, true)
	return nil
end

--[[ Every import of `recipe` there is, in the order they are tried: the two folders weapons
     are looked for in, and then the Workspace, which is where the importer puts what it made
     and where it stays if nobody moves it. There a model with anything else in it is a scene
     somebody built round the gun, and is let be. ]]
local function find(recipe: Recipe): { Model }
	local places: { Instance } = {}
	for _, root in { ReplicatedStorage, ServerStorage } :: { Instance } do
		local assets = root:FindFirstChild("Assets")
		local folder = assets and assets:FindFirstChild("Weapons")
		if folder then
			table.insert(places, folder)
		end
	end
	table.insert(places, Workspace)
	local all: { Model } = {}
	for _, place in places do
		for _, child in place:GetChildren() do
			if child:IsA("Model") and not child:IsA("Tool") then
				local _, count, mixed = meshesOf(child, recipe)
				if count > 0 and not (mixed and place == Workspace) then
					table.insert(all, child)
				end
			end
		end
	end
	return all
end

--[[ A model of this weapon that somebody else made, in either folder. ]]
local function othersModel(weaponId: string, ours: { Model }): Instance?
	local definition = WeaponConfig.get(weaponId)
	if not definition then
		return nil
	end
	local names = { fold(definition.modelName), fold(definition.id), fold(definition.displayName) }
	for _, root in { ReplicatedStorage, ServerStorage } :: { Instance } do
		local assets = root:FindFirstChild("Assets")
		local folder = assets and assets:FindFirstChild("Weapons")
		for _, child in if folder then folder:GetChildren() else {} do
			if
				not table.find(ours, child :: any)
				and table.find(names, fold(child.Name))
				and child:FindFirstChildWhichIsA("BasePart", true)
			then
				return child
			end
		end
	end
	return nil
end

--[[
	Every gun of this file that is in the place, made ready and under the name its weapon
	is looked up by. Answers what there is to tell its owner, a line each.

	Out of its folder and back in, as ModelNames does it: a client that has the folder
	already hears a model arrive, and its pictures wait for that.
]]
function ImportedModels.settle(): { string }
	local lines: { string } = {}
	for weaponId, recipe in RECIPES do
		local definition = WeaponConfig.get(weaponId)
		local imports = find(recipe)
		local entry = imports[1]
		if not entry or not definition then
			continue
		end
		local other = othersModel(weaponId, imports)
		local wrong: string? = nil
		if not other then
			-- Somebody who imports it again may leave the first one lying there: the first that is whole is used.
			for index, import in imports do
				local problem = ImportedModels.dress(import, weaponId)
				if not problem then
					entry, wrong = import, nil
					break
				elseif index == 1 then
					wrong = problem
				end
			end
		end
		-- The others give up the name, which would have them drawn as they came.
		for _, import in imports do
			if import ~= entry and import.Parent ~= Workspace then
				import.Name ..= UNUSED
			end
		end
		local home = entry.Parent :: Instance
		local name = definition.modelName
		local called = entry.Name
		entry.Parent = nil
		if other then
			entry.Name = called .. UNUSED
			entry.Parent = if home == Workspace then ServerStorage else home
			table.insert(
				lines,
				string.format(
					'"%s" in %s is used for the %s, and not the one out of %s.',
					other.Name,
					(other.Parent :: Instance):GetFullName(),
					definition.displayName,
					recipe.file
				)
			)
			continue
		end
		if wrong then
			entry.Name = called .. UNUSED
			entry.Parent = if home == Workspace then ServerStorage else home
			table.insert(
				lines,
				string.format(
					"the %s out of %s %s, so the game draws the old one. Import the file again with the "
						.. "importer's own settings: docs/WEAPON_MODELS.md.",
					definition.displayName,
					recipe.file,
					wrong
				)
			)
			continue
		end
		entry.Name = name
		if home == Workspace then
			local assets = ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
			assets.Name = "Assets"
			assets.Parent = ReplicatedStorage
			local folder = assets:FindFirstChild("Weapons") or Instance.new("Folder")
			folder.Name = "Weapons"
			folder.Parent = assets
			entry.Parent = folder
			table.insert(
				lines,
				string.format(
					'the new %s ("%s") lies in the Workspace. It is used all the same, but move it to '
						.. "Assets.Weapons, beside your other guns.",
					definition.displayName,
					called
				)
			)
		else
			entry.Parent = home
			table.insert(
				lines,
				string.format("the %s is the one out of %s.", definition.displayName, recipe.file)
			)
		end
	end
	return lines
end

--[[ For the checks: what each file is made of and where its points go. ]]
ImportedModels.Recipes = RECIPES

return ImportedModels
