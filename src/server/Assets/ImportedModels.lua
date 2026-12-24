--!strict
--[[
	ImportedModels — the guns modeled in Blender for this game, once they are in the
	place.

	── HOW ONE GETS THERE ──────────────────────────────────────────────────────
	Not through Rojo. Roblox only draws a mesh that was uploaded, and Studio's importer
	is what uploads one. So the file lies in the repository, under models/, somebody
	imports it once, and puts it in Assets.Weapons with every other gun of the place.
	The steps are in docs/WEAPON_MODELS.md. Until then the gun is the owner's own model, or
	the one WeaponModels builds out of parts. Once it is there it is used, and theirs waits.
	One file can bring several guns.

	── WHAT IT IS MISSING WHEN IT ARRIVES ──────────────────────────────────────
	Nothing in it says where the hand goes. PlaceholderFactory guesses that for a model
	it knows nothing about, and here it is known to the hundredth of a stud. And the
	importer has settings of its own for how big a unit is, which way is forward and
	where the pivot sits, so no number can be taken off the model as it stands.

	So each gun is several meshes, each with a name of its own, and where their middles
	lie to each other says how the whole gun was put down: how big, turned which way, and
	where. That is taken back here, whatever it was. Then the gun has the points the game
	goes by, each an attachment of that name: Grip, Muzzle, Sight and Support, which
	WeaponModels explains. From there on it is a supplied model with a Grip, like any
	other, and nobody after this has to know better. Its meshes stay apart, and those that
	move by themselves are told what they are (Shared/Util/GunPieces): in first person the
	hammers fall, the slides run and the magazines come out. The lights that say what is left
	in a gun are small parts of their own, set into the sockets its mesh has for them.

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
local ModelFacing = require(Shared.Util.ModelFacing)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local ImportedGuns = require(script.Parent.ImportedGuns)
local WeaponModels = require(script.Parent.WeaponModels)

local ImportedModels = {}

--[[ On a gun that was made ready here. ]]
ImportedModels.Attribute = GunPieces.Made

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

--[[
	`meshes`   every mesh of the file by its name there, and the middle of its box in the
	           gun's own space: studs, the barrel -Z, the top +Y, and (0, 0, 0) the middle
	           of the closed hand. models/README.md says how the numbers are made.
	`moves`    the meshes that move by themselves in first person: what each of them is
	           (Shared/Util/GunPieces), a point on the axle it turns about or slides along, and,
	           unless it is a hinge across the gun, which way that runs and how far it goes; then,
	           where that matters, where a hand takes it, and its second motion: a point, the way
	           the axle through that runs, and how many degrees
	`rides`    those that go with another one: a sight on a slide, the cartridges in a cylinder
	`lights`   the glowing parts for the sockets in the mesh, the one that goes dark first first:
	           where, which way a long one lies, how long and how wide, what it glows in, and
	           the piece it goes with when it is on one that moves. A flat one has two more: how
	           thick it is, and which way its wide side looks
	`always`   the same for the ones that never go dark, whatever is left in the magazine
	`bulk`     what a gun on the floor answers the pick-up ray with: see WeaponModels.Detail
	`handle`   the part it is moved by, which nobody sees: its size and its middle

	The others are the points, in the same space. `port` is the one a gun is loaded through that
	takes one shell after the other, `eject` where a casing comes out of it, and `breech` the middle of
	the open chambers of one that is opened, with the mesh they are in. ]]
type Recipe = {
	file: string,
	meshes: { [string]: Vector3 },
	moves: { [string]: { any } },
	rides: { [string]: string }?,
	lights: { { any } }?,
	always: { { any } }?,
	bulk: { [string]: boolean },
	handle: { Vector3 },
	muzzle: Vector3,
	sight: Vector3,
	support: Vector3?,
	port: Vector3?,
	eject: Vector3?,
	breech: { any }?,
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
		bulk = { SawnOff_Gun = true, SawnOff_Barrels = true },
		handle = { V(0.4, 0.4, 0.4), V(0, 0.25, -0.39) },
		muzzle = V(0, 0.41, -2.69),
		sight = V(0, 0.72, 0),
		support = V(0, -0.04, -1.47),
	},
}
-- And all the others, as models/pack.py wrote them down.
for weaponId, recipe in ImportedGuns :: { [string]: Recipe } do
	RECIPES[weaponId] = recipe
end

--[[ A weapon that is two guns, one for each hand: the recipe of the left one and that of the right.
     Neither is a weapon by itself. ]]
local PAIRS: { [string]: { string } } = {
	[Enums.Weapon.DualBerettas] = { "DualBerettasL", "DualBerettasR" },
}
-- How far apart they lie in the model they are put in, in studs. In the hands they are held as a pair is.
local APART = 1.2

-- What a vial glows in: old green, amber, or the red of a lamp on top of a mast. And what is
-- electric about the Tesla Rifle.
local GLOWS = table.freeze({
	green = Color3.fromRGB(186, 255, 128),
	amber = Color3.fromRGB(255, 158, 54),
	red = Color3.fromRGB(255, 62, 34),
	yellow = Color3.fromRGB(255, 224, 74),
	white = Color3.fromRGB(240, 244, 255),
	violet = Color3.fromRGB(170, 92, 255),
	blue = Color3.fromRGB(92, 176, 255),
})

--[[ How far a mesh may lie from where the others say it should, as a share of the gun's
     length. A model that is further out was changed by somebody, and is not touched. ]]
local SLACK = 0.02

-- What is hung on the name of an import that is not the gun, and on that of the model it stands in for.
local UNUSED = " (from Blender, not used)"
local ASIDE = " (yours, not used)"
-- On a gun that came in one model with others: what that one was called. It is what its owner sees.
local CAME_IN = "FL_CameIn"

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

--[[ Whether a model with `count` of a gun's meshes in it is an import of that gun, whole or not. One name
     proves nothing: somebody's own shotgun may well have a "Shotgun Shell" in it, and that one is
     theirs. So it is at least half of them, or, among the weapons, some of them and nothing else. ]]
local function isImport(count: number, mixed: boolean, recipe: Recipe, place: Instance): boolean
	if count * 2 >= total(recipe) then
		return not (mixed and place == Workspace)
	end
	return count > 0 and not mixed and place ~= Workspace
end

-- How far `point` is from the line through `a` and `b`.
local function off(point: Vector3, a: Vector3, b: Vector3): number
	local line = (b - a).Unit
	local to = point - a
	return (to - line * to:Dot(line)).Magnitude
end

--[[ The three of a gun's meshes that say best how it lies: the two that are farthest from each
     other, and the one farthest from the line between them. ]]
local function corners(recipe: Recipe): (string?, string?, string?)
	local first, second, third = nil :: string?, nil :: string?, nil :: string?
	local far = 1e-3
	for name, point in recipe.meshes do
		for other, there in recipe.meshes do
			local apart = (there - point).Magnitude
			-- (The same two come round twice: by their names, so that it is the same one first every time.)
			if name < other and apart > far then
				first, second, far = name, other, apart
			end
		end
	end
	if not first or not second then
		return nil, nil, nil
	end
	local wide = 1e-3
	for name, point in recipe.meshes do
		local away = off(point, recipe.meshes[first], recipe.meshes[second])
		if away > wide then
			third, wide = name, away
		end
	end
	return first, second, third
end

-- The frame three points stand for: at the first, its X toward the second, the third above it.
local function frameOf(a: Vector3, b: Vector3, c: Vector3): CFrame?
	if (b - a).Magnitude < 1e-4 or off(c, a, b) < 1e-4 then
		return nil
	end
	local x = (b - a).Unit
	local up = c - a
	local y = (up - x * up:Dot(x)).Unit
	return CFrame.fromMatrix(a, x, y, x:Cross(y))
end

--[[ How the gun was put down: `frame` takes a point of its own space, once that is
     multiplied by `scale`, to where it is in the model. Nil when the meshes do not lie as
     they do in the file. ]]
local function placing(found: { [string]: BasePart }, recipe: Recipe): (CFrame?, number)
	local first, second, third = corners(recipe)
	if not first or not second or not third then
		return nil, 1
	end
	local meshes = recipe.meshes
	local meant = frameOf(meshes[first], meshes[second], meshes[third])
	local stands = frameOf(found[first].Position, found[second].Position, found[third].Position)
	if not meant or not stands then
		return nil, 1
	end
	local reach = (meshes[second] - meshes[first]).Magnitude
	local scale = (found[second].Position - found[first].Position).Magnitude / reach
	local turn = stands.Rotation * meant.Rotation:Inverse()
	local frame = CFrame.new(stands.Position - turn * (meant.Position * scale)) * turn
	for name, point in meshes do
		if (frame * (point * scale) - found[name].Position).Magnitude > SLACK * scale * reach * 2 then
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

local function mark(name: string, host: BasePart, frame: CFrame): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.CFrame = host.CFrame:Inverse() * frame
	attachment.Parent = host
	return attachment
end

-- A frame at `point` whose X runs along `axis`. Across the gun it is the gun's own.
local function along(point: Vector3, axis: Vector3): CFrame
	local x = axis.Unit
	local z = x:Cross(if math.abs(x.Y) < 0.9 then Vector3.yAxis else Vector3.zAxis).Unit
	return CFrame.fromMatrix(point, x, z:Cross(x), z)
end

-- `order` says when it goes dark (GunPieces.Light). One without it never does.
local function light(entry: Model, order: number?, spec: { any })
	local at: Vector3, runs: Vector3, long: number, wide: number = spec[1], spec[2], spec[3], spec[4]
	local thick: number?, faces: Vector3? = spec[7], spec[8]
	local part = Instance.new("Part")
	part.Name = "FL_Light"
	if thick and faces then
		-- (What it faces is not quite across it when an artist wrote it down: its long side counts.)
		local x = runs.Unit
		local y = (faces - x * faces:Dot(x)).Unit
		part.Shape = Enum.PartType.Block
		part.Size = Vector3.new(long, thick, wide)
		part.CFrame = CFrame.fromMatrix(at, x, y, x:Cross(y))
	else
		local rod = long > wide * 1.2
		part.Shape = if rod then Enum.PartType.Cylinder else Enum.PartType.Ball
		part.Size = if rod then Vector3.new(long, wide, wide) else Vector3.new(wide, wide, wide)
		part.CFrame = along(at, runs)
	end
	part.Color = GLOWS[spec[5]] or GLOWS.green
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Locked = true
	part:SetAttribute(WeaponModels.Detail, true)
	part:SetAttribute(GunPieces.Light, order)
	part:SetAttribute(GunPieces.On, spec[6])
	part.Parent = entry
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
			part:SetAttribute(GunPieces.Reach, move[4])
			mark(GunPieces.Axle, part, along(move[2], move[3] or Vector3.xAxis))
			if move[5] then
				mark(GunPieces.Knob, part, CFrame.new(move[5]))
			end
			local second = move[6]
			if second then
				mark(GunPieces.Spin, part, along(second[1], second[2]))
				part:SetAttribute(GunPieces.Turned, second[3])
			end
		end
		if recipe.breech and recipe.breech[2] == name then
			mark(GunPieces.Breech, part, CFrame.new(recipe.breech[1]))
		end
		if recipe.rides then
			part:SetAttribute(GunPieces.On, recipe.rides[name])
		end
		-- What a hand brings for a reload is there for that one only, and first person shows it then.
		if move and GunPieces.Brought[move[1]] then
			part.Transparency = 1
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
	--[[ Whoever reads which way this gun points is not to turn it as well: WeaponConfig.modelRotation is
	     what the owner's model of the same weapon needs, and this one lies as it should. ]]
	mark("Grip", handle, CFrame.identity):SetAttribute(ModelFacing.TurnedAttribute, true)
	mark("Muzzle", handle, CFrame.new(recipe.muzzle))
	mark("Sight", handle, CFrame.new(recipe.sight))
	if recipe.support then
		mark("Support", handle, CFrame.new(recipe.support))
	end
	if recipe.port then
		mark(GunPieces.Port, handle, CFrame.new(recipe.port))
	end
	if recipe.eject then
		mark(GunPieces.Eject, handle, CFrame.new(recipe.eject))
	end
	handle.Parent = entry
	for order, spec in recipe.lights or {} do
		light(entry, order, spec)
	end
	for _, spec in recipe.always or {} do
		light(entry, nil, spec)
	end
	entry.PrimaryPart = handle
	entry:SetAttribute(ImportedModels.Attribute, true)
	return nil
end

--[[ Where an import can be, in the order they are tried: the two folders weapons are looked
     for in, and then the Workspace, which is where the importer puts what it made and where it
     stays if nobody moves it. ]]
local function places(): { Instance }
	local list: { Instance } = {}
	for _, root in { ReplicatedStorage, ServerStorage } :: { Instance } do
		local assets = root:FindFirstChild("Assets")
		local folder = assets and assets:FindFirstChild("Weapons")
		if folder then
			table.insert(list, folder)
		end
	end
	table.insert(list, Workspace)
	return list
end

local function isModel(child: Instance): boolean
	return child:IsA("Model") and not child:IsA("Tool")
end

--[[ Several guns come in one file, and so in one model. Each gets a model of its own, beside
     that one, before anybody looks for it. In the Workspace a model with anything else in it is
     a scene somebody built, and is let be. ]]
local function unpack()
	for _, place in places() do
		for _, child in place:GetChildren() do
			if not isModel(child) then
				continue
			end
			local inside: { [string]: { [string]: BasePart } } = {}
			local kinds, parts = 0, 0
			for weaponId, recipe in RECIPES do
				local found, count = meshesOf(child, recipe)
				-- (At least half of a gun: see isImport.)
				if count * 2 >= total(recipe) then
					inside[weaponId] = found
					kinds += 1
					parts += count
				end
			end
			if kinds < 2 then
				continue
			end
			local others = -parts
			for _, part in child:GetDescendants() do
				if part:IsA("BasePart") and not string.find(fold(part.Name), "root", 1, true) then
					others += 1
				end
			end
			if others > 0 and place == Workspace then
				continue
			end
			for weaponId, found in inside do
				local definition = WeaponConfig.get(weaponId)
				local own = Instance.new("Model")
				own.Name = if definition then definition.modelName else weaponId
				own:SetAttribute(CAME_IN, child.Name)
				for _, part in found do
					part.Parent = own
				end
				own.Parent = place
			end
			if others <= 0 then
				child:Destroy()
			end
		end
	end
end

-- Every model that has the meshes of one gun and nothing else, in the order of the places.
local function alone(recipe: Recipe): { Model }
	local all: { Model } = {}
	for _, place in places() do
		for _, child in place:GetChildren() do
			if isModel(child) then
				local _, count, mixed = meshesOf(child, recipe)
				if not mixed and isImport(count, mixed, recipe, place) then
					table.insert(all, child :: Model)
				end
			end
		end
	end
	return all
end

--[[ The two of a pair are put in one model, which is what the game takes for a pair: two models in it,
     each with a Handle. The first left one goes with the first right one, wherever either lies, and
     so on for a file that was imported twice. One with nobody to go with is no weapon: it is put
     aside, or its name would pass for the pair's, and its owner is told which one is missing. ]]
local function pairUp(): { string }
	local lines: { string } = {}
	for weaponId, halves in PAIRS do
		local left, right = RECIPES[halves[1]], RECIPES[halves[2]]
		local definition = WeaponConfig.get(weaponId)
		if not left or not right or not definition then
			continue
		end
		local lefts, rights = alone(left), alone(right)
		for index = 1, math.max(#lefts, #rights) do
			local one, other = lefts[index], rights[index]
			if one and other then
				local both = Instance.new("Model")
				both.Name = definition.modelName
				both:SetAttribute(CAME_IN, one:GetAttribute(CAME_IN))
				-- Among the weapons, if one of them is there already.
				local home = if one.Parent == Workspace then other.Parent else one.Parent
				one.Name, other.Name = halves[1], halves[2]
				one.Parent, other.Parent = both, both
				both.Parent = home
				continue
			end
			local half = one or other
			half.Name = halves[if one then 1 else 2] .. UNUSED
			if half.Parent == Workspace then
				half.Parent = ServerStorage
			end
			if index == 1 then
				table.insert(
					lines,
					string.format(
						"only the %s one of the %s out of %s is here, and the %s one is missing, so the game "
							.. "draws the old ones. Move both to Assets.Weapons, or import the file again.",
						if one then "left" else "right",
						definition.displayName,
						left.file,
						if one then "right" else "left"
					)
				)
			end
		end
	end
	return lines
end

-- Every import of a weapon there is, the one to try first first.
local function find(weaponId: string): { Model }
	local all: { Model } = {}
	local halves = PAIRS[weaponId]
	local recipe = RECIPES[weaponId]
	for _, place in places() do
		for _, child in place:GetChildren() do
			if halves and isModel(child) then
				if child:FindFirstChild(halves[1]) and child:FindFirstChild(halves[2]) then
					table.insert(all, child :: Model)
				end
			elseif isModel(child) then
				local _, count, mixed = meshesOf(child, recipe)
				if isImport(count, mixed, recipe, place) then
					table.insert(all, child :: Model)
				end
			end
		end
	end
	return all
end

-- The same as `dress`, for whatever `find` found: a gun, or both of a pair.
local function dressAny(entry: Model, weaponId: string): string?
	local halves = PAIRS[weaponId]
	if not halves then
		return ImportedModels.dress(entry, weaponId)
	end
	for index, name in halves do
		local half = entry:FindFirstChild(name) :: Model
		local problem = ImportedModels.dress(half, name)
		if problem then
			return problem
		end
		half:PivotTo(CFrame.new((index - 1.5) * APART, 0, 0) * half:GetPivot())
	end
	entry:SetAttribute(ImportedModels.Attribute, true)
	return nil
end

--[[ The models of this weapon that somebody else made: the owner's own, for the world and, where
     there is one, the other for first person. ]]
local function othersModels(weaponId: string, ours: { Model }): { Instance }
	local list: { Instance } = {}
	local definition = WeaponConfig.get(weaponId)
	if not definition then
		return list
	end
	local names = { fold(definition.modelName), fold(definition.id), fold(definition.displayName) }
	-- The one in Weapons last: it is the one that is named to its owner.
	for _, category in { "Viewmodels", "Weapons" } do
		for _, root in { ReplicatedStorage, ServerStorage } :: { Instance } do
			local assets = root:FindFirstChild("Assets")
			local folder = assets and assets:FindFirstChild(category)
			for _, child in if folder then folder:GetChildren() else {} do
				if
					not table.find(ours, child :: any)
					and table.find(names, fold(child.Name))
					and child:FindFirstChildWhichIsA("BasePart", true)
				then
					table.insert(list, child)
				end
			end
		end
	end
	return list
end

--[[
	Every gun out of a file that is in the place, made ready and under the name its weapon is
	looked up by. Answers what there is to tell its owner, a line each.

	WHOEVER IMPORTS ONE WANTS TO SEE IT, so it is used before a model of theirs that has the same
	name. That one is not touched: it gives up its name for as long as this server runs, and is
	back the moment the import is taken out of the folder.

	Out of its folder and back in, as ModelNames does it: a client that has the folder already
	hears a model arrive, and its pictures wait for that.
]]
function ImportedModels.settle(): { string }
	unpack()
	local lines = pairUp()
	-- By their names, so that what is said comes in the same order every time.
	local order: { string } = {}
	for weaponId in RECIPES do
		table.insert(order, weaponId)
	end
	for weaponId, halves in PAIRS do
		if RECIPES[halves[1]] and RECIPES[halves[2]] then
			table.insert(order, weaponId)
		end
	end
	table.sort(order)
	for _, weaponId in order do
		local definition = WeaponConfig.get(weaponId)
		-- (Half of a pair is no weapon.)
		local imports = if definition then find(weaponId) else {}
		local entry = imports[1]
		if not entry or not definition then
			continue
		end
		local file = RECIPES[if PAIRS[weaponId] then PAIRS[weaponId][1] else weaponId].file
		local others = othersModels(weaponId, imports)
		local wrong: string? = nil
		-- Somebody who imports it again may leave the first one lying there: the first that is whole is used.
		for index, import in imports do
			local problem = dressAny(import, weaponId)
			if not problem then
				entry, wrong = import, nil
				break
			elseif index == 1 then
				wrong = problem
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
		if wrong then
			entry.Name = called .. UNUSED
			entry.Parent = if home == Workspace then ServerStorage else home
			table.insert(
				lines,
				string.format(
					"the %s out of %s %s, so the game draws %s. Import the file again with the "
						.. "importer's own settings: docs/WEAPON_MODELS.md.",
					definition.displayName,
					file,
					wrong,
					if #others > 0 then "yours" else "the old one"
				)
			)
			continue
		end
		local theirs = ""
		for _, other in others do
			theirs = string.format(
				' "%s" in %s is yours and stays there, unused: take the new one out, and it is back.',
				other.Name,
				(other.Parent :: Instance):GetFullName()
			)
			other.Name ..= ASIDE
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
						.. "Assets.Weapons, beside your other guns.%s",
					definition.displayName,
					tostring(entry:GetAttribute(CAME_IN) or called),
					theirs
				)
			)
		else
			entry.Parent = home
			table.insert(
				lines,
				string.format(
					"the %s %s out of %s.%s",
					definition.displayName,
					if PAIRS[weaponId] then "are the ones" else "is the one",
					file,
					theirs
				)
			)
		end
	end
	return lines
end

--[[ For the checks: what each file is made of and where its points go. ]]
ImportedModels.Recipes = RECIPES

return ImportedModels
