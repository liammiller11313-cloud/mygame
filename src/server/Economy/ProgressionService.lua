--!nonstrict
--[[
	ProgressionService — the second axis. Levels, Scrip, quests, the pass.

	EconomyService pays Dollars for what you did in the last seventeen minutes,
	and those Dollars buy the guns you carry into the next seventeen. That loop is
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

	Two facts are not in the snapshot: the wave reached, which is an attribute on
	Workspace, and whether the round was won, which is the outcome that fired us.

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

	── WHAT IS REFUSED, AND WHY ─────────────────────────────────────────────────
	  * A player who was not here for the round is not paid for it. Same rule as
	    EconomyService, same reason: without it the biggest single XP award in the
	    game goes to whoever walks in while the scoreboard is up.
	  * A pass claim names no tier. The track is sequential and a tier number
	    crossing a remote is a tier number somebody sets to 20.
	  * A degraded profile still earns, for the session, and still saves nothing.
	    That is ProfileService's rule and this file does not get an opinion on it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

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
     for the two most interesting quests in the pool. ]]
local WAVE_STAT = "wave"
local VICTORY_STAT = "victory"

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

local function currentWave(): number
	local value = Attributes.get(Workspace, GA.WaveIndex, 0)
	if typeof(value) ~= "number" or value ~= value then
		return 0
	end
	return math.max(math.floor(value), 0)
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
	local stored = profiles:getQuests(player)
	--[[ Read once, so the quest set, the streak and `day` below all describe the
	     same day even when this runs across midnight. ]]
	local day = today()

	local quests = {}
	for _, quest in ProgressionConfig.questsForDay(day) do
		table.insert(quests, { id = quest.id, progress = stored[quest.id] or 0 })
	end

	--[[ The streak the client draws, and whether the CLAIM button is live.
	     Derived here rather than stored, so the panel and the server can never
	     disagree about what day it is — the same rule the quest set follows.

	     `streak` is what the reward would BECOME if claimed, not what is banked:
	     a player on a six-day streak with today unclaimed is shown day seven and
	     the day-seven reward, because that is the one they are about to get. ]]
	local heldStreak, claimedDay = profiles:getLoginStreak(player)
	local pending, streak = ProgressionConfig.loginStateFor(day, claimedDay, heldStreak)
	local reward = ProgressionConfig.loginReward(streak)

	return {
		xp = xp,
		level = level,
		into = into,
		cost = cost,
		scrip = profiles:getScrip(player),
		passTier = profiles:getPassTier(player),
		degraded = profiles:isDegraded(player),
		quests = quests,
		--[[ The day `quests` belongs to. The client's pending XP counts a
		     finished order only while the server clock is still on this day:
		     onRoundEnded rolls the day BEFORE it pays, so across UTC midnight
		     the old day's orders are never paid, and drawing them as pending
		     would promise XP the award then leaves out. ]]
		day = day,
		login = {
			streak = streak,
			pending = pending,
			day = reward.day,
			dollars = reward.dollars,
			scrip = reward.scrip,
		},
		--[[
			The eight lifetime counters, for the service record and for the
			feats the client announces by comparing one sync's row with the
			last (ProgressionController.takeFeats).

			Cloned because getLifetime hands out the profile's own table, the
			one LeaderboardService folds every round into. A snapshot is a
			value; nothing that holds this payload should hold a live view of a
			table another service keeps writing.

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
		lifetime = table.clone(profiles:getLifetime(player)),
	}
end

local function sync(player: Player)
	if not player.Parent then
		return
	end
	local snapshot = snapshotFor(player)
	if snapshot then
		Remotes.Event.ProgressionSynced:FireClient(player, snapshot)
	end
end

--[[ Puts today's quest set in front of this profile, wiping yesterday's
     counters. Called on load and again at every round end, so a server that
     outlives a day boundary rolls over with the players still in it rather than
     counting a new day's kills against an old day's quests. ]]
local function rollDay(player: Player)
	local profiles = profileService()
	if not profiles or not profiles:isReady(player) then
		return
	end
	local _, storedDay = profiles:getQuests(player)
	if storedDay ~= today() then
		profiles:rollQuests(player, today())
	end
end

-- ── awarding ────────────────────────────────────────────────────────────────

--[[
	Turns one player's round into experience: everything the row earned, plus
	Victory when this player won. Extraction and Wally are added by awardRound,
	which is where those two are known.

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

--[[
	How much one quest moved this round.

	Every quest is expressed as a positive delta, including the two that are not
	really additive. "Reach wave 11" is a best-of rather than a sum — reaching
	wave 6 twice is not reaching wave 12 — so its delta is however far past the
	stored best this round got, which is zero on a worse round. That keeps a
	single `addQuestProgress` on the profile instead of two kinds of write.
]]
local function questDelta(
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
	return ProgressionConfig.statOf(row, quest.stat)
end

--[[
	The whole round, for one player, in one place.

	Order matters and is not arbitrary. XP is awarded first so a quest reward
	cannot be the thing that crosses a level; the level-ups are paid in Scrip
	before quests are, so a claim button lighting up is attributable to something
	the player can point at. The client gets ONE ProgressionAwarded describing all
	of it, because three toasts racing each other over a results screen is worse
	than one that says what happened.
]]
local function awardRound(player: Player, row: any, waveReached: number, victory: boolean)
	local profiles = profileService()
	if not profiles or not profiles:isReady(player) then
		return
	end

	local xpEarned = xpForRound(row, waveReached, victory)
	--[[ Last Light. RoundService resolved who made it into the searchlight
	     before this round's roundEnded fired. ]]
	local extraction = Registry.find("ExtractionService")
	if
		victory
		and extraction
		and typeof(extraction.wasExtracted) == "function"
		and extraction:wasExtracted(player)
	then
		xpEarned += XP.Extraction or 0
	end
	--[[ Wally the Night-Light, for everybody, when he made it. Resolved by
	     RoundService before roundEnded fired, the same way. ]]
	local wally = Registry.find("WallyService")
	if victory and wally and typeof(wally.madeIt) == "function" and wally:madeIt() then
		xpEarned += XP.Wally or 0
	end
	--[[ Campaign's escape, for everybody who boarded the helicopter.
	     CampaignService froze who in its verdict inside endRound, before
	     this round's roundEnded fired, and keeps it until the next prep. ]]
	local campaign = Registry.find("CampaignService")
	if victory and campaign and typeof(campaign.hasEscaped) == "function" and campaign:hasEscaped(player) then
		xpEarned += XP.Escape or 0
	end
	local _, levels = profiles:addXp(player, xpEarned)

	local scripEarned = 0
	--[[ Every level crossed this round, wherever it came from. `levels` above is
	     only the ones the round's own XP paid for; a quest reward can cross one
	     too, and a card that said "+2,900 XP" with no level on it while the
	     number on the menu went up would read as the card being wrong. ]]
	local levelsTotal = levels
	if levels > 0 then
		local reached = profiles:getLevel(player)
		--[[ Paid per level CROSSED, not once for the round. A round that carries
		     somebody from 4 to 7 pays three levels and whichever milestones are
		     among them; paying once would quietly rob the best rounds. ]]
		for level = reached - levels + 1, reached do
			scripEarned += ProgressionConfig.scripForLevel(level)
		end
		if scripEarned > 0 then
			profiles:addScrip(player, scripEarned)
		end
	end

	local finished = {}
	local stored = profiles:getQuests(player)
	for _, quest in ProgressionConfig.questsForDay(today()) do
		local delta = questDelta(quest, row, stored[quest.id] or 0, waveReached, victory)
		if delta > 0 then
			local _, justFinished = profiles:addQuestProgress(player, quest.id, delta)
			if justFinished then
				table.insert(finished, quest.id)
				xpEarned += quest.xp
				scripEarned += quest.scrip
				--[[ A quest's XP can itself cross a level, and that level has to
				     be paid too — otherwise finishing a quest at 249/250 hands
				     out a level number with no Scrip behind it. ]]
				local _, bonusLevels = profiles:addXp(player, quest.xp)
				levelsTotal += bonusLevels
				if bonusLevels > 0 then
					local reached = profiles:getLevel(player)
					for level = reached - bonusLevels + 1, reached do
						scripEarned += ProgressionConfig.scripForLevel(level)
						profiles:addScrip(player, ProgressionConfig.scripForLevel(level))
					end
				end
				profiles:addScrip(player, quest.scrip)
			end
		end
	end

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

	for _, player in Players:GetPlayers() do
		--[[ Not here for the round, not paid for it. See the header. Nor
		     anybody who walked out of it (LEAVE MATCH), as EconomyService. ]]
		if not present[player] or player:GetAttribute(Attributes.Player.LeftMatch) == true then
			continue
		end
		--[[ Before awarding, not after: a round that ends after midnight must
		     count against the day it ends in, and the counters it is about to
		     write have to be the right day's counters. ]]
		rollDay(player)
		--[[ Spawned, one thread per player. awardRound ends in a flush, which is
		     an UpdateAsync round trip, and every profile write it makes happens
		     before that first yield. Awarded in a plain loop, the second to
		     fourth players waited behind the first one's DataStore call, and
		     one who closed the game on the scoreboard in those seconds was
		     released and saved WITHOUT the round: which player lost their XP,
		     quests and Scrip depended only on their place in GetPlayers. ]]
		task.spawn(awardRound, player, rows[player.Name], waveReached, wonFor(player, victory))
	end

	table.clear(present)
end

local function markPresent()
	for _, player in Players:GetPlayers() do
		present[player] = true
	end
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
	profiles:addDollars(player, reward.dollars)
	profiles:addScrip(player, reward.scrip)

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

function ProgressionService:init() end

function ProgressionService:start()
	local profiles = profileService()
	if profiles and profiles.loaded then
		--[[ The day is rolled the moment a profile lands rather than at the first
		     round end, so a player who opens the menu before playing sees today's
		     three quests at zero rather than yesterday's three part-finished. ]]
		serviceTrove:add(profiles.loaded:connect(function(player: Player)
			rollDay(player)
			sync(player)
		end))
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
			serviceTrove:add(round.waveChanged:connect(markPresent))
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
			end
		end
	end)

	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		present[player] = nil
	end)
end

function ProgressionService:destroy()
	table.clear(present)
	serviceTrove:destroy()
end

Registry.register("ProgressionService", ProgressionService)

return ProgressionService
