--!strict
--[[
	ModelNames — the model somebody plainly meant for a weapon, under a name that is
	not quite the weapon's.

	── WHY ─────────────────────────────────────────────────────────────────────
	A weapon's model is looked up by the weapon's own three names: WeaponConfig's
	modelName, the id and the displayName. The lookups forgive capitals, spaces and
	punctuation, and not one of them forgives a letter. So a machete called
	"Machette" lay in the right folder, the game drew its own stand-in, and nothing
	said why.

	── WHICH MODELS ────────────────────────────────────────────────────────────
	Only for a weapon with no model under its own names, and only out of the folder
	it would have been in:
	  * one under another name people have for that weapon (ALSO, below);
	  * or one whose name is a single slip away from any of them: a letter added,
	    missing or wrong, or two neighbours changed round. The first goes before
	    this: a Flame Gun is a flamethrower, not a Flare Gun with a letter wrong.
	The slip has to be inside a word. A digit, and a letter that stands beside one,
	say which gun it is: a Glock 17 is not a Glock 18, and an HK416C is not an
	HK416D.

	Never one that answers to another weapon, or that some code asks this folder for
	by name. Never when it fits two weapons, or when two models fit one: that is
	said instead, and nothing is done about it. And never one with no parts in it.

	── WHAT IS DONE WITH IT ────────────────────────────────────────────────────
	It is given the weapon's modelName, once, by the server, before anything has
	looked (init.server.lua). Five places look a weapon up, each in its own way:
	PlaceholderFactory, NativeToolService, first person, the hotbar's pictures, and
	the shop's and the loadout's. Names replicate, so all five find it and none of
	them had to learn anything. A running game is a copy of the place, so the name
	in the place file stays what its owner wrote.

	studio-scripts/GunFacingProbe.lua asks `find` with nothing running, and says the
	same about the folder as the game would.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Enums = require(script.Parent.Parent.Enums)
local WeaponConfig = require(script.Parent.Parent.Config.WeaponConfig)

type Definition = WeaponConfig.WeaponDefinition

local ModelNames = {}

--[[ The two folders weapon models are looked for in, under Assets. ]]
ModelNames.Categories = table.freeze({ "Weapons", "Viewmodels" })

--[[ On a model that was given another name: the one it has in the place file, which
     is the one its owner will look for in Studio. ]]
ModelNames.GivenAttribute = "FL_NameInPlace"

local WEAPON = Enums.Weapon

--[[ What else people call a weapon of this game. The same weapon, never a relative
     of it: "HK416" could be either of two here, and an AK-47 is not an AKM. The
     tables in docs/WEAPON_MODELS.md have these names too. ]]
local ALSO: { [string]: { string } } = {
	[WEAPON.M1911A1] = { "1911", "Colt 1911", "Colt M1911" },
	[WEAPON.M9] = { "Beretta M9" },
	[WEAPON.Magnum357] = { "Magnum", "Revolver" },
	[WEAPON.FlareGun] = { "Flare Pistol" },
	[WEAPON.DesertEagle] = { "Deagle" },
	[WEAPON.Glock18] = { "Glock", "Glock 18C", "G18" },
	[WEAPON.SawnOff] = { "Sawed-Off", "Sawed-Off Shotgun", "Sawn-Off Shotgun" },
	[WEAPON.RPG7] = { "RPG" },
	[WEAPON.TacticalShotty] = { "Tactical Shotgun" },
	[WEAPON.M1014] = { "XM1014", "Benelli M4" },
	[WEAPON.PPSh41] = { "PPSh" },
	[WEAPON.KrissVector] = { "Vector" },
	[WEAPON.MP7A1] = { "MP7" },
	[WEAPON.UMP45] = { "UMP" },
	[WEAPON.AKS74U] = { "AK-74U" },
	[WEAPON.MAC10] = { "Mac 10" },
	[WEAPON.LeverAction] = { "Lever Action Rifle", "Lever Rifle" },
	[WEAPON.M4A1] = { "M4" },
	[WEAPON.Mk18CQBR] = { "Mk 18" },
	[WEAPON.M16A4] = { "M16" },
	[WEAPON.M249] = { "M249 SAW" },
	[WEAPON.M60E4] = { "M60" },
	[WEAPON.M1AEBR] = { "M14 EBR" },
	[WEAPON.M24] = { "M24 Sniper Rifle" },
	[WEAPON.Flamethrower] = { "Flame Gun" },
	[WEAPON.FlintLock] = { "Flintlock Pistol" },
	[WEAPON.FireAxe] = { "Axe", "Fireman's Axe" },
	[WEAPON.BaseballBat] = { "Bat" },
	[WEAPON.LeadPipe] = { "Metal Pipe" },
}

-- A name shorter than this, or a word of one shorter than that, is too short to
-- say that a letter in it is a slip and not a different thing.
local SHORTEST_NAME = 6
local SHORTEST_WORD = 4

--[[ A model a weapon can be given. `own` is one that has a name of the weapon's
     already, only spelled in a way that some of the five lookups miss. ]]
export type Found = {
	entry: Instance,
	folder: Instance,
	definition: Definition,
	own: boolean,
}

-- As PlaceholderFactory folds one: letters and digits, small.
local function fold(name: string): string
	return (string.gsub(string.lower(name), "[^%w]", ""))
end

local function ownNames(definition: Definition): { string }
	return { definition.modelName, definition.id, definition.displayName }
end

-- A Tool is a Model in Roblox's class tree. Asked for anyway, as everywhere here.
local function isModel(instance: Instance): boolean
	return instance:IsA("Model") or instance:IsA("Tool")
end

local function modelsIn(entry: Instance): number
	if isModel(entry) then
		return 1
	end
	local count = 0
	if entry:IsA("Folder") then
		for _, child in entry:GetChildren() do
			count += if isModel(child) then 1 else 0
		end
	end
	return count
end

--[[ One model with something in it: by itself, or the only one in a folder. A part
     lying there with no model round it counts, because a mesh out of the toolbox
     comes that way (see settle). ]]
local function isOneModel(entry: Instance): boolean
	return entry:IsA("BasePart")
		or (modelsIn(entry) == 1 and entry:FindFirstChildWhichIsA("BasePart", true) ~= nil)
end

--[[ The model a weapon has under its own names, as PlaceholderFactory finds it:
     every name exactly, then every name loosely, ReplicatedStorage first. A part on
     its own comes last, because no lookup takes one, and is no use as a Tool. ]]
local function ownModel(definition: Definition, folders: { Instance }): Instance?
	local names = ownNames(definition)
	for _, name in names do
		for _, folder in folders do
			local entry = folder:FindFirstChild(name)
			if entry and modelsIn(entry) > 0 then
				return entry
			end
		end
	end
	local part: Instance? = nil
	for _, name in names do
		local wanted = fold(name)
		for _, folder in folders do
			for _, child in folder:GetChildren() do
				if fold(child.Name) ~= wanted then
					continue
				elseif modelsIn(child) > 0 then
					return child
				elseif child:IsA("BasePart") and not definition.nativeTool then
					part = part or child
				end
			end
		end
	end
	return part
end

--[[ Whether `said` is `meant` with one slip of the fingers in one of its words. Both
     folded, and not the same. ]]
local function isSlip(said: string, meant: string): boolean
	if math.min(#said, #meant) < SHORTEST_NAME then
		return false
	end
	-- What the two share at either end leaves the slip in the middle.
	local shorter = math.min(#said, #meant)
	local front, back = 0, 0
	while front < shorter and string.byte(said, front + 1) == string.byte(meant, front + 1) do
		front += 1
	end
	while back < shorter - front and string.byte(said, #said - back) == string.byte(meant, #meant - back) do
		back += 1
	end
	local wrong = string.sub(said, front + 1, #said - back)
	local right = string.sub(meant, front + 1, #meant - back)
	local swapped = #wrong == 2 and wrong == string.reverse(right)
	if not swapped and (#wrong > 1 or #right > 1) or string.find(wrong .. right, "%d") then
		return false
	end
	local before = string.match(string.sub(meant, 1, front), "%a*$") :: string
	local after = string.match(string.sub(meant, #meant - back + 1), "^%a*") :: string
	return #before + #right + #after >= SHORTEST_WORD
end

--[[ The weapons, out of `ids`, that a model under none of their own names could be
     meant for: by another of their names, or else by a slip in any of them. ]]
local function meantFor(entry: Instance, ids: { string }): { Definition }
	local said = fold(entry.Name)
	local called: { Definition } = {}
	local near: { Definition } = {}
	for _, id in ids do
		local definition = WeaponConfig.get(id) :: Definition
		-- Roblox itself holds these, and only a Tool can be held by it.
		if definition.nativeTool and not entry:IsA("Tool") then
			continue
		end
		local names, also = ownNames(definition), ALSO[id] or {}
		table.move(also, 1, #also, #names + 1, names)
		local isCalled, isNear = false, false
		for _, name in names do
			local meant = fold(name)
			isCalled = isCalled or said == meant
			isNear = isNear or isSlip(said, meant)
		end
		if isCalled then
			table.insert(called, definition)
		elseif isNear then
			table.insert(near, definition)
		end
	end
	return if #called > 0 then called else near
end

--[[
	The models in one of the two folders, in both storages, that a weapon would miss
	under the name they have now, and what to tell their owner about it, a line each.
	Changes nothing.
]]
function ModelNames.find(category: string): ({ Found }, { string })
	local folders: { Instance } = {}
	for _, root in { ReplicatedStorage, ServerStorage } :: { Instance } do
		local assets = root:FindFirstChild("Assets")
		local folder = assets and assets:FindFirstChild(category)
		if folder then
			table.insert(folders, folder)
		end
	end

	local ids: { string } = {}
	-- Names that are spoken for: every weapon's own, and the rounds ProjectileService
	-- asks this folder for.
	local spoken: { [string]: boolean } = {}
	for id, definition in WeaponConfig.all() do
		table.insert(ids, id)
		for _, name in ownNames(definition) do
			spoken[fold(name)] = true
		end
		spoken[fold(id .. "Round")] = true
		if definition.projectile and definition.projectile.model then
			spoken[fold(definition.projectile.model)] = true
		end
	end
	table.sort(ids)

	-- And whatever else lies there, with the weapons it could be meant for. The same
	-- name in both storages is one model kept twice, and ReplicatedStorage's is used.
	local strays: { { entry: Instance, folder: Instance, weapons: { Definition } } } = {}
	local met: { [string]: Instance } = {}
	for _, folder in folders do
		for _, child in folder:GetChildren() do
			local name = child.Name
			if spoken[fold(name)] or not isOneModel(child) or (met[name] and met[name] ~= folder) then
				continue
			end
			met[name] = folder
			local weapons = meantFor(child, ids)
			if #weapons > 0 then
				table.insert(strays, { entry = child, folder = folder, weapons = weapons })
			end
		end
	end

	local found: { Found } = {}
	local lines: { string } = {}
	local function say(text: string, ...: any)
		local line = string.format(text, ...)
		if not table.find(lines, line) then -- a model that fits two weapons comes up for each
			table.insert(lines, line)
		end
	end
	for _, id in ids do
		local definition = WeaponConfig.get(id) :: Definition
		-- Roblox holds these four in first person as well, from their own Tool.
		if definition.nativeTool and category ~= "Weapons" then
			continue
		end
		local entry = ownModel(definition, folders)
		if entry then
			-- By modelName or by id every lookup finds it, so long as it is a model and
			-- the first thing there of that name.
			local folder = entry.Parent :: Instance
			local exact = (entry.Name == definition.modelName or entry.Name == id)
				and folder:FindFirstChild(entry.Name) == entry
			if not exact or modelsIn(entry) == 0 then
				table.insert(found, { entry = entry, folder = folder, definition = definition, own = true })
			end
			continue
		end

		local mine = {}
		for _, stray in strays do
			if table.find(stray.weapons, definition) then
				table.insert(mine, stray)
			end
		end
		if #mine == 0 then
			continue
		end
		local first, second = mine[1], mine[2]
		if second then
			local where, other = first.folder:GetFullName(), second.folder:GetFullName()
			say(
				'"%s"%s and "%s" in %s could both be the %s, so neither is used. Rename the right one to "%s".',
				first.entry.Name,
				if where == other then "" else " in " .. where,
				second.entry.Name,
				other,
				definition.displayName,
				definition.modelName
			)
		elseif #first.weapons > 1 then
			say(
				'"%s" in %s could be the %s or the %s, so it is not used. Rename it to "%s" or to "%s".',
				first.entry.Name,
				first.folder:GetFullName(),
				first.weapons[1].displayName,
				first.weapons[2].displayName,
				first.weapons[1].modelName,
				first.weapons[2].modelName
			)
		else
			table.insert(
				found,
				{ entry = first.entry, folder = first.folder, definition = definition, own = false }
			)
			say(
				'"%s" in %s is used for the %s. Rename it to "%s" in Studio, and it will always be found.',
				first.entry.Name,
				first.folder:GetFullName(),
				definition.displayName,
				definition.modelName
			)
		end
	end
	return found, lines
end

--[[
	Gives every model `find` finds its weapon's modelName, for as long as this server
	runs, and answers the lines for the Output. The server's, once, before anything
	has looked.
]]
function ModelNames.settle(): { string }
	local all: { string } = {}
	for _, category in ModelNames.Categories do
		local found, lines = ModelNames.find(category)
		for _, one in found do
			local entry, name = one.entry, one.definition.modelName
			local given = entry.Name
			--[[ Out of the folder and back in, so that a client with the folder already
			     in front of it hears a model arrive. That is what its pictures wait for;
			     nobody listens for a name. ]]
			entry.Parent = nil
			-- An empty folder under the right name would be found first, and has nothing in it.
			local empty = one.folder:FindFirstChild(name)
			if empty and empty:IsA("Folder") then
				empty.Name ..= " (empty)"
			end
			if entry:IsA("BasePart") then
				-- Every lookup wants a model, so a part on its own is put in one.
				local model = Instance.new("Model")
				entry.Parent = model
				entry = model
			end
			entry.Name = name
			entry:SetAttribute(ModelNames.GivenAttribute, given)
			entry.Parent = one.folder
		end
		table.move(lines, 1, #lines, #all + 1, all)
	end
	return all
end

return ModelNames
