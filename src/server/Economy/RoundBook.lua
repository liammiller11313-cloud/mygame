--!nonstrict
--[[
	RoundBook — writes the round somebody has just played into their history: which mode, which map, how hard it
	was, how far it went, whether it was won, and what they did in it.

	It counts nothing and decides nothing. The numbers are StatsService's row, the one the results show; who has
	won is asked where the payouts ask (VersusService, EveryManService), so the history can never say something
	else than what was paid. ProfileService keeps the rows and drops the oldest.

	── ONE ROW A ROUND ─────────────────────────────────────────────────────────
	For everybody who had a body in it or a side of a Versus match, and for nobody who has only read the menu
	while it ran. Whoever leaves in the middle, by LEAVE MATCH or by leaving the server, gets it there and then,
	as a round that was not won. If they come back and play it to the end that row is replaced by the real one:
	an iPad that dropped the connection for ten seconds has not lost a round. By UserId, because they come back as
	another Player.

	A round that never got to its first wave is no round, and is not written.

	A Versus match is two rounds to the server and one to the people in it, so its first half is kept here until
	the second is over: what they did in both, the further of the two waves, and who won the match.

	── LEAVING ─────────────────────────────────────────────────────────────────
	The profile of somebody who leaves is let go of in the same moment, and StatsService clears their row. So this
	hears of it from ProfileService.leaving and not from Roblox, and holds on to the row itself (Page.row), which
	StatsService goes on writing into for as long as they are here.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local HardnessConfig = require(Shared.Config.HardnessConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local Registry = require(Shared.Util.Registry)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)

local LeaveMatch = require(script.Parent.Parent.Round.LeaveMatch)

local MODES = GameModeConfig.Modes
local statOf = ProgressionConfig.statOf

local RoundBook = {}

--[[ (player, row, left, again): a round is over for somebody and `row` is what is written of it. `left` when they went
     in the middle of it, `again` when it had been written before, as they dropped out, and they came back. ]]
RoundBook.written = Signal.new()

local serviceTrove = Trove.new()

-- How often it is looked who is in the round, in seconds.
local LOOK_EVERY = 1

type Page = {
	-- In the round now, and nothing written for them yet.
	open: boolean,
	-- The Player that is, and StatsService's own row of theirs, which goes on counting.
	player: Player,
	row: { [string]: number }?,
	-- What the halves of a Versus match before this one came to, and how many there were.
	kills: number,
	revives: number,
	wave: number,
	halves: number,
	-- The `when` of the row they have for this round already, if they left and are back.
	written: number?,
}

-- Everybody who was in this round, by UserId. Kept after it, until the next one's first wave.
local pages: { [number]: Page } = {}
--[[ Which round it is, noted at its first wave: a match that ends between its halves is written down when the
     server is on to something else. ]]
local mode, map = "", ""
local difficulty: string? = nil
-- Whether its first wave has started, and whether the next first wave is another round's.
local begun = false
local fresh = true
-- A half of a Versus match is over, and another one is to follow.
local halfway = false

--[[ Rows for a profile that was not here yet when the round was over, by UserId: somebody back from a dropped
     connection whose old session was still being written. ]]
local owed: { [number]: { row: any, instead: number? } } = {}

-- ── who is in it ────────────────────────────────────────────────────────────

local function roundService(): any
	return Registry.find("RoundService")
end

-- How far it has gone, as the results say it: Campaign counts the waves that were fought.
local function waveNow(): number
	local round = roundService()
	if not round or not begun then
		return 0
	end
	local wave = if round:getMode() == MODES.Campaign then round:getCampaignWave() else round:getWaveIndex()
	return math.max(math.floor(tonumber(wave) or 0), 0)
end

--[[ A body at some point and no LEAVE MATCH since (StatsService.since), or a side in the Versus match, half of
     which has no body of its own. ]]
local function isIn(player: Player, stats: any, versus: any): boolean
	if player:GetAttribute(Attributes.Player.LeftMatch) == true then
		return false
	end
	return stats:since(player) ~= nil or (versus ~= nil and versus:getSide(player) ~= nil)
end

local function look()
	local round = roundService()
	local stats = Registry.find("StatsService")
	if not round or not stats then
		return
	end
	local versus = if round:getMode() == MODES.Versus then Registry.find("VersusService") else nil
	for _, player in Players:GetPlayers() do
		if not isIn(player, stats, versus) then
			continue
		end
		local page = pages[player.UserId]
		--[[ Roblox can have the Player somebody comes back as before it has taken the old one out. What they have
		     done is under the old one until then (StatsService.known). ]]
		if page and page.open and page.player ~= player and page.player.Parent then
			continue
		end
		if not page then
			page = {
				open = true,
				player = player,
				row = nil,
				kills = 0,
				revives = 0,
				wave = 0,
				halves = 0,
				written = nil,
			}
			pages[player.UserId] = page
		end
		page.open = true
		page.player = player
		page.row = stats:get(player)
	end
end

-- ── writing it down ─────────────────────────────────────────────────────────

--[[ Somebody's other Player on this server, if there is one: they are back, and Roblox has not taken the one they
     were before out yet. ]]
local function twinOf(player: Player): Player?
	for _, other in Players:GetPlayers() do
		if other ~= player and other.UserId == player.UserId then
			return other
		end
	end
	return nil
end

--[[ Closes somebody's page, and puts the round into their history. Nothing in here may wait: the profile of
     whoever is leaving is gone when this returns. ]]
local function settle(player: Player, page: Page, won: boolean, left: boolean)
	page.open = false
	if not begun and page.halves == 0 then
		return
	end
	local row = {
		mode = mode,
		map = map,
		difficulty = difficulty,
		wave = math.max(page.wave, waveNow()),
		won = won,
		kills = page.kills + statOf(page.row, "kills"),
		revives = page.revives + statOf(page.row, "revives"),
		when = os.time(),
	}
	RoundBook.written:fire(player, row, left, page.written ~= nil)
	local profiles = Registry.find("ProfileService")
	if not profiles then
		return
	end
	-- The profile is with the newest Player they are (ProfileService.latest).
	local twin = twinOf(player)
	local holder = if twin and not profiles:isReady(player) then twin else player
	if profiles:addHistory(holder, row, page.written) then
		page.written = row.when
	elseif holder.Parent and not profiles:isReady(holder) then
		owed[player.UserId] = { row = row, instead = page.written }
		page.written = row.when
	end
end

-- LEAVE MATCH, or out of the server, with the round still going: it is over for them, and not won.
local function onLeft(player: Player)
	local page = pages[player.UserId]
	local round = roundService()
	if not page or not page.open or not round or not (round:isRunning() or halfway) then
		return
	end
	-- Not when it is only the old Player of somebody who is back already.
	if not twinOf(player) then
		settle(player, page, false, true)
	end
end

--[[ The first wave of a round: from here on it counts. The second half of a match goes on on the same pages. By
     now VersusService has counted it, which it does as the round comes up. ]]
local function onWave()
	if not fresh then
		return
	end
	fresh = false
	local round = roundService()
	local versus = Registry.find("VersusService")
	if halfway and round:getMode() == MODES.Versus and versus and versus:getHalf() > 1 then
		begun = true
		halfway = false
		return
	end
	if halfway then
		-- The other half never came. Whoever was in the first and is still here has played that much.
		begun = false
		for _, page in pages do
			if page.open and page.halves > 0 and page.player.Parent then
				settle(page.player, page, false, true)
			end
		end
	end
	halfway = false
	table.clear(pages)
	mode = round:getMode()
	local maps = Registry.find("MapService")
	map = if maps then maps:getCurrentId() else ""
	difficulty = if HardnessConfig.Enabled and HardnessConfig.Modes[mode]
		then HardnessConfig.current().id
		else nil
	begun = true
	look()
end

-- Who has won it, by the same word as the payouts. A match nobody has won is one that was not won.
local function wonFor(player: Player, victory: boolean): boolean
	if player:GetAttribute(Attributes.Player.LeftMatch) == true then
		return false
	elseif mode == MODES.EveryMan then
		local rivals = Registry.find("EveryManService")
		return rivals ~= nil and rivals:wonLastRound(player) == true
	elseif mode == MODES.Versus then
		local versus = Registry.find("VersusService")
		return versus ~= nil and versus:wonLastMatch(player) == true
	end
	return victory
end

local function onRoundEnded(outcome: string)
	fresh = true
	if not begun then
		return
	end
	look()
	local versus = Registry.find("VersusService")
	if mode == MODES.Versus and versus and versus:isActive() and versus:getHalf() > 0 then
		-- Half time. (After the last half VersusService is at none.)
		local wave = waveNow()
		for _, page in pages do
			page.kills += statOf(page.row, "kills")
			page.revives += statOf(page.row, "revives")
			page.wave = math.max(page.wave, wave)
			page.halves += 1
			page.row = nil
		end
		halfway = true
		begun = false
		return
	end
	local victory = outcome == Enums.RoundState.Victory
	for _, player in Players:GetPlayers() do
		local page = pages[player.UserId]
		if page and page.open and page.player == player then
			settle(player, page, wonFor(player, victory), false)
		end
	end
	halfway = false
	begun = false
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function RoundBook:init() end

function RoundBook:start()
	local round = roundService()
	local profiles = Registry.find("ProfileService")
	if not round or not profiles then
		warn("[RoundBook] no RoundService or no ProfileService; no round will be remembered")
		return
	end
	serviceTrove:add(round.waveChanged:connect(onWave))
	serviceTrove:add(round.roundEnded:connect(onRoundEnded))
	-- An emptied server goes back to the lobby without a roundEnded. The next round is another one all the same.
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), function()
		if Workspace:GetAttribute(Attributes.Game.RoundState) == Enums.RoundState.Starting then
			fresh = true
			begun = false
		end
	end)

	serviceTrove:connect(LeaveMatch.left, onLeft)
	serviceTrove:add(profiles.leaving:connect(onLeft))
	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		if not twinOf(player) then
			owed[player.UserId] = nil
		end
	end)
	serviceTrove:add(profiles.loaded:connect(function(player: Player)
		local late = owed[player.UserId]
		if late then
			owed[player.UserId] = nil
			profiles:addHistory(player, late.row, late.instead)
		end
	end))

	serviceTrove:add(task.spawn(function()
		while true do
			task.wait(LOOK_EVERY)
			if round:isRunning() then
				look()
			end
		end
	end))
end

function RoundBook:destroy()
	table.clear(pages)
	table.clear(owed)
	serviceTrove:destroy()
end

Registry.register("RoundBook", RoundBook)

return RoundBook
