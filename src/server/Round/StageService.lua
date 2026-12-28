--!strict
--[[
	StageService — the six parts of a Classic round: PREPARATION, ESCALATION, PRESSURE, SURVIVAL, FINAL STRETCH and
	FINAL STAND (Config/ClassicConfig).

	The waves were always cut like this and nobody was told. So the card of the wave a part begins with carries its
	name (RoundService:_announceWave), the break before every wave says what is coming, without naming it, and getting
	to the end of a part pays a little XP and puts supplies out for certain.

	Nothing in here has a clock. RoundService asks at the edges of its own: `starts` as a wave is announced, `finish` as
	one is over, `isEnd` before it rolls for supplies. Whoever is dead at the end of a part gets nothing for it; they are
	back on their feet in the same break and get the next.

	Attributes.Game.Stage is the part the round is in, 1 to 6, and 0 outside of a Classic round. The break after a
	part's last wave still belongs to it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local ClassicConfig = require(Shared.Config.ClassicConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)

local GA = Attributes.Game
local ROUND = Enums.RoundState
local STAGES = ClassicConfig.Stages

local StageService = {}

local serviceTrove = Trove.new()

local function stageAt(wave: number): ClassicConfig.Stage?
	return STAGES.List[ClassicConfig.stageOf(wave)]
end

local function publish()
	local stage = 0
	local state = Workspace:GetAttribute(GA.RoundState)
	if ClassicConfig.isOn("Stages") and (state == ROUND.Starting or state == ROUND.InProgress) then
		-- Before the first wave the round is in its first part already.
		stage = ClassicConfig.stageOf(math.max(tonumber(Workspace:GetAttribute(GA.WaveIndex)) or 0, 1))
	end
	if Workspace:GetAttribute(GA.Stage) ~= stage then
		Workspace:SetAttribute(GA.Stage, stage)
	end
end

-- One credit for everybody with a life in the round. The XP is paid with the round, like every kill in it.
local function credit()
	local stats: any = Registry.find("StatsService")
	local survivors: any = Registry.find("SurvivorService")
	if not stats or not survivors then
		return
	end
	for _, player in Players:GetPlayers() do
		local state = survivors:getState(player)
		if state ~= Enums.SurvivorState.Dead and state ~= Enums.SurvivorState.Spectating then
			stats:credit(player, "stages", 1)
		end
	end
end

-- The name of the part this wave begins, for its card. Nil for a wave in the middle of one.
function StageService:starts(wave: number): string?
	local stage = if ClassicConfig.isOn("Stages") then stageAt(wave) else nil
	return if stage and stage.from == wave then stage.name else nil
end

-- Whether a part ends with this wave. The last one ends with the round, which has its own pay and no break.
function StageService:isEnd(wave: number): boolean
	local stage = if ClassicConfig.isOn("Stages") then stageAt(wave) else nil
	return stage ~= nil and stage.to == wave and wave < GameModeConfig.getWaveCount()
end

--[[ This wave is over: pays for the part if it was its last, and gives back what is said in the break. Nil when there is
     nothing to say in the place of the old line. Asked once for each break, by RoundService. ]]
function StageService:finish(wave: number, seconds: number): string?
	if not ClassicConfig.isOn("Stages") then
		return nil
	end
	local tease = STAGES.Tease[wave + 1]
	local stage = stageAt(wave)
	if stage and self:isEnd(wave) then
		credit()
		-- PREPARATION is a sign; somebody saying it says Preparation.
		local name = string.sub(stage.name, 1, 1) .. string.lower(string.sub(stage.name, 2))
		local line = string.format("%s is over. +%d XP.", name, ProgressionConfig.Xp.Stage)
		-- How long the break is stands in the middle of the screen; this line is long enough without it.
		return if tease then line .. " " .. tease else line
	end
	return if tease then string.format("Wave %d down. %s %d seconds.", wave, tease, seconds) else nil
end

-- FL_DebugTest "Stage:<n>": on to the break before that part, so that its card and all it brings can be looked at.
function StageService:test(_key: string, argument: string?): (string, string)
	local number = tonumber(argument or "")
	local stage = if number then STAGES.List[number] else nil
	if not stage then
		return "refused", string.format("it is Stage:1 to Stage:%d", #STAGES.List)
	end
	if not ClassicConfig.isOn("Stages") then
		return "refused",
			"there are parts in a Classic round only, and this is none (or ClassicConfig has them off)"
	end
	local round: any = Registry.find("RoundService")
	if not round or not round:skipTo(stage.from) then
		return "refused", "no round is running, or it is waiting for READY or past that part already"
	end
	return "done", string.format("%s begins with wave %d, after this break", stage.name, stage.from)
end

function StageService:start()
	for _, name in { GA.RoundState, GA.WaveIndex, GA.Mode } do
		serviceTrove:connect(Workspace:GetAttributeChangedSignal(name), publish)
	end
	publish()
end

function StageService:destroy()
	serviceTrove:destroy()
end

Registry.register("StageService", StageService)

return StageService
