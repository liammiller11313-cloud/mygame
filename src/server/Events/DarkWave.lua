--!nonstrict
--[[
	DarkWave — wave 13 says THE LIGHTS ARE GOING, and they go.

	Every other event is drawn. This one the round has promised, by name, on its own poster, so it is
	started for certain: Events/Events/LightsWalk, through RandomEventDirector:certain, a few seconds
	into the wave, when the poster is off the screen and the siren has died away. On a map with lamps
	near the team they go out one by one toward it; on any other the light in the sky fails.

	If a blackout has the lamps already, the poster is true as it stands and nothing is started: lamps
	that come back only to go out again are two events telling one story. If it cannot be started for
	any other reason it is asked for again twice a second until the wave is nearly over.

	Classic and Campaign. Versus measures two halves against the same waves and gets nothing extra, and
	EVERY MAN FOR THEMSELVES has a light of its own.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local EventConfig = require(Shared.Config.EventConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)

local GA = Attributes.Game
local MODES = GameModeConfig.Modes

local WAVE = EventConfig.DarkWave
local AFTER = 4 -- seconds into it
local AGAIN = 0.5
local LEAST_LEFT = 20 -- with less of the wave than this there is no time for it

local DarkWave = {}

local serviceTrove = Trove.new()
-- Seconds until it is asked for; nil when nothing is owed. Counted down here, so a pause holds it.
local due: number? = nil

local function step(dt: number)
	if not due or Workspace:GetAttribute(GA.Paused) == true then
		return
	end
	due -= dt
	if due > 0 then
		return
	end
	local round = Registry.find("RoundService")
	if
		not round
		or round:getWaveIndex() ~= WAVE
		or Workspace:GetAttribute(GA.WavePhase) ~= "Active"
		or round:getWaveTimeRemaining() < LEAST_LEFT
	then
		due = nil
		return
	end
	if EventConfig.DarkEvents[Workspace:GetAttribute(GA.EventId)] then
		due = nil
		return
	end
	local director = Registry.find("RandomEventDirector")
	due = if director and director:certain(EventConfig.Id.LightsWalk) then nil else AGAIN
end

--[[ The same moment now, whatever the wave: FL_DebugTest "Dark" (Round/TestSwitches). ]]
function DarkWave:now(): boolean
	local director = Registry.find("RandomEventDirector")
	return director ~= nil and director:certain(EventConfig.Id.LightsWalk)
end

function DarkWave:start()
	local round = Registry.find("RoundService")
	if not round or not round.waveChanged then
		return
	end
	serviceTrove:add(round.waveChanged:connect(function(index: number)
		local mode = round:getMode()
		due = if index == WAVE and (mode == MODES.Classic or mode == MODES.Campaign) then AFTER else nil
	end))
	serviceTrove:add(round.roundEnded:connect(function()
		due = nil
	end))
	serviceTrove:connect(RunService.Heartbeat, step)
end

function DarkWave:destroy()
	serviceTrove:destroy()
	due = nil
end

Registry.register("DarkWave", DarkWave)

return DarkWave
