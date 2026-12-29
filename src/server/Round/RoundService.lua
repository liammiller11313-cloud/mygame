--!nonstrict
--[[
	RoundService — the fifteen minutes.

	A round is a fixed schedule: fifteen seconds of prep, then fifteen waves with a
	breather after each, totalling exactly GameModeConfig.Classic.TotalDuration.
	This service owns that clock and nothing else. It does not decide what spawns
	or where — the Director does, and keeps every bit of its intelligence — it
	decides WHEN pressure happens and hands the Director the budget it is allowed
	to spend inside each wave.

	── THE SCHEDULE IS ABSOLUTE ────────────────────────────────────────────────
	Every phase boundary is computed from the round's start time and
	GameModeConfig's own numbers, never accumulated tick by tick. A hitched
	server, a long LoadCharacter, a tick that lands 200ms late — none of them can
	push the finale out of place, because wave 15 starts when the clock says so
	and not when the previous phase happens to notice it is done.

	That is also why FL_WaveEndsAt and FL_RoundEndsAt are absolute
	workspace:GetServerTimeNow() stamps rather than remaining seconds. The client
	subtracts its own synchronised clock and renders a perfectly smooth countdown
	from a value that only changes when the phase does. A timer ticked over a
	remote would cost sixty messages a second to be less accurate.

	── THE BREATHER IS LOAD-BEARING ────────────────────────────────────────────
	It is not dead time between waves; it is the reason the next wave lands. Ammo
	comes back, the map restocks on a roll, and the dead come back at
	RespawnHealth. What does NOT happen is a free pickup for anyone who is down —
	being incapacitated has to stay expensive or the horde stops being frightening
	and starts being scenery. GameModeConfig.Classic.BreatherHealsIncapped is the
	switch, and it is off.

	── CALLOUTS ────────────────────────────────────────────────────────────────
	Nothing else on the server fires Remotes.Event.Subtitle. This service is its
	producer: waves, bosses, the last thirty seconds, teammates going down, and
	how the round ended. The client SubtitleController owns queueing and speaker
	colour; all that is sent is a speaker, a line, and how long it should hold.

	The random events have things to say too — a radio transmission, a supply
	drop's location — and they ASK, through `announce` below, rather than firing
	the remote themselves. One producer is worth keeping: it is what lets the
	queueing, the pacing and the speaker colours stay one problem instead of two.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local EveryManConfig = require(Shared.Config.EveryManConfig)
local ClassicConfig = require(Shared.Config.ClassicConfig)
local GameConfig = require(Shared.Config.GameConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local MapConfig = require(Shared.Config.MapConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local ModifierConfig = require(Shared.Config.ModifierConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)

-- Campaign's wave schedule: Classic's waves 1 to 14, then overtime, then the finale.
local Ladder = require(script.Parent.Campaign.Ladder)
local LeaveMatch = require(script.Parent.LeaveMatch)
-- And who the ready gate waits for because the film before it is still on their screen.
local Intro = require(script.Parent.Campaign.Intro)
-- And whether this one is somebody's first, with nobody else in it.
local FirstRound = require(script.Parent.FirstRound)
local Habits = require(script.Parent.Parent.Security.Habits)

local CLASSIC = GameModeConfig.Classic
--[[ The third mode. Every Campaign line in this file sits behind
     `mode == CAMPAIGN`, or asks campaignService() below, which answers nil
     in every other mode; Classic and Versus run exactly as they always have. ]]
local CAMPAIGN = GameModeConfig.Modes.Campaign
--[[ The fourth. EveryManService knows its rules; every line of it here asks everyMan() below,
     which answers nil in every other mode. ]]
local EVERYMAN = GameModeConfig.Modes.EveryMan

--[[ The four values of Attributes.Game.WavePhase. "Over" covers both the lobby
     and the result screen: it answers "what is the wave doing", and
     FL_RoundState is what answers "what is the round doing". ]]
local PHASE = table.freeze({
	Prep = "Prep",
	Active = "Active",
	Breather = "Breather",
	Over = "Over",
})

--[[ DirectorService's music vocabulary. These strings are its contract with
     MusicController; RoundService borrows two of them so that a wave landing and
     a breather starting move the music, and defines none of its own. ]]
local DIRECTOR_EVENT = table.freeze({
	HordeIncoming = "HordeIncoming",
	Calm = "Calm",
})

--[[ 4Hz. The only thing this loop does is notice that a deadline has passed and
     that the team is still alive; the countdown itself is drawn client-side from
     an absolute stamp, so asking sixty times a second would buy nothing but a
     quarter of a second of announcement latency nobody can perceive. ]]
local TICK_INTERVAL = 0.25

--[[ How long before the end of the round the finale callout goes out. Long
     enough that a team can decide to fall back to a corner, short enough that it
     still reads as "nearly there" rather than as a countdown. ]]
local FINAL_WARNING = 30

--[[ Bosses in the same wave are requested this far apart. Two Tanks asked for in
     the same frame get placed against the same sight lines and arrive shoulder
     to shoulder through one doorway, which is a wall, not a set piece. ]]
local BOSS_STAGGER = 3

--[[ The one source of chance in the wave schedule. Its own generator rather than
     math.random so nothing else in the round can perturb the sequence of bosses
     a server hands out, and so a future "seeded round" only has to reseed here. ]]
local bossRng = Random.new()

--[[ How long the prep waits for the bodies the round starts with. Long enough
     for nearly every avatar. Now and then Roblox takes most of a minute over
     one, or never finishes it, and that must cost one player their prep and
     not everybody theirs. ]]
local BODY_PATIENCE = 5
--[[ And the longest a round may take to set itself up, map and bodies both,
     before its clock runs whatever has happened: one whose setting up failed
     must not stand still for good. ]]
local SETUP_LIMIT = 90

-- From the send-home after a poster to the lobby having the server back.
local HOME_GAP = 2

-- Subtitle dwell times. SubtitleController clamps these; they are the intent.
local SAY_ANNOUNCE = 3.2
local SAY_CALLOUT = 2.2
-- And the rank of a line somebody has to see as it happens.
local URGENT = 2

--[[ "X has left the match." at most this often per player. Leaving is only
     announced when somebody really left, and coming back costs a RequestMode,
     but a client alternating the two could still fill everyone's four-line
     subtitle queue and push the callouts that matter off it. Weak-keyed, so a
     player who leaves the server takes their entry with them. ]]
local LEAVE_ANNOUNCE_COOLDOWN = 10
local leaveAnnouncedAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

local RoundService = {}

--[[ (index: number, definition: WaveDefinition) ]]
RoundService.waveChanged = Signal.new()
--[[ (isBreather: boolean, index: number) ]]
RoundService.phaseChanged = Signal.new()
--[[ (outcome: string) — Enums.RoundState.Victory or .TeamWipe ]]
RoundService.roundEnded = Signal.new()

local serviceTrove = Trove.new()
local random = Random.new()

-- ── round state ─────────────────────────────────────────────────────────────
local mode = GameModeConfig.DefaultMode
local roundState = Enums.RoundState.Lobby
--[[ Map the next round will load, decided by the vote as the last one ended. ]]
local pendingMap = ""
local phase = PHASE.Over
local waveIndex = 0

local startedAt = 0 -- absolute server time the prep window opened
local roundEndsAt = 0 -- absolute server time the schedule runs out
local phaseEndsAt = 0 -- absolute server time the current phase ends

local schedule: { any } = {}
local cursor = 0
local generation = 0 -- invalidates every delayed callback from an older round
--[[ How long a round that is setting itself up (startRound: the map, then a body
     for everybody) is waited for. Nothing on its clock runs until then; 0 once
     its prep has begun, and between rounds. ]]
local settleBy = 0
local bodiesOut = false -- startRound has asked for a body for everybody in the match

--[[ The round's one condition, or nil. Kept alongside the attribute so this
     file can announce it and read its flags without a lookup per wave; the
     ATTRIBUTE is what every other file reads. ]]
local activeModifier: any = nil

--[[ Campaign's hold on the clock. A Campaign round has no fifteen-minute
     end: its schedule is the Ladder, extended as it runs, until power-on
     replaces the rest of it with the finale's three waves; when the last of
     those ends with the team alive the round holds still for the escape
     cutscene, and CampaignService ends it. All four are reset with every
     round and mean nothing in any other mode. ]]
local campaignFinale = false -- the finale's waves have replaced the ladder
local campaignCutsceneAt = 0 -- serverNow() the round began holding for the cutscene, 0 none
local lastBudget: { any }? = nil -- the last setWaveBudget arguments and its headcount, for refreshBudget
local lastLine: { any }? = nil -- { kind, entry, seconds } the objective line was last composed from
--[[ Who LEAVE MATCH took out of the round running now, with a body or a corpse
     to their name. Leaving is final for the round: they can watch the rest of
     it, and letIn never puts them back, where a fresh body would be a heal,
     and their spent lives back, for a trip to the menu. By UserId, so that
     leaving the server as well changes nothing. Classic and Campaign only
     (Versus keeps a roster of its own), cleared as each round starts. ]]
local leavers: { [number]: boolean } = {}
--[[ And what somebody had spent of it when their connection dropped, or when
     they quit the game: the lives gone, the falls, whether they lay dead, and
     how many breathers the round had had by then. A lost signal is not a
     decision, so back on the same server they join the team again at the next
     breather, with what they had left (letIn, _dropIn). `fresh`: they went
     while the map was loading, or in the prep, before the round had cost them
     anything. They are put back all the same, and at full health. By UserId,
     because a rejoin is a new Player with a new record, and nothing else would
     remember. Classic and Campaign only, cleared as each round starts. ]]
type Spent = { fresh: boolean, deaths: number, falls: number, dead: boolean, breathers: number }
local dropped: { [number]: Spent } = {}
local breathers = 0 -- how many this round has begun
--[[ Whose coming the team has been told of this round (letIn), by UserId. Once
     each: somebody going back and forth to the menu must not fill four
     people's subtitles. Once more after each time they drop out of the server,
     which the team is told as well. ]]
local heralded: { [number]: boolean } = {}
--[[ Whom the end of a round sends back to the main menu once the poster has
     had its seconds (see endRound). After a Campaign round, everybody without
     LeftMatch as it ended: the team and its watchers, and also anybody who
     has sat in the menu since joining without ever picking a mode, which
     costs them nothing (picking clears the flag). After a wipe in the other
     modes, the same less anybody still asking to play (asksToPlay). In every
     mode, less anybody who sends LeaveMatch or picks a mode before then
     (onModePicked). RETURN and PLAY AGAIN on the poster both send LeaveMatch,
     and PLAY AGAIN's pick follows it: sending that player home a few seconds
     later would undo the one choice anybody made. Filled in endRound, emptied
     when spent. Weak-keyed. ]]
local homeward: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any

--[[ CampaignService, in a Campaign round, and nil in every other. Every call
     this file makes into it goes through here, so outside Campaign none is
     made at all. ]]
local function campaignService(): any
	return if mode == CAMPAIGN then Registry.find("CampaignService") else nil
end

-- The same for EVERY MAN FOR THEMSELVES.
local function everyMan(): any
	return if mode == EVERYMAN then Registry.find("EveryManService") else nil
end

--[[ Where Campaign puts a survivor coming back at a breather: beside the lit
     light tower nearest the team. Nil when none is lit, or outside Campaign,
     and the map's own spawn is used as before. ]]
local function campaignSpot(slot: number): CFrame?
	local campaign = campaignService()
	if campaign and typeof(campaign.getRespawnCFrame) == "function" then
		local ok, spot = pcall(campaign.getRespawnCFrame, campaign, slot)
		if ok and typeof(spot) == "CFrame" then
			return spot
		end
	end
	return nil
end

--[[ Whether this round takes people in once its first wave has started:
     Classic's and Campaign's do (Campaign's unless
     CampaignConfig.Join.DropInAtBreather is off). Never Versus's, where
     VersusService puts a late arrival on a side the moment they join. ]]
local function takesLateArrivals(): boolean
	if mode == CAMPAIGN then
		return CampaignConfig.Join.DropInAtBreather == true
	end
	-- Its first stage has cost nobody anything yet, and nobody waits for a breather: there are none.
	if mode == EVERYMAN then
		return waveIndex <= 1
	end
	return mode == GameModeConfig.Modes.Classic
end

--[[ When somebody who is watching can next join the team: at the next
     "breather", or as the next "wave" starts, in Campaign's finale, which has
     no breathers. Nil once the last wave of either is under way. (Campaign's
     ladder is extended as it runs, so it always has another breather on it.) ]]
local function nextWayIn(): string?
	for index = cursor + 1, #schedule do
		local entry = schedule[index]
		if entry.phase == PHASE.Breather then
			return "breather"
		elseif entry.finale then
			return "wave"
		end
	end
	return nil
end

--[[ Whether going now, by any road, is going with something already spent: any
     body once the first wave is under way, and in the prep only one already
     hurt, downed or dead there. The prep is not always free of it: a molotov
     or a pipe bomb hurts its own thrower, and the void kills. Otherwise nothing
     can be had back before wave 1, and somebody who goes in the prep (or
     while the round is still spawning, when every body is about to be made new
     anyway) is given a new one at full health if they return. Read off the
     attributes SurvivorService publishes, and before leaveRound takes the
     body. ]]
local function hasSpent(player: Player): boolean
	if phase == PHASE.Active or phase == PHASE.Breather then
		return true
	end
	return phase == PHASE.Prep
		and (
			(player:GetAttribute(Attributes.Player.Health) or 0) < GameConfig.Survivor.StartHealth
			or (player:GetAttribute(Attributes.Player.IncapCount) or 0) > 0
			or (player:GetAttribute(Attributes.Player.Deaths) or 0) > 0
		)
end

--[[ Whether this player is one of a Versus round's infected. SurvivorService
     keeps no record of them and reports Spectating, which everywhere else
     means "not in this round", so whatever tests for that asks this first. ]]
local function playsInfected(player: Player): boolean
	return mode == GameModeConfig.Modes.Versus
		and player:GetAttribute(Attributes.Player.VersusRole) == Enums.Team.Infected
end

--[[ Whether this player is still waiting to play: they have picked a mode
     since this round began and have no body in it. They were told they join at
     the next breather, or that they are in the next round, so a wipe that sends
     the team home leaves them be, and their pick starts the next one. (A pick
     from before the round needs no keeping: the round was the answer to it.) ]]
local function asksToPlay(player: Player): boolean
	local survivors = Registry.find("SurvivorService")
	local matchmaking = Registry.find("MatchmakingService")
	if not survivors or not matchmaking or typeof(matchmaking.hasPicked) ~= "function" then
		return false
	end
	local ok, picked = pcall(matchmaking.hasPicked, matchmaking, player)
	return ok
		and picked == true
		and survivors:getState(player) == Enums.SurvivorState.Spectating
		and not playsInfected(player)
end

--[[
	The pre-round ready gate.

	`holdUntil` is an absolute stamp: the latest moment wave 1 will wait. While
	the hold is on, `_step` pushes startedAt forward instead of advancing the
	schedule — which freezes the ROUND rather than pausing a phase, so every
	wave, the boss, and the round's own end time all move together and none of
	the arithmetic downstream has to know the gate exists.

	`holdSince` is the last moment that shift was applied. The push is computed
	from the gap between steps rather than accumulated per frame, so a server
	hitch during the hold does not quietly eat seconds off the round.
]]
--[[ When the round's clock stopped, or 0. Owned by PauseService, which decides
     WHETHER a pause is allowed; this only knows how to hold the schedule still
     while one is on. ]]
local pausedSince = 0

local holdUntil = 0
local holdSince = 0

--[[ False until every module's start() has run. _startIfReady refuses to do
     anything before then; see the comment there for why that matters. ]]
local bootComplete = false

local sawLivingSurvivor = false
--[[ When the team stopped being able to recover, or 0 while it still can. The
     wipe is declared CLASSIC.TeamWipeGrace after this rather than on the frame
     it happens — see _checkWipe. ]]
local downSince = 0
local warnedFinal = false
local accumulator = 0
-- When the round last said a line of its own, for whoever would rather not talk over it: see quietFor.
local spokeAt = -math.huge
-- And until when everything it has said is being read, one line after the other: see captionLeft.
local captionsUntil = 0

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[RoundService] " .. message)
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

--[[ Attributes replicate on write, so writing a value that has not changed is
     pure network cost for every client in the server. ]]
local function setGameAttribute(name: string, value: any)
	if Workspace:GetAttribute(name) ~= value then
		Workspace:SetAttribute(name, value)
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Presentation
-- ════════════════════════════════════════════════════════════════════════════

--[[ The game's own voice. `speaker` is a player's name when a survivor is the
     one saying it — SubtitleController draws that name in their identity colour
     — and "" for a line that belongs to nobody in particular. `rank` is URGENT for
     somebody in trouble, whose words do not wait their turn. ]]
local function say(speaker: string, text: string, duration: number?, rank: number?)
	local seconds = duration or SAY_CALLOUT
	spokeAt = serverNow()
	captionsUntil = math.max(captionsUntil, spokeAt) + seconds
	Remotes.Event.Subtitle:FireAllClients({
		speaker = speaker,
		text = text,
		duration = seconds,
		rank = rank,
	})
end

local function broadcastDirectorEvent(kind: string, payload: any?)
	Remotes.Event.DirectorEvent:FireAllClients({ kind = kind, payload = payload })
end

local function playUi(definition: any)
	local audio = Registry.find("AudioService")
	if not audio then
		return
	end
	for _, player in Players:GetPlayers() do
		audio:playForPlayer(player, definition)
	end
end

--[[ The objective line belongs to LevelService — it owns the attribute and the
     remote — so the round supplies the words and never writes the field. ]]
local function setObjective(text: string)
	local level = Registry.find("LevelService")
	if level and typeof(level.setObjective) == "function" then
		level:setObjective(text)
	end
end

--[[
	Campaign's objective line. Classic and Versus never call this.

	This file stays the line's only writer and Classic's strings are untouched;
	CampaignService only supplies the CLAUSE, what the team is meant to be doing
	right now ("put the fuse in light tower 1", "switch on the radio mast"), lowercase.
	The line is that goal and nothing more: `Gear up — <clause>` when the gate
	lets go, and `<Clause>` alone through every wave, breather and finale wave
	and the cutscene. The wave box and the centre countdown carry the live
	numbers, so the line never repeats the wave box's count, never freezes a
	breather's seconds under the countdown, and only changes (and HudController
	only punches it in) when the goal does. With no clause it falls back to the
	ladder's own words, which do count: `Wave <n> — <name>`, `Regroup — wave
	<n+1> in <s> seconds` and `Hold on · finale <k>/3`. `n` is the rung, the
	true count of waves fought.
]]
local function campaignLine(kind: string, entry: any, seconds: number?): string
	local campaign = campaignService()
	local clause = nil
	if campaign and typeof(campaign.getClause) == "function" then
		local ok, text = pcall(campaign.getClause, campaign)
		clause = if ok and typeof(text) == "string" and text ~= "" then text else nil
	end
	if kind == "release" then
		return if clause then "Gear up — " .. clause else "Gear up — the first wave is coming"
	elseif clause then
		return string.upper(string.sub(clause, 1, 1)) .. string.sub(clause, 2)
	end
	local rung = if entry then entry.rung or entry.index else 0
	if kind == "wave" then
		if entry and entry.finale then
			return string.format("Hold on · finale %d/3", entry.finale)
		end
		local name = if entry and entry.wave then entry.wave.name else ""
		return string.format("Wave %d — %s", rung, name)
	elseif kind == "breather" then
		return string.format("Regroup — wave %d in %d seconds", rung + 1, seconds or 0)
	end
	return ""
end

-- ════════════════════════════════════════════════════════════════════════════
--  Driving the Director
--
--  The Director keeps every bit of its intelligence: the intensity model, the
--  refusal to spawn inside somebody's field of view, health-weighted item
--  placement. All that changes is that its population and special budgets now
--  come from the wave instead of from its own pacing. Nothing here spawns
--  anything itself.
-- ════════════════════════════════════════════════════════════════════════════

--[[
	Hands the Director the ceiling for this phase.

	`populationScale` and `spawnRateScale` multiply its own per-pacing-state
	target and spawn rate; `maxSpecialsAlive` and `specialInterval` replace
	DirectorConfig.Specials outright, and zero specials means zero.

	A breather is handed a scale of 1, and it is `isBreather` that says what it is: the
	Director drops to Relax and sends nobody, neither horde nor special. What is left of
	the wave is still about, and that is enough: the calm is for reloading, not for
	eating a Hunter, and the quiet is what makes the next howl worth hearing.
]]
local function setWaveBudget(
	populationScale: number,
	spawnRateScale: number,
	maxSpecials: number,
	specialInterval: number,
	isBreather: boolean,
	headcount: number? -- refreshBudget's: the one the running phase started with
)
	local director = Registry.find("DirectorService")
	if not director then
		return
	end
	if typeof(director.setWaveBudget) ~= "function" then
		warnOnce(
			"nobudget",
			"DirectorService has no setWaveBudget(budget) — waves cannot scale population or "
				.. "specials, so the Director is running its own pacing inside the wave clock"
		)
		return
	end

	-- A fresh table per phase change (roughly fifteen a round, never in a hot
	-- path), because the Director is entitled to hold on to the one it is given.
	--[[ The round's modifier, applied HERE rather than inside the Director. This
	     is the one place a wave's numbers cross from the schedule into the thing
	     that spends them, so a modifier that scales the horde only has to be
	     right once — and the Director keeps its own clamps, which is what stops
	     DOUBLE SPAWN asking for more Commons than the roster can produce. ]]
	--[[
		And how many people are actually here.

		Applied in the same place and for the same reason the modifier is: this
		is the one seam a wave's numbers cross on their way to the thing that
		spends them, so a scale that has to be right has to be right once.

		Every number in the wave table is written against a full team of four.
		GameModeConfig.Headcount says what each other number of players gets of
		it. Read once at the top of each phase, so somebody joining or leaving
		moves the next one and never the wave that is running.

		Counted off the ROSTER rather than off who is still upright. Scaling on
		the living would soften the round the moment somebody went down, which
		pays a team for losing people.
	]]
	--[[ The ROSTER is SurvivorService's to count: whoever is in the fight,
	     dead or alive, and not whoever is connected. A player sitting in the
	     menu used to scale the wave as if they were in it. ]]
	local survivors = Registry.find("SurvivorService")
	-- (In EVERY MAN FOR THEMSELVES whoever is still in: SurvivorService counts the ones who are out as well.)
	local rivals = everyMan()
	local roster = headcount
		or (if rivals then rivals:stillIn() else nil)
		or (
			if survivors and typeof(survivors.getRosterCount) == "function"
				then survivors:getRosterCount()
				else #Players:GetPlayers()
		)
	local crew = GameModeConfig.headcountRow(roster)
	-- Kept for refreshBudget, which re-applies it when Campaign's dark spreads.
	if mode == CAMPAIGN or rivals then
		lastBudget = { populationScale, spawnRateScale, maxSpecials, specialInterval, isBreather, roster }
	end

	--[[ And Campaign's dark spreading: every light tower that has been lit and
	     is out again leans on the horde a little harder (CampaignService
	     .getPressureScale). Exactly 1 and 1 in every other mode, and x * 1 is
	     x, so Classic's numbers are the same to the last bit. ]]
	local darkPopulation, darkSpawn = 1, 1
	local campaign = campaignService()
	if campaign and typeof(campaign.getPressureScale) == "function" then
		local ok, population, spawn = pcall(campaign.getPressureScale, campaign)
		if ok and typeof(population) == "number" and typeof(spawn) == "number" then
			darkPopulation, darkSpawn = population, spawn
		end
	end

	director:setWaveBudget({
		populationScale = populationScale
			* ModifierConfig.populationScale(Workspace)
			* crew.population
			* darkPopulation,
		spawnRateScale = spawnRateScale
			* ModifierConfig.spawnRateScale(Workspace)
			* crew.spawnRate
			* darkSpawn,
		--[[ Floored at one. A wave that declared specials must be able to send
		     one of them, or a solo round quietly loses the entire special
		     roster and becomes a Common simulator. ]]
		maxSpecialsAlive = if maxSpecials > 0
			then math.max(1, math.floor(maxSpecials * crew.specials + 0.5))
			else 0,
		--[[ DIVIDED: this is seconds between specials, so a crew factor below one
		     has to make the gap longer rather than shorter. ]]
		specialInterval = specialInterval / math.max(crew.specialPace, 0.05),
		waveIndex = waveIndex,
		isBreather = isBreather,
		headcount = roster,
	})
end

--[[ Spawning on and off wholesale. Prep, the lobby and the scoreboard are all
     "not playing"; a breather is NOT — that is a budget, because the Director is
     still reading the team, and sends nobody because it is told that it is one. ]]
local function setDirectorActive(active: boolean)
	local director = Registry.find("DirectorService")
	if not director then
		return
	end
	if typeof(director.setActive) ~= "function" then
		warnOnce(
			"noactive",
			"DirectorService has no setActive(active) — the horde cannot be switched off for prep "
				.. "or for the scoreboard, so it will keep spawning outside the waves"
		)
		return
	end
	director:setActive(active)
end

--[[ Whoever in this server has not walked out. The roster a round is actually
     for, as opposed to everybody connected to it. ]]
local function playersInTheMatch(): number
	local count = 0
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(Attributes.Player.LeftMatch) ~= true then
			count += 1
		end
	end
	return count
end

--[[
	Rolls the round's one condition, publishes it, and lets everything that cares
	read it off Workspace.

	Classic only. Versus works because both halves face the same fifteen waves,
	and a modifier rolled per half would measure two teams against two different
	games — see the header of Shared/Config/ModifierConfig. It is cleared rather
	than left, so a Versus match that follows a Classic round on the same server
	does not inherit one.

	Called from startRound BEFORE the schedule is built and before anybody
	spawns, because the atmosphere, the Director's budget and the first Common's
	health all read it and all of them happen after.
]]
local function rollModifier()
	local chosen: any = nil
	if mode == GameModeConfig.Modes.Classic then
		chosen = ModifierConfig.roll(random, playersInTheMatch() == 1)
	end
	setGameAttribute(Attributes.Game.Modifier, if chosen then chosen.id else "")
	activeModifier = chosen
end

--[[ Asks the Director to place a boss. It picks the FL_BossZone, honours the
     sight rules and fires its own Boss music cue — this only says "now". ]]
local function releaseBoss(kind: string, elite: string?)
	local director = Registry.find("DirectorService")
	if not director then
		warnOnce("noboss", "DirectorService is not registered, so wave bosses will never arrive")
		return
	end
	if typeof(director.releaseBoss) ~= "function" then
		warnOnce(
			"norelease",
			"DirectorService has no releaseBoss(kind) — wave bosses cannot be placed. The round "
				.. "will not spawn one itself: placement is the Director's job and duplicating it "
				.. "would put a Tank in somebody's field of view"
		)
		return
	end
	director:releaseBoss(kind, elite)
end

--[[ "TANK!" for one, "TANK! 2 of them." for a wave whose pack roll came up. The
     wave's own announcement already sets the tone; this is the specific.

     Grouped by kind AND tier rather than by kind alone, because a wave can now
     release two different things and only one of them may be elite. ]]
local function bossCallout(releases: { GameModeConfig.BossRelease }): string?
	-- Never the Witch. Somebody is crying out there, and who it is, is for the team to find out.
	local order: { string } = {}
	local counts: { [string]: number } = {}
	local labels: { [string]: string } = {}

	for _, release in releases do
		local kind = release.kind
		if kind == Enums.Infected.Witch then
			continue
		end
		local definition = InfectedConfig.get(kind)
		local plain = if definition then definition.displayName else kind

		--[[ An elite boss is called out by the TIER's name, not the kind's: the
		     wave that releases an Apex Tank shouts "APEX TANK!", because a team
		     that hears the same word it heard on wave 5 will bring the same
		     plan. ]]
		local eliteTier = InfectedConfig.elite(release.tier)
		local label = if eliteTier then eliteTier.titlePrefix .. " " .. plain else plain
		local key = label

		if not counts[key] then
			counts[key] = 0
			labels[key] = string.upper(label)
			table.insert(order, key)
		end
		counts[key] += 1
	end

	local parts: { string } = {}
	for _, key in order do
		if counts[key] > 1 then
			table.insert(parts, string.format("%s! %d of them.", labels[key], counts[key]))
		else
			table.insert(parts, string.format("%s!", labels[key]))
		end
	end
	if #parts == 0 then
		return nil
	end
	return table.concat(parts, " ")
end

--[[ The bosses of one wave are rolled once, whoever asks first: the break before it, which lets a Witch out early so
     that she can be heard in it, or the wave. What is kept is the dice and not the answer, because the pack is for
     as many as are on their feet when it comes, and in the break some of them are not up again yet. `crying`: she
     is out already. ]]
local bossRoll = { entry = nil :: any, seed = 0, crying = false }

--[[ How many people are on their feet right now. This is what the Tank pack roll
     scales against, rather than the size of the lobby: four in the match with two
     of them on the floor is a team of two for as long as that lasts, and a second
     Tank landing on it is not a harder wave, it is the end of the round. ]]
local function uprightCount(): number
	local survivors: any = Registry.find("SurvivorService")
	if not survivors then
		return 0
	end
	if typeof(survivors.getRescueCounts) == "function" then
		local _, upright = survivors:getRescueCounts()
		return upright
	end
	return #survivors:getAliveSurvivors()
end

-- What this entry of the schedule sends, by the dice that are its own. See bossRoll, and _enterWave for the parts of it.
local function bossesOf(entry: any): { GameModeConfig.BossRelease }
	if bossRoll.entry ~= entry then
		bossRoll.entry, bossRoll.seed, bossRoll.crying = entry, bossRng:NextInteger(1, 2 ^ 31 - 1), false
	end
	--[[ ELITE WAVE's promotion goes IN rather than being applied to what comes
	     out. rollBosses has to know about it before it rolls the pack: a
	     promoted boss does not get one, and promoting the list afterwards
	     would hand a full team three Apex Tanks on a single wave. ]]
	local promotion = if ModifierConfig.eliteBosses(Workspace) then "Apex" else nil
	--[[ The map's own finale, looked up HERE rather than inside rollBosses:
	     GameModeConfig requires Enums and nothing else on purpose, and the
	     map that is loaded is a fact this service already holds. Nil on every
	     map but the Backrooms, and nil is the ordinary answer. ]]
	local mapService = Registry.find("MapService")
	local mapId = mapService and typeof(mapService.getCurrentId) == "function" and mapService:getCurrentId()
	local finale = MapConfig.finaleBossFor(if typeof(mapId) == "string" then mapId else nil)
	return GameModeConfig.rollBosses(
		entry.wave,
		uprightCount(),
		Random.new(bossRoll.seed),
		promotion,
		if everyMan() then nil else finale,
		mode == GameModeConfig.Modes.Versus
	)
end

-- ════════════════════════════════════════════════════════════════════════════
--  The schedule
-- ════════════════════════════════════════════════════════════════════════════

--[[
	Prep, then every wave and its breather, as offsets from the start of the
	round. Built from GameModeConfig alone, so the only way to change the shape of
	a round is to change that file.
]]
local function buildSchedule(): { any }
	--[[ Campaign's schedule has no last wave: the Ladder, which RoundService
	     extends as it runs and the finale cuts short. Classic and Versus get
	     the fifteen waves below, as ever. ]]
	if mode == CAMPAIGN then
		return Ladder.build(CLASSIC.PrepDuration)
	end
	local rivals = everyMan()
	if rivals then
		return rivals.schedule(playersInTheMatch())
	end
	local entries = {}
	local at = 0

	table.insert(
		entries,
		{ phase = PHASE.Prep, index = 0, wave = nil, startsAt = 0, endsAt = CLASSIC.PrepDuration }
	)
	at = CLASSIC.PrepDuration

	for _, wave in GameModeConfig.Waves do
		table.insert(entries, {
			phase = PHASE.Active,
			index = wave.index,
			wave = wave,
			startsAt = at,
			endsAt = at + wave.duration,
		})
		at += wave.duration

		-- The last wave has no breather; the schedule simply ends and the team has won.
		if wave.breather > 0 then
			table.insert(entries, {
				phase = PHASE.Breather,
				index = wave.index,
				wave = wave,
				startsAt = at,
				endsAt = at + wave.breather,
			})
			at += wave.breather
		end
	end

	return entries
end

-- ════════════════════════════════════════════════════════════════════════════
--  Phase entry
-- ════════════════════════════════════════════════════════════════════════════

function RoundService:_publishPhase(entry)
	phase = entry.phase
	waveIndex = entry.index
	phaseEndsAt = startedAt + entry.endsAt

	setGameAttribute(Attributes.Game.WaveIndex, waveIndex)
	setGameAttribute(Attributes.Game.WavePhase, phase)
	setGameAttribute(Attributes.Game.WaveEndsAt, phaseEndsAt)
	--[[ In Campaign FL_WaveIndex is the STAGE, which never passes 15 (see
	     Campaign/Ladder); the true count of waves fought goes here, and only
	     the HUD reads it. ]]
	if mode == CAMPAIGN then
		setGameAttribute(Attributes.Game.CampaignWave, entry.rung or 0)
	end
end

function RoundService:_publishRoundState(state: string, payload: { [string]: any }?)
	roundState = state
	setGameAttribute(Attributes.Game.RoundState, state)
	Remotes.Event.RoundStateChanged:FireAllClients({ state = state, payload = payload })
end

--[[ StageService's word on a wave, or nil: no such service, another mode, switched off. Guarded, because
     every phase of a round goes through here and none of them may be lost over a line of text. ]]
local function askStages(what: string, ...: any): any
	local stages = Registry.find("StageService")
	if not stages then
		return nil
	end
	local ok, answer = pcall(stages[what], stages, ...)
	if not ok then
		warnOnce("stages", "StageService:" .. what .. " threw: " .. tostring(answer))
		return nil
	end
	return answer
end

--[[ One remote for every phase edge, carrying the absolute stamp the client
     counts down to. `isBreather` is what tells a HUD whether to draw "WAVE 3" or
     "WAVE 3 CLEARED — 0:25". ]]
function RoundService:_announceWave(entry, isBreather: boolean)
	local wave = entry.wave
	local payload = {
		index = entry.index,
		name = if wave then wave.name else "",
		announcement = if wave then wave.announcement else "",
		isBreather = isBreather,
		endsAt = phaseEndsAt,
	}
	--[[ Campaign's three more: `index` is the stage there, so the HUD is also
	     told the true count (`rung`), which finale wave this is (1..3, nil on
	     the ladder) and that it is Campaign at all. Classic's payload is the
	     five fields above, unchanged. ]]
	if mode == CAMPAIGN then
		payload.rung = entry.rung
		payload.finale = entry.finale
		payload.campaign = true
	end
	-- And Classic's one, on the wave a part of the round begins with: that part's name.
	if not isBreather then
		payload.stage = askStages("starts", entry.index)
	end
	Remotes.Event.WaveChanged:FireAllClients(payload)
end

--[[
	Who the ready gate is waiting on, and how many of them have answered.

	Everyone who is IN the round, not everyone in the server: a spectator has no
	stake in the requisitions being chosen and nothing to ready up for, and
	waiting on one is how a gate with a cap turns into a gate that always runs
	the cap. Nor somebody who is away from their controls (Attributes.Player
	.Idle), until they are back or have pressed READY. But always somebody whose
	screen has the film before a Campaign round on it: they cannot press it yet.

	Counted rather than tracked, because both halves can change under the gate —
	a player joins during prep, a player leaves — and a running tally that had to
	be corrected on both edges is a tally that will eventually be wrong.
]]
local function readyTally(): (number, number)
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getAliveSurvivors) ~= "function" then
		return 0, 0
	end
	local ok, alive = pcall(survivors.getAliveSurvivors, survivors)
	if not ok or typeof(alive) ~= "table" then
		return 0, 0
	end
	local ready, needed = 0, 0
	for _, player in alive do
		if player:GetAttribute(Attributes.Player.Ready) == true then
			ready += 1
			needed += 1
		elseif player:GetAttribute(Attributes.Player.Idle) ~= true or Intro.isWatching(player) then
			needed += 1
		end
	end
	-- Everybody away: the cap runs, rather than a round that starts for nobody.
	return ready, if needed > 0 then needed else #alive
end

local function publishReady(holding: boolean)
	local ready, needed = readyTally()
	setGameAttribute(Attributes.Game.ReadyHold, holding)
	setGameAttribute(Attributes.Game.ReadyCount, ready)
	setGameAttribute(Attributes.Game.ReadyNeeded, needed)
end

--[[ Every answer wiped, at the top of every prep. Last round's "ready" is not
     this round's, and a flag that survived would start the new one instantly
     for anyone who had not touched it since. ]]
local function clearReady()
	for _, player in Players:GetPlayers() do
		player:SetAttribute(Attributes.Player.Ready, false)
	end
end

--[[ Whether the gate should let go. An empty roster releases immediately rather
     than waiting out the cap — with nobody in the round there is nobody to wait
     for, and holding would just delay the wipe check that ends it. ]]
local function readySatisfied(): boolean
	local ready, needed = readyTally()
	return needed == 0 or ready >= needed
end

--[[ Somebody's first round, alone: the gate, the prep and the first wave's quiet are the short ones of
     GameModeConfig.FirstRound. Settled as the prep opens, and over for good as soon as they are not alone. ]]
local short = false

-- How long the gate waits, and how long the prep behind it is.
local function readyCap(): number
	return if short then GameModeConfig.FirstRound.ReadyCap else CLASSIC.ReadyCap
end

local function prepSeconds(): number
	return if short then GameModeConfig.FirstRound.Prep else CLASSIC.PrepDuration
end

-- Whether it still is. Somebody who comes while the gate is up has a team's time to choose in, and so has whoever was here.
local function stillShort(): boolean
	if short and not FirstRound.isAlone(mode) then
		short = false
		if holdUntil > 0 then
			holdUntil += CLASSIC.ReadyCap - GameModeConfig.FirstRound.ReadyCap
			setGameAttribute(Attributes.Game.WaveEndsAt, holdUntil)
		end
	end
	return short
end

--[[ The film before a Campaign round (Campaign/Intro): how much longer the gate may wait for whoever has
     it still to see. It costs the round nothing more than that, so a fault in there is none here. ]]
local function introTime(): number
	if mode ~= CAMPAIGN then
		return 0
	end
	local survivors = Registry.find("SurvivorService")
	local ok, seconds = pcall(function()
		return Intro.begin(survivors:getAliveSurvivors())
	end)
	if not ok then
		warnOnce("intro", "Campaign/Intro.begin threw: " .. tostring(seconds))
		pcall(Intro.clear)
		return 0
	end
	return seconds
end

function RoundService:_enterPrep(entry)
	self:_publishPhase(entry)
	-- Before the state: a screen that is to have the film goes black in the frame its menu goes.
	local film = introTime()
	self:_publishRoundState(Enums.RoundState.Starting, { phase = phase, waveIndex = waveIndex })

	--[[ The gate opens here and `_step` closes it. Wave 1 waits for the team, or
	     for CLASSIC.ReadyCap, whichever comes first — see that constant for why
	     the cap is what makes waiting safe. Longer while the film before a Campaign
	     round is on anybody's screen; _stepHold takes that off again. ]]
	clearReady()
	local rivals = everyMan()
	short = FirstRound.isAlone(mode)
	holdSince = serverNow()
	holdUntil = holdSince + readyCap() + film
	if rivals then
		-- Nobody waits for anybody there: fifteen seconds, and it begins.
		holdSince, holdUntil = 0, 0
	end
	publishReady(holdUntil > 0)
	--[[ The client counts down THIS rather than the prep clock while the hold is
	     on, so the number on screen is the honest one: how long until the round
	     stops waiting. _releaseHold puts the prep clock back. ]]
	setGameAttribute(Attributes.Game.WaveEndsAt, if rivals then phaseEndsAt else holdUntil)

	-- Nothing spawns during prep. The window exists so a team can find a gun and
	-- find each other, and a Director trickling commons into it spends it.
	setWaveBudget(0, 1, 0, 0, false)
	setDirectorActive(false)

	--[[ The gate's line, not prep's. While the round is holding, "first wave in
	     15 seconds" is simply untrue — the wave is waiting on the team, and the
	     clock on screen is counting the cap. _releaseHold puts the prep line
	     back when the wait is actually over. ]]
	setObjective(
		if rivals
			then "Be the last one standing"
			else "Requisition and ready up — wave 1 waits for the team"
	)
	--[[ Campaign has no fifteen minutes to promise, so its opener is the
	     radio's instead: what the towers are for. ]]
	if mode == CAMPAIGN then
		say(CampaignConfig.Copy.Radio, CampaignConfig.Copy.PrepSay, SAY_ANNOUNCE)
	elseif not rivals then
		say(
			"",
			string.format(
				"%d minutes until the lights come back on. Spend what you have, then call it.",
				math.floor(CLASSIC.TotalDuration / 60)
			),
			SAY_ANNOUNCE
		)
	end

	--[[ And what is different about tonight. After the opening line rather than
	     instead of it: the first says what the round IS and is the same every
	     time, and this says what it is not. A modifier a player finds out about
	     by being caught by it is a modifier that reads as the game being broken. ]]
	if activeModifier then
		say("", string.upper(activeModifier.displayName) .. " — " .. activeModifier.blurb, SAY_ANNOUNCE)
	end

	-- The one stocking pass that is not a breather roll: the prep window is
	-- worthless if there is nothing on the shelves to pick up.
	--[[ Last round's unclaimed shelf stock goes first, so a replayed map is
	     rolled fresh rather than topped up around what was left. Called here,
	     synchronously, rather than on the RoundState attribute, which could
	     fire after this restock and take it away again. ]]
	local placer = Registry.find("ItemPlacer")
	if placer and typeof(placer.clearPlaced) == "function" then
		placer:clearPlaced()
	end
	--[[ Wally the Night-Light goes out BETWEEN the clear and the restock: he
	     reserves his pad, and the restock then leaves it alone instead of
	     putting a medkit on top of him. ]]
	local wally = Registry.find("WallyService")
	if wally and typeof(wally.onPrep) == "function" then
		pcall(wally.onPrep, wally)
	end
	--[[ Campaign's light towers go up in the same slot and for the same
	     reason: a tower standing on an item pad reserves it before the restock
	     below can stock it. After Wally, so his pad is already taken when the
	     towers pick their sites. Nil, and nothing called, in any other mode. ]]
	local campaign = campaignService()
	if campaign and typeof(campaign.onPrep) == "function" then
		local ok, err = pcall(campaign.onPrep, campaign)
		if not ok then
			warnOnce("campaignprep", "CampaignService:onPrep threw: " .. tostring(err))
		end
	end
	if rivals then
		rivals:onPrep()
	end
	local level = Registry.find("LevelService")
	if level and typeof(level.restockItems) == "function" then
		level:restockItems()
	end
end

function RoundService:_enterWave(entry)
	local temperament = Registry.find("DirectorTemperament")
	if temperament then
		temperament:beginWave(entry.index or 0)
	end

	local wave = entry.wave
	self:_publishPhase(entry)
	if roundState ~= Enums.RoundState.InProgress then
		self:_publishRoundState(Enums.RoundState.InProgress, { phase = phase, waveIndex = waveIndex })
	end

	setWaveBudget(
		wave.populationScale,
		wave.spawnRateScale,
		wave.maxSpecialsAlive,
		wave.specialInterval,
		false
	)
	setDirectorActive(true)
	--[[ Quiet, a warning, a wall (Director/WaveShape), where everybody is on the same side. Versus measures two teams
	     against the same horde and EVERY MAN FOR THEMSELVES has its own stages, so both keep the Director's own pacing. ]]
	if mode == CAMPAIGN or mode == GameModeConfig.Modes.Classic then
		local director = Registry.find("DirectorService")
		if director and typeof(director.beginShape) == "function" then
			local longer = if mode == CAMPAIGN then CampaignConfig.Ladder.Longer else 1
			local shape = wave.shape
			if entry.index == 1 and stillShort() then
				-- They have had their quiet: a film, a page and the prep.
				shape = table.clone(shape or {})
				shape.stalk = GameModeConfig.FirstRound.Quiet
			end
			director:beginShape(wave.duration, shape, entry.finale ~= nil, longer)
		end
	end

	--[[ No breathers there either, so each stage tops up what a breather would. ]]
	local rivals = everyMan()
	if rivals then
		rivals:onStage(entry)
		local level = Registry.find("LevelService")
		if level and typeof(level.restockItems) == "function" then
			level:restockItems()
		end
	end

	--[[ Campaign's finale has no breathers, so its waves are where somebody who
	     is watching joins, the first of them at POWER ON. Before the bosses
	     below, which are rolled for whoever is on their feet. ]]
	if entry.finale then
		self:_dropInWaiting()
	end

	self:_announceWave(entry, false)
	self.waveChanged:fire(entry.index, wave)
	self.phaseChanged:fire(false, entry.index)

	broadcastDirectorEvent(DIRECTOR_EVENT.HordeIncoming, { waveIndex = entry.index })
	-- The roar and the air-raid siren, together: one wave starting.
	playUi(AudioConfig.UI.WaveIncoming)
	playUi(AudioConfig.UI.WaveSiren)

	if mode == CAMPAIGN then
		-- There is no "of 15" to count toward; see campaignLine.
		lastLine = { "wave", entry }
		setObjective(campaignLine("wave", entry))
	elseif rivals then
		setObjective("Be the last one standing")
	else
		setObjective(
			string.format("Wave %d of %d — %s", entry.index, GameModeConfig.getWaveCount(), wave.name)
		)
	end
	--[[ With no radio mast (a light tower or the start sent the signal) there
	     is no mast to hold: a finale row's signal words, where it has them, as
	     the wave poster says them (WaveController). The mast's label is
	     published at the finale's unlock, before any finale wave can start. ]]
	local announcement = wave.announcement
	if
		mode == CAMPAIGN
		and entry.finale
		and wave.signalAnnouncement
		and Workspace:GetAttribute(Attributes.Game.CampaignMastLabel) == CampaignConfig.Copy.PromptSignal
	then
		announcement = wave.signalAnnouncement
	end
	--[[ The wave's card has the same words. In a first round's short clock the line is needed for what the horde's howl
	     says, which side they come from: with this one before it that came up as they arrived, or not at all. ]]
	if entry.index ~= 1 or not stillShort() then
		say("", announcement, SAY_ANNOUNCE)
	end

	--[[ Boss releases are staggered and generation-guarded: a Tank requested for
	     the finale must not walk in three seconds after a team wipe ended the
	     round. ]]
	if GameModeConfig.mayRelease(wave) then
		--[[ Rolled once, here, and everything downstream reads the RESULT: the
		     callout, the stagger and the spawns all have to agree, and a wave
		     that announced a Metallic and sent a Tank would be a bug rather than a
		     surprise. See GameModeConfig.rollBosses for what can vary, and bossRoll
		     for the break before this, which may have let the Witch out already. ]]
		local releases = {}
		for _, release in bossesOf(entry) do
			if release.kind ~= Enums.Infected.Witch or not bossRoll.crying then
				table.insert(releases, release)
			end
		end

		local callout = bossCallout(releases)
		if callout then
			say("", callout, SAY_ANNOUNCE)
		end

		--[[ The rare finale used to get a second announcement here: a red Notice
		     line naming the tier, because a subtitle scrolls past at exactly the
		     moment this happens. Every boss that is a fight now gets a card of its
		     own instead — MarqueeController types the name across the top strip in
		     the tier's colour, with a line on how to fight it, or folds it into the
		     wave poster's subtitle when it lands on the poster's frame — so the
		     Notice would only be a third copy of the same name at the same moment.
		     The Notice line is left to what it is for: things that just happened. ]]

		local mine = generation
		for order, release in releases do
			if order == 1 then
				releaseBoss(release.kind, release.tier)
			else
				task.delay((order - 1) * BOSS_STAGGER, function()
					if mine == generation and roundState == Enums.RoundState.InProgress then
						releaseBoss(release.kind, release.tier)
					end
				end)
			end
		end
	end
end

function RoundService:_enterBreather(entry)
	local wave = entry.wave
	breathers += 1
	self:_publishPhase(entry)

	-- The wave's own pressure stops here: no specials, and the Director's Relax
	-- state decides what little is still wandering around for the team to clear.
	setWaveBudget(1, 1, 0, 0, true)

	-- Before the clients hear of the break: what the end of a part paid belongs to the wave it ended with.
	local seconds = math.floor(entry.wave.breather + 0.5)
	local line = askStages("finish", entry.index, seconds)

	self:_announceWave(entry, true)
	self.phaseChanged:fire(true, entry.index)

	broadcastDirectorEvent(DIRECTOR_EVENT.Calm, { waveIndex = entry.index })
	playUi(AudioConfig.UI.WaveCleared)

	--[[ THE CRYING. When the next wave's dice hold a Witch she is put down now, far off and out of sight, and has the
	     quiet of the break to be heard in (Specials/Witch, and MusicController, which plays nothing over her). The
	     wave then sends the rest. In Versus and EVERY MAN FOR THEMSELVES a wave keeps its bosses to itself. ]]
	local following = schedule[cursor + 1]
	if
		(mode == CAMPAIGN or mode == GameModeConfig.Modes.Classic)
		and following
		and following.phase == PHASE.Active
		and GameModeConfig.mayRelease(following.wave)
	then
		for _, release in bossesOf(following) do
			if release.kind == Enums.Infected.Witch then
				bossRoll.crying = true
				releaseBoss(release.kind, release.tier)
			end
		end
	end

	if mode == CAMPAIGN then
		--[[ Counted by the rung, the waves actually fought: the stage stops at
		     14 and "Wave 14 down" eight times running would be a lie. ]]
		lastLine = { "breather", entry, seconds }
		setObjective(campaignLine("breather", entry, seconds))
		say(
			"",
			string.format("Wave %d down. %d seconds — reload.", entry.rung or entry.index, seconds),
			SAY_ANNOUNCE
		)
	else
		setObjective(string.format("Regroup — wave %d in %d seconds", entry.index + 1, seconds))
		say(
			"",
			line or string.format("Wave %d down. %d seconds — reload.", entry.index, seconds),
			SAY_ANNOUNCE
		)
	end

	-- Off the tick: respawning yields on LoadCharacter and the shared loop must
	-- not be held open waiting for four characters to stream in.
	local mine = generation
	task.spawn(function()
		if mine == generation then
			self:_restock(wave)
		end
	end)
end

--[[
	The breather's actual work.

	Ammo, a roll for a map restock, and the dead back on their feet at
	RespawnHealth. Every one of those is behind its own GameModeConfig flag,
	including BreatherHealsIncapped — which is false, and which is the reason
	going down still costs the team something after the wave is over.
]]
function RoundService:_restock(wave)
	local survivors = Registry.find("SurvivorService")
	local inventory = Registry.find("InventoryService")

	if CLASSIC.BreatherRestocksAmmo and inventory then
		for _, player in Players:GetPlayers() do
			for _, slot in { Enums.Slot.Primary, Enums.Slot.Secondary } do
				--[[ The ammo pile: full magazine, full reserve, nothing else about
				     the loadout disturbed. How full that is, is the inventory's to
				     say. It knows the AMMO SURPLUS ceiling, and the magazine that is
				     in this very gun: handing the gun out anew gave everybody the
				     factory's. ]]
				inventory:restock(player, slot)
			end
		end
	end

	-- The wave's own odds decide whether the map gets anything back. Wave 5 (the
	-- first Tank) is 0.9 and wave 15 is 0, which is the difficulty curve doing its
	-- work quietly rather than through a number on the screen.
	--[[ NO AMMO DROPS suppresses this and only this. The AIRDROP requisition
	     calls restockItems directly and still works, which is the point: the
	     modifier makes it worth buying rather than making it impossible. ]]
	local sure = askStages("isEnd", wave.index) == true
	if
		not ModifierConfig.blocksRestock(Workspace) and (random:NextNumber() < wave.itemDropChance or sure)
	then
		local level = Registry.find("LevelService")
		if level and typeof(level.restockItems) == "function" then
			local placed = level:restockItems()
			if placed > 0 then
				say("", "Supplies are out there. Grab what you need.", SAY_CALLOUT)
			end
		end
	end

	if not survivors then
		return
	end

	-- The slot is the player's place in the roster, not a running count of the
	-- dead: two survivors coming back in the same breather must not be handed the
	-- same spawn point and spend it pushing each other out of it.
	local slot = 0
	for _, player in Players:GetPlayers() do
		slot += 1
		--[[
			Only a real in-round death counts. Spectating is NOT a synonym for
			dead here: SurvivorService reports it for anyone with no record at
			all, which covers a Versus player who is currently an infected ghost
			and anyone who joined mid-round and is still sitting in the menu.
			Treating those as dead conscripted them into the survivor team every
			single breather — destroying the ghost's body, and dropping a player
			who was reading the menu into the middle of a wave.
		]]
		local state = survivors:getState(player)
		--[[ And not somebody who is out of lives for the round. The check is here
		     as well as inside _respawn, and both are wanted: the one there refuses
		     the respawn, and this one stops the body being released and the team
		     hearing "I'm back" from a player who is not. ]]
		local eliminated = typeof(survivors.isEliminated) == "function" and survivors:isEliminated(player)
		local isGone = state == Enums.SurvivorState.Dead and not eliminated

		if isGone and CLASSIC.BreatherRespawnsDead then
			self:_respawnSurvivor(survivors, player, slot)
			say(player.DisplayName, "I'm back.", SAY_CALLOUT)
		elseif CLASSIC.BreatherHealsIncapped and survivors:isIncapacitated(player) then
			survivors:revive(player)
		end
	end

	self:_dropInWaiting()
end

--[[
	Puts everybody who has been waiting to join on the team: whoever was let in
	while a wave was running, and has been watching since.

	Only those let into THIS round (letIn), not a player sitting in the menu,
	whether they walked out (LeftMatch) or never picked a mode. isAdmitted is
	MatchmakingService's, and without it nobody drops in: they wait for the next
	round.

	Everybody waiting is let in, whoever they are: letIn has already turned away
	those who may not come back, and told them so, and what the rest were
	promised is kept.
]]
function RoundService:_dropInWaiting()
	local survivors = Registry.find("SurvivorService")
	local matchmaking = Registry.find("MatchmakingService")
	if
		not survivors
		or not matchmaking
		or typeof(matchmaking.isAdmitted) ~= "function"
		or not takesLateArrivals()
	then
		return
	end
	for slot, player in Players:GetPlayers() do
		if
			survivors:getState(player) == Enums.SurvivorState.Spectating
			and player:GetAttribute(Attributes.Player.LeftMatch) ~= true
		then
			local ok, admitted = pcall(matchmaking.isAdmitted, matchmaking, player)
			if ok and admitted == true then
				self:_dropIn(survivors, player, slot)
			end
		end
	end
end

--[[
	Puts somebody who was not in a body on the team: a late arrival, or a
	teammate whose connection dropped and who is back.

	Beside the lit light tower nearest the team in Campaign, and at the map's own
	spawn when none is lit and in Classic, as the dead come back.

	A late arrival comes in at full health, so spawnSurvivor and not the dead's
	RespawnHealth: this round has cost them nothing yet. So does somebody who
	dropped out before it had begun (`fresh`). Anybody else back after a drop
	gets what they had left, at RespawnHealth. Anything more would make pulling
	the plug the cheapest medkit in the game.

	Neither spawn is waited for: LoadCharacter yields, and one slow avatar must
	not hold up whoever is behind it.
]]
function RoundService:_dropIn(survivors, player: Player, slot: number)
	local spot = campaignSpot(slot)
	local spent = dropped[player.UserId]
	if spent and not spent.fresh then
		survivors:returnSurvivor(player, spot, CLASSIC.RespawnHealth, spent.deaths, spent.falls)
	else
		if spot then
			survivors:setSpawnCFrame(player, spot)
		end
		task.spawn(survivors.spawnSurvivor, survivors, player)
	end
	say(player.DisplayName, if spent then "I'm back." else "I'm here!", SAY_CALLOUT)
end

--[[
	Puts a dead survivor back in the fight at RespawnHealth, with RespawnFalls
	against them.

	SurvivorService owns respawning; this only chooses the health, the spot and
	the falls. Not spawnSurvivor, which returns a survivor at FULL health: that
	would make dying during a wave strictly better than being hurt by it. And
	returnSurvivor rather than the plain `_respawn`, whose new body is a clean
	sheet: with one, dying was better than being got up as well.

	There used to be a `survivors.respawn` branch ahead of this one, tried first
	and never taken because no such method has ever existed. It was worse than
	dead: it omitted the _releaseBody call below, so the day anybody added a
	public respawn it would have quietly started leaving a defib-able corpse
	behind a living survivor. A guard for a method nobody has written is not
	future-proofing.
]]
function RoundService:_respawnSurvivor(survivors, player: Player, slot: number)
	--[[ In Campaign, beside the lit light tower nearest the team. Nil outside
	     Campaign and when no tower is lit, and the map's spawn below is used
	     exactly as before. ]]
	local cframe: CFrame? = campaignSpot(slot)
	if not cframe then
		local level = Registry.find("LevelService")
		if level and typeof(level.getSurvivorSpawnCFrame) == "function" then
			cframe = level:getSurvivorSpawnCFrame(slot)
		end
	end

	if typeof(survivors._respawn) == "function" then
		if typeof(survivors._releaseBody) == "function" then
			-- The corpse is a defib target; leaving it behind a living survivor
			-- means a teammate can spend a defibrillator on somebody who is
			-- standing next to them.
			survivors:_releaseBody(player)
		end
		local deaths = tonumber(Attributes.get(player, Attributes.Player.Deaths, 0)) or 0
		survivors:returnSurvivor(player, cframe, CLASSIC.RespawnHealth, deaths, CLASSIC.RespawnFalls)
		return
	end

	warnOnce(
		"norespawn",
		string.format(
			"SurvivorService exposes no _respawn(player, cframe, health); breather respawns fall back "
				.. "to spawnSurvivor and arrive at full health instead of %d",
			CLASSIC.RespawnHealth
		)
	)
	if cframe then
		survivors:setSpawnCFrame(player, cframe)
	end
	survivors:spawnSurvivor(player)
end

function RoundService:_enter(entry)
	if entry.phase == PHASE.Prep then
		self:_enterPrep(entry)
	elseif entry.phase == PHASE.Active then
		self:_enterWave(entry)
	else
		self:_enterBreather(entry)
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Lifecycle
-- ════════════════════════════════════════════════════════════════════════════

--[[ Starts a round. `mode` is a GameModeConfig.Modes key; the wave schedule is
     the same in every mode, which is what makes Versus fair — both teams are
     measured against the same fifteen waves. ]]
function RoundService:startRound(requestedMode: string?)
	if roundState == Enums.RoundState.Starting or roundState == Enums.RoundState.InProgress then
		return
	end

	--[[
		A round with nobody in it never starts.

		Whoever walked out is not spawned, so one started for a server where
		everyone had left would load a map for nobody and be lost three seconds
		into its prep, in front of players who are all in the menu.

		Staying in the lobby is the honest answer. Somebody picking a mode clears
		their own flag and the next tick starts the round properly.
	]]
	if playersInTheMatch() == 0 then
		return
	end

	--[[ And EVERY MAN FOR THEMSELVES needs two: somebody can leave as the countdown hits zero. The
	     lobby goes on holding, and whoever is left is told there (MatchmakingService). ]]
	if
		requestedMode == EVERYMAN
		and playersInTheMatch() < GameModeConfig.EveryMan.MinPlayersToStart
		and not (EveryManConfig.Debug.Solo and RunService:IsStudio())
	then
		return
	end

	--[[ The Director's temperament for this round, rolled here because this is
	     where a round begins and nowhere else was calling it.

	     beginRound is the only caller of rollTemperament, and nothing called
	     beginRound — so state.temperament sat on its initialiser, Temperaments[1]
	     = "Measured", for the entire life of the server. Every round anybody has
	     ever played has had the same Director personality, and the boot line
	     claiming one was rolled printed for a roll that never happened. The wave
	     hook beside it (beginWave) was wired; the round hook was not. ]]
	local temperament = Registry.find("DirectorTemperament")
	if temperament and typeof(temperament.beginRound) == "function" then
		pcall(temperament.beginRound, temperament)
	end

	-- The last round's leavers are this round's players again, and nobody owes it anything.
	table.clear(leavers)
	table.clear(dropped)
	table.clear(heralded)
	breathers = 0

	mode = if typeof(requestedMode) == "string" and GameModeConfig.Modes[requestedMode]
		then requestedMode
		else GameModeConfig.DefaultMode

	--[[ A Campaign round needs the mode switched on and a map that allows it
	     (MapConfig.allowsMode). Matchmaking refuses the first and the
	     vote never offers the second, so this is the last word rather than the
	     usual one: without either, the round is played as Classic, and says so
	     once in the log. ]]
	if mode == CAMPAIGN then
		local maps = Registry.find("MapService")
		local available = if maps and typeof(maps.getAvailableIds) == "function"
			then maps:getAvailableIds()
			else MapConfig.ids()
		if not CampaignConfig.Enabled then
			warnOnce("campaignoff", "Campaign is switched off (CampaignConfig.Enabled); starting Classic")
			mode = GameModeConfig.Modes.Classic
		elseif #MapConfig.idsForMode(mode, available) == 0 then
			warnOnce("nocampaignmap", "no map that allows Campaign is loaded; starting Classic")
			mode = GameModeConfig.Modes.Classic
		end
	end
	campaignFinale = false
	campaignCutsceneAt = 0
	lastLine = nil

	generation += 1
	local mine = generation
	rollModifier()
	if mode == CAMPAIGN then
		-- The zombies its film borrows, with the map's loading to reach every screen in.
		pcall(Intro.prepare)
	end

	schedule = buildSchedule()
	cursor = 1
	pausedSince = 0
	startedAt = serverNow()
	--[[ Campaign has no end time, but every client reads 0 as "no round", so a
	     far-future stamp nothing displays stands in for one until the finale
	     sets the real end (beginCampaignFinale). ]]
	roundEndsAt = startedAt
		+ (
			if mode == CAMPAIGN
				then CampaignConfig.Clock.NoClockHorizon
				elseif mode == EVERYMAN then schedule[#schedule].endsAt
				else CLASSIC.TotalDuration
		)
	sawLivingSurvivor = false
	downSince = 0
	warnedFinal = false

	--[[
		Claim the round BEFORE anything below yields. Loading the map and waiting
		for the bodies both do, for seconds at a time — long enough for
		MatchmakingService's own tick to see Lobby again and call startRound a
		second time, which would bump the generation, cancel in-flight boss
		releases, and re-LoadCharacter everyone. _enterPrep re-publishes the same
		value, and setGameAttribute skips an unchanged write, so this costs
		nothing.

		And hold the clock (settleBy). It used to run from here: a map and two
		avatars that took fifteen seconds between them walked the schedule on to
		wave 1 before the prep had been set up, and then it never was. No ready
		gate, nothing on the shelves, and in Campaign no light towers, so no way
		to win.
	]]
	roundState = Enums.RoundState.Starting
	settleBy = serverNow() + SETUP_LIMIT
	bodiesOut = false

	--[[ How hard it is, for the whole of it and for whoever joins it late: what the vote came to, and MEDIUM in
	     VERSUS and EVERY MAN FOR THEMSELVES. Before anything that is sized by it. ]]
	local hardness, director = Registry.find("DifficultyVoteService"), Registry.find("DirectorService")
	if hardness and director then
		director:setDifficulty(hardness:consume())
	end

	-- A scoreboard showing last round's kills is worse than one showing none.
	local statsService = Registry.find("StatsService")
	if statsService then
		statsService:reset()
	end

	--[[ Swap to whatever the vote landed on. `ensure` is a no-op when the winner
	     is already live, so voting to replay a map costs nothing rather than
	     throwing away a perfectly good world and paying for a reload. ]]
	local vote = Registry.find("MapVoteService")
	if vote then
		if vote:isActive() then
			-- Forced start before the clock ran out: honour the vote as it stands
			-- rather than discarding it.
			pendingMap = vote:finishNow()
		end
		--[[ Spend the decision. Clearing it here is what lets the next lull open a
		     fresh vote instead of the server believing the map was already
		     chosen for every subsequent round. ]]
		local decided = vote:consumeDecision()
		if decided ~= "" then
			pendingMap = decided
		end
	end

	local maps = Registry.find("MapService")
	if maps then
		local target = if pendingMap ~= "" then pendingMap else MapConfig.DefaultMap
		--[[ A map Campaign may not be played on (a vote held under Classic can
		     land on the Backrooms) gives way to the map already loaded, else the
		     default, else the first that allows it. ]]
		if mode == CAMPAIGN then
			target = MapConfig.resolveForMode(target, mode, maps:getCurrentId(), maps:getAvailableIds())
				or target
		end
		maps:ensure(target)
	end
	pendingMap = ""
	if mine ~= generation then
		return -- everybody quit while the map loaded, and the server is back in the lobby
	end

	--[[ Every window, crate and fence the last round broke, and every prop its
	     blasts threw across a room, back where the round found them — because
	     `ensure` above reloads nothing on a replay. Here, before anybody is
	     placed, rather than on the Starting attribute: that fires after the
	     survivors spawn, and a crate turning solid again around somebody
	     standing where its pieces were is a survivor stuck inside it. ]]
	local destruction = Registry.find("DestructionService")
	if destruction and typeof(destruction.restoreAll) == "function" then
		destruction:restoreAll()
	end

	-- Every crate back, so a new round never opens with half its resupply still
	-- on cooldown from the last one.
	local crates = Registry.find("AmmoCrateService")
	if crates then
		crates:resetAll()
	end

	--[[ And every crescendo back, for exactly the same reason. A panic trigger
	     latches when it fires and nothing used to put it back, so the map's only
	     set piece ran on the first round after a server booted and never again. ]]
	local level = Registry.find("LevelService")
	if level and typeof(level.resetTriggers) == "function" then
		level:resetTriggers()
	end

	setGameAttribute(Attributes.Game.Mode, mode)
	setGameAttribute(Attributes.Game.RoundEndsAt, roundEndsAt)

	local level = Registry.find("LevelService")
	if level and typeof(level.placeSurvivors) == "function" then
		level:placeSurvivors()
	end
	--[[ In EVERY MAN FOR THEMSELVES each of them somewhere else. The first time on a map this waits
	     for paths, a few seconds of a clock that has not started. ]]
	local rivals = everyMan()
	if rivals then
		rivals:prepare()
		if mine ~= generation then
			return
		end
	end

	--[[ Everyone starts this round on their feet, including whoever was dead when
	     the last one ended — but NOT whoever walked out. A player sitting in the
	     main menu having deliberately left is the one person in the server who
	     has said they do not want this, and spawning them anyway is how "return
	     to main menu" turned out to mean "return to main menu until the next
	     round starts". They come back by picking a mode.

	     All at once, each on a thread of its own: LoadCharacter yields until that
	     player's avatar has loaded, and one after the other the second player
	     waited for the first one's. ]]
	local survivors = Registry.find("SurvivorService")
	local loading = 0
	if survivors then
		local expected = {}
		for _, player in Players:GetPlayers() do
			if player:GetAttribute(Attributes.Player.LeftMatch) ~= true then
				table.insert(expected, player)
				loading += 1
				task.spawn(function()
					local ok, err = pcall(survivors.spawnSurvivor, survivors, player)
					loading -= 1
					if not ok and player.Parent == Players then
						warn(string.format("[RoundService] no body for %s: %s", player.Name, tostring(err)))
					end
				end)
			end
		end
		bodiesOut = true

		--[[
			And then check it actually happened.

			spawnSurvivor resets health, temp health, both ledgers and the rescue
			queue and then calls LoadCharacter, so a round is meant to open with
			every player upright at full strength whatever the last one left
			behind. This says so out loud when it does not.

			The STATE and the health, not the character: LoadCharacter has not
			finished by the time this runs and never will have, so testing for a
			body would fail every single round. What is being verified is that the
			service agreed to the spawn — which is the half that can silently not
			happen, and the half everything else reads.
		]]
		local wrong = {}
		for _, player in expected do
			local state = survivors:getState(player)
			local health = player:GetAttribute(Attributes.Player.Health) or 0
			if state ~= Enums.SurvivorState.Healthy or health < GameConfig.Survivor.MaxHealth then
				table.insert(wrong, string.format("%s (%s, %d hp)", player.Name, state, health))
			end
		end
		if #wrong > 0 then
			warn(
				string.format(
					"[RoundService] the round started with %d player(s) not upright at full health: %s "
						.. "— every one of them should have been reset by SurvivorService.spawnSurvivor",
					#wrong,
					table.concat(wrong, ", ")
				)
			)
		end
	end

	--[[ The prep waits for the bodies, because it is time to spend and they are
	     what spends it, and then goes ahead without whoever is still loading. ]]
	local giveUpAt = serverNow() + BODY_PATIENCE
	while loading > 0 and serverNow() < giveUpAt do
		task.wait(TICK_INTERVAL)
	end
	if mine ~= generation then
		return -- the same, while the bodies loaded
	end
	settleBy = 0

	--[[ And the clock starts now, so that neither the map nor an avatar is paid
	     for out of the prep. ]]
	local spentLoading = serverNow() - startedAt
	startedAt += spentLoading
	roundEndsAt += spentLoading
	setGameAttribute(Attributes.Game.RoundEndsAt, roundEndsAt)
	--[[ Whoever the round is for has been given a body, so nobody on their feet
	     from here on is a round that is over (_checkWipe). Waiting to see one
	     alive first left a round nothing could end when its only player quit, or
	     went back to the menu, while it was loading. ]]
	sawLivingSurvivor = true

	self:_enter(schedule[cursor])
end

--[[
	Whether the round that is ending is a Versus HALF that another half follows.

	A Versus match is two rounds, and the first ends the way a co-op round does,
	usually in a wipe: downing the survivors is the infected side's whole job.
	Everything endRound does after the scoreboard was written for the end of a
	RUN — a wipe sends the server to the main menu, a victory opens the map vote
	— and between halves both were wrong. The menu took every player out of the
	match, so the second half found nobody to start for and never began; the
	vote could move the second half to another map, which is the cross-half
	unfairness rollModifier already refuses for modifiers.

	Asked BEFORE roundEnded fires: VersusService's handler, which runs inside
	that fire, is what puts the half back to 0 after the final one.
]]
local function isVersusHalfTime(): boolean
	if mode ~= GameModeConfig.Modes.Versus then
		return false
	end
	local versus = Registry.find("VersusService")
	if not versus or typeof(versus.isActive) ~= "function" or typeof(versus.getHalf) ~= "function" then
		return false
	end
	local half = versus:getHalf()
	return versus:isActive() and half > 0 and half < GameModeConfig.Versus.Halves
end

--[[
	Ends the round now.

	A team wipe does not run out the clock: the moment the last survivor is down
	for good, the round is over and the result screen is up. Sitting on an empty
	map for nine more minutes is not tension, it is a bug with a timer.
]]
function RoundService:endRound(outcome: string)
	if roundState ~= Enums.RoundState.Starting and roundState ~= Enums.RoundState.InProgress then
		return
	end

	--[[ EVERY MAN FOR THEMSELVES always has a winner, however it ends. Asked before the state is
	     published: every screen reads the name as that arrives. ]]
	local rivals = everyMan()
	if rivals then
		outcome = Enums.RoundState.Victory
	end
	local victory = outcome == Enums.RoundState.Victory
	local elapsed = self:getElapsed()
	-- Kept for whoever asks once the round is over, when getElapsed says 0 (StatsService.stayOf).
	self.lasted = elapsed
	local rivalsVerdict = nil
	if rivals then
		local ok, answer = pcall(rivals.resolve, rivals, elapsed)
		if ok then
			rivalsVerdict = answer
		else
			warnOnce("everymanresolve", "EveryManService:resolve threw: " .. tostring(answer))
		end
	end
	generation += 1
	settleBy = 0

	--[[ The gate goes down with the round. A round that ended DURING the hold —
	     everyone left, or the last survivor quit — would otherwise leave
	     ReadyHold lit on Workspace with nothing left to release it. ]]
	holdUntil = 0
	holdSince = 0
	Intro.clear()
	publishReady(false)

	phase = PHASE.Over
	local now = serverNow()
	setGameAttribute(Attributes.Game.WavePhase, phase)
	setGameAttribute(Attributes.Game.WaveEndsAt, now)
	setGameAttribute(Attributes.Game.RoundEndsAt, now)
	phaseEndsAt = now
	roundEndsAt = now

	-- The Director stops on FL_RoundState too, but saying so explicitly is what
	-- clears its queue: a horde already in flight must not walk into a scoreboard.
	setDirectorActive(false)
	setWaveBudget(0, 1, 0, 0, false)

	-- Asked before the state changes: JobService forgets its round the moment it does.
	local jobsVerdict = nil
	local jobs = Registry.find("JobService")
	if ClassicConfig.isOn("Jobs") and jobs and typeof(jobs.tally) == "function" then
		local ok, tally = pcall(jobs.tally, jobs)
		if ok and typeof(tally) == "table" and (tonumber(tally.asked) or 0) > 0 then
			jobsVerdict = { done = tally.done, asked = tally.asked }
		end
	end

	self:_publishRoundState(outcome, {
		phase = phase,
		waveIndex = waveIndex,
		outcome = outcome,
		elapsed = elapsed,
	})

	local halfTime = isVersusHalfTime()
	if halfTime then
		--[[ The second half is played where the first one was. Pinned now, so
		     whichever of VersusService's backstop and this file's own restart
		     starts it, startRound finds a decision and keeps the map. ]]
		local maps = Registry.find("MapService")
		local current = if maps and typeof(maps.getCurrentId) == "function" then maps:getCurrentId() else ""
		if current ~= "" then
			pendingMap = current
		end
	end

	--[[ Last Light: who was standing in the searchlight when the clock ran out.
	     Asked here, before the result goes out, because the poster is the only
	     place the answer is shown. ]]
	local extracted, extraction = {}, false
	if victory and not rivals then
		local extractionService = Registry.find("ExtractionService")
		if extractionService and typeof(extractionService.resolve) == "function" then
			local ok, names, happened = pcall(extractionService.resolve, extractionService)
			if ok and typeof(names) == "table" then
				extracted, extraction = names, happened == true
			end
		end
	end

	--[[ Wally: still in one piece at Victory, carried or on the floor. Frozen
	     here, like the extraction, because the poster and the XP both read it
	     and the horde is still loose until the lobby. ]]
	local wallyMadeIt = false
	if victory and not rivals then
		local wallyService = Registry.find("WallyService")
		if wallyService and typeof(wallyService.resolve) == "function" then
			local ok, madeIt = pcall(wallyService.resolve, wallyService)
			wallyMadeIt = ok and madeIt == true
		end
	end

	--[[ Campaign: the light towers, the mast and who got out, frozen here,
	     win or lose, before the poster goes out (it is all the poster has to
	     say on a Campaign round). Nil in every other mode, so the payload's
	     `campaign` key is simply absent from theirs. ]]
	local campaignVerdict = nil
	local campaign = campaignService()
	if campaign and typeof(campaign.resolve) == "function" then
		-- With the round's own clock, the TIME SURVIVED the poster prints: the fastest escape is kept from it.
		local ok, verdict = pcall(campaign.resolve, campaign, victory, elapsed)
		if ok and typeof(verdict) == "table" then
			campaignVerdict = verdict
		end
	end
	-- The cutscene hold is over with the round, whichever way it ended.
	campaignFinale = false
	campaignCutsceneAt = 0

	-- Won, over a map with a sky: it gets light now (AtmosphereService). Under a roof nobody would see it.
	local atmosphere = Registry.find("AtmosphereService")
	local dawn = victory
		and ClassicConfig.isOn("Morning")
		and atmosphere ~= nil
		and typeof(atmosphere.hasSky) == "function"
		and atmosphere:hasSky()

	Remotes.Event.RoundEnded:FireAllClients({
		outcome = outcome,
		waveReached = waveIndex,
		elapsed = elapsed,
		scores = self:_buildScores(),
		-- Names of the players who were extracted, and whether a flare went up.
		extracted = extracted,
		extraction = extraction,
		-- LIGHTS ON, WALLY MADE IT.
		wally = wallyMadeIt,
		-- The poster's way of knowing it is a scoreboard between halves, not the
		-- end of the match: it counts down to the next half and does not leave.
		halfTime = halfTime,
		-- Campaign's verdict (towers lit, the mast, the finale, the waves fought,
		-- who escaped); nil, and so absent, in every other mode.
		campaign = campaignVerdict,
		-- Classic's: how many of the radio's jobs were done, of how many; absent when it asked for none.
		jobs = jobsVerdict,
		-- Classic's as well: it gets light behind the poster, which lets some of it through.
		dawn = if dawn then true else nil,
		-- Who won, and everybody's place (EveryManService.resolve); absent in every other mode.
		everyman = rivalsVerdict,
	})

	if rivals then
		local name = if rivalsVerdict and rivalsVerdict.winnerName ~= ""
			then rivalsVerdict.winnerName
			else "Nobody"
		local line = string.format("%s was the last one standing.", name)
		setObjective(line)
		say("", line, SAY_ANNOUNCE)
	elseif victory and mode == CAMPAIGN then
		setObjective(CampaignConfig.Copy.VictoryLine)
		say("", CampaignConfig.Copy.VictorySay, SAY_ANNOUNCE)
	elseif victory then
		setObjective("You held out.")
		say(
			"",
			if dawn then "That's it. We held. It's getting light." else "That's it. We held.",
			SAY_ANNOUNCE
		)
		if dawn then
			playUi(AudioConfig.UI.Dawn)
		end
	else
		setObjective("The team is down.")
		say("", "They're all down.", SAY_ANNOUNCE)
	end

	--[[ Whether this was a Campaign round, read now: `mode` is this round's
	     until the next startRound, but the decision below is made seconds
	     later. Whom it sends home is settled now too (homeward), for the same
	     reason, and before roundEnded, where MatchmakingService forgets the
	     picks of everybody on the list. After a Campaign round that is
	     everybody in the match, who are told to pick again. After a wipe in the
	     other modes it is everybody but those still asking to play. ]]
	local campaignRun = mode == CAMPAIGN
	table.clear(homeward)
	if campaignRun or (outcome == Enums.RoundState.TeamWipe and not halfTime) then
		for _, player in Players:GetPlayers() do
			if
				player:GetAttribute(Attributes.Player.LeftMatch) ~= true
				and (campaignRun or not asksToPlay(player))
			then
				homeward[player] = true
			end
		end
	end

	--[[ How long the lobby waits for the server from here on, said once for whoever needs it
	     (MatchmakingService's clock and its picks). A team that is sent home needs the poster's
	     time and a moment to go. The rest of PostRoundDuration belongs to the vote, which is
	     only held after a win: after a wipe it was twenty seconds of a countdown standing
	     still, for somebody who had pressed PLAY AGAIN long before. ]]
	local rest = if campaignRun or (outcome == Enums.RoundState.TeamWipe and not halfTime)
		then GameModeConfig.resultsTime(mode, outcome == Enums.RoundState.TeamWipe) + HOME_GAP
		else GameModeConfig.Matchmaking.PostRoundDuration
	self.restUntil = serverNow() + rest

	self.roundEnded:fire(outcome)
	-- After the payouts, which ask it for the places.
	if rivals then
		rivals:stop()
	end

	local mine = generation

	--[[
		The result gets the screen to itself, and THEN the vote.

		This used to open the vote on the same frame the round ended, so a card
		asking about the next map landed on top of the moment a team found out
		whether they held. Whatever the round was worth went with it.

		The winner is still cloned into storage the moment it is known, so the
		swap at the start of the next round is a reparent either way — the delay
		costs presentation time, not loading time.
	]]
	task.delay(GameModeConfig.resultsTime(mode, outcome == Enums.RoundState.TeamWipe), function()
		if mine ~= generation then
			return
		end

		-- Half time: nobody goes home and nothing is voted on. VersusService has
		-- already swapped the sides and starts the next half itself.
		if halfTime then
			return
		end

		--[[
			A CAMPAIGN ROUND ENDS THE RUN, WIN OR LOSE.

			After the escape comes the results poster and then the main menu: a
			Campaign round never runs straight into another. A Campaign win used
			to take the victory path below, which is Classic's: the map vote,
			then back to the lobby. MatchmakingService remembers each player's
			last pick, so the lobby claimed Campaign again from those picks the
			moment the round stopped, counted down, and started a new round 50
			seconds after the old one ended without anybody choosing one. That
			suits a Classic win, which earns the next map. After the escape,
			playing again is the team's decision.

			So everybody the round was for goes home, as after a wipe. LeftMatch
			is what makes it stick: the next round's spawn and the lobby's
			headcount both skip a player who carries it, so the lobby claims
			nothing and runs no clock. (MatchmakingService also forgets the
			picks as the round ends, so nothing is claimed during the poster
			either.) Picking a mode clears the flag, as always.

			No vote is held. The next round's map is chosen by the vote that
			runs with the lobby countdown once somebody picks a mode, from the
			maps that mode allows. A vote held now would pick a map for a round
			nobody has asked for, and its result would stop that later vote
			from opening.

			Both service calls are guarded: one body that cannot be removed
			must not keep the rest of the team out of the menu.
		]]
		if campaignRun then
			local survivors = Registry.find("SurvivorService")
			local versus = Registry.find("VersusService")
			for player in homeward do
				if player.Parent == Players then
					player:SetAttribute(Attributes.Player.LeftMatch, true)
					player:SetAttribute(Attributes.Player.Ready, false)
					if survivors and typeof(survivors.leaveRound) == "function" then
						pcall(survivors.leaveRound, survivors, player)
					end
					-- The LeaveMatch remote's own exit, as the wipe's below.
					if versus and typeof(versus.leaveMatch) == "function" then
						pcall(versus.leaveMatch, versus, player)
					end
				end
			end
			table.clear(homeward)
			--[[ To every client, as the wipe's: a poster still up comes down and a
			     closed menu opens, and a menu already open (PLAY AGAIN, RETURN)
			     is left as it is. ]]
			Remotes.Event.ReturnToMenu:FireAllClients({ reason = outcome })
			return
		end

		--[[
			A WIPE ENDS THE RUN, NOT JUST THE ROUND.

			The team died. There is no next map for them to vote on and no reason
			to hold everybody in a lobby waiting to be spawned into another one —
			so once the scoreboard has had its eight seconds, the server sends
			them back to the main menu, which is the same place RETURN TO MAIN MENU
			puts them and by the same mechanism.

			LeftMatch is the flag that makes it stick. It outlives the round, so
			the post-round _startIfReady below finds nobody in the match and does
			not start one; picking a mode again is what clears it, which is
			MatchmakingService's job and the reason coming back is a decision.

			And a decision already made stands. Everybody used to be sent home
			here, whoever had just pressed PLAY AGAIN included: its button comes
			up two seconds into those eight, so after a wipe it could never
			work, and the round it had asked for started without them.

			A Classic or Versus VICTORY is deliberately not this. Holding out earns
			the next map, and the vote is the thing that offers it. (A Campaign
			one is: see above.)
		]]
		if outcome == Enums.RoundState.TeamWipe then
			local survivors = Registry.find("SurvivorService")
			local versus = Registry.find("VersusService")
			for player in homeward do
				if player.Parent ~= Players then
					continue
				end
				player:SetAttribute(Attributes.Player.LeftMatch, true)
				player:SetAttribute(Attributes.Player.Ready, false)
				if survivors and typeof(survivors.leaveRound) == "function" then
					survivors:leaveRound(player)
				end
				-- The same exit the LeaveMatch remote takes, so a finished Versus
				-- match does not keep a roster of people sitting in the menu.
				if versus and typeof(versus.leaveMatch) == "function" then
					versus:leaveMatch(player)
				end
			end
			table.clear(homeward)
			Remotes.Event.ReturnToMenu:FireAllClients({ reason = outcome })
			return
		end

		--[[ And only for somebody. With everybody back in the menu (RETURN TO
		     LOBBY on the poster) there is no next round yet: the vote came up
		     over the menu, was answered, and nothing started. The countdown
		     holds one of its own once somebody has picked a mode. ]]
		local vote = Registry.find("MapVoteService")
		if vote and playersInTheMatch() > 0 then
			pendingMap = vote:beginVote()
		end
	end)

	-- A server that sits on a result screen forever cannot be playtested twice.
	-- MatchmakingService owns this decision when it exists; until then the round
	-- comes back on its own.
	task.delay(rest, function()
		if mine ~= generation then
			return
		end
		self:_returnToLobby()
		self:_startIfReady()
	end)
end

--[[ Per-player facts a scoreboard can render. Read from attributes rather than
     from service calls: this runs on the frame a round ends, when half the
     services are already tearing state down. ]]
function RoundService:_buildScores(): { [string]: any }
	-- Folded in rather than replaced: the attribute-derived fields below are
	-- readable even while services are tearing down, and the tally is a bonus
	-- when it is there rather than something the scoreboard depends on.
	local tally = {}
	local statsService = Registry.find("StatsService")
	if statsService then
		local ok, snapshot = pcall(function()
			return statsService:snapshot()
		end)
		if ok and typeof(snapshot) == "table" then
			tally = snapshot
		end
	end

	local scores = {}
	for _, player in Players:GetPlayers() do
		local state = Attributes.get(player, Attributes.Player.State, Enums.SurvivorState.Spectating)
		--[[ Not in the round, so not on its board: sitting in the menu, walked
		     out, or still waiting to join. They used to get a row that said they
		     had died. Versus's infected read as Spectating too, and were in it. ]]
		--[[ Except whoever's connection dropped out of it and who is back: they
		     were in it, and are named, as watching. ]]
		local comingBack = dropped[player.UserId] ~= nil and not leavers[player.UserId]
		if state == Enums.SurvivorState.Spectating and not playsInfected(player) and not comingBack then
			continue
		end
		local row = {
			state = state,
			--[[ On their feet, or held by something. Not down and not hanging: a
			     team is wiped the moment nobody is left to help the ones on the
			     floor, so most losses end with the last of them down rather
			     than dead, and a board under WIPED OUT that calls them standing
			     is wrong. `state` says which of the two it was. ]]
			alive = state ~= Enums.SurvivorState.Dead
				and state ~= Enums.SurvivorState.Spectating
				and state ~= Enums.SurvivorState.Incapacitated
				and state ~= Enums.SurvivorState.LedgeHanging,
			incaps = Attributes.get(player, Attributes.Player.IncapCount, 0),
			-- The side they played, for their own words on the poster: the sides change before it is read.
			infected = if playsInfected(player) then true else nil,
		}
		local counted = tally[player.Name]
		if typeof(counted) == "table" then
			for key, value in counted do
				if row[key] == nil then
					row[key] = value
				end
			end
		end
		scores[player.Name] = row
	end
	return scores
end

function RoundService:_returnToLobby()
	-- An empty server gets here without an end; after one this does nothing.
	local rivals = everyMan()
	if rivals then
		rivals:stop()
	end
	generation += 1
	settleBy = 0
	cursor = 0
	waveIndex = 0
	phase = PHASE.Over
	startedAt = 0
	roundEndsAt = 0
	phaseEndsAt = 0

	--[[ And the ready gate, for the same reason endRound clears it: an empty
	     server during the hold must not leave ReadyHold lit for whoever joins
	     next. ]]
	holdUntil = 0
	holdSince = 0
	pausedSince = 0
	Intro.clear()
	publishReady(false)

	campaignFinale = false
	campaignCutsceneAt = 0
	lastLine = nil

	setGameAttribute(Attributes.Game.WaveIndex, 0)
	setGameAttribute(Attributes.Game.WavePhase, phase)
	setGameAttribute(Attributes.Game.WaveEndsAt, 0)
	setGameAttribute(Attributes.Game.RoundEndsAt, 0)
	-- Campaign's count of waves fought goes back to none with the round.
	if mode == CAMPAIGN then
		setGameAttribute(Attributes.Game.CampaignWave, 0)
	end

	local infected = Registry.find("InfectedService")
	if infected then
		infected:despawnAll()
	end

	self:_publishRoundState(Enums.RoundState.Lobby, { phase = phase, waveIndex = 0 })
	setObjective("Waiting for survivors")
end

--[[ Starts a round if nobody else owns that decision. MatchmakingService runs
     the lobby countdown and calls startRound itself when it exists; a developer
     pressing Play with no matchmaking must still get a round. ]]
function RoundService:_startIfReady()
	if roundState ~= Enums.RoundState.Lobby then
		return
	end

	--[[
		Nothing auto-starts until the server has finished booting.

		This is the whole reason the main menu kept vanishing, and it took two
		goes to get right because there are two callers. The check below asks
		whether MatchmakingService has `started`, and during the boot the honest
		answer is "not yet" — it starts several entries after this one, and that
		stays true however the list is reordered because a service cannot have
		started before the phase reaches it. (The exact positions used to be
		written down here and drifted the first time a module was inserted
		between them.) Read as "there is no matchmaking here", that starts a
		round in the middle of boot.

		Deferring the call at the end of start() fixed only that one caller.
		Players.PlayerAdded is the other, and in Studio's Play Solo the player
		joins WHILE modules are still starting, so it walked straight through the
		same hole. Gating the function itself covers every caller there will ever
		be, including the next one somebody adds.
	]]
	if not bootComplete then
		return
	end

	--[[
		Only stand down for a matchmaking service that actually finished starting.
		It sets `started` as the final statement of its own start(), which the
		bootstrap pcalls — so a service that threw partway through is registered
		but inert, and if we deferred to it nothing would ever start a round.
	]]
	local matchmaking = Registry.find("MatchmakingService")
	if matchmaking and matchmaking.started then
		return
	end
	if #Players:GetPlayers() < CLASSIC.MinPlayersToStart then
		return
	end

	--[[ Said out loud, because it is the unusual path. A round beginning without
	     anybody choosing a mode is correct only when there is genuinely no
	     matchmaking on this server, and if that is ever wrong again this line is
	     what says so in the first second of the log. ]]
	print(
		string.format(
			"[RoundService] starting %s directly — no MatchmakingService is running, %d player(s) present",
			mode,
			#Players:GetPlayers()
		)
	)
	self:startRound(mode)
end

-- ════════════════════════════════════════════════════════════════════════════
--  The tick
-- ════════════════════════════════════════════════════════════════════════════

--[[
	A team that cannot recover ends the round.

	Read from survivor STATE rather than from whether a character exists: a
	character is briefly nil across every respawn, and a wipe declared in that
	gap would end a round the team was still winning.

	── WHY THIS IS NOT "EVERYBODY DEAD" ────────────────────────────────────────
	It used to be. getAliveSurvivors counts anyone who is not Dead and not
	Spectating, which includes every INCAPACITATED survivor — so four people on
	the floor calling for help was not a wipe, and the round ran until the last
	of them bled out. At IncapBleedPerSecond against IncapHealth that is a
	hundred and fifty seconds each, with nobody able to do anything about it:
	a revive, a pull-up and a defibrillator are interactions only an UPRIGHT
	survivor may begin, and there were none.

	So the question is not "is anyone alive" but "can anyone still change the
	outcome", which SurvivorService.canTeamRecover answers — and which
	deliberately still counts a PINNED survivor, because a downed teammate can
	shoot the thing holding them.

	`sawLivingSurvivor` still guards the start: every survivor is Spectating for
	the moment before the first spawn, and that must not read as a wipe.
]]
function RoundService:_checkWipe(): boolean
	-- No team, no wipe: it is over when one is left, and that one has won.
	local rivals = everyMan()
	if rivals then
		if rivals:isOver() then
			self:endRound(Enums.RoundState.Victory)
			return true
		end
		return false
	end
	if not CLASSIC.EndOnTeamWipe then
		return false
	end
	local survivors = Registry.find("SurvivorService")
	if not survivors then
		return false
	end

	if #survivors:getAliveSurvivors() > 0 then
		sawLivingSurvivor = true
	end
	if not sawLivingSurvivor or #Players:GetPlayers() == 0 then
		downSince = 0
		return false
	end

	if survivors:canTeamRecover() then
		downSince = 0
		return false
	end

	--[[ Held for a beat. There is nothing to recover from — the check above
	     already said so — but the last survivor going down is a moment, and
	     cutting to a scoreboard on the same frame reads as the game looking
	     away from it. ]]
	local now = os.clock()
	if downSince == 0 then
		downSince = now
		return false
	end
	if now - downSince < CLASSIC.TeamWipeGrace then
		return false
	end

	self:endRound(Enums.RoundState.TeamWipe)
	return true
end

--[[
	Holds wave 1 while the team decides, and returns true while it is holding.

	It works by pushing `startedAt` FORWARD rather than by pausing a phase. That
	distinction is the whole design: everything about a round — every wave
	boundary, the boss releases, the round's own end — is an offset from
	startedAt, so moving it moves all of them together and not one line of the
	arithmetic downstream has to learn that a gate exists. Pausing the prep phase
	alone would have started wave 1 late and then run the remaining fourteen on
	the original clock.

	Released by the team readying up, or by CLASSIC.ReadyCap, whichever comes
	first. The cap is what makes this safe to ship: see GameModeConfig.

	The push is measured between steps rather than added per frame, so a hitch
	during the hold cannot quietly cost the round seconds.
]]
--[[
	Holds the entire schedule still while the game is paused.

	The same trick the ready gate uses, and reusing it is the reason a pause did
	not need a single line of new arithmetic anywhere downstream: every wave
	boundary, every boss release and the round's own end are offsets from
	`startedAt`, so pushing that forward pushes all of them together. See
	_stepHold, which explains it at length and has been carrying it since before
	pausing existed.

	Measured between steps rather than added per frame, so a hitch during a pause
	cannot quietly cost the round seconds — and so a pause that outlives a server
	hiccup is still exactly as long as it looked.
]]
function RoundService:_stepPause(): boolean
	if pausedSince == 0 then
		return false
	end

	local now = serverNow()
	local shift = math.max(now - pausedSince, 0)
	pausedSince = now
	startedAt += shift
	roundEndsAt += shift
	phaseEndsAt += shift
	--[[ The ready gate can be up when the pause starts — a solo player pausing
	     during prep is the single most likely time for this to happen at all —
	     and its own deadline is in the same clock. ]]
	if holdUntil > 0 then
		holdUntil += shift
		holdSince += shift
	end

	setGameAttribute(Attributes.Game.RoundEndsAt, roundEndsAt)
	setGameAttribute(Attributes.Game.WaveEndsAt, if holdUntil > 0 then holdUntil else phaseEndsAt)
	return true
end

--[[ Starts and stops the hold above. PauseService owns the policy — who may
     pause, and when — and calls this; RoundService owns nothing but the clock. ]]
function RoundService:setClockPaused(on: boolean)
	if on == true then
		if pausedSince == 0 then
			pausedSince = serverNow()
		end
		return
	end

	if pausedSince == 0 then
		return
	end
	--[[ One last shift on the way out, so the tail of the pause between the most
	     recent step and this moment is paid for as well. Without it every pause
	     quietly costs the round up to one tick — bounded rather than
	     accumulating, but a player who pauses often enough would still be handed
	     a shorter round than one who never does, and there is no reason to make
	     them pay for it. ]]
	self:_stepPause()
	pausedSince = 0
end

function RoundService:_stepHold(): boolean
	if holdUntil <= 0 then
		return false
	end

	local now = serverNow()
	--[[ The last of the films is over, or the longest there can be is: the cap is what it always was,
	     and whole, because it is time to choose in and nobody could until now. ]]
	stillShort()
	if Intro.step(now >= holdUntil - readyCap()) then
		holdUntil = now + readyCap()
		setGameAttribute(Attributes.Game.WaveEndsAt, holdUntil)
	end
	if readySatisfied() or now >= holdUntil then
		self:_releaseHold()
		return false
	end

	local shift = math.max(now - holdSince, 0)
	holdSince = now
	startedAt += shift
	roundEndsAt += shift
	phaseEndsAt += shift
	setGameAttribute(Attributes.Game.RoundEndsAt, roundEndsAt)

	--[[ Republished every step because a player joining or leaving changes the
	     denominator, and a gate showing "2 / 4" to a team of three is a gate
	     nobody trusts. It is one attribute write on an unchanged value, which
	     setGameAttribute skips. ]]
	publishReady(true)
	return true
end

--[[ Lets the round go. The prep clock is put back to a full PrepDuration from
     NOW rather than from the original start, so a team that readied instantly
     still gets its fifteen seconds to find a gun — the gate buys deliberation
     time, it does not spend the run-up. ]]
function RoundService:_releaseHold()
	if holdUntil <= 0 then
		return
	end
	holdUntil = 0
	holdSince = 0
	Intro.clear()
	publishReady(false)

	local entry = schedule[cursor]
	if not entry then
		return
	end
	if stillShort() then
		-- The whole clock is moved, as skipTo does it, so that everything counted from the start stays together.
		local shift = math.max(CLASSIC.PrepDuration - prepSeconds(), 0)
		startedAt -= shift
		roundEndsAt -= shift
		setGameAttribute(Attributes.Game.RoundEndsAt, roundEndsAt)
	end
	phaseEndsAt = startedAt + entry.endsAt
	setGameAttribute(Attributes.Game.WaveEndsAt, phaseEndsAt)
	if mode == CAMPAIGN then
		-- Where to go rather than how long until: "Gear up — light tower 1 is up the road".
		lastLine = { "release" }
		setObjective(campaignLine("release", nil))
	else
		setObjective(string.format("Gear up — first wave in %d seconds", math.floor(prepSeconds())))
	end
	say("", "Move out.", SAY_ANNOUNCE)
end

function RoundService:_step()
	if roundState ~= Enums.RoundState.Starting and roundState ~= Enums.RoundState.InProgress then
		return
	end

	-- An empty server is not a wipe and not a victory. Put the round back in the
	-- lobby so the next person to join gets a fresh fifteen minutes rather than
	-- dropping into the middle of one nobody played.
	if #Players:GetPlayers() == 0 then
		self:_returnToLobby()
		return
	end

	-- Still setting itself up: there is no clock yet, and nobody to be wiped out.
	if serverNow() < settleBy then
		return
	end

	--[[ Campaign's escape cutscene. The finale's last wave has ended with the
	     team alive, the horde is gone and nothing is scheduled: the round holds
	     here, with no pause, no wipe check and no schedule, and CampaignService
	     ends it when the helicopter has gone. The watchdog is the guarantee that
	     a broken cutscene cannot hold the server forever. Always 0 outside
	     Campaign. ]]
	if campaignCutsceneAt > 0 then
		if
			serverNow() - campaignCutsceneAt
			> CampaignConfig.Cutscene.Duration + CampaignConfig.Cutscene.Watchdog
		then
			warnOnce("cutscenewatchdog", "the Campaign cutscene never ended the round; ending it now")
			self:endRound(Enums.RoundState.Victory)
		end
		return
	end

	--[[ Ahead of the wipe check on purpose. Nothing can hurt anybody while the
	     game is paused, so the only thing _checkWipe could do with a paused round
	     is trip its own grace timer on a team that went down before the pause and
	     call it a wipe they never had a chance to answer. ]]
	if self:_stepPause() then
		return
	end

	if self:_checkWipe() then
		return
	end

	if self:_stepHold() then
		return
	end

	local elapsed = serverNow() - startedAt

	-- Classic's and Versus's alone: Campaign has no clock to run out, and nobody else holds on together.
	if
		mode ~= CAMPAIGN
		and mode ~= EVERYMAN
		and not warnedFinal
		and CLASSIC.TotalDuration - elapsed <= FINAL_WARNING
	then
		warnedFinal = true
		say("", string.format("%d seconds! Hold on!", FINAL_WARNING), SAY_ANNOUNCE)
	end

	--[[ Campaign's ladder never runs out: a few more overtime waves go on the
	     end whenever it gets short, until power-on replaces the rest with the
	     finale. ]]
	if
		mode == CAMPAIGN
		and not campaignFinale
		and #schedule - cursor < CampaignConfig.Ladder.ExtendWhenLeft
	then
		Ladder.extend(schedule, CampaignConfig.Ladder.ExtendBy)
	end

	-- Phase boundaries are compared against the SCHEDULE, never accumulated, so a
	-- hitch that swallows two boundaries at once still runs both in order.
	while cursor <= #schedule do
		if elapsed < schedule[cursor].endsAt then
			return
		end
		cursor += 1
		if cursor > #schedule then
			-- Campaign never wins on the clock: its schedule ends in the finale's
			-- hand-over to the escape (or, after a monstrous hitch, more ladder).
			if mode == CAMPAIGN then
				self:_campaignScheduleEnd()
				return
			end
			-- Reaching the end of the last wave alive is the win, at four survivors
			-- or at one. Unconditional, and deliberately: GameModeConfig has a
			-- VictoryRequiresAllAlive flag set false, but nothing reads it, so
			-- naming it here read as "this line honours the flag" when in fact
			-- flipping it would change nothing at all. Either wire it up or drop
			-- it; until then the behaviour is stated rather than delegated.
			self:endRound(Enums.RoundState.Victory)
			return
		end
		self:_enter(schedule[cursor])
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Public reads
-- ════════════════════════════════════════════════════════════════════════════

function RoundService:getState(): string
	return roundState
end

function RoundService:getMode(): string
	return mode
end

function RoundService:getPhase(): string
	return phase
end

function RoundService:getWaveIndex(): number
	return waveIndex
end

--[[ The wave being fought, or the one just cleared during a breather. Clamped by
     GameModeConfig, so it is never nil — a caller in the lobby gets wave 1 and
     has FL_WavePhase to tell it that the round has not started. ]]
function RoundService:getWave(): any
	-- The row that is being fought: Campaign's lasts longer than Classic's of the same number.
	local entry = schedule[cursor]
	return if entry and entry.wave then entry.wave else GameModeConfig.getWave(math.max(waveIndex, 1))
end

function RoundService:isBreather(): boolean
	return phase == PHASE.Breather
end

--[[ The game's voice, for another service that has a line to deliver. The same
     `say` the waves and the bosses use — see the header on callouts — so an
     event's transmission queues behind a wave announcement instead of landing on
     top of it. ]]
function RoundService:announce(speaker: any, text: any, duration: any)
	if typeof(text) ~= "string" or text == "" then
		return
	end
	say(
		if typeof(speaker) == "string" then speaker else "",
		text,
		if typeof(duration) == "number" then duration else nil
	)
end

--[[ On to the break before this wave, for a look at what comes then (FL_DebugTest "Stage:<n>"): the whole clock is
     moved, so all that is measured by it (the light, the bell) is where it would be. Classic and Versus only, forward
     only, and not while the round waits for READY. Wave 1 has the prep before it, which is where a round starts. ]]
function RoundService:skipTo(wave: number): boolean
	if not self:isRunning() or mode == CAMPAIGN or everyMan() or holdUntil > 0 or serverNow() < settleBy then
		return false
	end
	for index, entry in schedule do
		if entry.phase == PHASE.Breather and entry.index == wave - 1 and index > cursor then
			local shift = math.max(entry.startsAt - self:getElapsed(), 0)
			startedAt -= shift
			roundEndsAt -= shift
			setGameAttribute(Attributes.Game.RoundEndsAt, roundEndsAt)
			setWaveBudget(0, 1, 0, 0, false)
			cursor = index
			self:_enter(entry)
			return true
		end
	end
	return false
end

-- How many seconds the round's own voice, RADIO included, has been quiet for.
function RoundService:quietFor(): number
	return serverNow() - spokeAt
end

--[[ How many more seconds the captions it has sent take to read, 0 once they are done. The
     screens hurry when several wait, so this is the longest it can be. What a survivor
     says by himself waits for it (Survivors/VoiceService). ]]
function RoundService:captionLeft(): number
	return math.max(captionsUntil - serverNow(), 0)
end

function RoundService:isRunning(): boolean
	return roundState == Enums.RoundState.Starting or roundState == Enums.RoundState.InProgress
end

--[[ Seconds to the end of the whole round. Zero outside one, so a HUD can render
     it blind. ]]
function RoundService:getTimeRemaining(): number
	if not self:isRunning() then
		return 0
	end
	return math.max(roundEndsAt - serverNow(), 0)
end

--[[ Seconds to the end of the current phase — the wave, or the breather. ]]
function RoundService:getWaveTimeRemaining(): number
	if not self:isRunning() then
		return 0
	end
	return math.max(phaseEndsAt - serverNow(), 0)
end

function RoundService:getElapsed(): number
	if not self:isRunning() then
		return 0
	end
	return math.max(serverNow() - startedAt, 0)
end

-- ════════════════════════════════════════════════════════════════════════════
--  Coming in late, coming back, going home
--
--  MatchmakingService decides who is let into a running round. What becomes of
--  them is decided here, because the round owns the clock and is what remembers
--  who has already been in it.
-- ════════════════════════════════════════════════════════════════════════════

--[[ Whether the round is still setting itself up: claimed, and its map or its
     bodies on their way (startRound). Nobody's screen has been told it is
     starting yet, so to everybody in the menu this is still the countdown. ]]
function RoundService:isSettingUp(): boolean
	return self:isRunning() and serverNow() < settleBy
end

--[[
	Whether somebody asking now could still get onto the team of the round that
	is running: before the first wave, in a breather, or because another way in is
	still to come (nextWayIn). MatchmakingService's door for the players of this
	server, and what the menu calls JOIN IN PROGRESS. Never asked in Versus.
]]
function RoundService:hasWayIn(): boolean
	if not self:isRunning() then
		return false
	end
	local rivals = everyMan()
	if rivals then
		return takesLateArrivals() and rivals:hasRoom()
	end
	return roundState == Enums.RoundState.Starting
		or (takesLateArrivals() and (phase == PHASE.Breather or nextWayIn() ~= nil))
end

--[[
	MatchmakingService has just let this player into the round running now.
	Answers what happens to them, so that what they are told is what they get:

	  "in"        they are on the team already. Before the first wave there is
	              nothing to interrupt, and a breather is the moment for it.
	  "breather"  a wave is running: they watch, and join at the next breather
	              (_dropInWaiting, through MatchmakingService:isAdmitted).
	  "wave"      the same in Campaign's finale, which has no breathers: they join
	              as its next wave starts.
	  "watch"     they watch to the end. Out of lives is out, and leaving is
	              final for the round; or the last wave is already running.
	              (Campaign's escape still takes a teammate whose connection
	              dropped along with the dead: see isComingBack.)

	The first time a round lets somebody in who has to wait, the team is told
	they are coming. (Somebody who is in at once says so themselves.)

	Two things keep a dropped connection from being worth anything. Whoever went
	in the breather running now waits for the next one: in at once, dropping out
	and back between two waves would be a heal that cost nothing. And whoever died
	in the finale does not get up again before the escape, because nobody who
	stayed does.

	Versus has rules of its own: VersusService puts a late arrival on a side by
	itself, and has done by the time this is asked, so here they only "watch".
	Except while the round is setting itself up, when nobody has a side yet.
]]
function RoundService:letIn(player: Player): string
	local survivors = Registry.find("SurvivorService")
	if not survivors or not self:isRunning() then
		return "watch"
	end
	if mode == GameModeConfig.Modes.Versus then
		if not self:isSettingUp() then
			-- Nobody has a side for having joined the server. Whoever asks for VERSUS gets one here.
			local versus = Registry.find("VersusService")
			if not versus or not versus:isActive() then
				return "watch"
			end
			versus:assignTeam(player)
		end
		return "in"
	end
	local rivals = everyMan()
	if rivals then
		return rivals:letIn(player, takesLateArrivals())
	end
	local spent = dropped[player.UserId]
	if
		leavers[player.UserId]
		or survivors:isEliminated(player)
		or (spent and spent.deaths >= GameConfig.Survivor.DeathsPerRound)
	then
		return "watch"
	end
	if survivors:getState(player) ~= Enums.SurvivorState.Spectating then
		return "in" -- and was before they asked
	end

	local slot = table.find(Players:GetPlayers(), player) or 1
	if roundState == Enums.RoundState.Starting then
		-- While the map is still loading, startRound has yet to come to them.
		if bodiesOut then
			self:_dropIn(survivors, player, slot)
		end
		return "in"
	end
	if not takesLateArrivals() then
		return "watch"
	end

	-- Whether they went since the last breather began: it has given them nothing.
	local justGone = spent ~= nil and spent.breathers == breathers
	if phase == PHASE.Breather and not justGone then
		self:_dropIn(survivors, player, slot)
		return "in"
	end
	local way = nextWayIn()
	if not way or (way == "wave" and justGone and (spent :: Spent).dead) then
		return "watch"
	end
	if not heralded[player.UserId] then
		heralded[player.UserId] = true
		say("", string.format("%s joins at the next %s.", player.DisplayName, way), SAY_CALLOUT)
	end
	return way
end

--[[ Whether this player's connection dropped out of the round running now, and
     they have not walked out of it since. MatchmakingService puts them back in
     it as soon as their game has loaded, and at any stage: a teammate is not a
     newcomer. And Campaign's escape stands up whoever of them has no body by
     then, as it does the dead (Campaign/Cutscene). ]]
function RoundService:isComingBack(player: Player): boolean
	local rivals = everyMan()
	if rivals then
		return self:isRunning() and rivals:isAway(player.UserId)
	end
	return self:isRunning() and dropped[player.UserId] ~= nil and not leavers[player.UserId]
end

--[[ Whether the round that has just ended sends this player back to the main
     menu once the poster has had its seconds (homeward). MatchmakingService
     asks as roundEnded fires, and forgets the pick of everybody it is true of. ]]
function RoundService:isGoingHome(player: Player): boolean
	return homeward[player] == true
end

--[[ MatchmakingService's word that this player has just picked a mode, which is
     how anybody comes back from the main menu. The send-home at the end of a
     round (homeward) leaves them be from then on, as it leaves anybody who
     sends LeaveMatch: PLAY AGAIN's pick must outlast the poster whatever the
     client sends, in whatever order. The list is empty outside the seconds
     after a round, so this does nothing then. ]]
function RoundService:onModePicked(player: Player)
	homeward[player] = nil
end

-- ════════════════════════════════════════════════════════════════════════════
--  Campaign
--
--  What only the clock's owner can safely do for Campaign: end its schedule
--  in the escape rather than a Victory, replace what is left of the ladder
--  with the finale, and re-say the objective or re-apply the budget when
--  CampaignService's answers change. CampaignService owns everything about
--  the objectives themselves. Every method here does nothing outside a
--  Campaign round.
-- ════════════════════════════════════════════════════════════════════════════

--[[ The schedule has run out, which in Campaign only the finale's last wave
     ending can mean: the team survived it. The round holds still from here
     (see the top of _step), the horde stops, and CampaignService takes over
     with the cutscene and ends the round when the helicopter has gone; if it
     cannot, the round is won now. ]]
function RoundService:_campaignScheduleEnd()
	if not campaignFinale then
		-- The ladder ran dry between extensions: hitch insurance, not a path.
		Ladder.extend(schedule, CampaignConfig.Ladder.ExtendBy)
		cursor = math.min(cursor, #schedule)
		self:_enter(schedule[cursor])
		return
	end
	campaignCutsceneAt = serverNow()
	-- The objective is the clause alone from here ("Get to the chopper").
	lastLine = { "cutscene" }
	setDirectorActive(false)
	setWaveBudget(0, 1, 0, 0, false)
	broadcastDirectorEvent(DIRECTOR_EVENT.Calm, { waveIndex = waveIndex })
	local campaign = campaignService()
	local ok = campaign ~= nil
		and typeof(campaign.onFinaleSurvived) == "function"
		and pcall(campaign.onFinaleSurvived, campaign)
	if not ok then
		self:endRound(Enums.RoundState.Victory)
	end
end

--[[
	POWER ON: the finale starts now. Whatever is left of the ladder, the wave or
	breather under way included, is replaced by the finale's three waves from
	this moment, back to back, and the round's end becomes the end of the last
	of them (FL_RoundEndsAt, which the Campaign card counts down and a pause
	moves like any other stamp). Called by CampaignService when the mast is
	powered; refuses outside a running Campaign round and after the first time.
]]
function RoundService:beginCampaignFinale(): boolean
	if mode ~= CAMPAIGN or campaignFinale or not self:isRunning() or cursor < 1 or cursor > #schedule then
		return false
	end
	--[[ Only the command bar can get here during the ready gate (the mast
	     cannot be powered before the towers it needs exist), and a gate left
	     up would freeze the finale's first wave and then say "Gear up" over
	     it. So it is let go first. ]]
	if holdUntil > 0 then
		self:_releaseHold()
	end
	--[[ And whatever the replaced wave still had coming goes with it: a pack
	     boss staggered behind its first release (waves 8 and 11 can roll one)
	     would otherwise walk into the finale's first wave seconds late. The
	     breather's restock never waits on this, so it is not cut short. ]]
	generation += 1
	local afterRung = schedule[cursor].rung or 0
	local at = math.max(serverNow() - startedAt, 0)
	for index = #schedule, cursor, -1 do
		table.remove(schedule, index)
	end
	local over = if CampaignConfig.wayOut() then CampaignConfig.Door.Waves else nil
	for _, entry in Ladder.finale(at, CampaignConfig.Debug.QuickTest, afterRung, over) do
		table.insert(schedule, entry)
	end
	campaignFinale = true
	roundEndsAt = startedAt + schedule[#schedule].endsAt
	setGameAttribute(Attributes.Game.RoundEndsAt, roundEndsAt)
	self:_enter(schedule[cursor])
	return true
end

--[[ FIND THE WAY OUT: everybody on their feet is at the open door, so the finale
     is over now and not when its clock says (Campaign/WayOut). The same end the
     clock running out comes to, and only from the finale's last wave. ]]
function RoundService:finishCampaignFinale(): boolean
	if mode ~= CAMPAIGN or not campaignFinale or campaignCutsceneAt > 0 or not self:isRunning() then
		return false
	end
	if #schedule == 0 or cursor ~= #schedule then
		return false
	end
	self:_campaignScheduleEnd()
	return true
end

--[[ Says the objective line again with CampaignService's clause as it is now.
     CampaignService calls this when its clause changes (a tower unlocks,
     every tower is lit, the mast is powered, the cutscene starts); the line's
     shape is whatever it was last composed for. A breather's seconds are
     what is left of it, not what it began with. ]]
function RoundService:refreshObjective()
	if mode ~= CAMPAIGN or not self:isRunning() or not lastLine then
		return
	end
	local kind, entry, seconds = lastLine[1], lastLine[2], lastLine[3]
	if kind == "breather" then
		seconds = math.max(math.floor(phaseEndsAt - serverNow() + 0.5), 0)
	end
	local text = campaignLine(kind, entry, seconds)
	if text ~= "" then
		setObjective(text)
	end
end

--[[ Hands the Director the current phase's budget again, so a change in
     CampaignService.getPressureScale (a light tower going out, or coming back)
     reaches the horde now rather than at the next phase. Not once the round is
     holding for the cutscene, whose budget is nothing. For the same number of
     players as the phase began with: somebody who joins or leaves in the middle
     of a wave counts from the next phase on, here as everywhere. ]]
function RoundService:refreshBudget()
	if everyMan() and lastBudget and phase == PHASE.Active then
		-- Somebody is out, and the horde is for whoever is left: counted again.
		setWaveBudget(table.unpack(lastBudget, 1, 5))
		return
	end
	if mode ~= CAMPAIGN or not self:isRunning() or not lastBudget or campaignCutsceneAt > 0 then
		return
	end
	setWaveBudget(table.unpack(lastBudget))
end

-- Whether the round is holding still for Campaign's escape cutscene.
function RoundService:isCampaignCutscene(): boolean
	return campaignCutsceneAt > 0
end

--[[ The true count of waves fought this Campaign round (FL_CampaignWave):
     the rung of the wave or breather under way, or of the finale's last wave
     once it is over. 0 outside Campaign and between rounds. ]]
function RoundService:getCampaignWave(): number
	local entry = if cursor >= 1 then schedule[math.min(cursor, #schedule)] else nil
	return if mode == CAMPAIGN and entry then entry.rung or 0 else 0
end

--[[ Which finale wave is under way (1..3), or of the last once it is over;
     0 before POWER ON, outside Campaign and between rounds. Read off the
     schedule, never matched from the stage: a late POWER ON holds the stage
     at 14 into the finale (Ladder.finale). ]]
function RoundService:getCampaignFinale(): number
	local entry = if cursor >= 1 then schedule[math.min(cursor, #schedule)] else nil
	return if mode == CAMPAIGN and entry then entry.finale or 0 else 0
end

-- ════════════════════════════════════════════════════════════════════════════
--  Boot
-- ════════════════════════════════════════════════════════════════════════════

function RoundService:init()
	-- GameModeConfig ships a validator and says to run it once at boot. If the
	-- waves and TotalDuration ever disagree the round timer and the waves drift
	-- apart, and the symptom (the last wave ending before the clock does) is miles from
	-- the cause.
	local ok, problem = GameModeConfig.validate()
	if not ok then
		warn("[RoundService] GameModeConfig is inconsistent: " .. tostring(problem))
	end

	setGameAttribute(Attributes.Game.Mode, mode)
	setGameAttribute(Attributes.Game.RoundState, roundState)
	setGameAttribute(Attributes.Game.WaveIndex, 0)
	setGameAttribute(Attributes.Game.WavePhase, phase)
	setGameAttribute(Attributes.Game.WaveEndsAt, 0)
	setGameAttribute(Attributes.Game.RoundEndsAt, 0)
end

function RoundService:start()
	--[[
		The team's answer to the ready gate.

		The only thing a client sends about it, and it decides nothing on its
		own: it sets one boolean and `_stepHold` re-reads the whole roster on the
		next step. A client that spams it, sends a non-boolean, or claims to be
		ready while spectating changes nothing — readyTally only counts players
		SurvivorService says are in the round.

		Accepted only while the gate is actually open. Outside it a "ready" flag
		means nothing and setting one would leave the attribute lit through a
		round for no reason.
	]]
	Intro.start(serviceTrove)
	serviceTrove:connect(Remotes.Event.SetReady.OnServerEvent, function(player: Player, ready: any)
		if holdUntil <= 0 then
			return
		end
		-- Everybody's screen counts it, and one that says yes and no a hundred times a second is a light that flickers.
		if not Habits.mayAsk(player, "ready") then
			return
		end
		player:SetAttribute(Attributes.Player.Ready, ready == true)
		publishReady(true)
	end)

	--[[
		Leaving a match in progress.

		Drops the sender out of the round and back to the lobby. It does NOT put
		them in another server: the mode entries on the main menu are how a player
		moves servers here, and this is the smaller thing — stop playing THIS
		round, keep the connection, be here for the next one.

		SurvivorService owns what that means to a body, so this asks rather than
		reaching in. The round carries on for everybody else; if the leaver was
		the last one standing, the wipe check on the next step ends it exactly as
		it would have if they had died.
	]]
	serviceTrove:connect(LeaveMatch.left, function(player: Player)
		--[[
			Marked BEFORE the running check, and that ordering is the whole fix.

			The guard used to cover this entire handler, which meant leaving was a
			no-op in exactly the state a player is most likely to do it from: the
			result screen after a wipe. RoundState is TeamWipe there, isRunning is
			false, nothing happened — and then the next round started and spawned
			everybody in the server, which put somebody who had walked out back in
			a match with the menu still fading off their screen.

			The flag is what makes RETURN TO MAIN MENU mean it. It outlives the
			round, and picking a mode again is what clears it — see
			MatchmakingService.requestMode. Leaving is a decision, so coming back
			is one too.
		]]
		local already = player:GetAttribute(Attributes.Player.LeftMatch) == true
		player:SetAttribute(Attributes.Player.LeftMatch, true)
		--[[ Gone home by their own hand, so a poster's send-home leaves them be:
		     PLAY AGAIN sends this and then picks a mode, and the pick must
		     outlast the poster (homeward). ]]
		homeward[player] = nil

		--[[ Their vote no longer counts toward the gate. Without this, one player
		     leaving during prep could leave the tally at 3/4 forever — the
		     denominator drops with them, but only if it is recounted. ]]
		player:SetAttribute(Attributes.Player.Ready, false)

		-- Read before leaveRound takes the body it is about (see the mark below).
		local spent = hasSpent(player)

		--[[
			And out of the survivor roster, in EVERY state.

			This used to return early unless a round was running, on the reasoning
			that taking a body out needs a round to take it out of. The body, yes.
			The RECORD, no — records outlive rounds, and that is the whole bug.

			Victory, TeamWipe and Lobby all report isRunning() false, and the
			results screen is exactly where this remote gets fired: the client
			sends LeaveMatch on every dismissal of the poster. So a player who
			clicked through their victory screen kept a record in Healthy for the
			rest of the server's life, with no body and no intention of playing.
			canTeamRecover then answers true forever on their behalf, _checkWipe
			can never fire, and the NEXT round cannot end when its real survivors
			go down — it runs its full fifteen minutes with somebody bleeding
			out on the floor and nobody left to reach them.

			leaveRound already returns false for a player who is Spectating, so
			calling it in the lobby is a no-op rather than a special case. The
			lines below it still need a live round, and still say so.
		]]
		local left = false
		local survivors = Registry.find("SurvivorService")
		if survivors and typeof(survivors.leaveRound) == "function" then
			left = survivors:leaveRound(player) == true
		end

		--[[ The round remembers who walked out, so a trip to the menu and back is
		     never a way into a fresh body (letIn). Asked here, while `left` is
		     SurvivorService's answer alone, which is true only when a body, or a
		     corpse, was taken: a watcher who never had one can come back and
		     still drop in. Not after the Versus call below: VersusService keeps
		     its roster when a match ends (sides kept for the next one) and gives
		     a slot to everybody who joins after it, so on a server that has
		     hosted Versus its leaveMatch says true for a bodiless watcher.

		     Somebody back after a dropped connection, and waiting for their
		     breather, has had a body in this round, so leaving is final for them
		     as well. And only when it is something to walk out on (hasSpent):
		     somebody who leaves in the prep with nothing spent and changes their
		     mind is let straight back in, rather than missing the whole round.
		     So is somebody who dropped out before it had begun (`fresh`) and has
		     had no body in it since. But they went by their own hand this time,
		     so from here on nothing puts them back by itself. ]]
		local owed = dropped[player.UserId]
		if owed and owed.fresh then
			owed = nil
			dropped[player.UserId] = nil
		end
		if (left or owed ~= nil) and spent and mode ~= GameModeConfig.Modes.Versus and self:isRunning() then
			leavers[player.UserId] = true
		end

		--[[ And out of a Versus roster. VersusService owns the infected half of
		     its match, which SurvivorService holds no record of, so an infected
		     leaver used to keep a live ghost that the service rebuilt at 5 Hz,
		     and a survivor leaver was put back in a body the next time anybody
		     joined or left the server. ]]
		local versus = Registry.find("VersusService")
		if versus and typeof(versus.leaveMatch) == "function" then
			left = versus:leaveMatch(player) == true or left
		end

		--[[ A repeat changes nothing, so it says nothing. Every later LeaveMatch
		     used to reach the announcement below, which made the remote a way
		     for any client to broadcast to every other client at its own send
		     rate and flush their callouts off the screen. ]]
		if already and not left then
			return
		end

		if not self:isRunning() then
			return
		end

		if holdUntil > 0 then
			publishReady(true)
		end
		local now = os.clock()
		-- And somebody still waiting to come in, whom the team has been told to expect (heralded).
		local expected = left or heralded[player.UserId] == true
		if expected and now - (leaveAnnouncedAt[player] or -math.huge) >= LEAVE_ANNOUNCE_COOLDOWN then
			leaveAnnouncedAt[player] = now
			heralded[player.UserId] = nil
			say("", string.format("%s has left the match.", player.DisplayName), SAY_CALLOUT)
		end
	end)

	local survivors = Registry.find("SurvivorService")
	if survivors then
		--[[ Callouts for the two things a team must hear over gunfire. The line
		     is spoken BY the survivor it happened to, so SubtitleController draws
		     their name in the same colour as their HUD panel and their outline.
		     Everything else a survivor says, a pin's cry with it, is
		     Survivors/VoiceService's. ]]
		if survivors.stateChanged then
			serviceTrove:add(survivors.stateChanged:connect(function(player, newState, oldState)
				if not self:isRunning() then
					return
				end
				if newState == oldState then
					return
				end
				if newState == Enums.SurvivorState.Incapacitated then
					say(player.DisplayName, "I'm down!", SAY_CALLOUT, URGENT)
				elseif newState == Enums.SurvivorState.LedgeHanging then
					say(player.DisplayName, "I'm hanging! Help!", SAY_CALLOUT, URGENT)
				end
			end))
		end
		if survivors.died then
			serviceTrove:add(survivors.died:connect(function(player)
				-- EVERY MAN FOR THEMSELVES says who is OUT, and only then (EveryManService).
				if self:isRunning() and mode ~= EVERYMAN then
					say("", string.format("%s is dead.", player.DisplayName), SAY_CALLOUT, URGENT)
				end
			end))
		end
	end

	serviceTrove:connect(Players.PlayerAdded, function()
		self:_startIfReady()
	end)

	--[[ Gone from the server with the round still running: what they had spent of
	     it is kept, so that coming back gives them that and no more (dropped).
	     Roblox does not say whether they quit or lost the signal, and it does
	     not matter, because nothing is to be gained either way. Nor does it
	     matter that they had spent nothing yet (`fresh`): a tablet is likeliest
	     to close the game while the round's map is loading, and that was the
	     one drop somebody had to find their own way back from, through the menu.

	     Read off the Player's attributes, which SurvivorService publishes and
	     its PlayerRemoving handler leaves in place, so the order the two
	     handlers run in does not matter. The falls go only with a body that
	     was still alive: a survivor who had died was going to get a new one,
	     with none. A watcher who has not had a body changes nothing here: back,
	     they are still a late arrival, or still owed what they were. Nor does
	     somebody LEAVE MATCH has already taken out, who has none either. Until
	     the bodies are out nobody has one, or it is the last round's, and
	     everybody who has not walked out is about to be given one. ]]
	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		local bouncer = Registry.find("BouncerService")
		if bouncer and bouncer:turnedAway(player) then
			return -- never let in, so nobody was counting on them
		end
		if
			mode == GameModeConfig.Modes.Versus
			or mode == EVERYMAN -- which keeps their place itself, and says so
			or not self:isRunning()
			or player:GetAttribute(Attributes.Player.LeftMatch) == true
		then
			return
		end
		local id = player.UserId
		local state = player:GetAttribute(Attributes.Player.State)
		local watching = bodiesOut and (state == nil or state == Enums.SurvivorState.Spectating)

		--[[ The team hears about anybody it was counting on: on it, or on their way
		     to it. Their panel went and nothing was said, so the one left behind
		     could not tell a friend who had gone from one who was standing still.
		     "Dropped out" is true of a quit as well. Not over the escape's film,
		     where nobody is needed and the line would wait for the poster. ]]
		if (not watching or heralded[id] or self:isComingBack(player)) and campaignCutsceneAt == 0 then
			say("", string.format("%s has dropped out.", player.DisplayName), SAY_CALLOUT)
		end
		heralded[id] = nil
		if watching then
			return
		end

		local fresh = not hasSpent(player)
		local dead = not fresh and state == Enums.SurvivorState.Dead
		dropped[id] = {
			fresh = fresh,
			deaths = if fresh then 0 else player:GetAttribute(Attributes.Player.Deaths) or 0,
			-- Whoever lies dead gets what the dead who stay get (_respawnSurvivor), or pulling the plug would be worth it.
			falls = if fresh
				then 0
				elseif dead then CLASSIC.RespawnFalls
				else player:GetAttribute(Attributes.Player.IncapCount) or 0,
			dead = dead,
			breathers = breathers,
		}
	end)

	-- The lobby is quiet on purpose. The Director starts life active, so without
	-- this it runs its own pacing against a round nobody has started yet.
	setWaveBudget(0, 1, 0, 0, false)
	setDirectorActive(false)

	-- THE loop. One connection for the whole round, throttled: everything in it
	-- is a deadline comparison and a list length.
	serviceTrove:connect(RunService.Heartbeat, function(delta)
		accumulator += delta
		if accumulator < TICK_INTERVAL then
			return
		end
		accumulator = 0
		self:_step()
	end)

	--[[
		Deferred, not called here.

		This runs during the bootstrap's start phase, and MatchmakingService is
		further down the list — so at this instant its `started` flag is still
		false and _startIfReady cannot tell "no matchmaking on this server" from
		"matchmaking has not had its turn yet". It read the second as the first
		and started a round at boot. (How MANY entries further down was written
		here once and stopped being true the moment one was inserted between
		them; what matters is only that it is after.)

		Live servers hid it: players arrive after the boot completes, so the
		PlayerAdded path always saw a started matchmaking. Studio's Play Solo does
		not — the player is already there while modules are still starting, Classic
		needs one player, and the round began before the client had drawn its main
		menu. The menu then opened onto a round already in progress and
		immediately closed itself, which looks exactly like the menu being gone.

		task.defer puts this after the whole start phase, which is the earliest
		moment the flag means what it says.
	]]
	--[[ task.defer lands after the bootstrap's synchronous start phase, which is
	     the earliest moment MatchmakingService's `started` flag means what it
	     says. Everything that wants to auto-start a round waits for this. ]]
	local booted = generation
	task.defer(function()
		-- Not if the service was torn down in between; destroy() bumps generation.
		if generation ~= booted then
			return
		end
		bootComplete = true
		self:_startIfReady()
	end)
end

function RoundService:destroy()
	generation += 1
	bootComplete = false
	serviceTrove:destroy()
end

Registry.register("RoundService", RoundService)

return RoundService
