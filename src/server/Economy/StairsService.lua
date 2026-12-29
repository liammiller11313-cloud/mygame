--!nonstrict
--[[
	StairsService: counts the first steps of somebody new, from coming in to the end of their second round, and tells
	Roblox (AnalyticsService's onboarding funnel). The steps are in Config/StairsConfig, with where to look at them.

	── WHO IS COUNTED ──────────────────────────────────────────────────────────
	Somebody whose profile was really read and has no finished round in it. An old player is never put on the first step,
	and neither is anybody whose profile could not be read: that one is empty for everybody. Whoever finished their first
	round on another day has the two steps after it still to go (StairsConfig.Since).

	── WHAT IS SENT ────────────────────────────────────────────────────────────
	A step, once, when it is true, and only upwards. Roblox takes a step that was left out for done as soon as a later one
	is sent. So somebody a friend takes along counts as having pressed PLAY, and whoever lost their first round without a
	kill as having had one. There is no way to say it otherwise, and it is better than keeping the later step back.
	Whoever comes back without having got through starts again at the first, and Roblox takes no notice of what it has.

	And for everybody, new or not, one event at the end of each of their rounds: the wave it got to, with the mode, the
	map and how hard it was. RoundBook says when, with the row it writes into their history, so this can say nothing else
	than their RECORDS do. Whoever leaves in the middle has theirs then.

	Where they are on the stairs is kept while they are on this server and not longer. No name and no UserId goes
	anywhere: Roblox is given the Player, as it wants it, and shows the owner sums.

	── A CLIENT CAN SAY ────────────────────────────────────────────────────────
	that the loading screen is gone (MenuSeen), and what everybody can send anyway (RequestMode). With both somebody can
	be two steps further than they are, in the owner's graph, and that is all there is to get.

	In Studio nothing is sent; what would have been stands in the Output. FL_DebugTest "Stairs" says where everybody is.
]]

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local StairsConfig = require(Shared.Config.StairsConfig)
local Trove = require(Shared.Util.Trove)

local PA = Attributes.Player
local MODES = GameModeConfig.Modes
local STEPS = StairsConfig.Steps

-- By number, because a later step is a larger one.
local CAME, MENU, PLAY, ROUND, WAVE, KILL, OVER, AGAIN, SECOND = 1, 2, 3, 4, 5, 6, 7, 8, 9

-- How often it is looked how far they are in a round, in seconds.
local LOOK_EVERY = 1

local StairsService = {}

local serviceTrove = Trove.new()

type Climber = {
	-- The last step that was sent.
	at: number,
	-- How many of the steps before it were true on another day already.
	from: number,
}

-- Everybody who is on the stairs now, and what was heard of the others while their profile was on its way.
local climbers: { [Player]: Climber } = {}
local early: { [Player]: { [number]: boolean } } = {}
-- Why somebody is not counted, for the test switch.
local others: { [Player]: string } = {}
-- Test switch: everybody is new.
local everybody = false

local inStudio = RunService:IsStudio()

-- ── what goes to Roblox ─────────────────────────────────────────────────────

local function send(player: Player, step: number)
	if inStudio then
		print(string.format("[Stairs] %s: %d %s", player.Name, step, STEPS[step]))
		return
	end
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, STEPS[step])
	end)
end

local function climb(player: Player, step: number)
	local climber = climbers[player]
	if climber and step > climber.at then
		climber.at = step
		send(player, step)
	end
end

--[[ `row` is what RoundBook writes into their history. ]]
local function sendRound(player: Player, row: any)
	local hard = if typeof(row.difficulty) == "string" then row.difficulty else "None"
	if inStudio then
		print(
			string.format(
				"[Stairs] %s: %s %d (%s, %s, %s)",
				player.Name,
				StairsConfig.RoundEvent,
				row.wave,
				row.mode,
				row.map,
				hard
			)
		)
		return
	end
	pcall(function()
		local fields = Enum.AnalyticsCustomFieldKeys
		AnalyticsService:LogCustomEvent(player, StairsConfig.RoundEvent, row.wave, {
			[fields.CustomField01.Name] = row.mode,
			[fields.CustomField02.Name] = row.map,
			[fields.CustomField03.Name] = hard,
		})
	end)
end

-- ── who is on them ──────────────────────────────────────────────────────────

--[[ The step somebody has behind them as their profile comes in, or nil and why they are not counted. EVERY MAN FOR
     THEMSELVES has a count of its own in the book, and is a round like any other here. ]]
local function startOf(profiles: any, player: Player): (number?, string?)
	if everybody then
		return 0, nil
	elseif profiles:isDegraded(player) then
		return nil, "their profile could not be read"
	end
	local life = profiles:getLifetime(player)
	local rounds = (tonumber(life.rounds) or 0) + (tonumber(life.rivalRounds) or 0)
	if rounds == 0 then
		return 0, nil
	end
	if rounds == 1 then
		for _, row in profiles:getHistory(player) do
			if (tonumber(row.when) or 0) >= StairsConfig.Since then
				return OVER, nil
			end
		end
	end
	return nil, string.format("%d finished round%s before they came", rounds, if rounds == 1 then "" else "s")
end

