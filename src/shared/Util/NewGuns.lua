--!strict
--[[
	NewGuns — the guns that are only there once their file has been imported, and whether they are.

	Every other gun has a stand-in: the owner's own model, or one built out of parts. These have
	none on purpose. A gun nobody has imported yet is not in the game: it is not sold, not found,
	not given, not picked by a bot and not counted, and nobody reads its name anywhere.

	THIS IS THE ONE PLACE THAT SAYS SO. The server finds the meshes before it has looked a single
	weapon up (Assets/ImportedModels.settle), and says here which of these guns it could make ready.
	That goes to every client as one attribute on Workspace. Nobody has to ask here one by one:
	WeaponConfig, EconomyConfig and GunsmithConfig answer about a gun that is not in as they do
	about one they have never heard of, and everything else asks those three. A game pass for a gun
	that is not in is not there either (PassConfig.all), so nobody can buy one for nothing.

	WHO STILL SEES THEM ALL: ImportedModels, which looks for their meshes, and ProfileService,
	which must not forget that somebody owns one. Both ask for WeaponConfig.known.

	A client that is quicker than the server's answer hears `changed` when it comes. A list that
	is made once and kept asks `version` whether it is still the right one.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)
local Attributes = require(Shared.Net.Attributes)
local Signal = require(Shared.Util.Signal)

local ATTRIBUTE = Attributes.Game.NewGuns

local NewGuns = {}

-- In the order they are named in. The first five are in models/Guns-6.glb, the last two in models/Guns-7.glb.
NewGuns.Ids = table.freeze({
	Enums.Weapon.MAC10,
	Enums.Weapon.P90,
	Enums.Weapon.DesertEagle,
	Enums.Weapon.LeverAction,
	Enums.Weapon.Crossbow,
	Enums.Weapon.Lamplighter,
	Enums.Weapon.FourthOfJuly,
})

NewGuns.changed = Signal.new()

local new: { [string]: boolean } = {}
for _, id in NewGuns.Ids do
	new[id] = true
end

local here: { [string]: boolean } = {}
local version = 0

-- Whether it is one of the guns this file is about.
function NewGuns.isNew(weaponId: any): boolean
	return new[weaponId] == true
end

-- Whether a gun is in the game. True for every one this file is not about.
function NewGuns.isIn(weaponId: any): boolean
	return new[weaponId] ~= true or here[weaponId] == true
end

-- Goes up by one whenever the answer changes.
function NewGuns.version(): number
	return version
end

local function take(ids: { string })
	local now: { [string]: boolean } = {}
	for _, id in ids do
		if new[id] then
			now[id] = true
		end
	end
	local same = true
	for id in new do
		same = same and now[id] == here[id]
	end
	if not same then
		here = now
		version += 1
		NewGuns.changed:fire()
	end
end

--[[ The server's, once, at its start: those that were found and could be made ready. Without any it
     says that too, so that a client can tell "none" from "not yet". ]]
function NewGuns.settle(ids: { string })
	take(ids)
	local list: { string } = {}
	for _, id in NewGuns.Ids do
		if here[id] then
			table.insert(list, id)
		end
	end
	Workspace:SetAttribute(ATTRIBUTE, table.concat(list, ","))
end

if RunService:IsClient() then
	local function read()
		local said = Workspace:GetAttribute(ATTRIBUTE)
		take(if typeof(said) == "string" then string.split(said, ",") else {})
	end
	Workspace:GetAttributeChangedSignal(ATTRIBUTE):Connect(read)
	read()
end

return NewGuns
