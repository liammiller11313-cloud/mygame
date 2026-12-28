--!nonstrict
--[[
	Board — which gun is to lie on the bench: the ones somebody owns, on the hooks of the pegboard.

	First the guns one has, best known first, and behind them the shapes of those one has not: somebody who
	buys the first rifle sees how much wall there is. Only as many hang there at a time as the screen has
	hooks for (Scene.hooks), because each is a whole model with its pictures; the rest are on the next page.

	A gun of the loot rooms, the Classic ones and everything that is swung do not lie on the bench, and are
	not on the board (GunsmithConfig.Guns).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Enums = require(Shared.Enums)
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local LoadoutConfig = require(Shared.Config.LoadoutConfig)
local Registry = require(Shared.Util.Registry)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local LA = Attributes.Loadout

local Board = {}

local function profile(): any
	return Registry.find("ProfileController")
end

function Board.owns(weaponId: string): boolean
	local store = profile()
	return store ~= nil and store:owns(weaponId) == true
end

function Board.nameOf(weaponId: string): string
	local definition = WeaponConfig.get(weaponId)
	return string.upper(if definition then definition.displayName else weaponId)
end

--[[ In the order the shop sells them, which is by kind and then by price. ]]
local function ranks(): { [string]: number }
	local at = {}
	for index, entry in EconomyConfig.stock() do
		at[entry.id] = index
	end
	return at
end

local function sorted(ids: { string }): { string }
	local at = ranks()
	table.sort(ids, function(a, b)
		local x, y = at[a] or 999, at[b] or 999
		return if x == y then a < b else x < y
	end)
	return ids
end

-- The guns somebody can put on the bench, in the board's order. In a round only what is in the hands.
function Board.mine(from: string?): { string }
	if from == "round" then
		local held = {}
		for _, name in { LA.PrimaryId, LA.SecondaryId } do
			local id = Players.LocalPlayer:GetAttribute(name)
			if typeof(id) == "string" and id ~= "" then
				table.insert(held, id)
			end
		end
		return held
	end
	local ids = {}
	for weaponId in GunsmithConfig.guns() do
		if Board.owns(weaponId) then
			table.insert(ids, weaponId)
		end
	end
	return sorted(ids)
end

-- And everything that is on the board: those, and behind them the shapes of the others.
function Board.all(from: string?): { { id: string, mine: boolean } }
	local list = {}
	local mine = Board.mine(from)
	for _, id in mine do
		table.insert(list, { id = id, mine = true })
	end
	if from ~= "round" then
		local others = {}
		for weaponId in GunsmithConfig.guns() do
			if not table.find(mine, weaponId) then
				table.insert(others, weaponId)
			end
		end
		for _, id in sorted(others) do
			table.insert(list, { id = id, mine = false })
		end
	end
	return list
end

--[[ What lies there when nobody said which: the primary of the kit one goes out with, or the first there
     is. ]]
function Board.first(from: string?): string?
	local mine = Board.mine(from)
	if from == "round" then
		-- One that can be worked on before one that was only found.
		local found = nil
		for _, id in mine do
			if GunsmithConfig.takes(id) then
				if Board.owns(id) then
					return id
				end
				found = found or id
			end
		end
		return found or mine[1]
	end
	local store = profile()
	if store then
		local ok, id = pcall(function()
			local loadout = store:getLoadout(store:getActiveIndex())
			return loadout and loadout[Enums.Slot.Primary]
		end)
		if ok and typeof(id) == "string" and table.find(mine, id) then
			return id
		end
	end
	-- Before the profile is there nobody owns anything yet, and there is a gun on the mat all the same.
	return mine[1] or LoadoutConfig.Default[Enums.Slot.Primary]
end

return table.freeze(Board)
