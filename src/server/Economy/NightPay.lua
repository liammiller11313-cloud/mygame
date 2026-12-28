--!strict
--[[
	NightPay — what a round was worth for how hard it was (Config/HardnessConfig, `win` and `scrip`).

	One answer for both who pay: EconomyService, whose Dollars it multiplies, and ProgressionService, whose XP it
	multiplies and who pays the Scrip. Each of them asks once, in its own answer to a round's end.

	── WHO GETS IT ─────────────────────────────────────────────────────────────
	Nobody for a round that was lost, whatever it was. For one that was won, everybody who is alive at its end, on
	their feet or on the floor, or who got away on the helicopter: it is the pay for having lived through it. Whoever
	is dead then has the win everybody has always had.

	And only somebody who was there for it (HardnessConfig.Stay): in the round for at least that share of its waves.
	A door that is open in the last break before the last wave would else be the best paid minute in the game. Nobody
	loses anything by that: a late arrival is paid the whole of a won round, as before. Counted by UserId, wave by
	wave, so that a dropped connection costs the waves that were missed and no more.

	EASY pays a win a little less, and that goes for everybody who won, dead or alive, or dying would pay.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local HardnessConfig = require(Shared.Config.HardnessConfig)
local Registry = require(Shared.Util.Registry)

local NightPay = {}

export type Pay = { hardness: string, win: number, scrip: number }

-- How many waves of this round have begun, and with how many of them each player was in it.
local waves = 0
local there: { [number]: number } = {}

local function stateOf(player: Player): any
	return player:GetAttribute(Attributes.Player.State)
end

--[[ A wave begins. The first one is where a round does. EconomyService, which hears of every wave, passes it on: dead
     counts as in it, and only whoever has no part in the round at all does not. ]]
function NightPay.wave(index: number)
	if index <= 1 then
		waves = 0
		table.clear(there)
	end
	waves += 1
	for _, player in Players:GetPlayers() do
		local state = stateOf(player)
		if state ~= nil and state ~= Enums.SurvivorState.Spectating then
			there[player.UserId] = (there[player.UserId] or 0) + 1
		end
	end
end

-- Whether they were there for enough of this round's waves to have a part in how it ended (HardnessConfig.Stay).
function NightPay.stayed(player: Player): boolean
	return waves > 0 and (there[player.UserId] or 0) >= waves * HardnessConfig.Stay
end

local function livedThroughIt(player: Player): boolean
	if not NightPay.stayed(player) then
		return false
	end
	local campaign: any = Registry.find("CampaignService")
	if campaign and typeof(campaign.hasEscaped) == "function" and campaign:hasEscaped(player) == true then
		return true
	end
	local state = stateOf(player)
	return state ~= nil and state ~= Enums.SurvivorState.Dead and state ~= Enums.SurvivorState.Spectating
end

-- What this round's difficulty does to one player's pay, `won` being their own result. Nil in a mode that has none.
function NightPay.of(player: Player, won: boolean): Pay?
	local mode = Workspace:GetAttribute(Attributes.Game.Mode)
	if not HardnessConfig.Enabled or typeof(mode) ~= "string" or not HardnessConfig.Modes[mode] then
		return nil
	end
	local row = HardnessConfig.current()
	if won and (row.win <= 1 or livedThroughIt(player)) then
		return { hardness = row.id, win = row.win, scrip = row.scrip }
	end
	return { hardness = row.id, win = 1, scrip = 0 }
end

-- What is paid on top of a win worth `worth`, in whole Dollars or XP. Under 0 on EASY.
function NightPay.extra(pay: Pay?, worth: number): number
	return if pay then math.floor(worth * pay.win + 0.5) - worth else 0
end

return table.freeze(NightPay)
