--!nonstrict
--[[
	GoalBook — what this player is working toward, in words.

	Four screens now say what is next: the menu nameplate names the gun being
	saved for and the tier to claim, the debrief's payout line names the next
	purchase, the award card's caption names the next tier or mark, and CAREER
	puts a round count on its claim. They have to say it the SAME way, or the
	menu promises THE M4A1 while the debrief talks about the M9. So the choice
	of goal and every sentence about it live here, once, and each screen asks.

	It draws nothing and stores nothing. Every answer is derived on the spot
	from the two mirrors the client already keeps — ProfileController (Dollars,
	what is owned, the pin) and ProgressionController (level, Scrip, the pass,
	lifetime counters) — plus one thing neither keeps: what this session's
	rounds have actually paid, which is what turns a shortfall into "~4 ROUNDS".

	── THE TARGET ──────────────────────────────────────────────────────────────
	  1. The pinned goal, while it is still a thing that can be pinned: priced,
	     for sale and not owned (ProfileController:canPin, the client copy of
	     the server's rule). Bought, or no longer sold, and it stops counting
	     here before the server has even cleared it.
	  2. Otherwise the cheapest unowned item on the ladder: a roster weapon
	     (priced, not coming soon, not prestige) or an ability that can be
	     bought. Ties go to catalogue order, weapons before abilities.
	  3. Otherwise a prestige item, which today is the RPG-7: what somebody
	     saves for once the roster is done.
	  4. Otherwise nothing, and the wallet says ARSENAL COMPLETE.
	Ownership is read through ProfileController's `owns` and `ownsAbility`,
	which answer from the merged sets the server syncs, so an owner holds
	everything by derivation and reads ARSENAL COMPLETE without a special case.

	── THE ROSTER COUNT IS THE SHOP'S ROWS ─────────────────────────────────────
	"5 OF 35 OWNED" counts what the shop's own rows say OWNED on: every weapon
	that is for sale, the free ones a player starts with among them, and not the
	SOON rows. It left the free ones out once, and said 0 OF 32 beside a UMP-45
	that said OWNED. The prestige row comes after the roster, and is counted from
	the moment it is owned. Counted from EconomyConfig at require, never written
	down, so a weapon added to the shop moves the footer by itself.

	── ESTIMATES COME FROM THIS SESSION ────────────────────────────────────────
	`rounds(kind, short)` divides a shortfall by the mean of the last five
	rounds this session actually paid (Round awards for XP and Scrip, the
	RoundPayout total for Dollars) and answers only between 1 and 30. A guess
	built from the economy model would be confident and wrong for everybody who
	does not play exactly like the model; a guess from the player's own last
	few rounds is right for them, and saying nothing until one round has been
	played is honest. XP alone may fall back to the career average, total XP
	over rounds played, once there are three rounds to average.

	── BUDGETS ARE CHARACTERS, NOT BYTES ───────────────────────────────────────
	Every line comes with the longest form that fits the caller's budget, and
	drops its estimate before it would run over: 38 for the menu's wallet line
	(the longest real one is exactly 38), 30 beside the award card's LEVEL
	chip. Counted with utf8.len — "·" is two bytes and "◈" three, so the #
	operator would cut lines that fit.

	── CALLED WITH A DOT ───────────────────────────────────────────────────────
	Like ServiceTag. Screens reach this through Registry (the menu cannot spare
	a top-level local) and a module found that way is easily called with a
	colon, so every function drops a leading GoalBook and both spellings work.

	── WHAT IT NEVER DOES ──────────────────────────────────────────────────────
	It never pins, buys or claims anything. Pinning is ProfileController's
	setGoal and the server's rule; this only reads the pin back.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityConfig = require(Shared.Config.AbilityConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local NewGuns = require(Shared.Util.NewGuns)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local RecordConfig = require(Shared.Config.RecordConfig)
local Registry = require(Shared.Util.Registry)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)
local WeaponConfig = require(Shared.Config.WeaponConfig)

--[[ The menu's wallet line, in characters. The longest real line that keeps
     its estimate is exactly this long ($1,500 TO THE DUAL PISTOLS · ~9
     ROUNDS), so it is the line's width rather than a round number; anything
     longer loses the estimate. ]]
local WALLET_CHARS = 38
--[[ How many rounds an estimate averages. Five is a session's worth: long
     enough that one wipe does not halve the answer, short enough that a
     player who has got better is told so within an evening. ]]
local SAMPLE_COUNT = 5
--[[ The furthest an estimate will reach. Past thirty rounds "~41 ROUNDS" is a
     number nobody plans around, and saying nothing reads better than it. ]]
local MAX_ROUNDS = 30
--[[ Career rounds before the career average stands in for session samples
     (XP), and before a lifetime rate is trusted for a mark. One or two rounds
     is a rate built from luck. ]]
local CAREER_MIN_ROUNDS = 3
--[[ The ladders that are never the nearest mark, because a count over rounds
     played is not a rate for them: the furthest wave is a wave reached and not a
     thing done per round, and a week's orders are done once a week however many
     rounds are played in it. EVERY MAN's own matches are not in the rounds played at
     all, and a wave is over in a minute: neither says anything about the next round. ]]
local UNRATED: { [string]: boolean } = table.freeze({
	bestWave = true,
	weeklies = true,
	wavesSurvived = true,
	rivalRounds = true,
	rivalWins = true,
})
local SEPARATOR = " · "

local GoalBook = {}

--[[ () — after a round's payout or award has been sampled. Every string here
     also moves with ProfileController.changed and ProgressionController.changed,
     which a screen already redraws on; this covers the one input neither of
     them announces, the estimate's own samples. ]]
GoalBook.changed = Signal.new()

local trove = Trove.new()

--[[ Every weapon there is to own, in catalogue order, the free ones as well, and the
     prestige rows beside it. Built once, and again when a gun turns up that needs its
     file (Util/NewGuns): the catalogue is frozen. ]]
local ROSTER: { any } = {}
local PRESTIGE: { any } = {}
local IN_ROSTER: { [string]: boolean } = {}
local function takeStock()
	table.clear(ROSTER)
	table.clear(PRESTIGE)
	table.clear(IN_ROSTER)
	for _, entry in EconomyConfig.stock() do
		if not entry.soon then
			if entry.prestige then
				table.insert(PRESTIGE, entry)
			else
				table.insert(ROSTER, entry)
				IN_ROSTER[entry.id] = true
			end
		end
	end
end
takeStock()
NewGuns.changed:connect(takeStock)

--[[ The last SAMPLE_COUNT amounts each kind of round pay came to this session,
     oldest first. ]]
local samples: { [string]: { number } } = {
	xp = {},
	scrip = {},
	dollars = {},
}

-- ── small helpers ───────────────────────────────────────────────────────────

local function profile(): any
	return Registry.find("ProfileController")
end

local function progression(): any
	return Registry.find("ProgressionController")
end

-- Characters, not bytes. See the header.
local function chars(text: string): number
	return utf8.len(text) or #text
end

--[[ The longest of `forms` that fits `limit` characters, else the last, which
     is always the shortest a caller is offered. ]]
local function fit(forms: { string }, limit: number): string
	for _, form in forms do
		if chars(form) <= limit then
			return form
		end
	end
	return forms[#forms]
end

-- A whole number with thousands separators: 6,210. EconomyConfig.format adds a $.
local function commas(amount: number): string
	local text = tostring(math.max(math.floor(amount), 0))
	while true do
		local replaced, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
		text = replaced
		if count == 0 then
			return text
		end
	end
end

-- " · ~4 ROUNDS", or "" when there is no estimate.
local function roundsText(count: number?): string
	if not count then
		return ""
	end
	return string.format("%s~%d ROUND%s", SEPARATOR, count, if count == 1 then "" else "S")
end

local function limitOf(maxChars: any, default: number): number
	if typeof(maxChars) == "number" and maxChars == maxChars and maxChars > 0 then
		return maxChars
	end
	return default
end

local function addSample(kind: string, value: any)
	local list = samples[kind]
	if not list or typeof(value) ~= "number" or value ~= value or value < 0 or value == math.huge then
		return
	end
	table.insert(list, value)
	while #list > SAMPLE_COUNT do
		table.remove(list, 1)
	end
end

-- ── names ───────────────────────────────────────────────────────────────────

--[[
	What to call an item: the shop's rule, so every screen names a gun exactly
	as its shop row does. A real weapon's own name from WeaponConfig, uppercased
	— two copies of a weapon's name is one copy too many, so a real catalogue
	row never carries one — then an ability's, then a placeholder's own
	`displayName`, then the id.

	Takes an id or any row with an `id` (a catalogue entry, a pass): the shop
	hands it whole rows, PassConfig ones included, which have a displayName of
	their own and no weapon behind them.
]]
function GoalBook.nameOf(item: any, extra: any?): string
	if item == GoalBook then
		item = extra
	end
	local id = if typeof(item) == "table" then item.id else item
	if typeof(id) ~= "string" then
		return ""
	end
	local weapon = WeaponConfig.get(id)
	if weapon then
		return string.upper(weapon.displayName)
	end
	local ability = AbilityConfig.get(id)
	if ability then
		return string.upper(ability.displayName)
	end
	local entry = EconomyConfig.get(id)
	if entry and entry.displayName then
		return entry.displayName
	end
	if typeof(item) == "table" and typeof(item.displayName) == "string" then
		return item.displayName
	end
	return string.upper(id)
end

-- ── the roster ──────────────────────────────────────────────────────────────

--[[ Whether `id` is one of the roster rows ownedCount counts: for sale and not
     prestige. The shop asks it of a purchase to know whether that one
     completed the roster. ]]
function GoalBook.inRoster(id: any, extra: any?): boolean
	if id == GoalBook then
		id = extra
	end
	return typeof(id) == "string" and IN_ROSTER[id] == true
end

--[[ How many of the shop's weapons this player holds, and how many there are: (5, 35),
     and one more on both sides for the prestige row once it is theirs. Zero owned until the profile has arrived, rather than a number drawn
     against an empty profile. ]]
function GoalBook.ownedCount(): (number, number)
	local store = profile()
	local owned, total = 0, #ROSTER
	if store and store:isReady() then
		for _, entry in ROSTER do
			if store:owns(entry.id) then
				owned += 1
			end
		end
		for _, entry in PRESTIGE do
			if store:owns(entry.id) then
				owned += 1
				total += 1
			end
		end
	end
	return owned, total
end

-- ── the target ──────────────────────────────────────────────────────────────

--[[
	The one thing this player is saving for, by the rule in the header:
	(id, kind, price, name), where kind is "weapon" or "ability" and price is
	the item's full price. (nil, nil, 0, "") once everything is owned, and
	before the profile has arrived — a caller tells the two apart with
	ProfileController:isReady.
]]
function GoalBook.target(): (string?, string?, number, string)
	local store = profile()
	if not store or not store:isReady() then
		return nil, nil, 0, ""
	end

	local pinned = store:getGoal()
	if pinned ~= "" and store:canPin(pinned) then
		local entry = EconomyConfig.get(pinned)
		if entry then
			return pinned, "weapon", entry.price, GoalBook.nameOf(pinned)
		end
		local ability = AbilityConfig.get(pinned)
		if ability then
			return pinned, "ability", ability.price, GoalBook.nameOf(pinned)
		end
	end

	--[[ Strictly cheaper replaces, so the first of two equal prices stands:
	     catalogue order, and every weapon before any ability. ]]
	local bestId: string? = nil
	local bestKind: string? = nil
	local bestPrice = math.huge
	for _, entry in ROSTER do
		if entry.price > 0 and entry.price < bestPrice and not store:owns(entry.id) then
			bestId, bestKind, bestPrice = entry.id, "weapon", entry.price
		end
	end
	for _, ability in AbilityConfig.Definitions do
		if
			not ability.codeOnly
			and ability.price > 0
			and ability.price < bestPrice
			and not store:ownsAbility(ability.id)
		then
			bestId, bestKind, bestPrice = ability.id, "ability", ability.price
		end
	end
	if bestId == nil then
		for _, entry in PRESTIGE do
			if entry.price < bestPrice and not store:owns(entry.id) then
				bestId, bestKind, bestPrice = entry.id, "weapon", entry.price
			end
		end
	end
	if bestId == nil then
		return nil, nil, 0, ""
	end
	return bestId, bestKind, bestPrice, GoalBook.nameOf(bestId)
end

-- ── the estimate ────────────────────────────────────────────────────────────

--[[
	About how many rounds `short` more of `kind` ("xp", "scrip" or "dollars")
	is: ceil(short / mean of this session's last five rounds). Nil without a
	sample, with a mean of zero, or when the answer would not be 1 to 30 — so
	nil also means "already there". XP falls back to the career average
	once three rounds have been played and before this session has a sample.
]]
function GoalBook.rounds(kind: any, short: any, extra: any?): number?
	if kind == GoalBook then
		kind, short = short, extra
	end
	if typeof(short) ~= "number" or short ~= short or short <= 0 then
		return nil
	end
	local list = samples[kind]
	if not list then
		return nil
	end

	local mean: number? = nil
	if #list > 0 then
		local total = 0
		for _, value in list do
			total += value
		end
		mean = total / #list
	elseif kind == "xp" then
		local career = progression()
		if career and career:isReady() then
			local played = ProgressionConfig.statOf(career:getLifetime(), "rounds")
			if played >= CAREER_MIN_ROUNDS then
				mean = career:getXp() / played
			end
		end
	end
	if not mean or mean <= 0 then
		return nil
	end

	local count = math.ceil(short / mean)
	if count < 1 or count > MAX_ROUNDS then
		return nil
	end
	return count
end

-- ── the purchase line ───────────────────────────────────────────────────────

--[[
	The sentence about the target, and which state it describes:

	  "$1,200 TO THE M4A1 · ~1 ROUND"             "short"
	  "THE M4A1 IS IN REACH"                       "reach"
	  "ROSTER 35 OF 35 · $24,000 TO THE RPG-7"     "short", the roster done
	  "ARSENAL COMPLETE"                           "complete"
	  ""                                           "none", no profile yet

	`balance` defaults to the live balance; the debrief passes the payout's own
	so the line agrees with the number printed beside it. `maxChars` defaults
	to the wallet's 38. Longest form that fits: the estimate goes first, then
	the roster count, so a phone box still names the RPG-7.
]]
function GoalBook.purchase(balance: any, maxChars: any, extra: any?): (string, string)
	if balance == GoalBook then
		balance, maxChars = maxChars, extra
	end
	local store = profile()
	if not store or not store:isReady() then
		return "", "none"
	end
	local id, _, price, name = GoalBook.target()
	if id == nil then
		return "ARSENAL COMPLETE", "complete"
	end

	local wallet = if typeof(balance) == "number" and balance == balance then balance else store:getDollars()
	local limit = limitOf(maxChars, WALLET_CHARS)

	--[[ The roster count leads only for the prestige row AFTER the roster: a
	     pinned RPG-7 halfway up the ladder is a goal like any other. ]]
	local prefix = ""
	local entry = EconomyConfig.get(id)
	if entry and entry.prestige then
		local owned, total = GoalBook.ownedCount()
		if owned >= total then
			prefix = string.format("ROSTER %d OF %d%s", owned, total, SEPARATOR)
		end
	end

	local short = math.max(price - math.floor(wallet), 0)
	if short <= 0 then
		local reach = "THE " .. name .. " IS IN REACH"
		return fit({ prefix .. reach, reach }, limit), "reach"
	end
	local base = EconomyConfig.format(short) .. " TO THE " .. name
	local estimate = roundsText(GoalBook.rounds("dollars", short))
	return fit({ prefix .. base .. estimate, prefix .. base, base .. estimate, base }, limit), "short"
end

-- ── career lines ────────────────────────────────────────────────────────────

--[[
	The next pass tier: "TIER 14 · ◈ 52 TO GO" or "TIER 14 · READY TO CLAIM",
	and without `short` the reward's name after the number ("TIER 13 HOLD FAST
	· ◈ 184 TO GO"). "" once the track is finished or before the first sync.
	Ready is the Scrip covering the cost, not canClaim, so a claim in flight
	does not read as ◈ 0 TO GO.
]]
function GoalBook.tierLine(short: any, extra: any?): string
	if short == GoalBook then
		short = extra
	end
	local career = progression()
	if not career or not career:isReady() then
		return ""
	end
	local reward, cost = career:nextTier()
	if not reward then
		return ""
	end
	local head = string.format("TIER %02d", math.floor(career:getPassTier()) + 1)
	if not short then
		head ..= " " .. reward.label
	end
	local owed = cost - career:getScrip()
	if owed <= 0 then
		return head .. SEPARATOR .. "READY TO CLAIM"
	end
	return string.format("%s%s%s %s TO GO", head, SEPARATOR, ProgressionConfig.CurrencySymbol, commas(owed))
end

--[[
	The NEXT level and the XP still to go: "LEVEL 61 · 6,210 XP TO GO", or
	"LEVEL 61 · 6,210 XP" with `short` (the nameplate, where the chip beside it
	already shows 60). "MAX LEVEL" at the top of the curve, "" before the
	first sync.
]]
function GoalBook.levelLine(short: any, extra: any?): string
	if short == GoalBook then
		short = extra
	end
	local career = progression()
	if not career or not career:isReady() then
		return ""
	end
	local level, into, cost = career:getLevelProgress()
	if cost <= 0 or level >= ProgressionConfig.MaxLevel then
		return "MAX LEVEL"
	end
	local line =
		string.format("LEVEL %d%s%s XP", math.floor(level) + 1, SEPARATOR, commas(math.max(cost - into, 0)))
	if not short then
		line ..= " TO GO"
	end
	return line
end

--[[
	The service-record rung this player will reach soonest at the rate they
	earn it: { stat, at, label, rounds, title? }, where label is the mark's
	name ("100 BOSSES"), rounds the estimate and title the RecordConfig title
	that rung earns, if any. The rate is the lifetime count over rounds played,
	trusted from three rounds on; the furthest wave and the weekly orders have
	no rate and are never named. Nil when nothing is 1 to 30 rounds away. Ties go
	to the rarer kind of feat, RecordConfig.Significance's order.
]]
function GoalBook.nearestMark(): { [string]: any }?
	local career = progression()
	if not career or not career:isReady() then
		return nil
	end
	local lifetime = career:getLifetime()
	local played = ProgressionConfig.statOf(lifetime, "rounds")
	if played < CAREER_MIN_ROUNDS then
		return nil
	end

	local best = nil
	for _, stat in RecordConfig.Significance do
		if UNRATED[stat] then
			continue
		end
		local value = ProgressionConfig.statOf(lifetime, stat)
		local _, nextAt = RecordConfig.nextRung(stat, value)
		if nextAt and value > 0 then
			local count = math.ceil((nextAt - value) / (value / played))
			if count >= 1 and count <= MAX_ROUNDS and (best == nil or count < best.rounds) then
				best = {
					stat = stat,
					at = nextAt,
					label = RecordConfig.label(stat, nextAt),
					rounds = count,
					title = RecordConfig.titleAt(stat, nextAt),
				}
			end
		end
	end
	return best
end

--[[
	One line naming the next career goal, at most `maxChars` characters (no
	limit when omitted): the tier line while the pass is unfinished, then the
	nearest mark ("100 BOSSES · ~6 ROUNDS"), then the level line. Each comes in
	its longest form that fits — the tier's reward name and the mark's estimate
	are the first things to go. The award card asks for 30 beside its LEVEL
	chip; every form fits that.
]]
function GoalBook.careerGoal(maxChars: any, extra: any?): string
	if maxChars == GoalBook then
		maxChars = extra
	end
	local career = progression()
	if not career or not career:isReady() then
		return ""
	end
	local limit = limitOf(maxChars, math.huge)
	if career:nextTier() then
		return fit({ GoalBook.tierLine(false), GoalBook.tierLine(true) }, limit)
	end
	local mark = GoalBook.nearestMark()
	if mark then
		return fit({ mark.label .. roundsText(mark.rounds), mark.label }, limit)
	end
	return fit({ GoalBook.levelLine(false), GoalBook.levelLine(true) }, limit)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

--[[ Nothing to build: GoalBook owns no instances. Present so the bootstrap's
     two phases treat it like every other entry in CONTROLLERS. ]]
function GoalBook.init() end

--[[ Samples every round's pay as it is announced. Connected at start, after
     every controller has registered, and before MainMenuController's own
     `paid` handler (it starts last), so the debrief's payout line is built
     with this round already in the average. ]]
function GoalBook.start()
	local career = progression()
	if career and career.awarded then
		trove:add(career.awarded:connect(function(payload: any)
			if typeof(payload) ~= "table" or payload.kind ~= "Round" then
				return
			end
			addSample("xp", payload.xp)
			addSample("scrip", payload.scrip)
			GoalBook.changed:fire()
		end))
	end

	local store = profile()
	if store and store.paid then
		trove:add(store.paid:connect(function(payload: any)
			if typeof(payload) ~= "table" then
				return
			end
			addSample("dollars", payload.total)
			GoalBook.changed:fire()
		end))
	end
end

function GoalBook.destroy()
	trove:destroy()
	for _, list in samples do
		table.clear(list)
	end
end

Registry.register("GoalBook", GoalBook)

return GoalBook
