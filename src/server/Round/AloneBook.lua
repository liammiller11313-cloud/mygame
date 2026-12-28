--!nonstrict
--[[
	AloneBook — how far somebody has come in this round with nobody else in it.

	Two of the orders ask for teammates to be got back on their feet, and whoever plays
	alone has none. For them a few waves count as one of those (ProgressionConfig.deltaAlone),
	and the waves that count are the ones up to the last that began with nobody else in the
	round. That number is Attributes.Player.AloneWave. ProgressionService pays by it at the
	round's end and the player's own screen counts by it meanwhile, so there is one number
	and the two cannot disagree.

	A number and not a yes or no, because of the friend who joins in wave 9: what was done
	alone until then stays done, and an order that said DONE is not taken back. From then
	on it stands still, for good: a friend who only comes to be sent away again would
	otherwise be worth something.

	Only in Classic and Campaign. In the other two nobody is alone, or everybody is.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)

local GA = Attributes.Game
local AW = Attributes.Player.AloneWave
local ROUND = Enums.RoundState

local AloneBook = {}

local serviceTrove = Trove.new()

local running = false
-- Whether more than one has been in this round, at any moment of it.
local company = false

local function isOn(): boolean
	local state = Workspace:GetAttribute(GA.RoundState)
	return state == ROUND.Starting or state == ROUND.InProgress
end

--[[ The numbers of the last round stay until the next one begins: a round is paid once it is
     over, and the screen that says what for is still up a minute later. ]]
local function begin()
	company = false
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(AW) ~= 0 then
			player:SetAttribute(AW, 0)
		end
	end
end

local function look()
	local on = isOn()
	if on and not running then
		begin()
	end
	running = on
	if not on or company then
		return
	end
	local mode = Workspace:GetAttribute(GA.Mode)
	if mode ~= GameModeConfig.Modes.Classic and mode ~= GameModeConfig.Modes.Campaign then
		return
	end
	local survivors = Registry.find("SurvivorService")
	if not survivors then
		return
	end
	local only: Player? = nil
	for _, player in Players:GetPlayers() do
		if survivors:getState(player) ~= Enums.SurvivorState.Spectating then
			if only then
				company = true
				return
			end
			only = player
		end
	end
	local wave = tonumber(Workspace:GetAttribute(GA.WaveIndex)) or 0
	if only and wave > (tonumber(only:GetAttribute(AW)) or 0) then
		only:SetAttribute(AW, wave)
	end
end

function AloneBook:start()
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), look)
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.WaveIndex), look)
	local survivors = Registry.find("SurvivorService")
	if survivors then
		serviceTrove:add(survivors.stateChanged:connect(look))
	end
end

function AloneBook:destroy()
	serviceTrove:destroy()
end

Registry.register("AloneBook", AloneBook)

return AloneBook
