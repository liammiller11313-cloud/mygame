--!nonstrict
--[[
	Strays: who has got lost from the team.

	The specials go for whoever is alone: a Hunter with the choice takes the one
	who stands apart, every time (Specials/Support's isolationOf). It was true
	and nobody was ever told. So somebody on their feet who has been further than
	NEAR from everybody for AFTER seconds is alone, and stays it until a friend is
	inside BACK. Then:

	  * they read YOU'RE ALONE. BEN IS 84 M AWAY, once, and Ben is on the ring
	    round their crosshair until it is over (UI/LifelineController);
	  * the others have them on theirs, ALONE and how far;
	  * and they say something about it, now and then (VoiceService, off the same attribute).

	It costs nothing and counts nothing down: it is a thing to know.

	── WHEN IT IS QUIET ────────────────────────────────────────────────────────
	In a breather and before the first wave, which is when a team is meant to
	spread out and look for things. In Campaign it takes FAR, because its towers
	pull a team apart, and whoever carries a fuse is on the team's errand and not
	lost. With nobody else on their feet there is no friend to point at. Not in
	Versus, where the other side would be glad to know, nor in EVERY MAN FOR
	THEMSELVES, where everybody is alone.

	A friend on the floor is company: whoever is with one is not lost. But the one
	that is pointed at is on their feet.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RigUtil = require(Shared.Util.RigUtil)
local Trove = require(Shared.Util.Trove)

local GA = Attributes.Game
local PA = Attributes.Player
local MODES = GameModeConfig.Modes
local STATE = Enums.SurvivorState

-- Studs from everybody, in a wave and in one of Campaign's, for this many seconds; and how near is back.
local NEAR = 60
local FAR = 90
local AFTER = 6
local BACK = 35

-- Not told again for this long: somebody who keeps crossing the line knows by now, and the ring says it.
local TELL_AGAIN = 60

local STEP = 1

local Strays = {}

local serviceTrove = Trove.new()
local accumulator = 0

-- How long each survivor has been out there, in seconds.
local since: { [Player]: number } = {}
local toldAt: { [Player]: number } = {}

--[[ How far apart counts just now, or nil while being apart is nobody's business. ]]
local function limit(): number?
	if
		Workspace:GetAttribute(GA.RoundState) ~= Enums.RoundState.InProgress
		or Workspace:GetAttribute(GA.WavePhase) ~= "Active"
		or Workspace:GetAttribute(GA.Paused) == true
	then
		return nil
	end
	local mode = Workspace:GetAttribute(GA.Mode)
	if mode == MODES.Classic then
		return NEAR
	elseif mode == MODES.Campaign then
		-- The escape's film moves the bodies about by itself.
		local doing = Workspace:GetAttribute(GA.CampaignState)
		return if doing == "Cutscene" or doing == "Ended" then nil else FAR
	end
	return nil
end

local function aloneFrom(player: Player): number
	return tonumber(player:GetAttribute(PA.AloneFrom)) or 0
end

-- Every write goes to every screen, so only when it is news.
local function setAlone(player: Player, userId: number)
	if aloneFrom(player) ~= userId then
		player:SetAttribute(PA.AloneFrom, userId)
	end
end

local function release(player: Player)
	since[player] = nil
	setAlone(player, 0)
end

local function releaseAll()
	for _, player in Players:GetPlayers() do
		release(player)
	end
end

--[[ Everybody the horde can get at, with where they are and whether they are on their feet. ]]
local function team(): { any }
	local survivors = Registry.find("SurvivorService")
	local found = {}
	for _, player in if survivors then survivors:getAliveSurvivors() else {} do
		local root = player.Character and RigUtil.getRoot(player.Character)
		if root then
			local state = survivors:getState(player)
			table.insert(found, {
				player = player,
				at = root.Position,
				up = state == STATE.Healthy or state == STATE.Hurt,
			})
		end
	end
	return found
end

local function step(dt: number)
	local far = limit()
	if not far then
		releaseAll()
		return
	end
	local everybody = team()
	local here: { [Player]: boolean } = {}
	for _, one in everybody do
		here[one.player] = true
		local company, friend, away = math.huge, nil, math.huge
		for _, other in everybody do
			if other ~= one then
				local gap = (other.at - one.at).Magnitude
				company = math.min(company, gap)
				if other.up and gap < away then
					friend, away = other.player, gap
				end
			end
		end

		local player = one.player
		local already = aloneFrom(player) ~= 0
		local lost = friend ~= nil
			and one.up
			and company > (if already then BACK else far)
			and player:GetAttribute(PA.CarryingFuse) == nil
		if not lost then
			release(player)
			continue
		end
		-- From the look that found them so.
		since[player] = (since[player] or -dt) + dt
		if already then
			-- Whoever is nearest by now.
			setAlone(player, friend.UserId)
		elseif since[player] >= AFTER then
			setAlone(player, friend.UserId)
			if os.clock() - (toldAt[player] or -math.huge) < TELL_AGAIN then
				continue
			end
			toldAt[player] = os.clock()
			Remotes.Event.Notice:FireClient(player, {
				text = string.format(
					"YOU'RE ALONE. %s IS %d M AWAY",
					string.upper(friend.DisplayName),
					math.floor(away + 0.5)
				),
				tone = "Warn",
			})
		end
	end
	for _, player in Players:GetPlayers() do
		if not here[player] then
			release(player)
		end
	end
end

function Strays:start()
	serviceTrove:connect(RunService.Heartbeat, function(delta: number)
		accumulator += delta
		if accumulator >= STEP then
			local dt = accumulator
			accumulator = 0
			step(dt)
		end
	end)
	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		since[player], toldAt[player] = nil, nil
	end)
end

function Strays:destroy()
	releaseAll()
	serviceTrove:destroy()
end

Registry.register("Strays", Strays)

return Strays
