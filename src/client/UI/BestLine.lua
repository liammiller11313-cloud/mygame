--!strict
--[[
	BestLine: YOUR BEST under what a round reached, on the results poster, or NEW BEST.

		local best = BestLine.of(payload) -- { new = false, text = "YOUR BEST   WAVE 11" }

	Asked as RoundEnded arrives, and that is what makes it right: what the server has just written
	down comes with a sync after its store has answered, so for now the mirror still holds the
	record as it was before this round.

	Classic has its furthest wave, and Campaign its own (`bestCampaignWave`), which is another
	count: it goes on past fifteen. VERSUS and EVERY MAN FOR THEMSELVES have none. Nothing is said
	to somebody with no best yet, or whose record is not known, or who was only watching.
	A team's Campaign has a poster of its own (UI/TeamPoster), which is full.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

export type Best = { new: boolean, text: string }

local BestLine = {}

-- A count off a payload or a record: whole, and 0 for anything that is none.
local function countOf(value: any): number
	local number = tonumber(value)
	return if number and number == number and number > 0 and number < 1e6 then math.floor(number) else 0
end

-- Nil where the poster says nothing about it.
function BestLine.of(payload: any): Best?
	if not UITheme.Reveal.Best or typeof(payload) ~= "table" or payload.everyman ~= nil then
		return nil
	end

	local reached, stat = 0, ""
	if typeof(payload.campaign) == "table" then
		reached, stat = countOf(payload.campaign.wave), "bestCampaignWave"
	elseif Workspace:GetAttribute(Attributes.Game.Mode) == GameModeConfig.Modes.Classic then
		reached = math.min(countOf(payload.waveReached), GameModeConfig.getWaveCount())
		stat = "bestWave"
	end
	if reached <= 0 then
		return nil
	end

	-- Somebody with no body in the round has reached nothing.
	local mine = if typeof(payload.scores) == "table" then payload.scores[Players.LocalPlayer.Name] else nil
	if typeof(mine) ~= "table" or mine.state == Enums.SurvivorState.Spectating then
		return nil
	end

	local career = Registry.find("ProgressionController")
	if not career or not career:isReady() or career:isDegraded() then
		return nil
	end
	local best = countOf(career:getLifetime()[stat])
	if best <= 0 then
		return nil
	elseif reached > best then
		return { new = true, text = string.format("NEW BEST   WAVE %d", reached) }
	end
	return { new = false, text = string.format("YOUR BEST   WAVE %d", best) }
end

return BestLine