local function begin(player: Player)
	local profiles = Registry.find("ProfileService")
	if climbers[player] or not player.Parent or not profiles or not profiles:isReady(player) then
		return
	end
	local from, why = startOf(profiles, player)
	local heard = early[player]
	early[player] = nil
	if not from then
		others[player] = why :: string
		return
	end
	others[player] = nil
	climbers[player] = { at = from, from = from }
	climb(player, CAME)
	if from >= OVER then
		if heard and heard[PLAY] then
			climb(player, AGAIN)
		end
		return
	end
	for _, step in { MENU, PLAY } do
		if heard and heard[step] then
			climb(player, step)
		end
	end
end

-- ── what they do ────────────────────────────────────────────────────────────

local function onMenu(player: Player)
	if climbers[player] then
		climb(player, MENU)
	elseif not others[player] and player.Parent == Players then
		early[player] = early[player] or {}
		early[player][MENU] = true
	end
end

local function onPlay(player: Player)
	local climber = climbers[player]
	if climber then
		climb(player, if climber.at >= OVER then AGAIN else PLAY)
	elseif not others[player] and player.Parent == Players then
		early[player] = early[player] or {}
		early[player][PLAY] = true
	end
end

--[[ How far they are in the round that is on. A body at some point and no LEAVE MATCH since, or a side in a Versus
     match, half of which has no body of its own (as RoundBook has it). ]]
local function look(player: Player, round: any, stats: any, versus: any)
	if player:GetAttribute(PA.LeftMatch) == true then
		return
	end
	if stats:since(player) == nil and not (versus and versus:getSide(player) ~= nil) then
		return
	end
	climb(player, ROUND)
	if round:getWaveIndex() < 1 then
		return
	end
	climb(player, WAVE)
	if (tonumber(player:GetAttribute(PA.RoundKills)) or 0) > 0 then
		climb(player, KILL)
	end
end

local function lookAround()
	if next(climbers) == nil then
		return
	end
	local round, stats = Registry.find("RoundService"), Registry.find("StatsService")
	if not round or not stats or not round:isRunning() or round:isSettingUp() then
		return
	end
	local versus = if round:getMode() == MODES.Versus then Registry.find("VersusService") else nil
	for player, climber in climbers do
		if climber.at < KILL then
			look(player, round, stats, versus)
		end
	end
end

--[[ A round is over for somebody: `row` is what is written of it, and `left` that they went in the middle of it. `again`
     when it had been written before, as they dropped out, and they came back. ]]
local function onWritten(player: Player, row: any, left: boolean, again: boolean)
	if not again then
		sendRound(player, row)
	end
	local climber = climbers[player]
	if not climber then
		return
	end
	-- What happened in the last second of it, which nobody has looked at.
	if climber.at < OVER then
		climb(player, ROUND)
		climb(player, WAVE)
		if row.kills > 0 then
			climb(player, KILL)
		end
	end
	if not left then
		climb(player, if climber.at >= OVER then SECOND else OVER)
	end
end

-- ── the test switch ─────────────────────────────────────────────────────────

--[[ FL_DebugTest "Stairs", and "Stairs:new", which puts everybody who is here on the first step and whoever comes. ]]
function StairsService:test(_key: string, argument: string?): (string, string)
	local how = string.lower(argument or "")
	if how ~= "" and how ~= "new" then
		return "refused", "it is Stairs, or Stairs:new"
	end
	if not StairsConfig.Enabled then
		return "refused", "StairsConfig.Enabled is false"
	end
	if how == "new" then
		everybody = true
		for _, player in Players:GetPlayers() do
			climbers[player] = nil
			begin(player)
			onMenu(player)
		end
	end
	local lines = {}
	for _, player in Players:GetPlayers() do
		local climber = climbers[player]
		local where = if climber
			then string.format("%d of %d, %s", climber.at, #STEPS, string.upper(STEPS[climber.at]))
			else "not counted, " .. (others[player] or "their profile is not here yet")
		table.insert(lines, string.format("%s: %s", player.Name, where))
	end
	return "done", if #lines > 0 then table.concat(lines, "; ") else "nobody is here"
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function StairsService:init() end

function StairsService:start()
	if not StairsConfig.Enabled then
		return
	end
	local profiles = Registry.find("ProfileService")
	local book = Registry.find("RoundBook")
	if not profiles or not book then
		warn("[StairsService] no ProfileService or no RoundBook; nobody's first steps are counted")
		return
	end
	serviceTrove:add(profiles.loaded:connect(begin))
	for _, player in Players:GetPlayers() do
		begin(player)
	end
	serviceTrove:add(book.written:connect(onWritten))

	serviceTrove:connect(Remotes.Event.MenuSeen.OnServerEvent, onMenu)
	serviceTrove:connect(Remotes.Event.RequestMode.OnServerEvent, function(player: Player, mode: any)
		if typeof(mode) == "string" and MODES[mode] then
			onPlay(player)
		end
	end)
	serviceTrove:connect(Remotes.Event.QuickMatch.OnServerEvent, function(player: Player, on: any)
		if on == true then
			onPlay(player)
		end
	end)
	serviceTrove:connect(Remotes.Event.PartyLaunch.OnServerEvent, onPlay)

	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		-- After RoundBook has said how their round went, which it does as their profile is let go of.
		task.defer(function()
			climbers[player], early[player], others[player] = nil, nil, nil
		end)
	end)

	local since = 0
	serviceTrove:connect(RunService.Heartbeat, function(dt: number)
		since += dt
		if since >= LOOK_EVERY then
			since = 0
			lookAround()
		end
	end)
end

function StairsService:destroy()
	serviceTrove:destroy()
end

Registry.register("StairsService", StairsService)

return StairsService
