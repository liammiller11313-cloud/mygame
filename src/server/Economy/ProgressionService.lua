--!nonstrict
--[[
	ProgressionService — the second axis. Levels, Scrip, quests, the pass.

	EconomyService pays Dollars for what you did in the last fifteen minutes,
	and those Dollars buy the guns you carry into the next fifteen. That loop is
	closed and finite by design: a player who has bought the roster has finished
	it. This file owns the loop that is not.

	Experience never resets, never gets spent and cannot be bought. Levelling pays
	Scrip, Scrip buys the pass, and the pass pays a name and a colour. Nothing
	here touches damage, health, price or spawn rate — see ProgressionConfig for
	why that is a rule rather than a shortage of ideas.

	── WHERE THE NUMBERS COME FROM ──────────────────────────────────────────────
	StatsService's snapshot, and nothing else. It already counts kills, headshots,
	specials, bosses and revives for the scoreboard, and a second tally in here
	would be a second thing that can drift — the exact bug the Dollars column on
	the player list was written to avoid.

	A few facts are not in the snapshot: the wave reached, which is an attribute
	on Workspace, whether the round was won, which is the outcome that fired us,
	and who got out on the helicopter and how long that took, which is
	CampaignService's verdict.

	── QUESTS ARE COMMITTED AT ROUND END, NOT DURING IT ─────────────────────────
	The obvious build hangs quest counters off the same signals StatsService
	listens to, so a counter moves the instant something dies. That is a profile
	write on every kill — three hundred a round, four players — to a key whose
	whole design is that it is touched as rarely as possible.

	So the committed progress moves once, at the end, out of the same snapshot the
	XP comes from. The player still watches it move DURING the round: StatsUpdated
	already broadcasts that snapshot to every client, so the client adds its own
	live row to the stored number and draws the sum. No extra traffic, one write,
	and the two can never disagree because they are the same arithmetic on the
	same numbers — see ProgressionController.questView.

	── A ROUND BELONGS TO THE DAY IT WAS PLAYED UNDER ───────────────────────────
	Midnight UTC is the middle of the evening for half the world, and rounds run
	straight through it. The orders on a player's card are the ones that were up
	when the round began, so those are the ones it is counted for and paid from,
	and the day turns over for them afterwards. It used to turn over first: an
	order finished on screen was wiped before anything was paid for it, and the
	whole round went to three orders nobody had been shown. The week's orders go
	by the same rule. See rollOver.

	── WHAT IS REFUSED, AND WHY ─────────────────────────────────────────────────
	  * A player who was not here for the round is not paid for it. Same rule as
	    EconomyService, same reason: without it the biggest single XP award in the
	    game goes to whoever walks in while the scoreboard is up. Nor is one who
	    was here and never in it, reading the menu from the first wave to the last
	    (StatsService.tookPart). Somebody who joined late and played is paid the
	    whole of it.
	  * A pass claim names no tier. The track is sequential and a tier number
	    crossing a remote is a tier number somebody sets to 20.
	  * A degraded profile still earns, for the session, and still saves nothing.
	    That is ProfileService's rule and this file does not get an opinion on it.
	  * THE LONG NIGHT's watts and the mission sheets are SeasonService's. This file
	    tells it what was won and finished, at the one place where it is known and
	    before the write, and sends on what it answers.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local ClassicConfig = require(Shared.Config.ClassicConfig)
local EngineCompat = require(Shared.Util.EngineCompat)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local SeasonConfig = require(Shared.Config.SeasonConfig)
local SheetConfig = require(Shared.Config.SheetConfig)
local Trove = require(Shared.Util.Trove)

local NightPay = require(script.Parent.NightPay)

local GA = Attributes.Game
local XP = ProgressionConfig.Xp

--[[ How often one client may ask for a push, and how often it may try to buy a
     pass tier. A booting client asks once and a claim is one button press; both
     of these exist because nothing stops a crafted client asking every frame. ]]
local REQUEST_COOLDOWN = 1.0
local CLAIM_COOLDOWN = 0.35

--[[ Quests whose stat is not a field of StatsService's snapshot. Named here so
     the round-end walk can skip them in the loop that reads the snapshot and
     handle them explicitly, rather than reading nil and silently awarding zero
     for the most interesting quests in the pool. ]]
local WAVE_STAT = "wave"
local VICTORY_STAT = "victory"
local CLEAN_ESCAPE_STAT = "cleanEscape"
local PLAYED_STAT = "played"

--[[ Everybody in a private server got there by a party, its code or the owner's
     own link, so they are together whatever Roblox's friend list says. ]]
local IS_PRIVATE = game.PrivateServerId ~= ""

--[[ How many times one pair of players is asked about in a round. A request can
     fail, two people can become friends on the way to the first tower, and
     Roblox's answer has been wrong in live servers before, so "no" is asked
     again at the next wave. "Yes" never is. ]]
local FRIEND_ASKS = 3

--[[ An escape cannot take less time than the finale it ends in. A clock that
     says it did is a clock that never arrived, and a record set by it would
     stand for ever. ]]
local FINALE_SECONDS = 0
for _, wave in CampaignConfig.FinaleWaves do
	FINALE_SECONDS += wave.duration
end

local ProgressionService = {}

--[[ There is deliberately no `levelled` signal. Nothing on the server needs to
     know, the client is told over ProgressionAwarded, and audit.py is right that
     a signal fired into no listeners is weight rather than an extension point.
     Add one the day something actually connects to it. ]]

local serviceTrove = Trove.new()

--[[ Who was actually here. See EconomyService's `present`, which this mirrors
     deliberately rather than sharing: the two services pay different things and
     coupling their presence rules would mean a change to one silently changing
     who the other pays. ]]
local present: { [Player]: boolean } = {}

--[[ Which players here are friends with which, both ways round, and how often
     each pair has been asked about. See askFriends. ]]
local friends: { [Player]: { [Player]: boolean } } = {}
local asked: { [Player]: { [Player]: number } } = {}

-- The daily drop's dice.
local dropRandom = Random.new()

-- ── helpers ─────────────────────────────────────────────────────────────────

local function profileService()
	return Registry.find("ProfileService")
end

--[[ Today, as the integer every server in the world agrees on. Quests are
     derived from this rather than rolled, so a player who rejoins gets the same
     three they left — see ProgressionConfig.questsForDay. ]]
local function today(): number
	return math.floor(os.time() / ProgressionConfig.QuestPeriod)
end

-- And this week, the same way.
local function thisWeek(): number
	return ProgressionConfig.weekOf(os.time())
end

--[[ Whether counters held for one day (or week) are out of date now. One ahead is
     not: a server whose clock runs a few seconds fast has turned the page
     first, and turning it back here would wipe what the player has done since
     and put yesterday's orders up to be paid a second time. Further ahead than
     that is not a clock, it is a number nobody meant. ]]
local function stale(held: number, now: number): boolean
	return held ~= now and held ~= now + 1
end

--[[
	Puts today's orders and this week's in front of a profile whose own are out of
	date, wiping the old counters. Returns whether it had to.

	Called when a profile loads, as a round begins and once it has been paid for,
	so a server that outlives a day turns over with the players still in it. Never
	in the middle of a round for somebody playing it: see the header, and sync.
]]
local function rollOver(player: Player): boolean
	local profiles = profileService()
	if not profiles or not profiles:isReady(player) then
		return false
	end
	local rolled = false
	local _, day = profiles:getQuests(player)
	if stale(day, today()) then
		profiles:rollQuests(player, today())
		rolled = true
	end
	local _, week = profiles:getWeekly(player)
	if stale(week, thisWeek()) then
		profiles:rollWeek(player, thisWeek())
		rolled = true
	end
	-- And THE LONG NIGHT, when it is over: what is lit and was never taken is theirs now.
	if profiles:settleSeason(player) then
		rolled = true
	end
	return rolled
end

--[[ Whether this player is in a round that is still being played, so that its end
     will pay the orders they hold now. ]]
local function midRound(player: Player): boolean
	local round = Registry.find("RoundService")
	local stats = Registry.find("StatsService")
	if
		not round
		or typeof(round.isRunning) ~= "function"
		or not stats
		or typeof(stats.since) ~= "function"
	then
		return false
	end
	return round:isRunning()
		and stats:since(player) ~= nil
		and player:GetAttribute(Attributes.Player.LeftMatch) ~= true
end

local function currentWave(): number
	local value = Attributes.get(Workspace, GA.WaveIndex, 0)
	if typeof(value) ~= "number" or value ~= value then
		return 0
	end
	return math.max(math.floor(value), 0)
end

--[[ THE LONG NIGHT as a client gets it, or nil when there is none: then it draws nothing and says nothing. One that is
     over is still sent, because its street can be looked at: `endsAt` says that it is. ]]
local function seasonFor(profiles: any, player: Player): any?
	local now = os.time()
	if not SeasonConfig.isOn(now) and not (SeasonConfig.Enabled and SeasonConfig.isOver(now)) then
		return nil
	end
	local season = profiles:getSeason(player)
	return {
		id = season.id,
		watts = season.watts,
		taken = season.taken,
		bought = season.bought,
		endsAt = SeasonConfig.endsAt(),
	}
end

--[[ Everything one client needs to draw its own progression, and nothing anybody
     else needs. Level, Scrip and the two worn rewards are NOT in here — they are
     attributes, because every other player's scoreboard wants them too. ]]
local function snapshotFor(player: Player): any?
	local profiles = profileService()
	if not profiles or not profiles:isReady(player) then
		return nil
	end

	local xp = profiles:getXp(player)
	local level, into, cost = ProgressionConfig.resolve(xp)

	--[[ The sets the counters were counted for, which are the sets that will be
	     paid, rather than whatever today is. The two are the same except in a
	     round that has run past midnight. See the header. ]]
	local stored, questDay = profiles:getQuests(player)
	local quests = {}
	for _, quest in ProgressionConfig.questsForDay(questDay) do
		table.insert(quests, { id = quest.id, progress = stored[quest.id] or 0 })
	end
	local storedWeek, questWeek = profiles:getWeekly(player)
	local weekly = {}
	for _, quest in ProgressionConfig.questsForWeek(questWeek) do
		table.insert(weekly, { id = quest.id, progress = storedWeek[quest.id] or 0 })
	end

	--[[ The streak the client draws, and whether the CLAIM button is live.
	     Derived here rather than stored, so the panel and the server can never
	     disagree about what day it is — the same rule the quest set follows.

	     `streak` is what the reward would BECOME if claimed, not what is banked:
	     a player on a six-day streak with today unclaimed is shown day seven and
	     the day-seven reward, because that is the one they are about to get. ]]
	local heldStreak, claimedDay = profiles:getLoginStreak(player)
	local pending, streak = ProgressionConfig.loginStateFor(today(), claimedDay, heldStreak)
	local reward = ProgressionConfig.loginReward(streak)

	local favourite, favouriteKills = profiles:getFavourite(player)

	return {
		xp = xp,
		level = level,
		into = into,
		cost = cost,
		scrip = profiles:getScrip(player),
		passTier = profiles:getPassTier(player),
		degraded = profiles:isDegraded(player),
		quests = quests,
		weekly = weekly,
		-- The day `quests` belongs to, and the week `weekly` does.
		day = questDay,
		week = questWeek,
		login = {
			streak = streak,
			pending = pending,
			day = reward.day,
			dollars = reward.dollars,
			scrip = reward.scrip,
		},
		-- The gun with the most kills, for the record's own row. Nil until there is one.
		favourite = if favourite ~= "" then { id = favourite, kills = favouriteKills } else nil,
		--[[
			The service record: the lifetime counters, the personal bests and the
			kills by class of weapon, for the record's screen and for the feats
			and records the client announces by comparing one sync's row with
			the last (ProgressionController.takeFeats).

			A new table on every ask (ProfileService.getRecord), never the
			profile's own, which LeaderboardService folds every round into. A
			snapshot is a value; nothing that holds this payload should hold a
			live view of a table another service keeps writing.

			The sync awardRound sends after its flush already carries THIS
			round, and that is an ordering, not luck. RoundService fires
			roundEnded with Signal.fire, which starts each handler in its own
			thread, in connection order, without yielding in between, so
			LeaderboardService's handler (connected after this file's; see
			MODULES in init.server.lua) starts inside the same fire. awardRound
			yields at its flush, an UpdateAsync, for any profile it has just
			paid, and nothing can resume it until that fire has returned;
			LeaderboardService folds the round into lifetime before its first
			yield. A degraded profile neither yields here nor gets folded there,
			so the two still agree. A profile with nothing to write (a round
			that paid no XP, just after an autosave) does not yield, so its sync
			goes out before the fold and the feats ride the next sync instead:
			one sync late, never lost.
		]]
		lifetime = profiles:getRecord(player),
		season = seasonFor(profiles, player),
		sheets = if SheetConfig.Enabled then profiles:getSheets(player) else nil,
		--[[ In Studio, a season that is tried out before its day (SeasonService.debug) begins on the server's copy of
		     the config alone, and the client's own would say that there is none. ]]
		seasonStartsAt = if RunService:IsStudio() then SeasonConfig.StartsAt else nil,
	}
end

local function sync(player: Player)
	if not player.Parent then
		return
	end
	--[[ Whoever is not playing a round is shown today the moment they look, so a
	     player who sat in the menu through midnight finds today's orders and
	     today's claim. Whoever is keeps the orders their round will be paid for
	     until it is over. ]]
	if not midRound(player) then
		rollOver(player)
	end
	local snapshot = snapshotFor(player)
	if snapshot then
		Remotes.Event.ProgressionSynced:FireClient(player, snapshot)
	end
end

-- ── friends ─────────────────────────────────────────────────────────────────

local function note(from: { [Player]: { [Player]: any } }, a: Player, b: Player, value: any)
	local row = from[a]
	if not row then
		row = {}
		from[a] = row
	end
	row[b] = value
end

--[[
	Asks Roblox which of the players here are friends, a pair at a time.

	Asked at every wave rather than when a round is won, because the answer is a
	web call and nothing at a round's end may wait: every profile write an award
	makes has to happen before anything yields (see onRoundEnded). By the end the
	answers are simply here, or they are not and nobody is paid for them.

	`newcomer` is somebody who has just arrived in a running round, very often a
	friend whose connection dropped and who is a new Player now. There may be no
	wave left to ask at, so they are asked about as they come: they alone, or
	everybody else's three asks would be used up by people coming and going.
]]
local function askFriends(newcomer: Player?)
	if IS_PRIVATE then
		return
	end
	local here = Players:GetPlayers()
	for i, a in here do
		for j = i + 1, #here do
			local b = here[j]
			if newcomer and a ~= newcomer and b ~= newcomer then
				continue
			end
			local known = friends[a] and friends[a][b]
			local times = asked[a] and asked[a][b] or 0
			-- Studio's pretend players have ids below 1, and are nobody's friends.
			if known or times >= FRIEND_ASKS or a.UserId <= 0 or b.UserId <= 0 then
				continue
			end
			note(asked, a, b, times + 1)
			note(asked, b, a, times + 1)
			task.spawn(function()
				local ok, answer = pcall(function()
					return EngineCompat.method(a, "IsFriendsWithAsync", "IsFriendsWith")(a, b.UserId)
				end)
				if ok and answer == true and a.Parent and b.Parent then
					note(friends, a, b, true)
					note(friends, b, a, true)
				end
			end)
		end
	end
end

local function forgetFriends(player: Player)
	for _, from in { friends, asked } :: { any } do
		from[player] = nil
		for _, row in from do
			row[player] = nil
		end
	end
end

-- Whether anybody else in `team` is this player's friend.
local function withFriend(player: Player, team: { Player }): boolean
	for _, other in team do
		if
			other ~= player and (IS_PRIVATE or (friends[player] ~= nil and friends[player][other] == true))
		then
			return true
		end
	end
	return false
end

-- ── awarding ────────────────────────────────────────────────────────────────

--[[
	Turns one player's round into experience: everything the row earned, plus
	Victory when this player won. What is paid on top of a win (Extraction, Wally,
	Escape, Friend, Together) is added by awardRound, which is where those are known.

	The row's part is ProgressionConfig.fieldXp, the same function the client
	draws as pending XP while the round runs. That is the whole point of it
	living there: the number a player watched climb and the number this pays
	are one sum, so the award can only ever be the pending figure plus what the
	end added, never a different count of the same round.
]]
local function xpForRound(row: any, waveReached: number, victory: boolean): number
	local earned = ProgressionConfig.fieldXp(row, waveReached)
	if victory then
		earned += XP.Victory
	end
	return earned
end

--[[ Whether this player left on Campaign's helicopter. CampaignService froze who
     did inside endRound, before this round's roundEnded fired, and keeps it
     until the next prep. ]]
local function escaped(player: Player): boolean
	local campaign = Registry.find("CampaignService")
	return campaign ~= nil
		and typeof(campaign.hasEscaped) == "function"
		and campaign:hasEscaped(player) == true
end

-- Whether they have had a body since the round's first wave (StatsService.since).
local function thereFromTheStart(player: Player): boolean
	local stats = Registry.find("StatsService")
	return stats ~= nil and typeof(stats.since) == "function" and stats:since(player) == 1
end

--[[ Escaped, in a body since wave 1, never down and never dead. Joining for the
     finale is not finishing a campaign without going down. Hanging from a ledge
     and being pinned are not going down either. ]]
local function cleanEscape(player: Player, row: any): boolean
	return escaped(player)
		and thereFromTheStart(player)
		and ProgressionConfig.statOf(row, "downs") == 0
		and ProgressionConfig.statOf(row, "deaths") == 0
end

--[[
	How many seconds this player's escape took, or nil when it is not a time worth
	keeping: they were not there from the start, the mast was never powered or the
	finale never fought (Studio can end a round with a win), towers were set to
	light four times too fast, or the clock did not arrive with the verdict. A
	record is written once and read for ever, so nothing is written on a doubt.

	The number is the one the results poster prints as TIME SURVIVED.
]]
local function escapeSeconds(player: Player): number?
	local campaign = Registry.find("CampaignService")
	if CampaignConfig.Debug.QuickTest or not campaign or typeof(campaign.getVerdict) ~= "function" then
		return nil
	end
	local verdict = campaign:getVerdict()
	local seconds = if typeof(verdict) == "table" then verdict.seconds else nil
	if
		typeof(seconds) ~= "number"
		or seconds ~= seconds
		or seconds == math.huge
		or seconds < FINALE_SECONDS
		or verdict.powered ~= true
		or (tonumber(verdict.finaleWave) or 0) < #CampaignConfig.FinaleWaves
		or not escaped(player)
		or not thereFromTheStart(player)
	then
		return nil
	end
	return math.floor(seconds)
end

--[[
	How much one quest moved this round.

	Every quest is expressed as a positive delta, including the ones that are not
	really additive. "Reach wave 11" is a best-of rather than a sum — reaching
	wave 6 twice is not reaching wave 12 — so its delta is however far past the
	stored best this round got, which is zero on a worse round. That keeps a
	single `addQuestProgress` on the profile instead of two kinds of write.
]]
local function questDelta(
	player: Player,
	quest: ProgressionConfig.Quest,
	row: any,
	stored: number,
	waveReached: number,
	victory: boolean
): number
	if quest.stat == WAVE_STAT then
		return math.max(waveReached - stored, 0)
	end
	if quest.stat == VICTORY_STAT then
		return if victory then 1 else 0
	end
	if quest.stat == CLEAN_ESCAPE_STAT then
		return if cleanEscape(player, row) then 1 else 0
	end
	--[[ Whoever gets here took part and did not walk out (onRoundEnded, settleEarly). A round that
	     was over before its first wave is no match; EVERY MAN FOR THEMSELVES has none to reach. ]]
	if quest.stat == PLAYED_STAT then
		return if waveReached >= 1 or Rivals.isOn() then 1 else 0
	end
	return ProgressionConfig.statOf(row, quest.stat)
		+ ProgressionConfig.deltaAlone(quest, player:GetAttribute(Attributes.Player.AloneWave))
end

-- Whether every one of `orders` is finished in `counters`.
local function allDone(orders: { ProgressionConfig.Quest }, counters: { [string]: number }): boolean
	for _, quest in orders do
		if (counters[quest.id] or 0) < quest.target then
			return false
		end
	end
	return true
end

--[[
	The whole round, for one player, in one place.

	Order matters and is not arbitrary. XP is awarded first so a quest reward
	cannot be the thing that crosses a level; the level-ups are paid in Scrip
	before quests are, so a claim button lighting up is attributable to something
	the player can point at. The client gets ONE ProgressionAwarded describing all
	of it, because three toasts racing each other over a results screen is worse
	than one that says what happened.

	`friend` is whether they won it beside a friend, settled for the whole team by
	onRoundEnded before any of these runs. NOTHING IN HERE MAY YIELD BEFORE THE
	FLUSH: see onRoundEnded.
]]
local function awardRound(player: Player, row: any, waveReached: number, victory: boolean, friend: boolean)
	local profiles = profileService()
	if not profiles or not profiles:isReady(player) then
		return
	end

	--[[ Counters from before this round's own day belong to no round at all: a
	     profile that was not in memory when anything else would have turned them
	     over. The round is counted for today's instead. ]]
	local _, heldDay = profiles:getQuests(player)
	if heldDay < today() - 1 then
		rollOver(player)
	end

	--[[ What the card is told it was worth, all of it: every level crossed,
	     wherever it came from, because a card that said "+2,900 XP" with no level
	     on it while the number on the menu went up would read as the card being
	     wrong. ]]
	local xpEarned, scripEarned, levelsTotal = 0, 0, 0
	local function pay(xp: number, scrip: number)
		local _, levels = profiles:addXp(player, xp)
		xpEarned += xp
		levelsTotal += levels
		--[[ Paid per level CROSSED, not once for the round. A round that carries
		     somebody from 4 to 7 pays three levels and whichever milestones are
		     among them; paying once would quietly rob the best rounds. And paid
		     whatever crossed it: an order's own XP at 249/250 would otherwise
		     hand out a level number with no Scrip behind it. ]]
		local reached = profiles:getLevel(player)
		for level = reached - levels + 1, reached do
			scrip += ProgressionConfig.scripForLevel(level)
		end
		if scrip > 0 then
			scripEarned += scrip
			profiles:addScrip(player, scrip)
		end
	end

	local earned = xpForRound(row, waveReached, victory)
	--[[ Last Light. RoundService resolved who made it into the searchlight
	     before this round's roundEnded fired. ]]
	local extraction = Registry.find("ExtractionService")
	if
		victory
		and extraction
		and typeof(extraction.wasExtracted) == "function"
		and extraction:wasExtracted(player)
	then
		earned += XP.Extraction or 0
	end
	--[[ Wally the Night-Light, for everybody, when he made it. Resolved by
	     RoundService before roundEnded fired, the same way. ]]
	local wallyService = Registry.find("WallyService")
	local wally = victory
		and wallyService
		and typeof(wallyService.madeIt) == "function"
		and wallyService:madeIt() == true
	if wally then
		earned += XP.Wally
	end
	-- Campaign's escape, for everybody who boarded the helicopter.
	if victory and escaped(player) then
		earned += XP.Escape or 0
	end
	--[[ The extras with a name of their own on the card. Everything in this list
	     is already in the XP beside it. ]]
	local bonuses = {}
	-- NOBODY LEFT BEHIND, for everybody in a Campaign team that got out with nobody dead.
	local campaign = if victory then Registry.find("CampaignService") else nil
	if campaign and typeof(campaign.leftNobodyBehind) == "function" and campaign:leftNobodyBehind() then
		earned += XP.Together
		table.insert(bonuses, { id = "together", xp = XP.Together })
	end
	if friend then
		earned += XP.Friend
		table.insert(bonuses, { id = "friend", xp = XP.Friend })
	end
	if wally then
		table.insert(bonuses, { id = "wally", xp = XP.Wally })
	end
	--[[ And how hard it was. The Scrip goes in with the round's own, and not through a level: it is paid for living
	     through HARD or DEVIL and for nothing else. ]]
	local night = NightPay.of(player, victory)
	local extra = if victory then NightPay.extra(night, XP.Victory) else 0
	pay(earned + extra, if night then night.scrip else 0)

	--[[ The orders of the day and the week this round was played under. The sets
	     are read off the profile, not off the clock: see the header. ]]
	local function settle(
		orders: { ProgressionConfig.Quest },
		counters: { [string]: number },
		advance: (any, Player, string, number) -> (number, boolean)
	): { string }
		local finished = {}
		for _, quest in orders do
			local delta = questDelta(player, quest, row, counters[quest.id] or 0, waveReached, victory)
			if delta > 0 then
				local _, justFinished = advance(profiles, player, quest.id, delta)
				if justFinished then
					table.insert(finished, quest.id)
					pay(quest.xp, quest.scrip)
				end
			end
		end
		return finished
	end

	local daily, day = profiles:getQuests(player)
	local finished = settle(ProgressionConfig.questsForDay(day), daily, profiles.addQuestProgress)
	--[[ The first match and the first win of the day are orders everywhere but on the
	     card, where they are named rather than counted: "2 ORDERS COMPLETE" would hide
	     them. The win is put in last, and so comes first. ]]
	for _, named in { ProgressionConfig.FirstMatch, ProgressionConfig.FirstWin } do
		local at = table.find(finished, named.id)
		if at then
			table.remove(finished, at)
			table.insert(bonuses, 1, { id = named.id, xp = named.xp })
		end
	end

	local weekly, week = profiles:getWeekly(player)
	local weekOrders = ProgressionConfig.questsForWeek(week)
	local finishedWeekly = settle(weekOrders, weekly, profiles.addWeeklyProgress)

	--[[ What the service record keeps of it, beside the totals LeaderboardService
	     folds in. Not on a profile that could not be read, whose record is a
	     blank one: LeaderboardService leaves those out for the same reason. ]]
	if not profiles:isDegraded(player) then
		local kept: { [string]: number } = {}
		--[[ A week counts when the last of its three orders is finished, which can
		     happen once: a finished order never moves again. ]]
		if #finishedWeekly > 0 and allDone(weekOrders, (profiles:getWeekly(player))) then
			kept.weeklies = 1
		end
		--[[ EVERY MAN FOR THEMSELVES leaves its own two counts and nothing else: the boards and
		     the bests are about surviving together. LeaderboardService never hears of it, so
		     they are kept here, where whoever ran out of lives early comes by as well.

		     Versus sets no bests: half of it is played as the infected, and the
		     other half against people. The best round is the number on this very
		     card, orders and all, so the card and the record always agree. ]]
		local mode = Attributes.get(Workspace, GA.Mode, GameModeConfig.DefaultMode)
		if Rivals.isOn() then
			kept.rivalRounds = 1
			kept.rivalWins = if victory then 1 else 0
		elseif mode ~= GameModeConfig.Modes.Versus then
			local book = Registry.find("StatsService")
			if book and typeof(book.stayOf) == "function" then
				kept.wavesSurvived, kept.longestRound = book:stayOf(player, victory)
			end
			local round = Registry.find("RoundService")
			if mode == GameModeConfig.Modes.Campaign and round then
				kept.bestCampaignWave = round:getCampaignWave()
			end
			kept.bestRevives = ProgressionConfig.statOf(row, "revives")
			kept.bestRound = xpEarned
			kept.fastestEscape = escapeSeconds(player)
			if ClassicConfig.Enabled and ClassicConfig.Runs.Enabled then
				kept.bestRun = ProgressionConfig.statOf(row, "bestRun")
				kept.bestKills = ProgressionConfig.statOf(row, "kills")
			end
		end
		profiles:recordLifetime(player, kept)
	end

	--[[ What it lit on THE STREET, and the stamps it put on the sheets. After the orders, which light something as well,
	     and before the flush like everything else. A mistake in there costs the watts, and not the round. ]]
	local lit: any = nil
	local street = Registry.find("SeasonService")
	if street then
		local ok, answer = pcall(street.payRound, street, player, row, {
			waves = waveReached,
			won = victory,
			winScale = if night then night.win else 1,
			orders = #finished,
			weekly = #finishedWeekly,
		})
		if ok then
			lit = answer
		else
			warn(string.format("[ProgressionService] no watts for %s: %s", player.Name, tostring(answer)))
		end
	end

	--[[ Paid for: now midnight may take the old orders away. Before the flush, so
	     the new day is in the same write. ]]
	rollOver(player)

	--[[ Written now rather than at the next autosave. This is the largest single
	     thing this file ever gives anybody, and a server that dies during the
	     results screen must not take a whole round of it with it. ]]
	profiles:flush(player)

	local stats = Registry.find("StatsService")
	if stats and typeof(stats.refresh) == "function" then
		--[[ The player list's Level column is live off the attribute, so nothing
		     would redraw it until somebody's next kill — which is next round. ]]
		pcall(stats.refresh, stats, player)
	end

	sync(player)
	if player.Parent then
		Remotes.Event.ProgressionAwarded:FireClient(player, {
			kind = "Round",
			xp = xpEarned,
			scrip = scripEarned,
			levels = levelsTotal,
			level = profiles:getLevel(player),
			quests = finished,
			weekly = finishedWeekly,
			bonuses = bonuses,
			night = if night then { hardness = night.hardness, extra = extra, scrip = night.scrip } else nil,
			season = lit,
		})
	end
end

--[[
	Whether THIS player won, which in Versus is not what the outcome says.

	`outcome` describes the survivor half. Without this the infected half is paid
	the Victory award — the single largest number in the XP table — for having
	lost, and a player learns that the fastest way to level is to be on the team
	that gives up. VersusService captures the real answer before it swaps roles
	at half time; nil means it has no opinion, which is every Classic round.
]]
local function wonFor(player: Player, victory: boolean): boolean
	-- One wins and everybody else has lost; nobody, when it was over too soon to count.
	if Rivals.isOn() then
		local rivals = Registry.find("EveryManService")
		return rivals ~= nil and rivals:wonLastRound(player) == true
	end
	local versus = Registry.find("VersusService")
	if not versus or typeof(versus.wonLastRound) ~= "function" then
		return victory
	end
	local ok, won = pcall(versus.wonLastRound, versus, player)
	if ok and typeof(won) == "boolean" then
		return won
	end
	return victory
end

local function onRoundEnded(outcome: string)
	local victory = outcome == Enums.RoundState.Victory
	local waveReached = currentWave()

	local rows = {}
	local stats = Registry.find("StatsService")
	if stats then
		local ok, snapshot = pcall(function()
			return stats:snapshot()
		end)
		if ok and typeof(snapshot) == "table" then
			rows = snapshot
		end
	end

	local paid: { Player } = {}
	for _, player in Players:GetPlayers() do
		--[[ Not here for the round, not paid for it. See the header. Nor
		     anybody who walked out of it (LEAVE MATCH), as EconomyService, nor
		     anybody who was only ever in the menu while it was played. ]]
		if
			present[player]
			and player:GetAttribute(Attributes.Player.LeftMatch) ~= true
			and (not stats or typeof(stats.tookPart) ~= "function" or stats:tookPart(player))
		then
			table.insert(paid, player)
		end
	end

	--[[ Who won it beside a friend, settled for everybody before anybody is paid.
	     Both of them have to have had a body in it, alive or dead at the end, so
	     a friend's second account left in the menu is nobody's company. Not in
	     Versus, where the friend may well be the one who lost, nor in EVERY MAN FOR
	     THEMSELVES, where they did. ]]
	local together: { Player } = {}
	if
		victory
		and Attributes.get(Workspace, GA.Mode, GameModeConfig.DefaultMode) ~= GameModeConfig.Modes.Versus
		and not Rivals.isOn()
	then
		for _, player in paid do
			if not stats or typeof(stats.since) ~= "function" or stats:since(player) ~= nil then
				table.insert(together, player)
			end
		end
	end

	for _, player in paid do
		local friend = table.find(together, player) ~= nil and withFriend(player, together)
		--[[ Spawned, one thread per player. awardRound ends in a flush, which is
		     an UpdateAsync round trip, and every profile write it makes happens
		     before that first yield. Awarded in a plain loop, the second to
		     fourth players waited behind the first one's DataStore call, and
		     one who closed the game on the scoreboard in those seconds was
		     released and saved WITHOUT the round: which player lost their XP,
		     quests and Scrip depended only on their place in GetPlayers. ]]
		task.spawn(awardRound, player, rows[player.Name], waveReached, wonFor(player, victory), friend)
	end

	table.clear(present)
end

local function markPresent()
	for _, player in Players:GetPlayers() do
		present[player] = true
	end
end

--[[ Every wave edge. The first one is where a round begins, so that is where the
     day turns over for everybody about to play it: the orders on their cards
     from here to the end are the ones it will be paid from. ]]
local function onWave(index: number)
	markPresent()
	if index <= 1 then
		table.clear(asked)
		for _, player in Players:GetPlayers() do
			if rollOver(player) then
				sync(player)
			end
		end
	end
	askFriends()
end

-- ── the pass ────────────────────────────────────────────────────────────────

local function onClaim(player: Player)
	local profiles = profileService()
	if not profiles or not profiles:isReady(player) then
		return
	end

	local ok, reason = profiles:claimNextPassTier(player)
	if ok then
		--[[ Flushed for the same reason a round award is: this spent something
		     the player earned over days, and losing the tier while keeping the
		     spend is the one outcome there is no way to apologise for. ]]
		profiles:flush(player)
	end

	sync(player)
	if player.Parent then
		Remotes.Event.ProgressionAwarded:FireClient(player, {
			kind = "Pass",
			ok = ok,
			reason = reason,
			tier = profiles:getPassTier(player),
		})
	end
end

--[[
	Pays today's login-streak reward, or says nothing happened.

	Nothing here decides whether a claim is DUE — ProfileService:claimLogin does,
	in one call with no yield in it, and returns nil when there was nothing owed.
	Two requests in the same frame therefore pay once, which is the only race this
	feature has and the reason the decision is not made in this file.

	Paid in Dollars and Scrip and NOT in XP, deliberately. XP is the axis that
	says how much of this game you have played; a streak says how many days you
	opened it, and those are not the same claim. A level bought by logging in is
	a level that stops meaning anything to everyone who earned theirs.

	The day's drop comes with it (ProgressionConfig.DailyDrop): one more small
	thing, by chance, rolled here once the claim has been accepted. The day is
	already written by then and goes to the store in the same save as the money,
	so leaving, rejoining or pressing twice never rolls a second time.
]]
local function onClaimLogin(player: Player)
	local profiles = profileService()
	if not profiles or not profiles:isReady(player) then
		return
	end

	local streak = profiles:claimLogin(player, today())
	if not streak then
		--[[ Already claimed today, or a clock that went backwards. Re-synced
		     anyway: a client that thought a claim was live and was wrong needs
		     the truth back, or its button stays lit forever. ]]
		sync(player)
		return
	end

	local reward = ProgressionConfig.loginReward(streak)
	local drop = ProgressionConfig.rollDrop(dropRandom:NextNumber())
	profiles:addDollars(player, reward.dollars + drop.dollars)
	profiles:addScrip(player, reward.scrip + drop.scrip)

	--[[ Flushed for the same reason a round award is, and a sharper one: this
	     wrote a counter measured in DAYS of somebody's life. A server that dies
	     between the claim and the next periodic save would not merely lose the
	     money, it would lose the streak and start them at day one tomorrow. ]]
	profiles:flush(player)

	sync(player)
	if player.Parent then
		Remotes.Event.ProgressionAwarded:FireClient(player, {
			kind = "Login",
			streak = streak,
			day = reward.day,
			dollars = reward.dollars,
			scrip = reward.scrip,
			-- The very row that was paid, so what is shown and what arrived cannot differ.
			drop = { dollars = drop.dollars, scrip = drop.scrip },
		})
	end
end

local function onSetWorn(player: Player, kind: any, id: any)
	local profiles = profileService()
	if not profiles or not profiles:isReady(player) then
		return
	end
	if typeof(kind) ~= "string" or typeof(id) ~= "string" then
		return
	end
	--[[ Bounded before it reaches the profile. Every real id is a short lowercase
	     word from ProgressionConfig; anything longer is not a near miss, it is
	     somebody seeing how much they can make the server hold. ]]
	if #id > 32 then
		return
	end
	--[[ No flush. setWorn marks the profile dirty, so the autosave and the
	     release on leave both write it, and a callsign is not worth more than
	     that. Flushing here made every accepted toggle an UpdateAsync, and the
	     0.35 s throttle still allowed about 170 a minute per client, which is
	     more than a full server's whole DataStore write budget. One client
	     flipping a callsign on and off could make every other player's
	     purchases, round-end saves and lock heartbeats fail. ]]
	profiles:setWorn(player, kind, id)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

--[[ Out of lives in EVERY MAN FOR THEMSELVES, and off to find another match while this one runs: a
     lost round, awarded now. Its end skips them, as it does everybody who walked out. ]]
function ProgressionService:settleEarly(player: Player)
	if not Rivals.isOn() or not present[player] then
		return
	end
	present[player] = nil
	local stats = Registry.find("StatsService")
	local rows = if stats then stats:snapshot() else {}
	task.spawn(awardRound, player, rows[player.Name], currentWave(), false, false)
end

--[[ Everything of theirs, sent to them again: for whoever has changed something in it that no attribute carries. ]]
function ProgressionService:sync(player: Player)
	sync(player)
end

function ProgressionService:init() end

function ProgressionService:start()
	local profiles = profileService()
	if profiles and profiles.loaded then
		--[[ The day is rolled the moment a profile lands rather than at the first
		     round end, so a player who opens the menu before playing sees today's
		     three quests at zero rather than yesterday's three part-finished.
		     sync does the rolling, and not for somebody whose connection dropped
		     and who is back in a round that will still pay the old ones. ]]
		serviceTrove:add(profiles.loaded:connect(sync))
	else
		warn("[ProgressionService] no ProfileService; nothing will be awarded")
	end

	local round = Registry.find("RoundService")
	if round then
		if round.roundEnded then
			serviceTrove:add(round.roundEnded:connect(onRoundEnded))
		end
		--[[ Every wave edge, not just the first, so a mid-round joiner is picked
		     up by the next wave. Mirrors EconomyService exactly. ]]
		if round.waveChanged then
			serviceTrove:add(round.waveChanged:connect(onWave))
		end
	else
		warn("[ProgressionService] no RoundService; rounds will not award experience")
	end

	local lastRequestAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	serviceTrove:connect(Remotes.Event.RequestProgression.OnServerEvent, function(player: Player)
		local now = os.clock()
		if lastRequestAt[player] and now - lastRequestAt[player] < REQUEST_COOLDOWN then
			return
		end
		lastRequestAt[player] = now
		sync(player)
	end)

	local lastClaimAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	serviceTrove:connect(Remotes.Event.ClaimPassTier.OnServerEvent, function(player: Player)
		local now = os.clock()
		if lastClaimAt[player] and now - lastClaimAt[player] < CLAIM_COOLDOWN then
			return
		end
		lastClaimAt[player] = now
		onClaim(player)
	end)

	--[[
		Throttled like its two neighbours, and it needs it more than either.

		This was the one raw connection in the file, and every accepted packet
		costs a DataStore UpdateAsync: onSetWorn ends in setWorn -> markChanged ->
		flush, and setWorn reports a change every time the value actually moves.
		The career screen's reward rows toggle between an id and "", so nothing
		dedupes a player mashing one — and a crafted client need not even mash.

		The budget that runs out is not theirs. UpdateAsync is a per-server
		resource, so one player at packet rate exhausts it for EVERYBODY on that
		server: purchases, level-ups and pass claims all stop being written for
		the rest of the session, silently, while two replicated attributes churn
		to every client.

		0.35s, the same as a pass claim, because both are a button a person
		presses and neither is something a person presses three times a second.
	]]
	--[[ Same throttle as the pass claim, and it wants one for the same reason:
	     the accepted path ends in a DataStore flush, and UpdateAsync is a
	     per-SERVER budget rather than a per-player one. A rejected claim is
	     cheap — claimLogin returns nil without writing — but a client need not
	     send rejectable ones, and the first accepted claim of a day would be
	     followed by however many the throttle did not stop. ]]
	local lastLoginAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	serviceTrove:connect(Remotes.Event.ClaimDailyLogin.OnServerEvent, function(player: Player)
		local now = os.clock()
		if lastLoginAt[player] and now - lastLoginAt[player] < CLAIM_COOLDOWN then
			return
		end
		lastLoginAt[player] = now
		onClaimLogin(player)
	end)

	local lastWornAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	serviceTrove:connect(Remotes.Event.SetWornReward.OnServerEvent, function(player: Player, ...)
		local now = os.clock()
		if lastWornAt[player] and now - lastWornAt[player] < CLAIM_COOLDOWN then
			return
		end
		lastWornAt[player] = now
		onSetWorn(player, ...)
	end)

	serviceTrove:connect(Players.PlayerAdded, function(player: Player)
		local active = Registry.find("RoundService")
		if active and typeof(active.isRunning) == "function" then
			local ok, running = pcall(active.isRunning, active)
			if ok and running then
				present[player] = true
				askFriends(player)
			end
		end
	end)

	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		present[player] = nil
		forgetFriends(player)
	end)
end

function ProgressionService:destroy()
	table.clear(present)
	table.clear(friends)
	table.clear(asked)
	serviceTrove:destroy()
end

Registry.register("ProgressionService", ProgressionService)

return ProgressionService
