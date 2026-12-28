--!nonstrict
--[[
	SheetService: the mission sheets (Config/SheetConfig). Who has done what on which map, and what it pays.

	Every map has a sheet with eight stamps, each to be had once. ProfileService keeps them (`stamp`), SeasonService asks
	here once at the end of a round (`settleRound`) and pays the watts; the Scrip is paid here, because it is paid with or
	without a season.

	── WHEN A STAMP IS THERE ───────────────────────────────────────────────────
	Exactly when its sentence in SheetConfig is true: a player reads that sentence, and it is all they can hold this file
	to. The answers come from whoever has them already, so that a stamp, a badge and an order never say three things about
	one night:

	  Out     on the helicopter (CampaignService.hasEscaped)
	  Clean   the same, in a body since wave 1, never down, never dead: the rule of the order for it
	  Alone   the same, and nobody else in the round from its start to its end: the rule of the badge ALL ALONE
	  Wally   the same, with Wally in one piece (WallyService.madeIt)
	  Hard    the same, on a difficulty that pays for having lived through it (NightPay.of)
	  Held    a Classic round won
	  Room    alive as the loot room opened, however the round ended: the rule of the badge for it
	  Quiet   so far and so many kills, and no gun among them that is not a pistol or a blade

	Held, Wally and Hard are what a whole team has done, and ask that one was there for half of it at least
	(NightPay.stayed), or the last minute of somebody else's night would be worth three stamps. The others are somebody's
	own deed or a moment they were there for, and need no such rule.

	── WHAT WAS DONE BEFORE THERE WERE SHEETS ──────────────────────────────────
	Counts. The service record knows how often each map was escaped from, so ESCAPED is stamped as a profile comes in, and
	paid like any other. What the record cannot say has to be done once more.

	── WALLY'S DARE ────────────────────────────────────────────────────────────
	As a round begins one stamp is picked that somebody in it has not got yet, and stands in Attributes.Game.Dare until the
	lobby. Whoever is missing it hears of it once, from Wally, before the first wave: after the round's own opening lines,
	and never over the film. Not in somebody's very first round: they have a trigger to find first. Getting it that night
	pays a little more (SeasonConfig.Watts.Dare). It decides nothing else.

	── NOBODY CAN ASK FOR ONE ──────────────────────────────────────────────────
	No remote comes in here.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local HardnessConfig = require(Shared.Config.HardnessConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local RecordConfig = require(Shared.Config.RecordConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local SeasonConfig = require(Shared.Config.SeasonConfig)
local SheetConfig = require(Shared.Config.SheetConfig)
local Trove = require(Shared.Util.Trove)
local WallyConfig = require(Shared.Config.WallyConfig)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local NightPay = require(script.Parent.NightPay)

local GA = Attributes.Game
local PA = Attributes.Player
local MODES = GameModeConfig.Modes
local ROUND = Enums.RoundState
local STATE = Enums.SurvivorState

local QUIET = { Pistol = true, Melee = true }

--[[ What Wally says for each. His own words, because the sheet's are written to be read under a ring and his are heard
     once, with a hand on READY. %s is the difficulty of tonight. ]]
local DARES = {
	Out = "Tonight: get to the end and get out.",
	Clean = "Tonight: escape without going down once.",
	Alone = "Tonight: escape all by yourself.",
	Wally = "Tonight: take me with you, and in one piece.",
	Hard = "Tonight: escape on %s.",
	Held = "Tonight: hold out to the last wave.",
	Room = "Tonight: be there when the loot room opens.",
	Quiet = "Tonight: %d kills by wave %d, all of them with pistols and blades.",
}
-- Winning is what everybody is there for anyway. These two are asked for when nothing else is left.
local PLAIN = { Out = true, Held = true }

--[[ How long after the gate has gone up the dare is picked (Wally has been put down by then, and the loot room is known),
     and how long the round's own opening lines may keep him waiting, in seconds. ]]
local PICK_AFTER = 0.75
local SAY_WITHIN = 12
local SAY_SECONDS = 4.5
local LOOK_EVERY = 0.25

local SheetService = {}

local serviceTrove = Trove.new()

--[[ The round that is running, by UserId, so that somebody whose connection dropped is still one person. Kept after its
     end, because it is asked about then, and cleared as the next one begins. ]]
local night = {
	number = 0,
	seen = {} :: { [number]: boolean },
	-- Alive as the loot room opened.
	room = {} :: { [number]: boolean },
	-- In Studio, with nobody able to die or no horde at any wave of it.
	tested = false,
	-- Who has heard the dare.
	told = {} :: { [Player]: boolean },
}

--[[ One answer of another service, or nil when it is not there or has failed: a stamp is never worth a round. ]]
local function ask(name: string, method: string, ...: any): any
	local service = Registry.find(name)
	if not service or typeof(service[method]) ~= "function" then
		return nil
	end
	local ok, answer = pcall(service[method], service, ...)
	return if ok then answer else nil
end

local function modeNow(): string
	return Attributes.get(Workspace, GA.Mode, GameModeConfig.DefaultMode)
end

local function mapNow(): string?
	local map = ask("MapService", "getCurrentId")
	return if SheetConfig.isMap(map) then map else nil
end

local function roundRunning(): boolean
	return ask("RoundService", "isRunning") == true
end

--[[ Whether this profile may be stamped now. One that is only lent for a test in Studio may not: it is thrown away with
     all that was done on it. ]]
local function mayStamp(player: Player): boolean
	return SheetConfig.Enabled
		and player.Parent ~= nil
		and ask("ProfileService", "isReady", player) == true
		and ask("ProfileService", "isLent", player) ~= true
end

local function sheetOf(player: Player, map: string): { [string]: boolean }
	local sheets = ask("ProfileService", "getSheets", player)
	local sheet = if typeof(sheets) == "table" then sheets[map] else nil
	return if typeof(sheet) == "table" then sheet else {}
end

local function isFull(player: Player, map: string): boolean
	local sheet = sheetOf(player, map)
	for _, stamp in SheetConfig.Stamps do
		if not sheet[stamp.id] then
			return false
		end
	end
	return true
end

--[[ Writes one down and pays its Scrip, and the full sheet's with the last of them. True when it is new, which it is
     once: that is what makes everything here be paid once. ]]
local function ink(player: Player, map: string, id: string): boolean
	if ask("ProfileService", "stamp", player, map, id) ~= true then
		return false
	end
	local scrip = SheetConfig.Scrip + if isFull(player, map) then SheetConfig.Full else 0
	ask("ProfileService", "addScrip", player, scrip)
	return true
end

-- ── what a round has come to ────────────────────────────────────────────────

local function isTested(): boolean
	local switches = Registry.find("TestSwitches")
	return RunService:IsStudio() and switches ~= nil and (switches.isGod() or switches.isCalm())
end

-- Never down and never dead, from the first wave on. ProgressionService asks the same for the order CLEAN ESCAPE.
local function wasClean(player: Player, row: any): boolean
	return ask("StatsService", "since", player) == 1
		and ProgressionConfig.statOf(row, "downs") == 0
		and ProgressionConfig.statOf(row, "deaths") == 0
end

local function wasQuiet(player: Player, wave: number): boolean
	if wave < SheetConfig.Quiet.Wave then
		return false
	end
	local kills = 0
	for weaponId, count in ask("StatsService", "weaponKills", player) or {} do
		local weapon = WeaponConfig.get(weaponId)
		if not weapon or not QUIET[weapon.class] then
			return false
		end
		kills += count
	end
	return kills >= SheetConfig.Quiet.Kills
end

-- Every stamp whose sentence this round has made true for them, had already or not.
local function earned(
	player: Player,
	row: any,
	mode: string,
	wave: number,
	victory: boolean
): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if mode == MODES.Campaign then
		if victory and ask("CampaignService", "hasEscaped", player) == true then
			local stayed = NightPay.stayed(player)
			local pay = NightPay.of(player, true)
			out.Out = true
			out.Clean = wasClean(player, row)
			out.Alone = SheetService:wasAlone(player)
			out.Wally = stayed and ask("WallyService", "madeIt") == true
			out.Hard = stayed and pay ~= nil and pay.scrip > 0
		end
	elseif mode == MODES.Classic then
		out.Held = victory and NightPay.stayed(player)
		out.Room = night.room[player.UserId] == true
		out.Quiet = wasQuiet(player, wave)
	end
	return out
end

--[[
	A round is over: writes down every stamp it has earned this player for the first time and pays their Scrip.

	SeasonService asks this once for everybody a round pays, with StatsService's row, the wave it got to and whether they
	have won it. DOES NOT YIELD: it runs before the flush that writes the round (ProgressionService.awardRound).
]]
function SheetService:settleRound(player: Player, row: any, wave: number, victory: boolean): any
	local result = { stamps = {} :: { string }, dare = false }
	local mode, map = modeNow(), mapNow()
	if not map or not mayStamp(player) or night.tested or isTested() then
		return result
	end
	local has = sheetOf(player, map)
	local done = earned(player, row, mode, tonumber(wave) or 0, victory == true)
	local dare = Workspace:GetAttribute(GA.Dare)
	-- In the order of the sheet, which is the order the card says them in.
	for _, stamp in SheetConfig.Stamps do
		if done[stamp.id] and not has[stamp.id] and ink(player, map, stamp.id) then
			table.insert(result.stamps, stamp.id)
			if dare == map .. ":" .. stamp.id then
				result.dare = true
			end
		end
	end
	return result
end

-- Whether nobody but them has been in this round, from its start to now.
function SheetService:wasAlone(player: Player): boolean
	for userId in night.seen do
		if userId ~= player.UserId then
			return false
		end
	end
	return night.seen[player.UserId] == true
end

-- ── what was done before ────────────────────────────────────────────────────

--[[ A profile is here. Before ProgressionService sends it out (its place in MODULES), so that the first thing a page
     hears has these in it. The watts a moment later: SeasonService has to see first which season this profile is in. ]]
local function onLoaded(player: Player)
	if typeof(player) ~= "Instance" or not mayStamp(player) then
		return
	end
	local record = ask("ProfileService", "getRecord", player) or {}
	local new = 0
	for _, map in SheetConfig.Maps do
		local stat = RecordConfig.Campaigns[map]
		if
			stat
			and (tonumber(record[stat]) or 0) > 0
			and not sheetOf(player, map).Out
			and ink(player, map, "Out")
		then
			new += 1
		end
	end
	if new > 0 then
		task.defer(function()
			if player.Parent then
				ask("SeasonService", "grant", player, new * SeasonConfig.Watts.Stamp)
			end
		end)
	end
end

-- ── the dare ────────────────────────────────────────────────────────────────

-- Everybody who has a body in the round, and a profile that can be asked.
local function whoPlays(): { Player }
	local out = {}
	for _, player in ask("SurvivorService", "getAliveSurvivors") or {} do
		if mayStamp(player) then
			table.insert(out, player)
		end
	end
	return out
end

-- Whether it can be had tonight at all: a dare nobody can win is a bad joke.
local function canBeHad(id: string, alone: boolean): boolean
	if id == "Alone" then
		return alone
	elseif id == "Hard" then
		return HardnessConfig.Enabled and HardnessConfig.current().scrip > 0
	elseif id == "Wally" then
		return WallyConfig.Enabled
	elseif id == "Room" then
		return Workspace:GetAttribute(GA.VaultPresent) == true
	end
	return true
end

--[[ The stamp most of them are missing, by chance among those that are missed as much, so that the same night on the same
     map is not the same dare. Nil when they have all there is. ]]
local function pickDare(map: string, mode: string): string?
	local players = whoPlays()
	local alone = #players == 1 and SheetService:wasAlone(players[1])
	local best: { string } = {}
	local most = 0
	for _, stamp in SheetConfig.Stamps do
		if stamp.mode ~= mode or not canBeHad(stamp.id, alone) then
			continue
		end
		local open = 0
		for _, player in players do
			if not sheetOf(player, map)[stamp.id] then
				-- Twenty for one of these: a plain one only wins when it is the only one left.
				open += if PLAIN[stamp.id] then 1 else 20
			end
		end
		if open > most then
			most = open
			best = { stamp.id }
		elseif open == most and open > 0 then
			table.insert(best, stamp.id)
		end
	end
	return if #best > 0 then best[math.random(#best)] else nil
end

local function wordsOf(id: string): string
	local words = DARES[id]
	if id == "Hard" then
		return string.format(words, HardnessConfig.current().name)
	elseif id == "Quiet" then
		return string.format(words, SheetConfig.Quiet.Kills, SheetConfig.Quiet.Wave)
	end
	return words
end

local function isNew(player: Player): boolean
	local record = ask("ProfileService", "getRecord", player)
	return typeof(record) == "table" and (tonumber(record.rounds) or 0) == 0
end

--[[ Said to whoever is missing it, once each. False while somebody has still to be told, who has the film before the round
     on their screen. ]]
local function tellThem(map: string, id: string): boolean
	local all = true
	for _, player in whoPlays() do
		if night.told[player] or sheetOf(player, map)[id] or isNew(player) then
			continue
		end
		if player:GetAttribute(PA.Intro) ~= nil then
			all = false
			continue
		end
		night.told[player] = true
		Remotes.Event.Subtitle:FireClient(player, {
			speaker = "Wally",
			text = wordsOf(id),
			duration = SAY_SECONDS,
		})
	end
	return all
end

--[[ The time before the first wave. Said when the round's own voice has done with its opening, or at the latest when the
     gate lets go: nobody is shooting at anything yet, and whoever presses READY at once should hear it as well. ]]
local function dareThem(mine: number)
	task.wait(PICK_AFTER)
	local mode, map = modeNow(), mapNow()
	if
		night.number ~= mine
		or not map
		or not roundRunning()
		or (mode ~= MODES.Campaign and mode ~= MODES.Classic)
	then
		return
	end
	local id = pickDare(map, mode)
	if not id then
		return
	end
	Workspace:SetAttribute(GA.Dare, map .. ":" .. id)
	local spoken = os.clock() + SAY_WITHIN
	while night.number == mine and roundRunning() and Attributes.get(Workspace, GA.WaveIndex, 0) == 0 do
		local quiet = (ask("RoundService", "captionLeft") or 0) <= 0.5
		local gate = Workspace:GetAttribute(GA.ReadyHold) == true
		if (quiet or not gate or os.clock() >= spoken) and tellThem(map, id) then
			return
		end
		task.wait(LOOK_EVERY)
	end
end

-- ── a round ─────────────────────────────────────────────────────────────────

-- Notes everybody who has a body in the round now.
local function look()
	if not roundRunning() then
		return
	end
	night.tested = night.tested or isTested()
	for _, player in Players:GetPlayers() do
		local state = ask("SurvivorService", "getState", player)
		if state ~= nil and state ~= STATE.Spectating and state ~= STATE.Dead then
			night.seen[player.UserId] = true
		end
	end
end

local function onRoundState()
	local state = Workspace:GetAttribute(GA.RoundState)
	if state == ROUND.Starting then
		night.number += 1
		table.clear(night.seen)
		table.clear(night.room)
		table.clear(night.told)
		night.tested = false
		Workspace:SetAttribute(GA.Dare, "")
		look()
		task.spawn(dareThem, night.number)
	elseif state == ROUND.Lobby then
		Workspace:SetAttribute(GA.Dare, "")
	end
end

--[[ The loot room is open. PuzzleService says so on Workspace, and shuts it with every round's end. ]]
local function onVault()
	if Workspace:GetAttribute(GA.VaultSolved) ~= true or modeNow() ~= MODES.Classic or not roundRunning() then
		return
	end
	for _, player in ask("SurvivorService", "getAliveSurvivors") or {} do
		night.room[player.UserId] = true
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function SheetService:init() end

function SheetService:start()
	local profiles = Registry.find("ProfileService")
	if not SheetConfig.Enabled or not profiles then
		return
	end
	if typeof(profiles.stamp) ~= "function" or typeof(profiles.getSheets) ~= "function" then
		warn("[SheetService] ProfileService keeps no sheets, so there are no stamps")
		return
	end
	Workspace:SetAttribute(GA.Dare, "")
	serviceTrove:add(profiles.loaded:connect(onLoaded))
	-- Whoever's profile was here before this was: the first player of a server in Studio.
	for _, player in Players:GetPlayers() do
		task.spawn(onLoaded, player)
	end

	local survivors = Registry.find("SurvivorService")
	if survivors and survivors.stateChanged then
		serviceTrove:add(survivors.stateChanged:connect(function(player, state)
			if state ~= STATE.Spectating and state ~= STATE.Dead and roundRunning() then
				night.seen[player.UserId] = true
			end
		end))
	end
	local round = Registry.find("RoundService")
	if round then
		serviceTrove:add(round.waveChanged:connect(look))
	end
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), onRoundState)
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.VaultSolved), onVault)
	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		night.told[player] = nil
	end)
end

function SheetService:destroy()
	serviceTrove:destroy()
	night.number += 1
	table.clear(night.seen)
	table.clear(night.room)
	table.clear(night.told)
end

Registry.register("SheetService", SheetService)

return SheetService
