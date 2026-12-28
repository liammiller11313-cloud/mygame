--!nonstrict
--[[
	EconomyService — where Dollars come from, and the only place they are spent.

	Two halves of one job. Earning listens to signals the combat and round
	systems already fire and hands the result to ProfileService; spending answers
	the shop's one remote. Both sides are here because they are the same
	question — how much is a thing worth — and splitting them across two files is
	how a payout and a price end up disagreeing.

	Nothing in this file decides an AMOUNT. Every number comes out of
	EconomyConfig, which is where they can be tuned together and where a script
	checks that the pacing they produce is still the pacing that was intended.

	── THE CLIENT NEVER NAMES A PRICE ───────────────────────────────────────────
	A purchase request carries an item id and nothing else. The price, whether
	the thing is for sale at all, whether it is already owned, and whether the
	player can afford it are all answered here from the server's own copy of the
	catalogue. A client that sends a made-up id, a coming-soon id, or an id it
	already owns is refused with a reason rather than ignored — silence reads as
	a broken button, and the shop shows the reason.

	── WHY PAYING IS IMMEDIATE ──────────────────────────────────────────────────
	Kills pay the moment they happen rather than being banked to the end of the
	round. The balance is an attribute, so the client sees it move and can draw
	the "+$4" off the delta for free; and a player who dies on wave 6 keeps what
	they earned, which is the difference between a loss that felt worth playing
	and one that did not.

	── THE PER-ROUND CAP ────────────────────────────────────────────────────────
	Every payout is counted against EconomyConfig.MaxPerRound. Not distrust of
	the arithmetic — distrust of what feeds it. A Director fault that spawned ten
	thousand Commons would otherwise hand every player the entire roster in one
	round, and there is no way to take that back once it is in a DataStore.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local Trove = require(Shared.Util.Trove)

local NightPay = require(script.Parent.NightPay)

local GA = Attributes.Game

--[[ How often one client may attempt a purchase. See the handler: every refusal
     costs a FireClient, and this is what stops that being unbounded. ]]
local PURCHASE_COOLDOWN = 0.25
--[[ The pin is a preference that rides the autosave, never a flush, so the only
     thing this throttle protects is the corrective sync a refused pin sends. ]]
local GOAL_COOLDOWN = 0.35
-- And between two words that the way round the menu is done. It is said once.
local TOUR_COOLDOWN = 1
local GOAL_MAX_LENGTH = 32

local EconomyService = {}

--[[ (player: Player, itemId: string, price: number) — after a successful
     purchase. For anything that wants to react to an unlock: an announcement,
     a stat, a badge. ]]

local serviceTrove = Trove.new()

--[[
	What each player has been paid this round, and for what.

	Kept per round rather than per session so the cap means "one round" and so
	the end-of-round screen can say where the money came from. Cleared when a
	round starts, which is the wave-1 edge — see `resetRound`. By UserId, because
	somebody whose connection drops comes back into the same round as a new
	Player: the cap still holds for them, and the screen still tells the whole.
	`rescues` is how many rescues it has paid, `rescuedAt` when it last paid one for each
	friend, by theirs.
]]
type RoundTally = { kills: number, bonus: number, rescues: number, rescuedAt: { [number]: number } }
local tally: { [number]: RoundTally } = {}

--[[
	Who was actually here for the round.

	The round bonus is most of a round's money — $1,220 for a win — and paying it
	to everyone in the server at the moment it ends pays it to somebody who
	joined during the scoreboard. That is a farm: hop servers, land on a
	scoreboard, collect. So a player is only paid if they were present while the
	round was RUNNING, which is stamped on every wave change and on any join that
	happens during one.

	Deliberately generous inside that rule: somebody who joins at wave 6 is paid
	the full bonus, because splitting it by waves-attended would pay a player who
	fought the finale less than one who idled through the first four.

	Being in the server is not quite being in the round, though: see the last of
	the tests in onRoundEnded.
]]
local present: { [Player]: boolean } = {}

--[[ Reasons a purchase is refused, as strings the shop prints verbatim. Written
     for a player rather than for a log: "YOU ALREADY OWN THIS" is an answer,
     "ERR_DUPLICATE" is a shrug. ]]
local REFUSED = table.freeze({
	Unknown = "THAT IS NOT FOR SALE",
	Soon = "NOT AVAILABLE YET",
	Owned = "YOU ALREADY OWN THIS",
	Poor = "NOT ENOUGH DOLLARS",
	NotReady = "YOUR PROFILE IS STILL LOADING",
	Failed = "THE PURCHASE COULD NOT BE COMPLETED",
})

local function tallyFor(player: Player): RoundTally
	local existing = tally[player.UserId]
	if existing then
		return existing
	end
	local fresh: RoundTally = { kills = 0, bonus = 0, rescues = 0, rescuedAt = {} }
	tally[player.UserId] = fresh
	return fresh
end

local function earnedThisRound(entry: RoundTally): number
	return entry.kills + entry.bonus
end

--[[
	Pays a player, honouring the per-round cap.

	Returns what was ACTUALLY paid, which can be less than what was asked for and
	can be zero. Callers add the return value to their tally rather than what
	they requested, so the end-of-round breakdown adds up to the balance the
	player is looking at.
]]
local function pay(player: Player, amount: number, into: string): number
	if amount <= 0 then
		return 0
	end
	local profiles = Registry.find("ProfileService")
	if not profiles or not profiles:isReady(player) then
		return 0
	end

	local entry = tallyFor(player)
	local room = EconomyConfig.MaxPerRound - earnedThisRound(entry)
	local granted = math.min(math.floor(amount), math.max(room, 0))
	if granted <= 0 then
		return 0
	end

	entry[into] += granted
	profiles:addDollars(player, granted)
	return granted
end

-- ── earning ─────────────────────────────────────────────────────────────────

local function onInfectedDied(_model: Model, kind: string, ctx: any)
	local attacker = ctx and ctx.attacker
	if not attacker or typeof(attacker) ~= "Instance" or not attacker:IsA("Player") then
		return
	end
	--[[ Nor once the round is over. Its card is out by then with the sum of it, and XP and the history
	     have been counted: what still falls while the results are up was paid, and stood on no card. ]]
	local round = Registry.find("RoundService")
	if round and not round:isRunning() then
		return
	end
	--[[ A survivor killed by a teammate is not an infected and never reaches
	     here; this is the infected death signal. The region comes off the same
	     context that decided the headshot multiplier, so the money and the
	     hitmarker agree about what just happened. ]]
	local isHeadshot = ctx.region == Enums.HitRegion.Head
	-- And the slide off the same question the word SLIDE KILL is drawn from.
	local survivors = Registry.find("SurvivorService")
	local inSlide = survivors ~= nil and survivors:isSlideKill(ctx)
	local reward = EconomyConfig.rewardForKill(kind, isHeadshot, inSlide)
	local director = Registry.find("DirectorService")
	if director and director:isAlone() then
		reward *= EconomyConfig.AloneWorth
	end
	pay(attacker, reward, "kills")
end

--[[ Marks everybody currently in the server as having played this round.
     Called on every wave edge rather than only the first, so a mid-round joiner
     is picked up by the next wave. ]]
local function markPresent()
	for _, player in Players:GetPlayers() do
		present[player] = true
	end
end

--[[ What the round was worth to one player, paid and said. `won` is their own result (wonFor,
     below), `waves` what the round reached. `early` is settleEarly's: they are on their way out,
     and that they took part is known. ]]
local function settleOne(player: Player, won: boolean, waves: number, early: boolean?)
	local profiles = Registry.find("ProfileService")
	local stats = Registry.find("StatsService")
	--[[ Not here for the round, not paid for it. See `present`: without this
	     the biggest single payout in the game goes to anyone who arrives
	     while the scoreboard is up. ]]
	if not present[player] then
		return
	end
	--[[ Nor anybody who walked out (LEAVE MATCH) and sat the end out in the
	     menu: the flag outlives the round they left, so this also skips a
	     whole round watched from the menu. A wipe sets it for everybody, but
	     only once the scoreboard has had its seconds, after this. ]]
	if not early and player:GetAttribute(Attributes.Player.LeftMatch) == true then
		return
	end
	--[[ Nor anybody who was never in it: arrived while it ran, never picked
	     a mode, and read the menu to the end. That one has walked out of
	     nothing, so the flag above says nothing about them. Dead on wave
	     two, or in for the last minute, is still in it. ]]
	if not early and stats and typeof(stats.tookPart) == "function" and not stats:tookPart(player) then
		return
	end
	local rivals = if Rivals.isOn() then Registry.find("EveryManService") else nil
	-- The first wave empties the tally. Over before that, it still has the round before in it (onRoundEnded).
	if waves < 1 then
		tally[player.UserId] = nil
	end
	local entry = tallyFor(player)
	--[[ The first round they have ever finished. Whether it is one is what the lifetime record says, and
	     that counts this round only after this: LeaderboardService answers roundEnded as well, and is
	     further down MODULES (init.server.lua). Nothing on the way there waits, so the money and the
	     count go out in the same write. Not in EVERY MAN FOR THEMSELVES, which is not in that count,
	     and not on a profile that could not be read, which says 0 of everybody. A round that was over
	     before its first wave is on no record, and could be the first one again and again. ]]
	local first = 0
	if
		not rivals
		and waves >= 1
		and profiles
		and profiles:isReady(player)
		and not profiles:isDegraded(player)
		and (profiles:getLifetime(player).rounds or 0) == 0
	then
		first = EconomyConfig.FirstMatchPay
	end
	local total = if rivals
		then rivals:payFor(player) -- by place, and nothing for the stages: everybody who lives sees them
		else (if won then EconomyConfig.VictoryBonus else EconomyConfig.DefeatBonus)
			+ EconomyConfig.WaveBonus * waves
	--[[ NOBODY LEFT BEHIND: a Campaign team of two or more, all of it alive when the finale was
	     survived. For everybody, as the win is. ]]
	local campaign = if won then Registry.find("CampaignService") else nil
	if campaign and typeof(campaign.leftNobodyBehind) == "function" and campaign:leftNobodyBehind() then
		total += EconomyConfig.TeamBonus
	end
	--[[ And how hard it was: a won round's bonus is worth more on HARD and DEVIL and a little less on EASY.
	     `night` is on the card by itself, and its Scrip is ProgressionService's to pay. ]]
	local night = NightPay.of(player, won)
	local extra = if won then NightPay.extra(night, EconomyConfig.VictoryBonus) else 0
	total += extra + first
	local missing = total - pay(player, total, "bonus")
	if missing > 0 and extra > 0 then
		-- What the round's ceiling took is not said to have been paid.
		extra = math.max(extra - missing, 0)
	end
	first = math.max(first - missing, 0)

	Remotes.Event.RoundPayout:FireClient(player, {
		kills = entry.kills,
		bonus = entry.bonus,
		waves = waves,
		--[[ THIS player's result, not the round's. In Versus they differ for
		     half the server — see wonFor above. Nothing on the client reads
		     it yet; it is sent correct rather than sent wrong and waiting to
		     be discovered by whatever reads it first. ]]
		victory = won,
		total = earnedThisRound(entry),
		balance = if profiles then profiles:getDollars(player) else 0,
		night = if night then { hardness = night.hardness, extra = extra, scrip = night.scrip } else nil,
		first = if first > 0 then first else nil,
	})

	--[[ Written out now rather than at the next autosave. A player who
	     closes the game on the scoreboard has just finished a round, and it
	     is the one moment where losing a minute of progress would be
	     obvious and unforgivable. ]]
	if profiles then
		task.spawn(function()
			profiles:flush(player)
		end)
	end
end

--[[
	The round bonus, and the report.

	Paid to everyone who was here for it, including players who died on wave two:
	they held the line with everybody else, and paying only the survivors would
	make the last two minutes of a lost round worth more than the first forty of
	a good one. Players who were NOT here — who arrived while the scoreboard was
	already up — are skipped; see `present`.
]]
local function onRoundEnded(outcome: string)
	local victory = outcome == Enums.RoundState.Victory
	local waves = Attributes.get(Workspace, GA.WaveIndex, 0)
	waves = if typeof(waves) == "number" then math.max(math.floor(waves), 0) else 0

	--[[ Over before its first wave: that pays nothing, as it gives no XP (ProgressionService). What is in the
	     tally and in `present` is still the round before, whose money would be on this one's card a second time. ]]
	if waves < 1 and not Rivals.isOn() then
		return
	end

	--[[
		In Versus the outcome is only half the answer.

		`outcome` describes the SURVIVOR half. Paying every player against it hands
		the infected half the winning purse for having failed to stop anybody —
		and VictoryBonus is 5.5x DefeatBonus, so that is not a rounding error, it
		is the whole round's reward going to the losing team.

		VersusService records who actually won before it swaps the roles at half
		time; nil from it means "no opinion", which is every Classic round and any
		player who was not in the match. See VersusService.wonLastRound.
	]]
	local versus = Registry.find("VersusService")
	local wonFor = if versus and typeof(versus.wonLastRound) == "function"
		then function(player: Player): boolean
			local ok, won = pcall(versus.wonLastRound, versus, player)
			if ok and typeof(won) == "boolean" then
				return won
			end
			return victory
		end
		else function(_player: Player): boolean
			return victory
		end
	-- And everybody but one has lost in EVERY MAN FOR THEMSELVES.
	local rivals = if Rivals.isOn() then Registry.find("EveryManService") else nil
	if rivals then
		wonFor = function(player: Player): boolean
			return rivals:wonLastRound(player) == true
		end
	end

	for _, player in Players:GetPlayers() do
		settleOne(player, wonFor(player), waves)
	end
end

local function resetRound()
	table.clear(tally)
	table.clear(present)
end

-- ── spending ────────────────────────────────────────────────────────────────

local function refuse(player: Player, itemId: string, reason: string)
	Remotes.Event.PurchaseResult:FireClient(player, {
		itemId = itemId,
		ok = false,
		reason = reason,
	})
end

--[[
	The whole purchase path, server-side, from an id and nothing else.

	The order of the checks is the order a player would ask them in, so the
	message they get back is the most useful true thing: "not for sale" before
	"not yet", "you own it" before "you cannot afford it".
]]
local function onPurchase(player: Player, itemId: any)
	if typeof(itemId) ~= "string" then
		return
	end

	local profiles = Registry.find("ProfileService")
	if not profiles or not profiles:isReady(player) then
		refuse(player, itemId, REFUSED.NotReady)
		return
	end

	local entry = EconomyConfig.get(itemId)
	if not entry then
		refuse(player, itemId, REFUSED.Unknown)
		return
	end
	if entry.soon then
		refuse(player, itemId, REFUSED.Soon)
		return
	end
	if profiles:owns(player, itemId) then
		refuse(player, itemId, REFUSED.Owned)
		return
	end

	--[[ Priced from the server's own catalogue. The request carried an id and
	     nothing else, so there is no number here a client could have chosen. ]]
	local price = EconomyConfig.priceOf(itemId)
	if price == nil then
		refuse(player, itemId, REFUSED.Unknown)
		return
	end

	if not profiles:trySpend(player, price) then
		refuse(player, itemId, REFUSED.Poor)
		return
	end

	if not profiles:grant(player, itemId) then
		--[[ Spent but not granted. Only reachable if the profile vanished
		     between the two calls — a player leaving mid-purchase — but the
		     money is put back rather than left gone, because the alternative is
		     a player returning to a balance they cannot account for. ]]
		profiles:addDollars(player, price)
		refuse(player, itemId, REFUSED.Failed)
		return
	end

	Remotes.Event.PurchaseResult:FireClient(player, {
		itemId = itemId,
		ok = true,
		price = price,
	})

	--[[ Written immediately. An unlock is the single thing in this game a player
	     would be most upset to lose to a server crash, and it is rare enough
	     that a DataStore write per purchase costs nothing. ]]
	task.spawn(function()
		profiles:flush(player)
	end)
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ What this player has been paid this round, and for what. For the
     end-of-round screen and for anything debugging the cap. ]]
function EconomyService:getRoundTally(player: Player): { kills: number, bonus: number }
	local entry = tally[player.UserId]
	return { kills = entry and entry.kills or 0, bonus = entry and entry.bonus or 0 }
end

--[[
	A friend got up, brought back or let go, paid now: SurvivorService asks as it happens, and
	what it is told is what the rescuer's stamp says. EconomyConfig has the ceilings. 0 where
	it pays nothing, which is always in Versus, whose money is the round's, and in EVERY MAN
	FOR THEMSELVES, where there is nobody to rescue.
]]
function EconomyService:payRescue(rescuer: Player, rescued: Player): number
	if
		Rivals.isOn()
		or Attributes.get(Workspace, GA.Mode, GameModeConfig.DefaultMode) == GameModeConfig.Modes.Versus
	then
		return 0
	end
	local entry = tallyFor(rescuer)
	local now = os.clock()
	if
		entry.rescues >= EconomyConfig.RescuesPaid
		or now - (entry.rescuedAt[rescued.UserId] or -math.huge) < EconomyConfig.RescueAgain
	then
		return 0
	end
	local granted = pay(rescuer, EconomyConfig.RescueReward, "bonus")
	if granted > 0 then
		entry.rescues += 1
		entry.rescuedAt[rescued.UserId] = now
	end
	return granted
end

--[[ Pays a player directly, for anything that is not a kill or a round end — a
     scripted reward, a compensation grant, a developer command. Goes through
     the same cap and the same profile as everything else. ]]
function EconomyService:award(player: Player, amount: number): number
	return pay(player, amount, "bonus")
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

--[[ Out of lives in EVERY MAN FOR THEMSELVES, and off to find another match while this one runs:
     their place is settled, so it is paid now, and not again at the end. ]]
function EconomyService:settleEarly(player: Player)
	if Rivals.isOn() and present[player] then
		settleOne(player, false, Attributes.get(Workspace, GA.WaveIndex, 0), true)
		present[player] = nil
	end
end

function EconomyService:init() end

function EconomyService:start()
	local infected = Registry.find("InfectedService")
	if infected and infected.died then
		serviceTrove:add(infected.died:connect(onInfectedDied))
	else
		warn("[EconomyService] no InfectedService.died; kills will not pay")
	end

	local round = Registry.find("RoundService")
	if round then
		if round.roundEnded then
			serviceTrove:add(round.roundEnded:connect(onRoundEnded))
		end
		--[[ Wave 1 is the start of a round. Watching the wave rather than a
		     round-started signal because there is not one, and because the wave
		     edge is the same moment by definition. ]]
		if round.waveChanged then
			serviceTrove:add(round.waveChanged:connect(function(index: number)
				if index <= 1 then
					resetRound()
				end
				NightPay.wave(index)
				markPresent()
			end))
		end
	else
		warn("[EconomyService] no RoundService; round bonuses will not be paid")
	end

	--[[
		Purchases are throttled.

		Not because a fast buyer is a problem — because every refusal answers with
		a FireClient, so an unthrottled handler lets a crafted client turn one
		socket into unlimited outbound traffic from the server. A quarter of a
		second is imperceptible to somebody pressing BUY and ends that entirely.
	]]
	local lastPurchaseAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	serviceTrove:connect(Remotes.Event.PurchaseItem.OnServerEvent, function(player, itemId)
		local now = os.clock()
		if lastPurchaseAt[player] and now - lastPurchaseAt[player] < PURCHASE_COOLDOWN then
			return
		end
		lastPurchaseAt[player] = now
		onPurchase(player, itemId)
	end)

	--[[
		What a player is saving for (SetPurchaseGoal). ProfileService:setGoal
		owns every rule: priced, for sale, not owned, never for an owner. The
		client predicts the pin locally, so a refusal answers with one sync to
		put its screen back, which is the traffic the throttle bounds.
	]]
	local lastGoalAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	serviceTrove:connect(Remotes.Event.SetPurchaseGoal.OnServerEvent, function(player, id)
		local now = os.clock()
		if lastGoalAt[player] and now - lastGoalAt[player] < GOAL_COOLDOWN then
			return
		end
		lastGoalAt[player] = now
		if typeof(id) ~= "string" or #id > GOAL_MAX_LENGTH then
			return
		end
		local profiles = Registry.find("ProfileService")
		if not profiles then
			return
		end
		if not profiles:setGoal(player, id) and profiles:getGoal(player) ~= id then
			profiles:sync(player)
		end
	end)

	--[[ The way round the menu, walked to its end (UI/TourController). ProfileService:payTour
	     owns the rule, and the answer is only what the last card says. Written out at once: the next
	     thing this player does is pick a mode, which can move them to another server. ]]
	local lastTourAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	serviceTrove:connect(Remotes.Event.TourDone.OnServerEvent, function(player)
		local now = os.clock()
		if lastTourAt[player] and now - lastTourAt[player] < TOUR_COOLDOWN then
			return
		end
		lastTourAt[player] = now
		local profiles = Registry.find("ProfileService")
		local paid = if profiles then profiles:payTour(player) else 0
		Remotes.Event.TourPaid:FireClient(player, { paid = paid })
		if paid > 0 then
			task.spawn(function()
				profiles:flush(player)
			end)
		end
	end)

	--[[ Anyone joining while a round is already running counts as present for
	     it. The wave edges cover everybody else. ]]
	serviceTrove:connect(Players.PlayerAdded, function(player: Player)
		local round = Registry.find("RoundService")
		if round and typeof(round.isRunning) == "function" then
			local ok, running = pcall(round.isRunning, round)
			if ok and running then
				present[player] = true
			end
		end
	end)

	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		present[player] = nil
	end)
end

function EconomyService:destroy()
	table.clear(tally)
	table.clear(present)
	serviceTrove:destroy()
end

Registry.register("EconomyService", EconomyService)

return EconomyService
