--!nonstrict
--[[
	NewcomerKit — what somebody in their first rounds has with them beside their guns: a medkit and pain pills in
	the very first, pills in the two after it (EconomyConfig.Newcomers).

	Nobody spawns with anything to heal with, and where it lies is one of the things a first round teaches. A player
	who dies before they have found a medkit has learned that the game is over, and not that there are medkits.

	── WHO AND WHEN ────────────────────────────────────────────────────────────
	Whoever has finished fewer rounds than there are rows, by their own lifetime record, once a round, with their
	first body in it. Dying and coming back gives nothing, nor does dropping out of the server and back into the
	round: it goes by UserId. In Classic and Campaign, where nobody plays against them.

	A profile that is late counts as nothing known, and so does one that could not be read: it says 0 rounds of
	everybody. The first of the two is made up for when it arrives, while the round is still being got ready for.
	Later than that they are in the middle of a fight, and what is in their hands stays as it is.

	A slot with something in it is left alone.

	InventoryService asks this for every body it has armed, and starts it. It has no place in MODULES: with no
	InventoryService there would be nothing to put a medkit in.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)

local GA = Attributes.Game
local MODES = GameModeConfig.Modes

local NewcomerKit = {}

-- What a kit may be made of, where it goes, and its word for the notice.
local THINGS: { [string]: { slot: string, word: string } } = table.freeze({
	[Enums.HealthItem.Medkit] = { slot = Enums.Slot.Health, word = "A MEDKIT" },
	[Enums.PillItem.PainPills] = { slot = Enums.Slot.Pills, word = "PILLS" },
})

-- Who has had theirs in this round, by UserId, and what is still to be said to whom.
local given: { [number]: boolean } = {}
local unsaid: { [Player]: string } = {}

--[[ Said when the wait for everybody's READY is over: before that there is a card over the middle of the screen,
     and in Campaign a film. To somebody who comes later, at once. ]]
local function say()
	for player, text in unsaid do
		if player.Parent then
			Remotes.Event.Notice:FireClient(player, { text = text, tone = "Good" })
		end
	end
	table.clear(unsaid)
end

-- For a body that has just been given its guns.
function NewcomerKit.give(player: Player)
	local config = EconomyConfig.Newcomers
	if not config.Enabled or given[player.UserId] then
		return
	end
	local round = Registry.find("RoundService")
	if not round or not round:isRunning() then
		return
	end
	local mode = round:getMode()
	if mode ~= MODES.Classic and mode ~= MODES.Campaign then
		return
	end
	local profiles = Registry.find("ProfileService")
	if not profiles or not profiles:isReady(player) or profiles:isDegraded(player) then
		return
	end
	local kit = config.Kits[(profiles:getLifetime(player).rounds or 0) + 1]
	if not kit then
		return
	end

	given[player.UserId] = true
	local inventory = Registry.find("InventoryService")
	local words = {}
	for _, itemId in kit do
		local thing = THINGS[itemId]
		if
			thing
			and not inventory:getItem(player, thing.slot)
			and inventory:giveItem(player, thing.slot, itemId)
		then
			table.insert(words, thing.word)
		end
	end
	if #words == 0 then
		return
	end
	unsaid[player] = table.concat(words, " AND ") .. " TO START WITH"
	if round:getState() == Enums.RoundState.InProgress then
		say()
	end
end

function NewcomerKit.start(trove: any)
	local round = Registry.find("RoundService")
	if round and round.roundEnded then
		trove:add(round.roundEnded:connect(function()
			table.clear(given)
			table.clear(unsaid)
		end))
	end
	trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		local state = Workspace:GetAttribute(GA.RoundState)
		if state == Enums.RoundState.Lobby then
			-- Everybody left, and the round went without an end.
			table.clear(given)
			table.clear(unsaid)
		elseif state == Enums.RoundState.InProgress then
			say()
		end
	end)
	trove:connect(Workspace:GetAttributeChangedSignal(GA.ReadyHold), function()
		if Workspace:GetAttribute(GA.ReadyHold) ~= true then
			say()
		end
	end)

	local profiles = Registry.find("ProfileService")
	if profiles and profiles.loaded then
		trove:add(profiles.loaded:connect(function(player: Player)
			local survivors = Registry.find("SurvivorService")
			if
				round
				and round:getState() == Enums.RoundState.Starting
				and player.Character
				and survivors
				and survivors:isAlive(player)
			then
				NewcomerKit.give(player)
			end
		end))
	end
end

return NewcomerKit
