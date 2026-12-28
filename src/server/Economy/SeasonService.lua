--!nonstrict
--[[
	SeasonService — THE LONG NIGHT on the server: what lights the lamps, and who may take what lies under them.

	What there is, what it takes and what a round is worth are Config/SeasonConfig, and all of the arithmetic is there.
	How far somebody is and what they have taken is in their profile, and ProfileService alone writes it and alone
	decides whether they may have it. This listens, finds out what a round was, and says why not in words.

	── A ROUND ─────────────────────────────────────────────────────────────────
	ProgressionService asks for it (payRound), once for everybody a round pays, after the orders of the day are settled
	and before the write. So the watts are in the same write as the XP, and a server that dies on the results screen
	has lost all of it or nothing. NOTHING IN payRound MAY YIELD, for the reason onRoundEnded gives there. The mission
	sheets are asked in there as well, by SheetService, with a season and without: a stamp pays Scrip in any case.

	Watts are for whoever did something (SeasonConfig.LeastKills), or a body left standing in a corner would light
	the street as fast as somebody who plays.

	── TWO THINGS ARE ASKED FOR ────────────────────────────────────────────────
	TakeGift and BuyGift carry the number of a lamp and nothing else. Whether it is lit, what lies there and what it
	costs never comes from a client. Every press has an answer, because a button waits for it.

	── WHEN THERE IS NO SEASON ─────────────────────────────────────────────────
	StartsAt is 0, or Enabled is off: nothing in here listens, no client is told of a season, and a round is paid as if
	this file were not there. When one is over, what was lit and not taken is given by itself: at the next load, or as
	soon as anybody still playing is looked at (ProfileService.settleSeason).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local SeasonConfig = require(Shared.Config.SeasonConfig)
local SheetConfig = require(Shared.Config.SheetConfig)
local Trove = require(Shared.Util.Trove)

local MODES = GameModeConfig.Modes
local statOf = ProgressionConfig.statOf

local SeasonService = {}

local serviceTrove = Trove.new()

-- The least time between two presses of one player, in seconds.
local PRESS_EVERY = 0.3
--[[ How long after the last gift the profile is written, as at the other counters: people take what lies under four
     lamps one after the other, and a write each would run into Roblox's limit for one key. The bit and the thing are in
     one write, so a server that dies in between has lost both or neither. Leaving the game writes in any case. ]]
local SAVE_AFTER = 5

--[[ Refusals, as the button says them. The one that carries a number is put together in `reasonFor`. ]]
local REASON = table.freeze({
	notready = "YOUR PROFILE IS STILL LOADING",
	over = "THE LONG NIGHT IS OVER",
	early = "IT HAS NOT BEGUN YET",
	dark = "LIGHT THIS LAMP FIRST",
	taken = "YOU HAVE THIS ALREADY",
	owned = "THIS IS YOURS ALREADY",
	degraded = "NOTHING CAN BE SAVED RIGHT NOW",
	fast = "ONE AT A TIME",
	failed = "THAT DID NOT WORK. NOTHING WAS PAID.",
}) :: { [string]: string }

type Desk = {
	-- When the last press, and the last refusal for being too quick, went out.
	pressedAt: number,
	toldAt: number,
	-- Which gift is waited after for the write.
	given: number,
}

local desks: { [Player]: Desk } = setmetatable({}, { __mode = "k" }) :: any

local function deskOf(player: Player): Desk
	local desk = desks[player]
	if not desk then
		desk = { pressedAt = -math.huge, toldAt = -math.huge, given = 0 }
		desks[player] = desk
	end
	return desk
end

local warned: { [string]: boolean } = {}
local function warnOnce(tag: string, message: string)
	if not warned[tag] then
		warned[tag] = true
		warn("[Season] " .. message)
	end
end

local function profileService(): any
	return Registry.find("ProfileService")
end

local function today(): number
	return math.floor(os.time() / ProgressionConfig.QuestPeriod)
end

-- ── what a round was ────────────────────────────────────────────────────────

--[[ When this round's first wave began, or 0 before there was one. RoundService's own clock reads 0 as soon as a round
     is over, which is when it would be asked. ]]
local startedAt = 0
--[[ Who has had a body on the infected side of this half. Nothing they do there is counted in StatsService's row, and
     this is how one who plays is told from one who only has the side. Looked at whenever a wave comes or goes. ]]
local hunted: { [number]: boolean } = {}

--[[ What the first half of a Versus match was for everybody in it. The match is two rounds to the server and one to
     whoever plays it, and is paid as one, when it is over. ]]
local halves: { [number]: { seconds: number, did: boolean } } = {}

local function lookForHunters()
	local versus = Registry.find("VersusService")
	if not versus or Workspace:GetAttribute(Attributes.Game.Mode) ~= MODES.Versus then
		return
	end
	for _, player in Players:GetPlayers() do
		if versus:getControlledModel(player) ~= nil then
			hunted[player.UserId] = true
		end
	end
end

local function onWave(index: number)
	if index <= 1 then
		startedAt = os.clock()
		table.clear(hunted)
		local versus = Registry.find("VersusService")
		if not versus or not versus:isActive() or versus:getHalf() < 2 then
			table.clear(halves)
		end
	end
	lookForHunters()
end

--[[ Whether this player did anything for the round. A bonus goal is not in it: everybody in the round is credited with
     that, whoever met it. Against other players there are few zombies and hardly anybody to help, so there what counts
     is having hit something, or having had a body among the infected. Whoever wins an EVERY MAN needs one hit for it:
     somebody does win when nobody has done anything. ]]
local function didSomething(player: Player, row: any, mode: string, won: boolean): boolean
	if
		statOf(row, "kills") >= SeasonConfig.LeastKills
		or statOf(row, "revives") > 0
		or statOf(row, "frees") > 0
		or statOf(row, "lights") > 0
		or statOf(row, "healed") > 0
	then
		return true
	elseif mode == MODES.EveryMan then
		return statOf(row, "hits") >= (if won then 1 else SeasonConfig.LeastKills)
	elseif mode == MODES.Versus then
		return hunted[player.UserId] == true or statOf(row, "hits") >= SeasonConfig.LeastKills
	end
	return false
end

--[[ How long this player has been at it, whether they did anything, and whether they won. Between the halves of a Versus
     match the first is written down and lasts no time yet, so it pays nothing for itself. ]]
local function howItWent(player: Player, row: any, mode: string, won: boolean): (number, boolean, boolean)
	local seconds = if startedAt > 0 then os.clock() - startedAt else 0
	local did = didSomething(player, row, mode, won)
	local versus = if mode == MODES.Versus then Registry.find("VersusService") else nil
	if not versus then
		return seconds, did, won
	end
	-- (After the last half VersusService is at none.)
	if versus:isActive() and versus:getHalf() > 0 then
		halves[player.UserId] = { seconds = seconds, did = did }
		return 0, did, false
	end
	local before = halves[player.UserId]
	halves[player.UserId] = nil
	if before then
		seconds += before.seconds
		did = did or before.did
	end
	return seconds, did, versus:wonLastMatch(player) == true
end

--[[ The stamps this round put on the sheets, already written down and paid in Scrip. A mistake in there costs a stamp
     and never the round, and neither does one that waits for something: it is asked in a thread of its own, and what
     is not here at once is not waited for, because the write comes next. ]]
local function askSheets(player: Player, row: any, wave: number, won: boolean): ({ string }, boolean)
	local sheets = if SheetConfig.Enabled then Registry.find("SheetService") else nil
	if not sheets or typeof(sheets.settleRound) ~= "function" then
		return {}, false
	end
	local said: any = nil
	local over = false
	task.spawn(function()
		local ok, result = pcall(sheets.settleRound, sheets, player, row, wave, won)
		over = true
		if ok then
			said = result
		else
			warnOnce("sheets", "SheetService:settleRound threw: " .. tostring(result))
		end
	end)
	if not over then
		warnOnce(
			"sheetsyield",
			"SheetService:settleRound waits for something, and nothing at a round's end may"
		)
	end
	if typeof(said) ~= "table" then
		return {}, false
	end
	return if typeof(said.stamps) == "table" then said.stamps else {}, said.dare == true
end

export type RoundFacts = {
	waves: number,
	won: boolean,
	winScale: number, -- what the difficulty makes of a win for this player (NightPay)
	orders: number, -- finished by this round, without the first win of the day, which has a line of its own on the card
	weekly: number,
}

--[[
	What a round lights for one player, and the stamps it put on their sheets, all of it written into the profile. Nil
	when it is neither. For ProgressionService, once a round.

	The answer goes to their screen as it is, as `season` in ProgressionAwarded: the watts, what there was before and what
	there is after, the lines it is made of, and the stamps. `scrip` is what those have paid, which is not in the
	round's own Scrip.
]]
function SeasonService:payRound(player: Player, row: any, facts: RoundFacts): any?
	local profiles = profileService()
	if not profiles or not profiles:isReady(player) then
		return nil
	end
	local scrip = profiles:getScrip(player)
	local stamps, dare = askSheets(player, row, facts.waves, facts.won)
	scrip = math.max(profiles:getScrip(player) - scrip, 0)

	local street = profiles:getSeason(player)
	local total, lines = 0, {}
	if SeasonService:isOn() then
		local mode = Workspace:GetAttribute(Attributes.Game.Mode) or GameModeConfig.DefaultMode
		local day = today()
		-- One ahead is a server whose clock runs a little fast, and has paid it: ProgressionService.stale.
		local first = street.day ~= day and street.day ~= day + 1
		local seconds, did, won = howItWent(player, row, mode, facts.won)
		total, lines = SeasonConfig.wattsFor({
			mode = mode,
			waves = facts.waves,
			won = won,
			winScale = facts.winScale,
			did = did,
			seconds = seconds,
			first = first,
			orders = facts.orders,
			weekly = facts.weekly,
			stamps = #stamps,
			dare = dare,
		})
		local before, after = profiles:addWatts(player, total, if first and did then day else nil)
		if after > before or #stamps > 0 then
			return {
				watts = after - before,
				before = before,
				after = after,
				lines = lines,
				stamps = stamps,
				dare = dare,
				scrip = scrip,
			}
		end
		return nil
	end
	if #stamps == 0 then
		return nil
	end
	return {
		watts = 0,
		before = street.watts,
		after = street.watts,
		lines = lines,
		stamps = stamps,
		dare = dare,
		scrip = scrip,
	}
end

--[[ Watts for something that is not a round: a stamp for what was done long ago. Says what there was before and what
     there is now, which is the same without a season. Their screen is told. ]]
function SeasonService:grant(player: Player, watts: number): (number, number)
	local profiles = profileService()
	if not profiles then
		return 0, 0
	end
	local before, after = profiles:addWatts(player, watts)
	if after > before then
		SeasonService:_show(player)
	end
	return before, after
end

function SeasonService:isOn(): boolean
	return SeasonConfig.isOn(os.time())
end

-- Where they are on the street now, to their own screens.
function SeasonService:_show(player: Player)
	local progression = Registry.find("ProgressionService")
	if progression then
		progression:sync(player)
	end
end

-- ── what lies under a lamp ──────────────────────────────────────────────────

local function answer(player: Player, lamp: number, more: boolean, ok: boolean, reason: string?, gift: any?)
	if player.Parent then
		Remotes.Event.GiftTaken:FireClient(
			player,
			{ lamp = lamp, more = more, ok = ok, reason = reason, gift = gift }
		)
	end
end

local function reasonFor(player: Player, profiles: any, lamp: number, why: string?): string
	local more = SeasonConfig.Lamps[lamp].more
	if why == "scrip" and more then
		local missing = math.max((more.price or 0) - profiles:getScrip(player), 1)
		return string.format("%d MORE %s", missing, ProgressionConfig.CurrencySymbol)
	end
	return REASON[why or ""] or REASON.failed
end

local function saveSoon(player: Player, desk: Desk)
	desk.given += 1
	local mine = desk.given
	task.delay(SAVE_AFTER, function()
		local profiles = profileService()
		if desk.given == mine and profiles then
			profiles:flush(player)
		end
	end)
end

--[[ One press, on the free thing of a lamp or on the one beside it. What is no lamp gets no answer: no button of ours
     has sent it. Nor does anything while the game has no season. ]]
local function onPress(player: Player, lamp: any, more: boolean)
	if typeof(lamp) ~= "number" or not SeasonConfig.Lamps[lamp] or SeasonConfig.StartsAt <= 0 then
		return
	elseif more and not SeasonConfig.Lamps[lamp].more then
		return
	end
	local desk = deskOf(player)
	local now = os.clock()
	if now - desk.pressedAt < PRESS_EVERY then
		--[[ Told all the same, because their button waits for an answer. Not every time, though, or somebody who
		     sends a thousand of these is sent a thousand back. ]]
		if now - desk.toldAt >= PRESS_EVERY * 0.5 then
			desk.toldAt = now
			answer(player, lamp, more, false, REASON.fast)
		end
		return
	end
	desk.pressedAt = now

	local profiles = profileService()
	if not profiles then
		answer(player, lamp, more, false, REASON.notready)
		return
	end
	local ok, why, gift
	if more then
		ok, why, gift = profiles:buyGift(player, lamp)
	else
		ok, why, gift = profiles:takeGift(player, lamp)
	end
	--[[ Refused or not, their screen is sent what is so now, before the answer: a page that thinks a lamp is lit that is
	     not, or that something is still to be had, would go on asking. ]]
	if profiles:isReady(player) then
		SeasonService:_show(player)
	end
	if not ok then
		answer(player, lamp, more, false, reasonFor(player, profiles, lamp, why))
		return
	end
	answer(player, lamp, more, true, nil, gift)
	saveSoon(player, desk)
end

-- ── trying it out ───────────────────────────────────────────────────────────

-- What SeasonConfig.StartsAt really says, while a season is only being tried out.
local realStart: number? = nil

--[[
	FL_DebugTest "Season:<watts>" and "Season:off", in Studio only (Round/TestSwitches). Gives everybody here so many
	watts, on profiles that are put aside for it, so that nothing of it is ever saved (ProfileService.lendSeason). With no
	season in the config one begins now, on this server, and the clients hear of it by ProgressionSynced.

	Says whether it was done, and what there is to say about it.
]]
function SeasonService:debug(argument: string?): (boolean, string)
	local profiles = profileService()
	if not RunService:IsStudio() or not profiles then
		return false, "THE LONG NIGHT is only tried out in Studio"
	elseif not SeasonConfig.Enabled then
		return false, "SeasonConfig.Enabled is off"
	end
	local word = string.lower(argument or "")
	local count = 0
	if word == "off" then
		if realStart then
			SeasonConfig.StartsAt = realStart
			realStart = nil
		end
		for _, player in Players:GetPlayers() do
			if profiles:lendSeason(player, false) then
				count += 1
			end
			SeasonService:_show(player)
		end
		return true, string.format("%d of the players here have back what they really had", count)
	end
	local watts = tonumber(word)
	if not watts or watts ~= watts or watts < 0 or watts > 99999 then
		return false, "Season takes a number of watts, or off"
	end
	if not SeasonService:isOn() then
		realStart = realStart or SeasonConfig.StartsAt
		SeasonConfig.StartsAt = os.time()
	end
	local lines = {}
	for _, player in Players:GetPlayers() do
		if profiles:isReady(player) then
			profiles:lendSeason(player, true)
			local _, after = profiles:addWatts(player, watts)
			SeasonService:_show(player)
			table.insert(
				lines,
				string.format("%s has %d watts and %d lamps", player.Name, after, SeasonConfig.litBy(after))
			)
		end
	end
	return true,
		(if #lines > 0 then table.concat(lines, ", ") else "nobody is here") .. ". Nothing of it is saved"
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

-- One line for whoever reads the Output: which day it is, and when it ends.
local function announce()
	local now, starts, ends = os.time(), SeasonConfig.StartsAt, SeasonConfig.endsAt()
	local day = 86400
	local function said(at: number): string
		return os.date("!%Y-%m-%d %H:%M", at) :: string
	end
	if now < starts then
		print(
			string.format("[Season] THE LONG NIGHT starts %s UTC, and ends %s UTC", said(starts), said(ends))
		)
	elseif now >= ends then
		print(string.format("[Season] THE LONG NIGHT is over since %s UTC", said(ends)))
	else
		print(
			string.format(
				"[Season] THE LONG NIGHT: day %d of %d, ends %s UTC",
				(now - starts) // day + 1,
				math.ceil((ends - starts) / day),
				said(ends)
			)
		)
	end
end

function SeasonService:init() end

function SeasonService:start()
	if not SeasonConfig.Enabled then
		return
	end
	serviceTrove:connect(Remotes.Event.TakeGift.OnServerEvent, function(player: Player, lamp: any)
		onPress(player, lamp, false)
	end)
	serviceTrove:connect(Remotes.Event.BuyGift.OnServerEvent, function(player: Player, lamp: any)
		onPress(player, lamp, true)
	end)

	local round = Registry.find("RoundService")
	if round then
		serviceTrove:add(round.waveChanged:connect(onWave))
		serviceTrove:add(round.phaseChanged:connect(lookForHunters))
	end
	if SeasonConfig.StartsAt > 0 then
		announce()
	end
end

function SeasonService:destroy()
	table.clear(desks)
	table.clear(hunted)
	table.clear(halves)
	serviceTrove:destroy()
end

Registry.register("SeasonService", SeasonService)

return SeasonService
