--!nonstrict
--[[
	ProgressionController — this client's copy of its level, Scrip and quests.

	The same discipline as ProfileController next door: it is a MIRROR, not a
	store. Nothing here decides that a quest is finished, that a level was
	crossed, or that a pass tier may be bought. It sends a request and draws what
	comes back.

	── THREE CHANNELS, FOR THREE DIFFERENT SHAPES ───────────────────────────────
	  * `Attributes.Player.Level / Scrip / Callsign / Accent` — the four facts
	    OTHER players' screens need too, so they ride attributes and cost nothing.
	  * `ProgressionSynced` — quest counters, the pass tier, the XP inside the
	    current level. Only the owner needs these.
	  * `ProgressionAwarded` — "this just happened", which is a different message
	    from "this is the state". A client cannot tell a level-up from a fresh
	    join by comparing two numbers, so the server says which it was.

	── THE LIVE QUEST NUMBER IS COMPUTED HERE ───────────────────────────────────
	The server commits quest progress once, at round end — see ProgressionService
	for why a profile write per kill was not an option. So the number this screen
	shows during a round is the committed progress PLUS what StatsUpdated says
	this client has done since, and at the round end the two collapse into one
	because they are the same arithmetic on the same snapshot.

	This is the one place the client computes anything, and it is safe precisely
	because it is not authoritative: the worst a wrong live number can do is show
	a bar slightly ahead of itself for a few seconds. It never grants anything.

	── THE LEDGER: PENDING XP, OUT OF THE SAME ROW ──────────────────────────────
	pendingRound applies the same move to experience. ProgressionConfig.fieldXp
	is one function, called by ProgressionService on the final snapshot to pay
	and by this file on the live row to draw, so the figure a player watches
	climb is the payout minus only what the end decides (Victory and everything
	paid on top of one, and the orders that ask for a win or an escape). Counters
	only grow, so the award is never below the last pending figure. Everything it
	returns is unbanked, and every screen that draws it says PENDING or AT ROUND
	END.

	The orders it counts are the ones on this screen, the day's and the week's,
	whatever the clock has done since the round began: a round that runs past
	midnight is paid from the orders it started with, and the server turns the
	day over afterwards (ProgressionService).

	The live row is only ever this round's. onStats takes a StatsUpdated row
	while a round is being played and its first wave has begun, and nowhere
	else: StatsService re-broadcasts the finished round whenever somebody joins
	during the results, and taking that row after the award had cleared it drew
	the round twice on every quest bar.

	── THE SERVICE RECORD: LIFETIME, AND FEATS SYNC TO SYNC ─────────────────────
	ProgressionSynced carries the service record: the lifetime counters, the
	personal bests and the kills by class of weapon. The first sync of a session
	is a baseline; every later one is compared with the one before
	(RecordConfig.crossed), and each rung it passed becomes a feat for the award
	card (takeFeats) and a NEW MARK or NEW TITLE marker for the menu (newMarks).
	A best that beat an older one is handed over the same way (takeRecords).
	Comparing sync to sync rather than trusting any one sync's timing means a
	feat can arrive a sync late but cannot be lost or announced twice.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local RecordConfig = require(Shared.Config.RecordConfig)
local SeasonConfig = require(Shared.Config.SeasonConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)

local PA = Attributes.Player
local GA = Attributes.Game
local ROUND = Enums.RoundState
local SPECTATING = Enums.SurvivorState.Spectating

local player = Players.LocalPlayer

--[[ How long a pass claim may sit unanswered before the button comes back. Same
     reason ProfileController has one: without it a dropped remote locks the
     panel for the session. ]]
local CLAIM_TIMEOUT = 6

--[[ How soon this client may ask for a fresh sync again. Just over the second
     ProgressionService makes everybody wait, so an ask that goes out is one that
     is answered. ]]
local ASK_COOLDOWN = 1.2

--[[ Seconds past midnight UTC before asking what the new day owes. The server
     reads its own clock and the two agree to about a second. ]]
local MIDNIGHT_GRACE = 3

local ProgressionController = {}

--[[ () — after anything changed. Screens redraw off this rather than polling. ]]
ProgressionController.changed = Signal.new()

--[[ (payload) — a round's award, or a pass claim's answer. For the toast; the
     panel reads state instead, because a toast is about a moment and a panel is
     about a total. ]]
ProgressionController.awarded = Signal.new()

local trove = Trove.new()

--[[ The day's quest ids from the last sync, in the server's order, and the
     week's. Nil until then. ]]
local questOrder: { string }? = nil
local weekOrder: { string }? = nil

local state = {
	ready = false,
	degraded = false,
	xp = 0,
	level = 1,
	into = 0,
	cost = ProgressionConfig.xpForLevel(1),
	scrip = 0,
	passTier = 0,
	callsign = "",
	accent = "",
	--[[ { [questId] = committed progress }. What the SERVER has written down;
	     see questView for the number actually drawn. ]]
	quests = {} :: { [string]: number },
	-- The same for the week's orders.
	weekly = {} :: { [string]: number },
	--[[ This client's row out of the last StatsUpdated taken during this round
	     (see onStats for which ones count). The live half of the sum. ]]
	round = {} :: { [string]: number },
	--[[ Whether this player is in the round being played, rather than reading
	     the menu while it is: see noteBody. ]]
	inIt = false,
	--[[ The day and the week the synced orders belong to, or nil until a sync
	     has said. Only for the words over them (ordersKept): what they pay does
	     not depend on it. ]]
	day = nil :: number?,
	--[[ Where THE LONG NIGHT stands (SeasonConfig), nil while there is none, and the stamps on the mission sheets.
	     Both as of the last sync. ]]
	season = nil :: { id: string, watts: number, taken: number, bought: number, endsAt: number }?,
	sheets = {} :: { [string]: { [string]: boolean } },
	week = nil :: number?,
	--[[ The gun with the most kills and how many, or nil until there is one. ]]
	favourite = nil :: { id: string, kills: number }?,
	--[[ The service record from the last sync that carried it, frozen and
	     replaced wholesale, so a caller may hold it and nobody can write it.
	     `hasLifetime` is false until the first such sync, which is the
	     baseline: feats and pending marks are measured from it, never from an
	     empty row that would make a veteran's 100 INFECTED look new. ]]
	lifetime = table.freeze({}) :: { [string]: number },
	hasLifetime = false,
	--[[ Rungs passed between two syncs, waiting for the award card (takeFeats).
	     Bounded without a cap: lifetime only grows, so each mark can be passed
	     once a session at most. ]]
	feats = {} :: { any },
	--[[ Personal bests beaten between two syncs, by stat, waiting the same way
	     (takeRecords). One each: a newer record replaces the one it beat. ]]
	records = {} :: { [string]: any },
	--[[ Session flags for the menu's NEW MARK / NEW TITLE marker. Set when a
	     feat lands, cleared when the record view opens (clearNewMarks). ]]
	newMark = false,
	newTitle = false,
	--[[ This round's pending marks by "stat:at", kept once seen so each is one
	     entry with one first-seen time for the whole round. Wiped when a new
	     round starts and when the round's award arrives. ]]
	marks = {} :: { [string]: any },
	--[[ isLive() as of the last time it was announced; see noteLive. ]]
	live = false,
	claimPending = false,
	claimAt = 0,
	--[[ The login streak, exactly as the server described it. Nothing here is
	     derived: `pending` is the server's answer to "is there anything to claim
	     today", and a client that worked out its own day would disagree with the
	     server twice a day for every player not on UTC. ]]
	login = {
		streak = 0,
		pending = false,
		day = 1,
		dollars = 0,
		scrip = 0,
	},
	loginPending = false,
	loginAt = 0,
	-- When this client last asked for a sync. See ask.
	askedAt = -math.huge,
}

-- ── the round in progress ───────────────────────────────────────────────────

--[[ The wave the round is on: 0 in prep, in the lobby, and for anything that
     is not a usable number. ]]
local function waveIndex(): number
	local wave = Attributes.get(Workspace, GA.WaveIndex, 0)
	if typeof(wave) ~= "number" or wave ~= wave then
		return 0
	end
	return math.max(math.floor(wave), 0)
end

-- Whether a round is being played, its prep included.
local function roundRunning(): boolean
	local round = Attributes.get(Workspace, GA.RoundState, ROUND.Lobby)
	return round == ROUND.Starting or round == ROUND.InProgress
end

--[[
	Whether a StatsUpdated row is this round's: a round is being played and its
	first wave has begun.

	Prep is excluded because its rows are the zeroed board from the round
	start, and everything after the round is excluded because StatsService
	keeps the finished round's counters until the next one starts and
	re-broadcasts them whenever anybody joins (its PlayerAdded marks the board
	dirty for the next Heartbeat). The RoundState attribute leaves InProgress
	before roundEnded fires, so it has already moved by the time any of those
	rows, or the award, can arrive.
]]
local function inRoundWindow(): boolean
	return roundRunning() and waveIndex() >= 1
end

--[[
	Notes whether this player is in the round being played: in a body, alive or
	dead, or on the infected side of a Versus half, which has no survivor's body.
	Or by the server's own word, which rides in their row (`since`, StatsService):
	somebody whose connection dropped is back in the round before they are back in
	a body, and what they had done in it is still theirs.

	The server asks the same question before it pays anybody
	(StatsService.tookPart), and pays somebody who read the menu through the
	whole round nothing. So nothing may be drawn as pending for them either: the
	waves alone would otherwise climb past four hundred XP that never comes. Nor
	for somebody who walked out and picked the mode again to watch the rest, which
	is why this is asked afresh every time and not kept. Dying is not leaving: the
	dead still have a state of their own.
]]
local function noteBody()
	if not roundRunning() then
		return
	end
	-- Walked out. The last row may still say otherwise, until the next one comes.
	if player:GetAttribute(PA.LeftMatch) == true then
		state.round.since = nil
	end
	local versus = Attributes.get(Workspace, GA.Mode, GameModeConfig.DefaultMode)
		== GameModeConfig.Modes.Versus
	state.inIt = state.round.since ~= nil
		or Attributes.get(player, PA.State, SPECTATING) ~= SPECTATING
		or (versus and Attributes.get(player, PA.VersusRole, "") == Enums.Team.Infected)
end

--[[ RecordConfig's order for naming one mark: the rarer kind of feat first,
     then the higher rung. Feats and pending marks are both handed out in it,
     so [1] is always the one to name. ]]
local SIGNIFICANCE: { [string]: number } = {}
for rank, stat in RecordConfig.Significance do
	SIGNIFICANCE[stat] = rank
end

local function bySignificance(a: any, b: any): boolean
	local ra, rb = SIGNIFICANCE[a.stat] or math.huge, SIGNIFICANCE[b.stat] or math.huge
	if ra ~= rb then
		return ra < rb
	end
	return a.at > b.at
end

-- ── reading ─────────────────────────────────────────────────────────────────

function ProgressionController:isReady(): boolean
	return state.ready
end

--[[ Whether a round is live for the ledger: the mirror has synced, a round is
     being played (Starting or InProgress), its first wave has begun, and this
     player is in it and has not walked out of it. Whoever still carries
     FL_LeftMatch when a round ends, and whoever had no body in it, or none since
     they walked out, is paid none of it (EconomyService, ProgressionService and
     LeaderboardService skip them), so CAREER opened from the main menu must not
     show them a PENDING the end never pays. The one test pendingRound and every
     pending segment hang off. ]]
function ProgressionController:isLive(): boolean
	return state.ready and inRoundWindow() and state.inIt and player:GetAttribute(PA.LeftMatch) ~= true
end

--[[ Total committed XP, from the last sync. The base pendingRound adds to. ]]
function ProgressionController:getXp(): number
	return state.xp
end

--[[ The service record, { [stat] = n }: LeaderboardConfig's lifetime keys and
     RecordConfig's kills by class of weapon, as of the last sync that carried
     them. Frozen and replaced wholesale on each sync, so a caller may keep the
     table but never write to it. Empty until the first sync. ]]
function ProgressionController:getLifetime(): { [string]: number }
	return state.lifetime
end

--[[ THE LONG NIGHT as the server has written it down, or nil: no season, or no sync yet. `taken` and `bought` hold a
     bit for every lamp (SeasonConfig.has). ]]
function ProgressionController:getSeason(): {
	id: string,
	watts: number,
	taken: number,
	bought: number,
	endsAt: number,
}?
	return state.season
end

-- { [map] = { [stamp] = true } }, never nil.
function ProgressionController:getSheets(): { [string]: { [string]: boolean } }
	return state.sheets
end

-- The gun with the most kills and how many of them, or nil before there is one.
function ProgressionController:getFavourite(): { id: string, kills: number }?
	return state.favourite
end

--[[ Whether a mark, and whether a title, has been earned this session since
     the record view last opened. Drives the menu's NEW MARK / NEW TITLE. A
     title is a mark too, so `title` never comes without `mark`. ]]
function ProgressionController:newMarks(): (boolean, boolean)
	return state.newMark, state.newTitle
end

--[[ Called when the record view opens: the player has seen what is new.
     Fires `changed` so the menu line drops its marker. ]]
function ProgressionController:clearNewMarks()
	if not state.newMark and not state.newTitle then
		return
	end
	state.newMark = false
	state.newTitle = false
	ProgressionController.changed:fire()
end

--[[
	Hands over the feats earned since the last call, and forgets them.

	Each is { stat, at, label, title?, t }: the rung, its name
	(RecordConfig.label), the RecordConfig title it earns if any, and the
	os.clock() it was seen at. Most significant first. With `maxAge`, feats
	older than that many seconds are dropped rather than returned: the award
	card asks for the ones its own round's sync just brought, not a feat that
	arrived a sync late and has already been on the menu for minutes. Every feat
	is cleared either way, so each is handed out once.
]]
function ProgressionController:takeFeats(maxAge: number?): { any }
	local now = os.clock()
	local out = {}
	for _, feat in state.feats do
		if typeof(maxAge) ~= "number" or now - feat.t <= maxAge then
			table.insert(out, feat)
		end
	end
	table.clear(state.feats)
	table.sort(out, bySignificance)
	return out
end

--[[
	Hands over the personal bests beaten since the last call, and forgets them:
	RecordConfig.Beaten rows with the os.clock() each was seen at, in the order
	RecordConfig.Bests names them. `maxAge` as takeFeats.
]]
function ProgressionController:takeRecords(maxAge: number?): { any }
	local now = os.clock()
	local out = {}
	for _, best in RecordConfig.Bests do
		local record = state.records[best.stat]
		if record and (typeof(maxAge) ~= "number" or now - record.t <= maxAge) then
			table.insert(out, record)
		end
	end
	table.clear(state.records)
	return out
end

--[[ Whether this session's profile is running in memory only. The panel says so
     rather than letting somebody spend Scrip that will not be there tomorrow. ]]
function ProgressionController:isDegraded(): boolean
	return state.degraded
end

function ProgressionController:getLevel(): number
	return state.level
end

function ProgressionController:getScrip(): number
	return state.scrip
end

function ProgressionController:getPassTier(): number
	return state.passTier
end

function ProgressionController:getWorn(): (string, string)
	return state.callsign, state.accent
end

--[[
	What a named player is wearing: their accent colour and their callsign.

	Any player, not just this one — which is the whole point of the pass. The
	four progression facts ride Player attributes precisely so that every client
	already has everybody else's, and a scoreboard can draw a teammate's callsign
	without a remote, a cache, or a round trip.

	Returns nil and "" for somebody who has claimed nothing, who has left, or
	whose saved reward is no longer on the track. A caller that draws whatever it
	gets is correct in all three cases. An earned title comes back with its mark
	(◆ LIFELINE), because getReward resolves titles too.
]]
function ProgressionController:describe(name: string): (Color3?, string)
	local other = Players:FindFirstChild(name)
	if not other or not other:IsA("Player") then
		return nil, ""
	end
	local accentId = tostring(other:GetAttribute(PA.Accent) or "")
	local callsignId = tostring(other:GetAttribute(PA.Callsign) or "")
	local accent = if accentId ~= "" then ProgressionConfig.getReward("Accent", accentId) else nil
	local callsign = if callsignId ~= "" then ProgressionConfig.getReward("Callsign", callsignId) else nil
	return (if accent then accent.color else nil), (if callsign then callsign.label else "")
end

--[[
	The one thing most worth opening CAREER for, as a word: "DAILY", "TIER",
	"TITLE" or "MARK", or nil when there is nothing (and until the first sync).

	The only nudge CAREER gets outside its own panel, so it names one thing,
	not four: four markers on a line that already scales down to fit is a line
	nobody reads.

	The streak first, because it is the one that expires: a daily reward nobody
	is told about sits unclaimed until the streak it was counting has broken.
	Then a tier the Scrip already covers, which is waiting on one tap. Then what
	the service record has earned since it was last opened, a title above a mark
	because a title is the rarer of the two. The menu redraws off `changed`,
	which every sync and clearNewMarks fire, so a marker appears the moment its
	reason does and goes the moment it is dealt with.

	summaryLine writes it out on the CAREER line; a screen with no room for the
	line (the menu on a phone) can show the same answer as a mark of its own.
]]
function ProgressionController:marker(): string?
	if not state.ready then
		return nil
	end
	if state.login.pending then
		return "DAILY"
	elseif self:canClaim() then
		return "TIER"
	elseif state.newTitle then
		return "TITLE"
	elseif state.newMark then
		return "MARK"
	end
	return nil
end

--[[ The one-line readout the main menu puts under CAREER. Built here rather
     than there because the currency's name and symbol belong to
     ProgressionConfig, and MainMenuController is close enough to Luau's
     200-local limit that a require of its own is a real cost. Empty until the
     first sync: "LEVEL 0" for the second before a profile lands is a worse first
     impression than the words it would replace. The marker on its end is
     marker()'s, written out. ]]
function ProgressionController:summaryLine(): string
	if not state.ready then
		return ""
	end
	-- (EconomyConfig.format for the commas, without its dollar sign.)
	local scrip = string.sub(EconomyConfig.format(state.scrip), 2)
	local line = string.format("LEVEL %d   %s %s", state.level, ProgressionConfig.CurrencySymbol, scrip)
	local marker = self:marker()
	-- On an iPad the three of them went onto two lines. The level is the one that also stands at the top.
	if marker == "DAILY" or marker == "TIER" or marker == "TITLE" or marker == "MARK" then
		line = string.format("%s %s", ProgressionConfig.CurrencySymbol, scrip)
	end
	if marker == "DAILY" then
		line ..= "   •  DAILY READY"
	elseif marker == "TIER" then
		line ..= "   •  TIER READY"
	elseif marker == "TITLE" then
		line ..= "   •  NEW TITLE"
	elseif marker == "MARK" then
		line ..= "   •  NEW MARK"
	end
	return line
end

--[[ Level, XP into it, and what it costs — the three numbers a progress bar
     needs. Returned together so a screen cannot draw a bar out of one sync and a
     label out of the next. ]]
function ProgressionController:getLevelProgress(): (number, number, number)
	return state.level, state.into, state.cost
end

--[[ How far past the last committed number this round has got, for one quest.
     Zero outside a round, and zero for the quests that only resolve at the end:
     a victory is not a thing you are partway through, nor is an escape. ]]
local function liveDelta(quest: ProgressionConfig.Quest, committed: number): number
	if quest.stat == "victory" or quest.stat == "cleanEscape" then
		return 0
	end
	if quest.stat == "wave" then
		--[[ The wave stays where the round left it until the next one begins, so
		     it is only read while there is a row of this round's to go with it.
		     Read alone, a round that ran past midnight would show the new day's
		     REACH WAVE order as half done by the night before. ]]
		return if next(state.round) then math.max(waveIndex() - committed, 0) else 0
	end
	--[[ Read through statOf, the function ProgressionService.questDelta pays
	     with, so the bar and the payout read the row identically. And the waves of
	     somebody alone through deltaAlone, for the same reason, and only beside a row of
	     this round's: the number itself outlives the round it is about. ]]
	return ProgressionConfig.statOf(state.round, quest.stat)
		+ if next(state.round)
			then ProgressionConfig.deltaAlone(quest, player:GetAttribute(PA.AloneWave))
			else 0
end

--[[ Today's quest set: the server's, in its order. Worked out from this
     device's own clock, a phone set a day out showed three orders the server
     was not tracking and would never pay. The synced server clock is only the
     fallback before the first sync. ]]
local function todaysQuests(): { ProgressionConfig.Quest }
	if not questOrder then
		local day = math.floor(Workspace:GetServerTimeNow() / ProgressionConfig.QuestPeriod)
		return ProgressionConfig.questsForDay(day)
	end
	local today: { ProgressionConfig.Quest } = {}
	for _, id in questOrder do
		local quest = ProgressionConfig.getQuest(id)
		if quest then
			table.insert(today, quest)
		end
	end
	return today
end

-- The week's orders, the same way.
local function thisWeeksQuests(): { ProgressionConfig.Quest }
	if not weekOrder then
		return ProgressionConfig.questsForWeek(ProgressionConfig.weekOf(Workspace:GetServerTimeNow()))
	end
	local week: { ProgressionConfig.Quest } = {}
	for _, id in weekOrder do
		local quest = ProgressionConfig.getWeekly(id)
		if quest then
			table.insert(week, quest)
		end
	end
	return week
end

export type QuestView = {
	quest: ProgressionConfig.Quest,
	--[[ Committed plus live, capped at the target — a bar that reads 163/150 is
	     a bar nobody trusts. ]]
	progress: number,
	complete: boolean,
	--[[ True while part of `progress` is this round's and has not been written
	     down yet. The panel draws that part differently, because "you have done
	     this" and "you will have done this when the round ends" are not the same
	     promise. ]]
	pending: boolean,
}

--[[ One set of orders, with the number to draw beside each. Nothing live for a
     player who walked out (FL_LeftMatch) or is not in the round (noteBody):
     the round end pays them no quest progress, so CAREER must not draw a
     PENDING it never pays. ]]
local function viewOf(set: { ProgressionConfig.Quest }, counters: { [string]: number }): { QuestView }
	local out: { QuestView } = {}
	local outOfIt = player:GetAttribute(PA.LeftMatch) == true or not state.inIt
	for _, quest in set do
		local committed = counters[quest.id] or 0
		local delta = if committed >= quest.target or outOfIt then 0 else liveDelta(quest, committed)
		local progress = math.min(committed + delta, quest.target)
		table.insert(out, {
			quest = quest,
			progress = progress,
			complete = progress >= quest.target,
			pending = delta > 0,
		})
	end
	return out
end

--[[ Today's three quests, and the first win of the day after them. ]]
function ProgressionController:questView(): { QuestView }
	return viewOf(todaysQuests(), state.quests)
end

--[[ What the card in a round says for an order that somebody alone gets with waves, or nil for every
     other order, and for whoever has company or is not in a wave yet. ]]
function ProgressionController:aloneCard(quest: ProgressionConfig.Quest): string?
	local alone = tonumber(player:GetAttribute(PA.AloneWave)) or 0
	if not quest.alonePer or not inRoundWindow() or alone < waveIndex() then
		return nil
	end
	return ProgressionConfig.aloneText(quest, math.max(quest.target - (state.quests[quest.id] or 0), 1))
end

--[[ The week's three. ]]
function ProgressionController:weeklyView(): { QuestView }
	return viewOf(thisWeeksQuests(), state.weekly)
end

--[[
	Whether the day's orders, and the week's, are ones the clock has already
	left behind: the round being played began before midnight UTC and is paid
	from them, and new ones come when it ends. Never outside a round, where the
	server turns them over as soon as anybody asks.
]]
function ProgressionController:ordersKept(): (boolean, boolean)
	if not self:isLive() then
		return false, false
	end
	local now = Workspace:GetServerTimeNow()
	return state.day ~= nil and state.day < math.floor(now / ProgressionConfig.QuestPeriod),
		state.week ~= nil and state.week < ProgressionConfig.weekOf(now)
end

-- ── the ledger ──────────────────────────────────────────────────────────────

--[[ One order this round has finished and the round end will pay: the quest's
     id and text, the XP and Scrip it adds, and whether it is one of the week's
     rather than the day's. ]]
export type PendingOrder = {
	id: string,
	text: string,
	xp: number,
	scrip: number,
	weekly: boolean,
}

--[[ One rung a live counter has passed this round. `key` is "stat:at", stable
     for the round, so a screen announces a mark the first time its key shows
     up and never again. `title` is the RecordConfig title the rung earns, if
     any (its label is drawn after RecordConfig.EarnedMark). `t` is the
     os.clock() this client first saw it. Frozen, because the same entry is
     handed to every caller for the rest of the round. ]]
export type PendingMark = {
	key: string,
	stat: string,
	at: number,
	label: string,
	title: RecordConfig.Title?,
	t: number,
}

export type PendingRound = {
	xp: number,
	field: number,
	ordersXp: number,
	ordersScrip: number,
	orders: { PendingOrder },
	levels: number,
	level: number,
	into: number,
	cost: number,
	scrip: number,
	marks: { PendingMark },
	live: { [string]: number },
}

--[[
	The rungs this round has carried a live counter past: lifetime as of the
	last sync, plus this round's row, for RecordConfig.LiveStats only. Rounds,
	victories and the furthest wave are left to the end, where the wave poster
	and the LAST LIGHT lockup already own those moments.

	Kept once seen (state.marks), so each mark is one entry with one first-seen
	time for the rest of the round however often this is asked, and handed out
	most significant first. Nothing while degraded: that lifetime is a blank
	row the server never folds, and AT ROUND END would be a promise nothing
	keeps. Nothing before the first lifetime sync either, which is the only
	baseline that is not an empty row.
]]
local function pendingMarks(): { PendingMark }
	local out: { PendingMark } = {}
	if state.degraded or not state.hasLifetime then
		return out
	end
	local reached: { [string]: number } = {}
	for _, stat in RecordConfig.LiveStats do
		reached[stat] = ProgressionConfig.statOf(state.lifetime, stat)
			+ ProgressionConfig.statOf(state.round, stat)
	end
	local now = os.clock()
	for _, crossing in RecordConfig.crossed(state.lifetime, reached) do
		local key = crossing.stat .. ":" .. tostring(crossing.at)
		if not state.marks[key] then
			state.marks[key] = table.freeze({
				key = key,
				stat = crossing.stat,
				at = crossing.at,
				label = RecordConfig.label(crossing.stat, crossing.at),
				title = RecordConfig.titleAt(crossing.stat, crossing.at),
				t = now,
			})
		end
	end
	for _, mark in state.marks do
		table.insert(out, mark)
	end
	table.sort(out, bySignificance)
	return out
end

--[[ This round's own count of each live stat, for a screen that shows the
     round's share beside a lifetime total (the record view's dim +14). ]]
local function liveCounts(): { [string]: number }
	local out: { [string]: number } = {}
	for _, stat in RecordConfig.LiveStats do
		out[stat] = ProgressionConfig.statOf(state.round, stat)
	end
	return out
end

--[[
	What the round in progress will bank when it ends, as far as anything in the
	middle of it can know. Nil unless isLive(), so a screen that draws it cannot
	draw last round's figure in a lobby or over the results.

	  field          fieldXp of this client's live row at the current wave
	  orders         the orders the round has finished, the day's and then the
	                 week's: {id, text, xp, scrip, weekly}, counted with
	                 questView's own arithmetic
	  ordersXp       their XP;  ordersScrip  their Scrip
	  xp             field + ordersXp, the pending XP
	  level, into, cost
	                 ProgressionConfig.resolve(committed XP + xp): the level the
	                 round leaves this player on, the XP into it and what it
	                 costs (0 at MAX LEVEL). Post-round, not the committed bar,
	                 which is getLevelProgress.
	  levels         how many levels that is above the committed one
	  scrip          what those levels pay, plus ordersScrip
	  marks          pendingMarks
	  live           liveCounts

	Never pending: Victory and everything paid on top of one, and the orders
	that ask for a win or an escape, none of which the middle of a round can
	know. With those out, the server pays the final snapshot through the same
	fieldXp and the same quest test, from the same orders, and counters only
	grow, so for any player present at the end, and still in the match, the
	award is never below the last figure this returned.
]]
function ProgressionController:pendingRound(): PendingRound?
	if not self:isLive() then
		return nil
	end
	local field = ProgressionConfig.fieldXp(state.round, waveIndex())

	local orders: { PendingOrder } = {}
	local ordersXp, ordersScrip = 0, 0
	local function count(set: { ProgressionConfig.Quest }, counters: { [string]: number }, weekly: boolean)
		for _, quest in set do
			local committed = counters[quest.id] or 0
			if committed < quest.target and committed + liveDelta(quest, committed) >= quest.target then
				table.insert(orders, {
					id = quest.id,
					text = quest.text,
					xp = quest.xp,
					scrip = quest.scrip,
					weekly = weekly,
				})
				ordersXp += quest.xp
				ordersScrip += quest.scrip
			end
		end
	end
	--[[ Only orders a sync has named. Before the first one there is nothing to
	     say how far any of them had already got. ]]
	if questOrder then
		count(todaysQuests(), state.quests, false)
	end
	if weekOrder then
		count(thisWeeksQuests(), state.weekly, true)
	end

	local xp = field + ordersXp
	--[[ Both ends from state.xp, so the levels counted between them are the ones
	     this XP crosses even if the Level attribute has moved ahead of the last
	     sync. ]]
	local from = ProgressionConfig.resolve(state.xp)
	local level, into, cost = ProgressionConfig.resolve(state.xp + xp)
	local scrip = ordersScrip
	for crossed = from + 1, level do
		scrip += ProgressionConfig.scripForLevel(crossed)
	end

	return {
		xp = xp,
		field = field,
		ordersXp = ordersXp,
		ordersScrip = ordersScrip,
		orders = orders,
		levels = math.max(level - from, 0),
		level = level,
		into = into,
		cost = cost,
		scrip = scrip,
		marks = pendingMarks(),
		live = liveCounts(),
	}
end

--[[ The next tier and what it costs, or nil once the track is finished. One
     call rather than two so a panel cannot draw tier 7's name over tier 8's
     price. ]]
function ProgressionController:nextTier(): (ProgressionConfig.PassTier?, number)
	local wanted = state.passTier + 1
	local reward = ProgressionConfig.PassTrack[wanted]
	if not reward then
		return nil, 0
	end
	return reward, ProgressionConfig.passCost(wanted)
end

--[[ Today's login-streak row: the streak it would become, the rung of the
     seven-day cycle, and what claiming pays. Returned as the stored table
     rather than copied — the panel reads it and never writes it, the same
     arrangement questView already relies on. ]]
function ProgressionController:getLogin()
	return state.login
end

--[[ Whether the CLAIM button on the streak card should be live. Both halves
     matter: the server says there is something owed, and no request of ours is
     already in flight. ]]
function ProgressionController:canClaimLogin(): boolean
	return state.ready and state.login.pending and not self:isLoginPending()
end

function ProgressionController:isLoginPending(): boolean
	-- Expires for the same reason the pass claim's does: a dropped remote must
	-- not cost the player the button for the rest of the session.
	if state.loginPending and os.clock() - state.loginAt > CLAIM_TIMEOUT then
		state.loginPending = false
	end
	return state.loginPending
end

function ProgressionController:canClaim(): boolean
	local reward, cost = self:nextTier()
	return reward ~= nil and not state.claimPending and state.scrip >= cost
end

function ProgressionController:isClaimPending(): boolean
	--[[ Expired rather than stuck. A claim whose answer never arrived must give
	     the button back; the server is the only thing that can actually spend
	     the Scrip, so the worst case of a timeout is a second request it
	     refuses. ]]
	if state.claimPending and os.clock() - state.claimAt > CLAIM_TIMEOUT then
		state.claimPending = false
	end
	return state.claimPending
end

-- ── asking ──────────────────────────────────────────────────────────────────

--[[ Asks the server for all of this again. A screen that says CLAIMED, or draws
     a day's orders, can be left open or left behind through midnight UTC, when
     every one of those changes without anybody having done anything. ]]
function ProgressionController:ask()
	local now = os.clock()
	if now - state.askedAt < ASK_COOLDOWN then
		return
	end
	state.askedAt = now
	Remotes.Event.RequestProgression:FireServer()
end

function ProgressionController:claim(): boolean
	if not self:canClaim() then
		return false
	end
	state.claimPending = true
	state.claimAt = os.clock()
	Remotes.Event.ClaimPassTier:FireServer()
	ProgressionController.changed:fire()
	return true
end

--[[ Asks for today's login reward. Predicts nothing at all — not the money,
     not the streak, not even that the button should go out — because the server
     answers with a full sync either way, including when it refuses. ]]
function ProgressionController:claimLogin(): boolean
	if not self:canClaimLogin() then
		return false
	end
	state.loginPending = true
	state.loginAt = os.clock()
	Remotes.Event.ClaimDailyLogin:FireServer()
	ProgressionController.changed:fire()
	return true
end

--[[ Wears a claimed reward. Not predicted locally: the attribute is what every
     other player's screen reads, and a name that changed here and nowhere else
     is a lie only this client can see. ]]
function ProgressionController:setWorn(kind: string, id: string)
	if kind ~= "Callsign" and kind ~= "Accent" then
		return
	end
	Remotes.Event.SetWornReward:FireServer(kind, id)
end

-- ── receiving ───────────────────────────────────────────────────────────────

--[[
	Takes a sync's lifetime row and turns what moved into feats.

	The first row of the session is only a baseline: a join is not an
	achievement, and a client cannot tell a rung passed a minute ago from one
	passed last year by looking at one row. Every later row is compared with the
	last, so whichever sync first carries a round's fold is the one that
	announces it, normally the one awardRound sends just ahead of the award.
	A sync without a lifetime row (a server older than this client) changes
	nothing rather than reading as a row of zeroes.
]]
local function takeLifetime(lifetime: any)
	if typeof(lifetime) ~= "table" then
		return
	end
	local row: { [string]: number } = {}
	for key in lifetime do
		if typeof(key) == "string" then
			row[key] = ProgressionConfig.statOf(lifetime, key)
		end
	end
	if state.hasLifetime then
		local now = os.clock()
		for _, beaten in RecordConfig.beaten(state.lifetime, row) do
			state.records[beaten.stat] = {
				stat = beaten.stat,
				value = beaten.value,
				label = beaten.label,
				short = beaten.short,
				t = now,
			}
		end
		for _, crossing in RecordConfig.crossed(state.lifetime, row) do
			local title = RecordConfig.titleAt(crossing.stat, crossing.at)
			--[[ Not frozen, unlike a pending mark: takeFeats hands each one over
			     and keeps no copy, so the caller owns it. ]]
			table.insert(state.feats, {
				stat = crossing.stat,
				at = crossing.at,
				label = RecordConfig.label(crossing.stat, crossing.at),
				title = title,
				t = now,
			})
			state.newMark = true
			if title then
				state.newTitle = true
			end
		end
	end
	state.lifetime = table.freeze(row)
	state.hasLifetime = true
end

--[[ A list of { id, progress } out of a sync, into `counters`. Returns the ids
     in the server's order, or nil when the sync did not say. ]]
local function takeOrders(list: any, counters: { [string]: number }): { string }?
	table.clear(counters)
	if typeof(list) ~= "table" then
		return nil
	end
	local order: { string } = {}
	for _, entry in list do
		if typeof(entry) == "table" and typeof(entry.id) == "string" then
			counters[entry.id] = tonumber(entry.progress) or 0
			table.insert(order, entry.id)
		end
	end
	return order
end

-- THE LONG NIGHT and the mission sheets out of a sync. Replaced whole, like the rest: what is not sent is not there.
local function takeStreet(payload: any)
	-- Only in Studio, and only while a season is tried out before its day: this side has a copy of the config of its own.
	if RunService:IsStudio() and typeof(payload.seasonStartsAt) == "number" then
		SeasonConfig.StartsAt = payload.seasonStartsAt
	end
	local season = payload.season
	state.season = if typeof(season) == "table" and typeof(season.id) == "string"
		then {
			id = season.id,
			watts = math.max(math.floor(tonumber(season.watts) or 0), 0),
			taken = math.max(math.floor(tonumber(season.taken) or 0), 0),
			bought = math.max(math.floor(tonumber(season.bought) or 0), 0),
			endsAt = math.max(math.floor(tonumber(season.endsAt) or 0), 0),
		}
		else nil
	local sheets: { [string]: { [string]: boolean } } = {}
	if typeof(payload.sheets) == "table" then
		for map, stamps in payload.sheets do
			if typeof(map) == "string" and typeof(stamps) == "table" then
				local kept: { [string]: boolean } = {}
				for id, there in stamps do
					if typeof(id) == "string" and there == true then
						kept[id] = true
					end
				end
				sheets[map] = kept
			end
		end
	end
	state.sheets = sheets
end

local function onSynced(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	state.ready = true
	state.degraded = payload.degraded == true
	state.xp = tonumber(payload.xp) or state.xp
	state.level = tonumber(payload.level) or state.level
	state.into = tonumber(payload.into) or 0
	state.cost = tonumber(payload.cost) or ProgressionConfig.xpForLevel(state.level)
	state.scrip = tonumber(payload.scrip) or state.scrip
	state.passTier = tonumber(payload.passTier) or state.passTier
	takeLifetime(payload.lifetime)
	local favourite = payload.favourite
	state.favourite = if typeof(favourite) == "table"
			and typeof(favourite.id) == "string"
			and ProgressionConfig.statOf(favourite, "kills") > 0
		then { id = favourite.id, kills = ProgressionConfig.statOf(favourite, "kills") }
		else nil

	-- Replaced on every sync, with the orders they name.
	state.day = if typeof(payload.day) == "number" and payload.day == payload.day
		then math.floor(payload.day)
		else nil
	state.week = if typeof(payload.week) == "number" and payload.week == payload.week
		then math.floor(payload.week)
		else nil
	questOrder = takeOrders(payload.quests, state.quests)
	weekOrder = takeOrders(payload.weekly, state.weekly)

	takeStreet(payload)

	--[[ A sync is the server's answer to everything outstanding, including a
	     claim. Clearing it here rather than only in the award handler means a
	     dropped ProgressionAwarded still frees the button. ]]
	state.claimPending = false
	state.loginPending = false

	--[[ Replaced wholesale rather than merged. A field the server stopped
	     sending must not survive as whatever it was last set to — and `pending`
	     is exactly the field where a stale true would light a button the server
	     is about to refuse. ]]
	local login = payload.login
	if typeof(login) == "table" then
		state.login = {
			streak = math.max(math.floor(tonumber(login.streak) or 0), 0),
			pending = login.pending == true,
			day = math.max(math.floor(tonumber(login.day) or 1), 1),
			dollars = math.max(math.floor(tonumber(login.dollars) or 0), 0),
			scrip = math.max(math.floor(tonumber(login.scrip) or 0), 0),
		}
	end
	ProgressionController.changed:fire()
end

--[[ This client's own row out of the broadcast. Everybody else's is ignored:
     the only thing this table feeds is the live half of a quest number and the
     pending XP, and both are by definition about this player.

     Taken only inside the round window (inRoundWindow), and left alone outside
     it rather than cleared, so the quest bars hold their live part from the
     round's end until the award folds it into the committed half. The award
     clears the row and nothing after it can refill it: every broadcast between
     then and the next round's first wave is refused here. ]]
local function onStats(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if not inRoundWindow() then
		return
	end
	local row = payload[player.Name]
	if typeof(row) ~= "table" then
		return
	end
	table.clear(state.round)
	for key, value in row do
		if typeof(key) == "string" and typeof(value) == "number" and value == value then
			state.round[key] = value
		end
	end
	noteBody()
	state.live = ProgressionController:isLive()
	ProgressionController.changed:fire()
end

local function readAttributes()
	local level = Attributes.get(player, PA.Level, nil)
	if typeof(level) == "number" then
		state.level = math.max(math.floor(level), 1)
	end
	local scrip = Attributes.get(player, PA.Scrip, nil)
	if typeof(scrip) == "number" then
		state.scrip = math.max(math.floor(scrip), 0)
	end
	state.callsign = tostring(Attributes.get(player, PA.Callsign, "") or "")
	state.accent = tostring(Attributes.get(player, PA.Accent, "") or "")
end

--[[ Asks once a day, just after midnight UTC, by the server's clock: today's
     orders, today's claim and the menu's DAILY READY turn up by themselves for
     somebody who has left the game sitting. ]]
local function watchMidnight()
	while true do
		local period = ProgressionConfig.QuestPeriod
		task.wait(period - Workspace:GetServerTimeNow() % period + MIDNIGHT_GRACE)
		ProgressionController:ask()
	end
end

--[[ Forgets the round: its live row and the marks it had passed. Called when a
     new round starts and when a round's award lands, the two moments the live
     half stops being anything the committed half does not already hold. ]]
local function resetRound()
	table.clear(state.round)
	table.clear(state.marks)
end

--[[ Fires `changed` when pendingRound's answer can move without a StatsUpdated
     to say so: the round went live or stopped being live (a round that ends
     sends no broadcast), the wave moved under a live round (WaveReached is
     part of the field XP), or `force`, for a new round wiping the live row. ]]
local function noteLive(force: boolean)
	noteBody()
	local live = ProgressionController:isLive()
	if force or live or live ~= state.live then
		state.live = live
		ProgressionController.changed:fire()
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function ProgressionController:init()
	trove:connect(Remotes.Event.ProgressionSynced.OnClientEvent, onSynced)
	trove:connect(Remotes.Event.StatsUpdated.OnClientEvent, onStats)

	trove:connect(Remotes.Event.ProgressionAwarded.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		state.claimPending = false
		state.loginPending = false
		if payload.kind == "Round" then
			--[[ The round just went into the profile. The live half of every
			     quest number is now ALSO in the committed half, and leaving it
			     here would draw the round twice — a bar that jumps to double on
			     the results screen and then quietly halves when the next round
			     resets the stats broadcast. onStats refuses every row from here
			     to the next round's first wave, so nothing puts it back. ]]
			resetRound()
		end
		ProgressionController.awarded:fire(payload)
		ProgressionController.changed:fire()
	end)

	--[[ A new round wipes the live row as it starts, as well as at the award: a
	     player who was owed no award (or whose award never arrived) must not
	     carry last round's row into this one's quest bars. Prep publishes
	     WaveIndex 0 before RoundState, so the round is not live again until its
	     first wave, and that wave's own broadcast refills the row. ]]
	trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		local starting = Attributes.get(Workspace, GA.RoundState, ROUND.Lobby) == ROUND.Starting
		if starting then
			resetRound()
			state.inIt = false
		end
		noteLive(starting)
	end)
	trove:connect(Workspace:GetAttributeChangedSignal(GA.WaveIndex), function()
		noteLive(false)
	end)
	-- A moment behind it: whether that wave was one alone.
	trove:connect(player:GetAttributeChangedSignal(PA.AloneWave), function()
		noteLive(false)
	end)
	--[[ Walking out, picking a mode again, and being handed a body or a side all
	     move isLive with no broadcast to say so. ]]
	for _, name in { PA.LeftMatch, PA.State, PA.VersusRole } do
		trove:connect(player:GetAttributeChangedSignal(name), function()
			local was = state.live
			noteBody()
			if ProgressionController:isLive() ~= was then
				noteLive(false)
			end
		end)
	end

	for _, name in { PA.Level, PA.Scrip, PA.Callsign, PA.Accent } do
		trove:connect(player:GetAttributeChangedSignal(name), function()
			readAttributes()
			ProgressionController.changed:fire()
		end)
	end
end

function ProgressionController:start()
	--[[ Both halves of the same race ProfileController describes: progression can
	     land before this client was listening, so ask once — and the attributes
	     may already be set, so read them once. ]]
	readAttributes()
	noteLive(false)
	self:ask()
	trove:add(task.spawn(watchMidnight))
	ProgressionController.changed:fire()
end

function ProgressionController:destroy()
	trove:destroy()
end

Registry.register("ProgressionController", ProgressionController)

return ProgressionController
