--!nonstrict
--[[
	MatchmakingService — which round you are in, and when it starts.

	One place, one round per server. A player opens the main menu, picks a mode,
	and this service answers exactly one question: do they play HERE, or somewhere
	else? Left 4 Dead answers it the same way, and the order matters more than the
	mechanism:

	  1. Here, if here will have them. The server is idle, or it is already running
	     that mode and still has a way into it (hasWayIn), with room. No teleport,
	     no network round trip — this is the overwhelmingly common case and it has
	     to feel like the menu closed, not like a matchmaker ran.
	  2. Somebody else's server, found in the MemoryStore browser and reached with
	     TeleportAsync (see Teleport.lua). Not for a player who is here with
	     friends, in a party or in a party's own server: they stay together.
	  3. Nobody's server. This one claims the mode and counts down.

	EVERY MAN FOR THEMSELVES cannot be played alone, so there step 3 is a search
	instead: this server is listed as waiting, and 1 and 2 are asked again every few
	seconds until there is somebody (startSearch). QUICK MATCH is the same search in
	any mode.

	── FILL SERVERS, DO NOT SPREAD THEM ────────────────────────────────────────
	The browser is sorted so the FULLEST joinable server wins. Spreading eight
	players across eight servers gives eight people a lonely map and a Director
	with nothing to work with; putting all eight in one gives them a horde. That
	single sort direction is most of what makes the game feel populated.

	── IT MUST DEGRADE INTO A PLAYABLE ROUND ───────────────────────────────────
	MemoryStoreService is unavailable in Studio and throws. TeleportService fails
	there too. Every call into either is wrapped, and every failure path leads to
	the same place: run it on this server. A developer pressing Play must always
	get a round, because a matchmaking error is a game that cannot be tested, and
	an untestable game stops being worked on.

	RoundService owns the round itself — the waves, the clock, the Director's
	budget. This service decides WHICH round a player is in and WHEN one starts,
	and then gets out of the way.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local FirstRound = require(script.Parent.FirstRound)
local QuickSearch = require(script.Parent.QuickSearch)
local LeaveMatch = require(script.Parent.LeaveMatch)
local Teleport = require(script.Parent.Teleport)

local MM = GameModeConfig.Matchmaking
local MODES = GameModeConfig.Modes
local EVERYMAN = MODES.EveryMan
local AGAINST: { [string]: boolean } = GameModeConfig.AgainstPlayers

--[[ MemoryStoreService does not exist on every platform this code can be run on
     (and asking for a service that is not there throws), so even the lookup is
     guarded. Everything downstream treats a missing map as "no other servers". ]]
local memoryStoreService: any = nil
do
	local ok, service = pcall(game.GetService, game, "MemoryStoreService")
	if ok then
		memoryStoreService = service
	end
end

--[[ Cross-server matchmaking needs three things that only a live server has: a
     MemoryStore backend, a JobId to advertise, and a PlaceId to teleport within.
     Deciding this once, at boot, is what makes pressing Play in Studio produce a
     round instead of a stack trace — nothing below ever calls out at all. ]]
local IS_LIVE = not RunService:IsStudio() and game.JobId ~= "" and game.PlaceId ~= 0

--[[ A reserved or private server: a party's own, launched from the lobby. It
     never advertises itself, because nobody can join one by its JobId, and
     listing it sent Quick Play strangers at a server that refused them. ]]
local IS_PRIVATE = game.PrivateServerId ~= ""

--[[ 4Hz, the same clock RoundService runs. Everything in the loop is a deadline
     comparison; the countdown is a number the menu renders, so polling faster
     would buy nothing but traffic. ]]
local TICK_INTERVAL = 0.25

--[[ Repeat the lobby state on this cadence even when nothing changed. A client
     that was still loading when the last change went out would otherwise sit on
     an empty menu forever, and this is four numbers to at most eight people. ]]
local RESEND_INTERVAL = 5

--[[ Seconds between teleport attempts, multiplied by the attempt number. The
     wait is not politeness: a server that refused a join because it was full is
     still full a frame later, and this gives it time to drain a slot. ]]
local TELEPORT_BACKOFF = 0.75

--[[ A client can fire RequestMode as fast as it can send, and every request can
     cost a MemoryStore read and a teleport. One per player per second is faster
     than anyone can click and slow enough that the quota is never at risk. ]]
local REQUEST_COOLDOWN = 1

--[[ How many advertised servers to pull per browse. The map hands them back
     fullest first, so the tail of a longer page is servers we would never pick. ]]
local BROWSE_COUNT = 24
-- And to a page of the whole list (Matchmaking.ListPages). Roblox gives two hundred at most.
local LIST_COUNT = 100
-- More than a server can hold: what the sort key of one that waits has on top of its players.
local LISTED_FIRST = 100

--[[ A state change re-advertises immediately instead of waiting out
     AdvertiseInterval, but never faster than this — player counts churn, and the
     browser does not need to see every single one. ]]
local MIN_ADVERTISE_GAP = 5

--[[ Consecutive MemoryStore failures before cross-server matchmaking leaves the
     store alone. One failure is a blip and deserves a retry; three in a row is an
     outage, and retrying an outage every thirty seconds just fills the log while
     every player still gets a round here. So it rests for RemoteRest seconds, and
     up to RemoteSpread more, so that not every server there is comes back in the
     same second. It used to rest for the life of the server, and one bad minute at
     Roblox left every server that lived through it unable to find another, for
     hours. ]]
local REMOTE_FAILURE_LIMIT = 3
local REMOTE_REST, REMOTE_SPREAD = 120, 60

--[[ How long a move that Roblox took may stay in the air before the menu answers its
     player again. Shorter than the client's own wait (MainMenuController, MOVE_WAIT),
     so that the first press after HOLD ON has gone is heard. ]]
local MOVE_LOST = 35

--[[ What a search allows for: how long a server that could not be reached is left out,
     how long a move that Roblox took may stay in the air before the search goes on
     without it, and how long it leaves a browser alone that did not answer. ]]
local SEARCH = table.freeze({
	LeaveOut = 30,
	MovePatience = 25,
	StoreDown = 15,
	Words = "Use the menu while you wait.",
})

-- A headcount as a sentence says it.
local NUMBER_WORDS = table.freeze({ "one", "two", "three", "four", "five", "six", "seven", "eight" })

local MatchmakingService = {}

local serviceTrove = Trove.new()

-- ── lobby state ─────────────────────────────────────────────────────────────
local claimedMode: string? = nil
local countdownEndsAt = 0 -- absolute server time the lobby countdown fires
--[[ When this lobby began to count, and how long it may go on for: another mode in front is a new
     clock for whoever has to choose a map, but where one player's pick decides, every change of mind
     used to be twenty more seconds for everybody, for as long as they liked. ]]
local countingSince = 0
local LOBBY_LONGEST = 60
-- Whether what is counted is the short one of somebody new who is alone (isFirstAlone), and since when: another mode
-- is a new count.
local countsShort = false
local countsFrom = 0
local lobbyHoldUntil = 0 -- the post-round scoreboard window; no countdown until then
--[[ Set as a round that sends its team home ends (every Campaign round, and a
     wipe in the other modes), to the end of its post-round window. Until then
     only a player with a pick that round did not answer counts in the lobby's
     tally, as a head or as a vote (see lobbyPlayers). It is 0 until the first
     such round ends, and a time already past once that window is over; either
     way it changes nothing. ]]
local picksOnlyUntil = 0

local desired: { [Player]: string } = {} -- the last mode each player asked for
--[[ Who has picked since the last round began, the players another server sent
     with a mode among them, and everybody let into a running round (admit). A
     tie in the lobby's vote goes to these: `desired` outlives a round, so
     without this last round's CLASSIC would count for as much as the CAMPAIGN
     somebody has just pressed. RoundService reads it too (hasPicked). Cleared
     as each round starts, and as it ends for whoever had asked for its mode.
     Weak-keyed. ]]
local pickedFresh: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local lastRequestAt: { [Player]: number } = {}
-- (Each move has a mark of its own, so that an old one's clock does not let go of a new one.)
local teleporting: { [Player]: any } = {}
--[[ Who admit() let into a round already under way to join its team at the next
     breather: somebody new to the server, or back from the main menu or from a
     dropped connection. Cleared as each round starts, so it only ever names
     this round's joiners. RoundService reads it (isAdmitted) at each breather
     of Classic and Campaign, and at each wave of Campaign's finale. Weak-keyed,
     and cleared on PlayerRemoving as well. ]]
local admittedMidRound: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
--[[ Whom FIND ANOTHER SERVER is moving, and whether admit() had let each into
     the running round. The admission is withdrawn while the move is in flight,
     so a breather cannot drop them in on their way out (a body, "I'm here!",
     then gone), and handed back if the move fails, whether TeleportAsync
     throws or TeleportInitFailed reports it later. Cleared with the
     admissions as each round starts, so it never reaches another round. ]]
local movingAdmitted: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
--[[ Whom another server's matchmaker sent for the round running here, or a
     party's code brought into it (seedFromJoinData), by mode, while their
     client is still loading. They are admitted when it has booted
     (onClientBooted, from the bootstrap's RequestInitialState), not at
     PlayerAdded: admit() puts them in the round, now or at the next breather,
     and that would be a body nobody is at the controls of, standing still on a
     loading screen into the next wave. Forgotten as each round starts (that
     round spawns everybody), when the player picks a mode themselves, and on
     PlayerRemoving. ]]
local arriving: { [Player]: string } = setmetatable({}, { __mode = "k" }) :: any
--[[ Whose client has booted, so an arrival seeded after its client already
     reported (a bootstrap still starting this service) is let in at once. ]]
local booted: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
--[[ Whose FIND ANOTHER SERVER TeleportAsync has not come back yet. A second
     press in that wait is not sent: Roblox can refuse it because the first
     move is still going, and that refusal would hand back the admission the
     first one withdrew while it carries the player away. Weak-keyed. ]]
local findYielding: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
-- And the last one Roblox took, of each player: an old one's clock says nothing about a new one.
local findMark: { [Player]: any } = setmetatable({}, { __mode = "k" }) :: any
--[[ How far a party's pick reaches (pickForParty). `takenBy` is the host whose
     pick a member last went along with, `ownWay` the host of a member who has
     picked for themselves since, and is let be until the next round begins.
     `walkedOut` is whoever pressed LEAVE MATCH in a round. No friend's pick moves
     them, however long ago that was, until they say themselves that they are back
     (cameBack). ]]
local along = {
	takenBy = setmetatable({}, { __mode = "k" }) :: any,
	ownWay = setmetatable({}, { __mode = "k" }) :: any,
	walkedOut = setmetatable({}, { __mode = "k" }) :: any,
	-- Who has said that they play in the round that comes next, with a pick or with a vote (nothingOpen).
	said = setmetatable({}, { __mode = "k" }) :: any,
	-- Who has been told that EVERY MAN FOR THEMSELVES cannot start for one, and cannot be searched for.
	toldAlone = setmetatable({}, { __mode = "k" }) :: any,
}
--[[ Whether a round has begun on this server yet. In a party's own server the
     first one is what START was pressed for, and none after it is: the mode the
     party's code carries counts until then and no longer (seedFromJoinData). ]]
local begunHere = false

--[[ QUICK MATCH, and EVERY MAN FOR THEMSELVES picked with nobody here to fight: who is
     looking for other players from this server. `only` is the one mode they want, nil
     for any. `state` and `told` are what their card was last sent, `since` is what it
     counts from. `leaveOut` is the servers that could not be reached, until when.
     `wasLeft` is whether they stood outside the match before they asked: a search called
     off puts them back there, so that the next round here does not take them along. ]]
type Search = {
	since: number,
	only: string?,
	nextLook: number,
	state: string,
	told: string,
	wasLeft: boolean,
	leaveOut: { [string]: number },
	target: string?,
	movedAt: number,
}
local searching: { [Player]: Search } = {}
local lookInFlight = false
--[[ Who has left the round running here, and in which stage. Cleared as each round starts.
     A search does not send them back into it. Weak-keyed. ]]
local leftAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

-- ── cross-server state ──────────────────────────────────────────────────────
local sortedMap: any = nil
local remoteDisabled = not IS_LIVE
local remoteFailures = 0
local advertised = false
local advertiseDirty = true
local advertiseInFlight = false
-- One interval in the past, so the first tick writes rather than waiting out a
-- cadence measured from a process clock that did not start at zero.
local lastAdvertiseAt = -MM.AdvertiseInterval

-- ── loop bookkeeping ────────────────────────────────────────────────────────
local accumulator = 0
local wasRunning = false
local lastWaveIndex = -1
local lastCampaignState: any = nil
local warned: { [string]: boolean } = {}

local sentMode = ""
local sentCountdown = -1
local sentPlayers = -1
local sentCanStart = false
local sentAwaiting = false
local sentRunning = false
local sentJoinable = true
local sentPickedBy = ""
local sentStarring = ""
local sentAt = 0

-- ════════════════════════════════════════════════════════════════════════════
--  Small reads
-- ════════════════════════════════════════════════════════════════════════════

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[MatchmakingService] " .. message)
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

--[[
	Whether this player is actually IN the match this lobby is counting toward.

	LeftMatch is the flag RETURN TO MAIN MENU writes and requestMode clears — see
	RoundService's LeaveMatch handler, which calls it "a decision, so coming back
	is one too". It is the only honest answer to "is this person playing", and
	the lobby was not asking it.

	Everything below counted every player in the SERVER. Somebody sitting in the
	main menu therefore made the countdown run without them: they filled a slot
	against MinPlayersToStart, so three players and one in the menu started
	Versus with three, and their stale `desired` vote helped choose the mode of a
	match they were not in. A wipe made it worse than that, since a wipe now puts
	the WHOLE server in the menu at once.
]]
local function inMatch(player: Player): boolean
	return player:GetAttribute(Attributes.Player.LeftMatch) ~= true
end

--[[ Whoever is put out of a VERSUS here gives up their side, as with LEAVE MATCH. It is theirs from one match to the
     next: they sat in the menu, and a ghost of theirs stood in the fight and counted for one side of it. ]]
local function leaveSides(player: Player)
	local versus = Registry.find("VersusService")
	if versus and typeof(versus.leaveMatch) == "function" then
		pcall(versus.leaveMatch, versus, player)
	end
end

local function playerCount(): number
	local count = 0
	for _, player in Players:GetPlayers() do
		if inMatch(player) then
			count += 1
		end
	end
	return count
end

--[[ How many others here have asked for EVERY MAN FOR THEMSELVES. Only they are its
     players: everybody else here is in the menu, and stays there as it starts. ]]
local function othersAsking(player: Player?): number
	local count = 0
	for _, other in Players:GetPlayers() do
		if other ~= player and inMatch(other) and desired[other] == EVERYMAN then
			count += 1
		end
	end
	return count
end

--[[ Whether this player is one of those a round of `mode` against other players takes. In a
     party's own server that has played, silence goes along with the others (tallyPreferredMode),
     but for EVERY MAN FOR THEMSELVES, which is always asked for. ]]
local function asksFor(player: Player, mode: string): boolean
	if desired[player] == nil and mode ~= EVERYMAN then
		return IS_PRIVATE and begunHere
	end
	return desired[player] == mode
end

--[[ The heads a mode's limits are held against. Against other players that is whoever has
     picked it, and nobody else: see GameModeConfig.AgainstPlayers. ]]
local function headsFor(mode: string): number
	if not AGAINST[mode] then
		return playerCount()
	end
	local count = 0
	for _, player in Players:GetPlayers() do
		if inMatch(player) and asksFor(player, mode) then
			count += 1
		end
	end
	return count
end

-- What a sentence calls a mode.
local function named(mode: string): string
	return if mode == EVERYMAN then GameModeConfig.modeTitle(mode, true) else mode
end

--[[ Each mode carries its own headcount rules — Versus needs four people to be a
     mode at all. An unknown mode falls back to Classic's, which is the permissive
     pair, so a new mode added to the config without limits still starts.
     Campaign's live beside the other two (GameModeConfig.Campaign: Classic's
     eight, from one player). ]]
local function modeConfig(mode: string): any
	return if mode == MODES.Versus
		then GameModeConfig.Versus
		elseif mode == MODES.Campaign then GameModeConfig.Campaign
		elseif mode == EVERYMAN then GameModeConfig.EveryMan
		else GameModeConfig.Classic
end

local function maxPlayersFor(mode: string): number
	return modeConfig(mode).MaxPlayers
end

local function minPlayersFor(mode: string): number
	return modeConfig(mode).MinPlayersToStart
end

--[[ A client can put anything at all in a RequestMode payload: a number, a
     table, a mode that has not existed since the campaign build. Only a value
     that is a key of GameModeConfig.Modes gets past here. ]]
local function normalizeMode(value: any): string?
	if typeof(value) ~= "string" then
		return nil
	end
	local mode = MODES[value]
	--[[ Campaign is a real mode that can be switched off (CampaignConfig.Enabled,
	     on since alpha52). Off, it is refused like a mode that does not exist:
	     from RequestMode, from a party's teleport data and from the server
	     browser alike. ]]
	if mode == MODES.Campaign and not CampaignConfig.Enabled then
		return nil
	end
	return mode
end

--[[ Whether this server has a map Campaign may be played on: one in
     ServerStorage > Maps that MapConfig allows it (none says no today).
     Without one RoundService plays a Campaign round as Classic
     under a menu that said CAMPAIGN, so it is refused here instead. True
     when MapService cannot be asked: RoundService still has the last word. ]]
local function campaignHasMap(): boolean
	local maps = Registry.find("MapService")
	if not maps or typeof(maps.getAvailableIds) ~= "function" then
		return true
	end
	local ok, available = pcall(maps.getAvailableIds, maps)
	return not ok or typeof(available) ~= "table" or #MapConfig.idsForMode(MODES.Campaign, available) > 0
end

-- ── RoundService, read defensively ──────────────────────────────────────────
-- Every one of these tolerates RoundService being absent or half-loaded. This
-- service must be able to run a lobby on a server where the round system failed
-- to boot, because otherwise one broken module takes matchmaking with it.

local function round(): any
	return Registry.find("RoundService")
end

local function roundState(): string
	local service = round()
	if service and typeof(service.getState) == "function" then
		local ok, state = pcall(service.getState, service)
		if ok and typeof(state) == "string" then
			return state
		end
	end
	return Enums.RoundState.Lobby
end

local function roundIsRunning(): boolean
	local state = roundState()
	return state == Enums.RoundState.Starting or state == Enums.RoundState.InProgress
end

local function roundMode(): string
	local service = round()
	if service and typeof(service.getMode) == "function" then
		local ok, mode = pcall(service.getMode, service)
		if ok and typeof(mode) == "string" and MODES[mode] then
			return mode
		end
	end
	return claimedMode or GameModeConfig.DefaultMode
end

local function roundWaveIndex(): number
	local service = round()
	if service and typeof(service.getWaveIndex) == "function" then
		local ok, index = pcall(service.getWaveIndex, service)
		if ok and typeof(index) == "number" then
			return index
		end
	end
	return 0
end

--[[ Whether a round already under way would still take somebody from another
     server, which is what this one advertises. In Classic and Campaign nobody
     is put into the middle of a wave: they are in at once before the first one
     and in a breather, and otherwise they watch and join at the next breather
     (RoundService.letIn). ]]
local function acceptsJoinInProgress(): boolean
	if not roundIsRunning() then
		return false
	end
	local running = roundMode()
	--[[ Campaign is open to strangers until its finale unlocks, whatever the
	     wave: its FL_WaveIndex is the stage, and a slow team is past any one
	     wave long before the radio mast has power. CampaignService writes
	     FL_CampaignState, and an absent or empty one (before prep, or the
	     stub) counts as open. ]]
	if running == MODES.Campaign then
		local state = Workspace:GetAttribute(Attributes.Game.CampaignState)
		local open = state == nil or state == "" or state == "Prep" or state == "Towers"
		return not CampaignConfig.Join.UntilFinale or open
	end
	--[[ Versus does not wait for a breather: VersusService puts a latecomer on
	     a side in the middle of a half that is being scored, and past wave
	     JoinInProgressUntilWave that is no game to send anybody into. ]]
	if running == MODES.Versus then
		return roundWaveIndex() <= MM.JoinInProgressUntilWave
	end
	-- EVERY MAN FOR THEMSELVES takes people in its first stage, and nobody after it.
	if running == EVERYMAN then
		return roundWaveIndex() <= 1
	end
	-- Classic is open at any wave but its last, which has no breather after it.
	return roundWaveIndex() < GameModeConfig.getWaveCount()
end

--[[ And whether it would still take somebody who is in this server already. Not
     the same question: a teammate who arrives with the finale unlocked, or
     running, is a friend and not a stranger, and there is still a wave for them
     to join at. RoundService has the schedule, so it is the one that knows. ]]
local function hasWayIn(): boolean
	local service = round()
	if roundMode() == MODES.Versus or not service or typeof(service.hasWayIn) ~= "function" then
		return acceptsJoinInProgress()
	end
	local ok, way = pcall(service.hasWayIn, service)
	return ok and way == true
end

--[[ Case 1 of the resolution order, as one question. In the lobby the answer is
     yes only for the mode the lobby is already counting down to, or when it is
     counting down to nothing at all. ]]
local function isJoinableHere(mode: string): boolean
	if roundIsRunning() then
		return roundMode() == mode and hasWayIn() and playerCount() <= maxPlayersFor(mode)
	end
	return claimedMode == nil or claimedMode == mode
end

--[[ Whether this player belongs in the round running here though there is no way
     onto its team any more, so that requestMode never goes looking elsewhere
     for them: that search would send one of two friends to a server full of
     strangers. Whoever picks Classic in its last wave, or Campaign in the last
     of its finale, stays to watch the end of it, a couple of minutes at most.

     Not once Campaign's escape has started: a film is no moment to walk in on.
     Except for somebody whose connection dropped out of this round, who has a
     place in it at any stage.

     And whoever picks ANY mode in the seconds a round takes to set itself up is
     in that round, as they were going to be when the countdown reached zero a
     moment ago. Refused, they were left out of it with nothing on the screen:
     the menu closes on everybody as the round starts. (On everybody who asked, where
     players fight each other: there another mode is no way into the fight.) ]]
local function belongsHere(player: Player, mode: string): boolean
	local service = round()
	if not service or not roundIsRunning() then
		return false
	end
	if typeof(service.isSettingUp) == "function" then
		local ok, settingUp = pcall(service.isSettingUp, service)
		if ok and settingUp == true then
			return mode == roundMode() or not AGAINST[roundMode()]
		end
	end
	if roundMode() ~= mode or mode == MODES.Versus or mode == EVERYMAN then
		return false
	end
	if mode ~= MODES.Campaign or Workspace:GetAttribute(Attributes.Game.CampaignState) ~= "Cutscene" then
		return true
	end
	if typeof(service.isComingBack) ~= "function" then
		return false
	end
	local ok, back = pcall(service.isComingBack, service, player)
	return ok and back == true
end

-- ════════════════════════════════════════════════════════════════════════════
--  The cross-server browser
-- ════════════════════════════════════════════════════════════════════════════

local function noteRemoteFailure(what: string, err: any)
	remoteFailures += 1
	if remoteFailures < REMOTE_FAILURE_LIMIT or remoteDisabled then
		return
	end
	remoteDisabled = true
	warn(
		string.format(
			"[MatchmakingService] %s failed %d times in a row (%s). Cross-server matchmaking rests for "
				.. "a few minutes; until then everyone who picks a mode plays it here.",
			what,
			remoteFailures,
			tostring(err)
		)
	)
	task.delay(REMOTE_REST + math.random() * REMOTE_SPREAD, function()
		remoteDisabled, remoteFailures = false, 0
		advertiseDirty = true
	end)
end

local function memoryMap(): any?
	if remoteDisabled then
		return nil
	end
	if sortedMap then
		return sortedMap
	end
	if not memoryStoreService then
		remoteDisabled = true
		return nil
	end
	local ok, map = pcall(memoryStoreService.GetSortedMap, memoryStoreService, MM.MemoryStoreMapName)
	if not ok or not map then
		noteRemoteFailure("MemoryStoreService:GetSortedMap", map)
		return nil
	end
	sortedMap = map
	return map
end

--[[ Marks the advertisement stale. The write itself happens on the tick, off the
     caller's thread: SetAsync yields, and nothing that changes state here should
     ever be waiting on a network round trip. ]]
local function requestAdvertise()
	advertiseDirty = true
end

--[[ Would this advertised server take a player right now? Read from the entry
     alone — it is a snapshot up to MemoryStoreTtl old, and a teleport into a
     round that has since closed is better handled by that server sending them
     back than by trusting a fresher number we do not have. ]]
local function isEntryJoinable(entry: any, mode: string): boolean
	if typeof(entry) ~= "table" then
		return false
	end
	if typeof(entry.jobId) ~= "string" or entry.jobId == "" or entry.jobId == game.JobId then
		return false
	end
	if entry.mode ~= mode then
		return false
	end
	if typeof(entry.players) ~= "number" or entry.players >= maxPlayersFor(mode) then
		return false
	end

	local state = entry.state
	if state == Enums.RoundState.Lobby or state == Enums.RoundState.Starting then
		return true
	end
	if state == Enums.RoundState.InProgress then
		--[[ The other server applies its own door (acceptsJoinInProgress) and
		     takes its entry down as that closes (see _step), so an entry still
		     listed was open when it was written. Versus is held to the wave
		     here as well: its door shuts early in a half, and a snapshot is up
		     to MemoryStoreTtl old. ]]
		if mode == MODES.Versus then
			return typeof(entry.waveIndex) == "number" and entry.waveIndex <= MM.JoinInProgressUntilWave
		end
		if mode == EVERYMAN then
			return typeof(entry.waveIndex) == "number" and entry.waveIndex <= 1
		end
		return true
	end
	-- TeamWipe and Victory are result screens. Sending someone into one lands
	-- them on a scoreboard for a round they never played.
	return false
end

--[[ The rest of the servers there are, after the first page and onto it, for a list that is to be the
     best of all. A page is asked for from where the last one ended. One that does not come ends it:
     what is there already is a list. It costs a request for each server that is read, and there are
     as many of those to spend as there are players to fill the servers. ]]
local function readOn(map: any, page: { any })
	local got = #page
	local wanted = BROWSE_COUNT
	for _ = 1, MM.ListPages do
		local last = page[#page]
		if got < wanted or typeof(last) ~= "table" then
			return
		end
		wanted = LIST_COUNT
		local ok, more = pcall(
			map.GetRangeAsync,
			map,
			Enum.SortDirection.Descending,
			LIST_COUNT,
			nil,
			{ key = last.key, sortKey = last.sortKey }
		)
		if not ok or typeof(more) ~= "table" then
			return
		end
		got = #more
		table.move(more, 1, got, #page + 1, page)
	end
end

--[[ Every other server running `mode` that would have this player, fullest
     first. Returns an empty list in Studio, during an outage, and whenever the
     browser genuinely has nothing — all three mean the same thing to the caller.
     Out of one page, which is enough for whoever is sent to the fullest; `all` of them for a list. ]]
local function browse(mode: string, all: boolean?): { any }
	local map = memoryMap()
	if not map then
		return {}
	end

	local ok, page = pcall(map.GetRangeAsync, map, Enum.SortDirection.Descending, BROWSE_COUNT)
	if not ok or typeof(page) ~= "table" then
		noteRemoteFailure("MemoryStoreSortedMap:GetRangeAsync", page)
		return {}
	end
	remoteFailures = 0
	if all then
		readOn(map, page)
	end

	local candidates = {}
	-- (One whose number of players changes between two pages is on both.)
	local had: { [string]: boolean } = {}
	for _, item in page do
		local entry = if typeof(item) == "table" then item.value else nil
		if isEntryJoinable(entry, mode) and not had[entry.jobId] then
			had[entry.jobId] = true
			table.insert(candidates, entry)
		end
	end

	-- The map is already ordered by player count, but only within the page it
	-- returned and only where the sort key took. Sorting the handful that came
	-- back guarantees the fullest server wins either way.
	table.sort(candidates, function(a, b)
		return a.players > b.players
	end)
	return candidates
end

--[[
	Writes this server into the cross-server browser, or removes it when the
	round has closed to joining.

	The sort key is the player count (but see LISTED_FIRST) and the browser reads descending, so the
	FULLEST joinable server wins. Filling one server to eight beats scattering
	eight players across eight empty ones — that is the difference between a
	horde and a lonely map, and it is decided entirely by this one number.
]]
function MatchmakingService:advertise()
	lastAdvertiseAt = os.clock()
	advertiseDirty = false
	if IS_PRIVATE then
		return
	end

	local map = memoryMap()
	if not map then
		return
	end

	local running = roundIsRunning()
	local mode = if running then roundMode() else claimedMode
	local players = headsFor(mode or GameModeConfig.DefaultMode)
	local joinable = mode ~= nil
		and players < maxPlayersFor(mode)
		-- Whoever only reads the menu here takes up a place as well.
		and #Players:GetPlayers() < Players.MaxPlayers
		and (not running or acceptsJoinInProgress())

	if not joinable then
		if not advertised then
			return
		end
		local removed, err = pcall(map.RemoveAsync, map, game.JobId)
		if removed then
			advertised = false
			remoteFailures = 0
		else
			noteRemoteFailure("MemoryStoreSortedMap:RemoveAsync", err)
		end
		return
	end

	local entry = {
		jobId = game.JobId,
		mode = mode,
		state = roundState(),
		players = players,
		waveIndex = roundWaveIndex(),
	}

	--[[ One page is all that QUICK MATCH reads, and a server where somebody waits for a second player
	     has the fewest people of all. Those come first, or on a busy day nobody finds them;
	     whoever reads the page puts it in their own order. ]]
	local place = if mode == EVERYMAN and not running then LISTED_FIRST + players else players

	--[[ Twice, and always with its place. It used to take one failure for a store that knows no sort keys and
	     never sent one again: such servers come before all others on the page, and enough of them hide
	     everybody who waits for a second player. ]]
	local ok, err = pcall(map.SetAsync, map, game.JobId, entry, MM.MemoryStoreTtl, place)
	if not ok then
		ok, err = pcall(map.SetAsync, map, game.JobId, entry, MM.MemoryStoreTtl, place)
	end

	if ok then
		advertised = true
		remoteFailures = 0
	else
		noteRemoteFailure("MemoryStoreSortedMap:SetAsync", err)
	end
end

local function withdrawAdvertisement()
	if remoteDisabled or not advertised or not sortedMap then
		return
	end
	pcall(sortedMap.RemoveAsync, sortedMap, game.JobId)
	advertised = false
end

-- ════════════════════════════════════════════════════════════════════════════
--  The lobby
-- ════════════════════════════════════════════════════════════════════════════

--[[
	One round per server, so the lobby's mode is a vote.

	Whoever has not picked is no vote at all: they are still reading, and three of them
	used to turn one person's CAMPAIGN into CLASSIC. It drags nobody into a fight against
	players, which takes only those who asked for it (beginRound). Only while nothing that
	was picked can be started here are they counted for the default, and in a party's own
	server, once it has played, not even then. (Matchmaking.SilenceCounts is how it was:
	each of them a vote for the default as soon as anybody had picked anything.)

	EVERY MAN FOR THEMSELVES is asked for and never defaulted into: while it is all that
	anybody here has picked, silence is no vote against it either, and whoever said
	nothing stays in the menu (beginRound). One lonely pick for it claims the lobby
	only while nobody has picked anything else, because it cannot start by itself.

	A mode nobody could start at this headcount is not eligible. Three people who
	all want Versus (MinPlayersToStart 4) get a Classic round instead of a
	countdown that never reaches zero — an unplayable lobby is a worse answer than
	the wrong mode.

	── NOBODY HAS CHOSEN YET IS NOT A VOTE FOR THE DEFAULT ─────────────────────
	Silence may be counted for the default ONCE somebody has actually picked
	something. It must not be what STARTS the lobby, and for a while it was: a
	server with one player who had touched nothing claimed the default mode and
	began counting down within a second of them spawning in.

	From the player's side that is the menu shoving them into a round while they
	are still reading it. There is a shop, a loadout screen and a gunsmith on
	that menu and no time to open any of them, which is the whole complaint.

	So the lobby waits. Until at least one person has said what they want to
	play, this returns nil, the claim stays empty and there is no clock. The
	countdown is a consequence of somebody choosing — which is also what makes it
	mean anything when it appears.
]]
local function anyoneHasChosen(): boolean
	for _, player in Players:GetPlayers() do
		if inMatch(player) and desired[player] then
			return true
		end
	end
	return false
end

--[[ Who counts in the lobby's tally, as a head and as a vote: everybody in the
     match. Except just after a round that sends its team home (every Campaign
     round, and a wipe in the other modes), through the post-round window: then
     only a player with a pick that round did not answer counts at all. The rest
     of the team is on its way to the main menu (RoundService sends it there
     once the poster has had its seconds). Counted for the default, the ones
     still reading the poster would hand the lobby to Classic over the one
     player who pressed PLAY AGAIN for another Campaign. Counted as heads,
     three of them still on the poster would let one player's Versus pick claim
     Versus, and the claim would fall to Classic the moment those three went
     home, after that player had been told a Versus round was starting. ]]
local function lobbyPlayers(): { Player }
	local picksOnly = serverNow() < picksOnlyUntil
	local players = {}
	for _, player in Players:GetPlayers() do
		if inMatch(player) and (desired[player] ~= nil or not picksOnly) then
			table.insert(players, player)
		end
	end
	return players
end

local function tallyPreferredMode(): string?
	local players = lobbyPlayers()
	local count = #players
	if count == 0 then
		return nil
	end
	if not anyoneHasChosen() then
		return nil
	end

	local forEveryMan, forOthers = 0, 0
	for _, player in players do
		if desired[player] == EVERYMAN then
			forEveryMan += 1
		elseif desired[player] then
			forOthers += 1
		end
	end
	if forEveryMan > 0 and forOthers == 0 then
		return EVERYMAN
	end

	local votes: { [string]: number } = {}
	local anyEligible = false
	for _, mode in MODES do
		if (if AGAINST[mode] then headsFor(mode) else count) >= minPlayersFor(mode) then
			votes[mode] = 0
			anyEligible = true
		end
	end
	if not anyEligible then
		return nil
	end

	local picks: { [string]: number } = {}
	local decided = false
	for _, player in players do
		decided = decided or votes[desired[player] or ""] ~= nil
	end
	local silence = if (IS_PRIVATE and begunHere) or (decided and not MM.SilenceCounts)
		then nil
		else GameModeConfig.DefaultMode
	for _, player in players do
		local vote = desired[player] or silence
		if vote and votes[vote] then
			votes[vote] += 1
			if pickedFresh[player] then
				picks[vote] = (picks[vote] or 0) + 1
			end
		end
	end

	local best: string? = nil
	local bestVotes = -1
	for mode, tally in votes do
		--[[ A tie goes to the mode more people have picked since the last round
		     began. With two players every disagreement is a tie, and the one
		     who has just pressed CAMPAIGN has to beat the one who has pressed
		     nothing, or whose CLASSIC is left over from the round before.

		     Then it keeps whatever the lobby is already counting down to, then
		     the default. Flipping the claim resets the clock, and a lobby that
		     re-rolls its clock every time somebody joins never starts. ]]
		local more = (picks[mode] or 0) - (if best then picks[best] or 0 else 0)
		local wins = tally > bestVotes
			or (
				tally == bestVotes
				and (
					more > 0
					or (
						more == 0
						and (
							mode == claimedMode
							or (best ~= claimedMode and mode == GameModeConfig.DefaultMode)
						)
					)
				)
			)
		if wins then
			best = mode
			bestVotes = tally
		end
	end
	return best
end

--[[ Whether the lobby has a clock that runs. EVERY MAN FOR THEMSELVES is the one mode that
     can be claimed by too few to start it: somebody is waiting then, and no number and no
     map vote is put in front of them for a round nobody can say the time of. ]]
local function isCounting(): boolean
	return not roundIsRunning()
		and claimedMode ~= nil
		and (claimedMode ~= EVERYMAN or headsFor(EVERYMAN) >= minPlayersFor(EVERYMAN))
end

--[[ When the round will start, which is what the screens are told. It is the end of the countdown, but in Classic and
     Campaign, where the vote on how hard it is to be is held under it and is not cut off (DifficultyVoteService). ]]
local function startsAt(): number
	local hardness = Registry.find("DifficultyVoteService")
	if not hardness or not claimedMode then
		return countdownEndsAt
	end
	local ok, held = pcall(hardness.heldUntil, hardness, claimedMode, countdownEndsAt)
	if not ok then
		warnOnce("heldUntil", "DifficultyVoteService:heldUntil threw: " .. tostring(held))
		return countdownEndsAt
	end
	return math.max(countdownEndsAt, held)
end

--[[ Whether that vote is still in the way of a round whose countdown is over. One that throws is not: a lobby that
     can never start is worse than a round on MEDIUM. ]]
local function isHeld(mode: string): boolean
	local hardness = Registry.find("DifficultyVoteService")
	if not hardness then
		return false
	end
	local ok, held = pcall(hardness.holds, hardness, mode)
	if not ok then
		warnOnce("holds", "DifficultyVoteService:holds threw: " .. tostring(held))
	end
	return ok and held == true
end

local function countdownSeconds(): number
	if not isCounting() then
		return 0
	end
	return math.max(math.ceil(startsAt() - serverNow()), 0)
end

--[[ Whose pick the lobby is counting down to, for everybody else's menu. Between
     rounds each of them picks again on their own, and a countdown alone did not
     say that a friend already had. "" while a round runs or nobody has picked. ]]
local function pickedBy(): string
	if roundIsRunning() or not claimedMode then
		return ""
	end
	for _, player in Players:GetPlayers() do
		if inMatch(player) and desired[player] == claimedMode then
			return player.Name
		end
	end
	return ""
end

-- Whether this player has a part in the round running now, or is let into it.
local function inRound(player: Player): boolean
	if not roundIsRunning() or not inMatch(player) then
		return false
	end
	if admittedMidRound[player] then
		return true
	end
	local survivors = Registry.find("SurvivorService")
	if
		survivors
		and typeof(survivors.getState) == "function"
		and survivors:getState(player) ~= Enums.SurvivorState.Spectating
	then
		return true
	end
	local versus = Registry.find("VersusService")
	return roundMode() == MODES.Versus
		and versus ~= nil
		and typeof(versus.getSide) == "function"
		and versus:getSide(player) ~= nil
end

--[[ Who the menu's card names, { UserId, DisplayName } each, and by that how many it
     counts: while a round runs whoever is in it, on their feet or not, and whoever is let
     into it. Before that, and while its bodies are still on their way, whoever the next one
     takes: against other players that is whoever asked for it. Somebody who only reads
     the menu while others play is in neither the names nor the number. ]]
local function starring(mode: string, running: boolean): { { any } }
	local service = round()
	local settled = running
	if running and service and typeof(service.isSettingUp) == "function" then
		local ok, settingUp = pcall(service.isSettingUp, service)
		settled = not (ok and settingUp == true)
	end
	local list = {}
	for _, player in Players:GetPlayers() do
		local isIn = if settled
			then inRound(player)
			else inMatch(player) and (not AGAINST[mode] or asksFor(player, mode))
		if isIn then
			table.insert(list, { player.UserId, player.DisplayName })
		end
	end
	return list
end

--[[ Everything the main menu needs to draw itself. `endsAt` is an absolute
     workspace:GetServerTimeNow() stamp for the same reason FL_WaveEndsAt is: the
     menu renders a smooth countdown from a value that only changes when the
     lobby does, rather than from a number ticked over the wire. ]]
local function buildPayload(): { [string]: any }
	local running = roundIsRunning()
	local mode = if running then roundMode() else (claimedMode or GameModeConfig.DefaultMode)
	local who = starring(mode, running)
	return {
		mode = mode,
		countdown = countdownSeconds(),
		endsAt = if isCounting() then startsAt() else 0,
		-- How many are in the list below it, always: the menu shows the two side by side.
		players = #who,
		starring = who,
		maxPlayers = maxPlayersFor(mode),
		canStart = claimedMode ~= nil and headsFor(mode) >= minPlayersFor(mode),
		--[[ True while the lobby is deliberately not counting down because nobody
		     has picked a mode. The menu needs this to say CHOOSE A MODE rather
		     than WAITING FOR SURVIVORS: one is an instruction and the other is a
		     lie about whose turn it is. ]]
		awaitingChoice = not running and claimedMode == nil,
		inProgress = running,
		waveIndex = roundWaveIndex(),
		joinable = isJoinableHere(mode),
		pickedBy = pickedBy(),
	}
end

--[[ Broadcasts only when something a human could see has changed, plus a slow
     repeat so a client that loaded late still finds a menu with numbers in it. ]]
local function broadcastLobbyState(force: boolean?)
	local payload = buildPayload()
	local now = os.clock()
	-- One gone and another come in the same step leave the number as it was.
	local named = ""
	for _, one in payload.starring do
		named ..= one[1] .. " "
	end

	local unchanged = payload.mode == sentMode
		and payload.countdown == sentCountdown
		and payload.players == sentPlayers
		and payload.canStart == sentCanStart
		and payload.awaitingChoice == sentAwaiting
		and payload.inProgress == sentRunning
		-- The door closing (the last wave starting, Classic's or the finale's) is news too:
		-- the menu's JOIN IN PROGRESS goes on it, not up to RESEND_INTERVAL later.
		and payload.joinable == sentJoinable
		and payload.pickedBy == sentPickedBy
		and named == sentStarring
	if not force and unchanged and now - sentAt < RESEND_INTERVAL then
		return
	end

	sentMode, sentCountdown, sentPlayers = payload.mode, payload.countdown, payload.players
	sentCanStart, sentRunning, sentAt = payload.canStart, payload.inProgress, now
	sentAwaiting = payload.awaitingChoice
	sentJoinable = payload.joinable
	sentPickedBy = payload.pickedBy
	sentStarring = named
	Remotes.Event.LobbyStateChanged:FireAllClients(payload)
end

--[[ The current state to one player, for someone who arrived after the last
     broadcast and has nothing on their menu yet. ]]
local function push(player: Player)
	if not player.Parent then
		return
	end
	Remotes.Event.LobbyStateChanged:FireClient(player, buildPayload())
end

--[[ The same payload, to one player, carrying the sentence that explains what
     just happened to their request. A menu that closes with no explanation and a
     menu that never closes are the same bug from the player's side. ]]
local function tell(player: Player, message: string, joined: boolean)
	-- A player can leave mid-request, and every path in requestMode ends in one
	-- of these.
	if not player.Parent then
		return
	end
	local payload = buildPayload()
	payload.message = message
	payload.joined = joined
	Remotes.Event.LobbyStateChanged:FireClient(player, payload)
end

--[[ Whether the only one here has never finished a round, and nobody is on the way to them. Nobody has to be waited for
     then, and what is counted down to a round of Classic or Campaign is short (GameModeConfig.FirstRound.Vote). A party's
     own server fills up one loading screen at a time, and a search may bring somebody any moment: those are never alone,
     whoever is here so far. With no mode picked they are in the menu for a moment, which brings nobody. ]]
function MatchmakingService:isFirstAlone(): boolean
	local here = Players:GetPlayers()
	if
		not GameModeConfig.FirstRound.Enabled
		or #here ~= 1
		or (claimedMode ~= nil and claimedMode ~= MODES.Classic and claimedMode ~= MODES.Campaign)
		or (IS_PRIVATE and not begunHere)
		or next(searching) ~= nil
	then
		return false
	end
	local parties = Registry.find("LobbyService")
	return not (parties and parties:isSending()) and FirstRound.isNew(here[1])
end

--[[ Whether this countdown is the short one. The vote for the map goes by it (MapVoteService), so that both are short or
     neither is: one that ends before the other is cut off, or leaves a clock that is not when the round begins. ]]
function MatchmakingService:isShort(): boolean
	return countsShort and self:isFirstAlone()
end

-- Whether it may be short: not under a vote that is open for longer, which somebody has left behind.
local function mayBeShort(): boolean
	local maps = Registry.find("MapVoteService")
	return MatchmakingService:isFirstAlone() and not (maps and maps:isWhole())
end

--[[ When a countdown that begins at `from` is over, for whoever is here now. One that has been a team's stays one,
     whoever goes and whatever is picked, until there is a new one (`anew`). ]]
local function countFrom(from: number, anew: boolean): number
	countsShort = (anew or countsShort) and mayBeShort()
	countsFrom = from
	return from + (if countsShort then GameModeConfig.FirstRound.Vote else MM.LobbyCountdown)
end

--[[ Somebody has come while one who was new and alone was being asked: it is a team's countdown from here on. True when
     that has moved its end. ]]
local function lengthen(): boolean
	if not countsShort or mayBeShort() then
		return false
	end
	countsShort = false
	countdownEndsAt =
		math.max(countdownEndsAt, math.min(countsFrom + MM.LobbyCountdown, countingSince + LOBBY_LONGEST))
	return true
end

--[[ Recomputes which mode this server's lobby belongs to, resetting the clock
     only when the answer actually changed, and not without end (LOBBY_LONGEST). Never runs during a round: the mode
     is settled the moment the first wave lands. ]]
local function refreshClaim()
	if roundIsRunning() then
		return
	end
	local preferred = tallyPreferredMode()
	if preferred == claimedMode then
		return
	end

	--[[ The first claim of this lobby, and not asked of isCounting: that says no the moment the pick
	     that made up EVERY MAN's two is gone, and going back and forth through it would be a new
	     clock each time. (wasRunning: what is claimed is still the last round's, until _step has
	     seen that round end.) ]]
	local first = claimedMode == nil or wasRunning
	claimedMode = preferred
	if preferred then
		local from = math.max(serverNow(), lobbyHoldUntil)
		if first then
			countingSince = from
			countdownEndsAt = countFrom(from, true)
		else
			countdownEndsAt =
				math.max(countdownEndsAt, math.min(countFrom(from, false), countingSince + LOBBY_LONGEST))
		end
	else
		countdownEndsAt = 0
	end
	requestAdvertise()
	broadcastLobbyState(true)
end

-- ════════════════════════════════════════════════════════════════════════════
--  Putting a player into a round
-- ════════════════════════════════════════════════════════════════════════════

--[[ A failed FIND ANOTHER SERVER hands back the admission it withdrew, while
     the round it was withdrawn from is still running. ]]
local function restoreAdmission(player: Player)
	local was = movingAdmitted[player]
	movingAdmitted[player] = nil
	if was and roundIsRunning() then
		admittedMidRound[player] = true
	end
end

--[[
	Somewhere else to be, for a player who does not want to watch.

	The only way out of a running round that is not waiting for it to finish, and
	the honest framing is in the button's own words: it finds another SERVER, not
	another round. Roblox's matchmaking picks the instance and does not promise a
	different one — occasionally it hands back the server they are standing in,
	and a button that had promised a new round would have lied.

	Failure is ANSWERED rather than swallowed. A teleport can be refused for
	reasons none of this can see — the place is not published, the player is
	already teleporting, Roblox is rate-limiting — and the failure mode that
	matters is somebody pressing a button that does nothing, forever, with no
	way to tell whether it is broken or slow.
]]
local function findAnotherServer(player: Player)
	if findYielding[player] then
		return
	end
	--[[ Withdrawn BEFORE the call: TeleportAsync yields until Roblox accepts
	     the move, and a breather can land in that wait as well as in the
	     seconds after it. A second press keeps what the first one withdrew. ]]
	if movingAdmitted[player] == nil then
		movingAdmitted[player] = admittedMidRound[player] == true
	end
	admittedMidRound[player] = nil
	findYielding[player] = true
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, { player })
	end)
	findYielding[player] = nil
	if ok then
		-- Unless nothing ever comes of it (MOVE_LOST): then they have their place in this round back.
		local mark: any = {}
		findMark[player] = mark
		task.delay(MOVE_LOST, function()
			if player.Parent and findMark[player] == mark and movingAdmitted[player] ~= nil then
				restoreAdmission(player)
				Remotes.Event.TeleportFailed:FireClient(player, {
					reason = "Could not find another server. Staying here.",
				})
			end
		end)
		return
	end
	restoreAdmission(player)
	warnOnce("teleport", "TeleportAsync threw for a joiner: " .. tostring(err))
	Remotes.Event.TeleportFailed:FireClient(player, {
		reason = "Could not find another server. Staying here.",
	})
end

--[[ Puts a player into whatever this server is doing. No teleport and no
     network round trip on this path — it is the overwhelmingly common one, and
     it has to feel like the menu closed rather than like a matchmaker ran. ]]
local function admit(player: Player, mode: string)
	desired[player] = mode
	pickedFresh[player] = true

	local survivors = Registry.find("SurvivorService")
	if survivors and typeof(survivors.setReady) == "function" then
		survivors:setReady(player, true)
	end

	local audio = Registry.find("AudioService")
	if audio then
		audio:playForPlayer(player, AudioConfig.UI.MenuConfirm)
	end

	if roundIsRunning() then
		--[[
			A wave that is already under way is not interrupted.

			This used to drop the player straight in, on their feet at full
			health, in the middle of whatever wave was happening. That is
			generous to the person who just clicked PLAY and it is paid for by
			the four people already in the run — a stranger materialising mid-
			wave with a starting pistol is a body the Director now has to
			pressure and the team now has to cover.

			So they WATCH. No character is created, which is all "spectating"
			has ever meant to this codebase — SurvivorService reports Spectating
			for anybody with no record, SpectateController engages off exactly
			that, and the breather respawn already refuses to conscript them.

			And they are on the team at the next breather, in Classic and in
			Campaign: RoundService drops an admitted joiner in there, and this
			is how it knows one (isAdmitted). Classic used to make them watch
			the whole round out, up to fifteen minutes of it, for being half
			a minute late. Campaign's finale has no breathers, and they join
			as its next wave starts. Before the first wave, or in a breather,
			there is nothing to interrupt and they are in at once.

			Which of those it is, letIn decides, and it is the one that knows
			who may not come back: out of lives is out, and leaving is final for
			the round. A fresh body for either would be a heal, and their spent
			lives back, for a trip to the menu.

			`desired` and setReady above are untouched. So whoever is still
			watching when a Classic or Versus round ends, won or lost, is in the
			next one without touching a menu again. (The end of a Campaign round
			sends everybody back to the main menu, watchers included: see
			RoundService.endRound.)
		]]
		local answer = "watch"
		local service = round()
		if service and typeof(service.letIn) == "function" then
			local ok, said = pcall(service.letIn, service, player)
			if ok then
				answer = said
			else
				warnOnce("letin", "RoundService:letIn threw: " .. tostring(said))
			end
		end
		if answer == "in" then
			local words = "You're in."
			if roundMode() ~= mode then
				words = string.format("%s round starting.", named(roundMode()))
			elseif roundState() == Enums.RoundState.Starting then
				words = "You're in. The first wave has not started."
			end
			tell(player, words, true)
			return
		end
		local waiting = answer == "breather" or answer == "wave"
		admittedMidRound[player] = if waiting then true else nil
		Remotes.Event.RoundInProgress:FireClient(player, {
			wave = roundWaveIndex(),
			mode = roundMode(),
			--[[ Whether this player joins the team in this round rather than in
			     the next, so the spectate card can say which. ]]
			dropIn = if waiting then true else nil,
			-- A party's own server, so the card offers no way out to a stranger's.
			private = if IS_PRIVATE then true else nil,
		})
		return
	end

	refreshClaim()
	tell(player, string.format("%s round starting.", named(claimedMode or mode)), true)
end

--[[ Hands the round over to RoundService. Every failure here leaves the lobby
     counting down again rather than wedged: a server stuck at zero with no round
     is invisible to the players in it and looks like the game crashed. ]]
local function beginRound(mode: string)
	local service = round()
	if not service or typeof(service.startRound) ~= "function" then
		warnOnce("noround", "RoundService is not registered, so there is no round to start.")
		countingSince = serverNow()
		countdownEndsAt = countFrom(countingSince, true)
		return
	end

	-- Everyone the new round starts with is in it from the start: the last
	-- round's mid-round joiners are not joiners of this one, and an arrival
	-- still loading is spawned with everybody else (startRound).
	table.clear(admittedMidRound)
	table.clear(movingAdmitted)
	table.clear(arriving)
	-- And every pick so far has been answered: this round is what they asked for,
	-- a party's START included.
	table.clear(pickedFresh)
	begunHere = true
	table.clear(along.said)
	table.clear(along.takenBy)
	table.clear(along.ownWay)
	local lobbies = Registry.find("LobbyService")
	if lobbies and typeof(lobbies.onRoundBegan) == "function" then
		pcall(lobbies.onRoundBegan, lobbies)
	end

	table.clear(leftAt)
	for _, player in Players:GetPlayers() do
		--[[ Nobody is put into this fight for reading a menu. Outside the match they
		     are not spawned, their menu stays up, and the card there says how the
		     round stands. ]]
		if AGAINST[mode] and inMatch(player) and not asksFor(player, mode) then
			player:SetAttribute(Attributes.Player.LeftMatch, true)
			--[[ And out of the roster, as LEAVE MATCH does it. Whoever won the last round still stands in its
			     body: left there it would be in this one, hunted while its player reads the menu, and theirs
			     again on their next pick, in a fight that knows nothing of them and never brings them back. ]]
			local survivors = Registry.find("SurvivorService")
			if survivors then
				pcall(survivors.leaveRound, survivors, player)
			end
			leaveSides(player)
		end
		-- And whoever was still looking has a round now, if not the one they looked for.
		if searching[player] and inMatch(player) and not teleporting[player] then
			searching[player] = nil
			Remotes.Event.QuickMatchState:FireClient(player, {
				state = "Off",
				since = 0,
				players = 0,
				text = "",
			})
		end
	end

	local ok, err = pcall(service.startRound, service, mode)
	if not ok then
		warnOnce("startfailed", "RoundService:startRound threw: " .. tostring(err))
		--[[ A round that broke off half way is given back, or the server stays in it for
		     fifteen minutes with nobody on the map. Only while its bodies are not out:
		     after that everybody plays, and what threw was some last small thing. ]]
		if typeof(service.isSettingUp) == "function" and typeof(service._returnToLobby) == "function" then
			local asked, half = pcall(service.isSettingUp, service)
			if asked and half == true then
				pcall(service._returnToLobby, service)
			end
		end
		countingSince = serverNow()
		countdownEndsAt = countFrom(countingSince, true)
		return
	end
	-- Somebody left as the count hit zero, and one is too few: the lobby goes on.
	if mode == EVERYMAN and roundState() == Enums.RoundState.Lobby then
		countingSince = serverNow()
		countdownEndsAt = countingSince + MM.LobbyCountdown
	end

	if mode == MODES.Versus then
		local versus = Registry.find("VersusService")
		if versus and typeof(versus.startVersus) == "function" then
			-- After the round starts, not before: startRound spawns everyone as a
			-- survivor, and VersusService is what decides which half of them
			-- should not have been. A Versus round that fails to split is still a
			-- playable round; one that fails to start is not.
			local split, splitErr = pcall(versus.startVersus, versus)
			if not split then
				warnOnce("versusfailed", "VersusService:startVersus threw: " .. tostring(splitErr))
			end
		else
			warnOnce(
				"noversus",
				"VersusService is not registered; running the wave schedule with everyone as a survivor."
			)
		end
	end

	requestAdvertise()
	broadcastLobbyState(true)
end

--[[
	Moves a player to another server instance.

	Retries TeleportRetries times, walking down the candidate list as it goes so a
	single full server does not eat every attempt. Every failure path ends in the
	same place: the player back at the menu with a sentence. Someone left staring
	at a loading screen with nothing behind it is the worst outcome in this file.
]]
local function teleportTo(
	player: Player,
	candidates: { any },
	mode: string,
	stillWanted: (() -> boolean)?
): boolean
	if remoteDisabled or #candidates == 0 then
		return false
	end

	local mark: any = {}
	teleporting[player] = mark
	local lastError: any = nil

	for attempt = 1, MM.TeleportRetries do
		if not player.Parent then
			-- They left mid-retry. Nothing to return to a menu, and nothing failed.
			teleporting[player] = nil
			return true
		end
		if stillWanted and not stillWanted() then
			-- Called off between two attempts (stopSearch, which has let go of them).
			return false
		end

		local target = candidates[math.min(attempt, #candidates)]
		--[[ The mode goes with them, as a party's does: the other server seeds
		     their vote from it and, with a round of it running that still
		     takes joiners, lets them in once their client has booted
		     (seedFromJoinData, onClientBooted), so a Campaign arrival drops in
		     at the next breather rather than sitting in the menu until they
		     pick it a second time. ]]
		local ok, err = Teleport.toInstance(game.PlaceId, target.jobId, { player }, { lobbyMode = mode })
		if ok then
			-- Still not home: the move can fail asynchronously, which is what the
			-- TeleportInitFailed handler is for. teleporting[player] stays set
			-- until they are gone or that fires.
			-- Or neither: then the menu would never answer them again. A search has
			-- a patience of its own (stepSearches).
			if not stillWanted then
				task.delay(MOVE_LOST, function()
					if player.Parent and teleporting[player] == mark then
						teleporting[player] = nil
						tell(player, "Could not reach that server. Pick a mode to play here.", false)
					end
				end)
			end
			return true
		end

		lastError = err
		task.wait(TELEPORT_BACKOFF * attempt)
	end

	if stillWanted and not stillWanted() then
		return false
	end
	teleporting[player] = nil
	warnOnce("teleport", "the teleport failed every attempt: " .. tostring(lastError))
	return false
end

--[[
	A row of FIND SERVERS, pressed: that server and no other.

	Not requestMode with a hint. That asks this server first, which an idle one
	never refuses, so two friends on two idle servers each pressed the other's
	row and each got a countdown of their own. And nothing about the player is
	settled here, not their pick, not LeftMatch and not this lobby's mode: until
	the move is made they are exactly where they were, and so they stay if it is
	not.

	The client names the server but cannot choose it. Only a row LobbyService
	last showed this player counts, and it is looked up again in the browser
	first, because a list on a screen goes stale while somebody reads it.
]]
local function joinListed(player: Player, jobId: any)
	if teleporting[player] then
		return
	end
	local lobbies = Registry.find("LobbyService")
	local row = if lobbies then lobbies:listedServer(player, jobId) else nil
	if not row then
		tell(player, "That list is out of date. Refresh it and pick again.", false)
		return
	end
	for _, entry in browse(row.mode, true) do
		if entry.jobId == row.jobId then
			tell(player, "Taking you to that server.", false)
			if not teleportTo(player, { entry }, row.mode) then
				tell(player, "Could not reach that server. Refresh the list.", false)
			end
			return
		end
	end
	tell(player, "That server is full or no longer open. Refresh the list.", false)
end

-- ════════════════════════════════════════════════════════════════════════════
--  Public API
-- ════════════════════════════════════════════════════════════════════════════

--[[
	The resolution order, in order. Yields only in step 2, and only on a server
	that has already failed to seat the player locally.
]]
function MatchmakingService:requestMode(player: Player, requested: string): boolean
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return false
	end

	local mode = normalizeMode(requested)
	if not mode then
		-- Not an error and not a kick: a client can send anything, and the honest
		-- answer to nonsense is the menu it came from.
		tell(player, "That mode does not exist.", false)
		return false
	end
	if mode == MODES.Campaign and not campaignHasMap() then
		tell(player, "No map on this server can host Campaign.", false)
		return false
	end

	if teleporting[player] then
		return false
	end

	--[[ Picking a mode is how somebody who walked out of a match comes back. The
	     flag survives the round they left and nothing else clears it, so this is
	     the one place that has to — leaving is a decision the player made, and
	     asking to play again is the decision that undoes it. See RoundService's
	     LeaveMatch handler. ]]
	local wasLeft = not inMatch(player)
	local search = searching[player]
	if search then
		wasLeft = search.wasLeft
	end
	player:SetAttribute(Attributes.Player.LeftMatch, false)
	--[[ And the admission is decided again with it. Clearing LeftMatch is what
	     lets RoundService's drop-in take a watcher at the next breather, so an
	     earlier admission must not outlive this ask: admit() below marks the
	     player again if this request lets them into the running round, and one
	     it refuses (another mode, or a Campaign past its door) leaves them out
	     of this round, which is what the menu tells them. An arrival's own
	     pick replaces the one its teleport carried (arriving). ]]
	admittedMidRound[player] = nil
	movingAdmitted[player] = nil
	arriving[player] = nil
	--[[ And the send-home at the end of a round leaves them be. Once the poster
	     of a wipe, or of any Campaign round, has had its seconds, RoundService
	     sends that round's team back to the main menu, and a pick is the
	     choice that send-home exists to wait for: one made while the poster is
	     up (PLAY AGAIN) must outlast the poster. LeaveMatch takes its sender
	     off that list too, but this must not depend on a client sending that
	     first. ]]
	local service = round()
	if service and typeof(service.onModePicked) == "function" then
		pcall(service.onModePicked, service, player)
	end

	--[[ EVERY MAN FOR THEMSELVES with nobody here to fight is a search and not a lobby.
	     Before the pick is made, for the first look to come before this server is listed
	     as waiting (stepSearches). Not for somebody with friends here, who stays. ]]
	local alone = mode == EVERYMAN
		and (
			if roundIsRunning()
				then roundMode() ~= EVERYMAN or not self:_takesBack(player)
				else othersAsking(player) == 0
		)
	if alone and self:_whyNotSearch(player) == nil then
		self:startSearch(player, EVERYMAN, wasLeft)
		return true
	end
	self:stopSearch(player)

	desired[player] = mode
	pickedFresh[player] = true
	refreshClaim()

	if alone and not roundIsRunning() and claimedMode == EVERYMAN then
		along.toldAlone[player] = nil
		self:_searchForLonely()
		return true
	end

	-- 1. Here, if here will have them.
	if isJoinableHere(mode) or belongsHere(player, mode) then
		admit(player, mode)
		return true
	end

	--[[ 2. Somebody else's server. This is the only yielding branch, and it is not
	     for a player with friends here: out of a party's own server, or away
	     from the rest of a party, one press of the other mode put one of two
	     friends in a stranger's round and left the other behind. ]]
	local lobbies = Registry.find("LobbyService")
	local together = IS_PRIVATE or (lobbies ~= nil and lobbies:hasCompany(player))
	local candidates = if together then {} else browse(mode)
	if #candidates > 0 and teleportTo(player, candidates, mode) then
		return true
	end

	-- 3. Nothing anywhere. The browse yielded, so ask again before giving up —
	--    a round can have ended or a slot opened while we were waiting.
	refreshClaim()
	if isJoinableHere(mode) then
		admit(player, mode)
		return true
	end

	if roundIsRunning() then
		local running = roundMode()
		--[[ A Campaign round promises nobody the next one. Its whole team goes
		     back to the main menu after the poster, and the picks go with the
		     round, so a pick made now would not outlast it. ]]
		local settingUp = service and typeof(service.isSettingUp) == "function" and service:isSettingUp()
		-- (Whoever has a body already is in that round, as in any other mode's. Out of the match
		-- with the body left standing, they would sit in the menu and lose its lives.)
		local bodies = Registry.find("SurvivorService")
		local bodiless = not bodies or bodies:getState(player) == Enums.SurvivorState.Spectating
		if
			AGAINST[running]
			and mode ~= running
			and bodiless
			and (settingUp == true or running == MODES.Versus)
		then
			-- Its bodies are still being handed out, or will be again at half time, and this player did not ask
			-- for one.
			player:SetAttribute(Attributes.Player.LeftMatch, true)
			leaveSides(player)
		end
		local promise = if running == MODES.Campaign or not inMatch(player)
			then "Pick a mode again when it ends."
			elseif running == mode then "You are in the next one."
			else "You are in the next round."
		if running == mode then
			tell(player, string.format("This %s round is too far in. %s", named(mode), promise), false)
		else
			tell(player, string.format("This server is running %s. %s", named(running), promise), false)
		end
	else
		--[[ Too few people here for the mode, or too few of them asking for it.
		     It used to say no other server had room, which is not why, and
		     tells nobody what would help. ]]
		local starting = claimedMode or GameModeConfig.DefaultMode
		local needs, here = minPlayersFor(mode), #lobbyPlayers()
		if here < needs then
			tell(
				player,
				string.format(
					"%s needs %s %s. There %s here, so this is starting %s.",
					named(mode),
					NUMBER_WORDS[needs] or tostring(needs),
					if mode == EVERYMAN then "players" else "survivors",
					if here == 1 then "is 1" else "are " .. here,
					named(starting)
				),
				false
			)
		else
			tell(
				player,
				string.format(
					"Not enough of you picked %s, so this is starting %s.",
					named(mode),
					named(starting)
				),
				false
			)
		end
	end
	return false
end

--[[ Whether a member goes along with what their host has just picked: somebody
     who is in the menu, with their game loaded, and has not said otherwise. ]]
local function goesAlong(member: Player, host: Player): boolean
	if not booted[member] or teleporting[member] or along.ownWay[member] == host then
		return false
	end
	return not along.walkedOut[member] and not inRound(member)
end

--[[ Somebody who left a match has said that they are back: a mode picked, PLAY AGAIN, a
     vote for the next map, READY UP, or JOIN on an invitation. From here on they go
     along with their host again. ]]
function MatchmakingService:cameBack(player: Player)
	along.walkedOut[player] = nil
	along.said[player] = true
end

--[[ One member brought along: their request made for them, and a line that says
     whose doing it was. The line goes first, so that it is there to be read
     when the menu closes on the answer. ]]
function MatchmakingService:_bring(member: Player, host: Player, mode: string)
	along.takenBy[member] = host
	Remotes.Event.PartyPicked:FireClient(member, { host = host.DisplayName, mode = mode })
	self:requestMode(member, mode)
	if roundIsRunning() and member.Parent then
		Remotes.Event.Subtitle:FireClient(member, {
			speaker = "",
			text = string.format("%s picked %s for your party.", host.DisplayName, named(mode)),
			duration = 3,
		})
	end
end

--[[
	A mode picked on the main menu, and the picker's party with it.

	A host's pick is made for everybody in their party who is in the menu too, so
	that PLAY means "us" to somebody who has gathered three friends. The rest
	stay as they are: whoever is in the round, has walked out of one and not said
	that they are back, is still loading, or has picked for themselves since the
	last time.

	Their votes are in before the host's request is answered: Versus needs four,
	and a party of four has them.

	No client can aim this. The party is LobbyService's, everybody in it said yes
	to being there, and a pick from inside a running round moves nobody.
]]
function MatchmakingService:pickForParty(player: Player, requested: any): boolean
	-- A member who picks for themselves is let be from then on.
	along.ownWay[player] = along.takenBy[player]
	self:cameBack(player)

	local mode = normalizeMode(requested)
	local lobbies = Registry.find("LobbyService")
	local members: { Player } = {}
	if
		mode
		and lobbies
		and typeof(lobbies.hostPicked) == "function"
		and not teleporting[player]
		and not inRound(player)
		and (mode ~= MODES.Campaign or campaignHasMap())
	then
		for _, member in lobbies:hostPicked(player, mode) do
			if goesAlong(member, player) then
				table.insert(members, member)
			end
		end
	end
	if not mode or #members == 0 then
		return self:requestMode(player, requested)
	end

	local going: { [Player]: boolean } = {}
	for _, member in members do
		going[member] = desired[member] == mode and pickedFresh[member] == true and inMatch(member)
		if not roundIsRunning() then
			member:SetAttribute(Attributes.Player.LeftMatch, false)
			desired[member] = mode
			pickedFresh[member] = true
		end
	end
	local taken = self:requestMode(player, mode)
	for _, member in members do
		-- Somebody going there already is not told so twice.
		if member.Parent and not going[member] then
			self:_bring(member, player, mode)
		end
	end
	return taken
end

--[[ LobbyService's word that somebody has just joined this host's party, or is READY
     in it. ]]
function MatchmakingService:onPartyJoined(member: Player, host: Player)
	-- What a search has picked for them is no pick of their own, which would keep them from the host's.
	if searching[member] then
		self:stopSearch(member, self:_whyNotSearch(member) or "")
	end
	self:cameBack(member)
	self:_catchUp(member, host)
end

--[[ With the lobby counting down to what the host picked, a member is in on it: the
     friend who says yes a moment after PLAY is who it was pressed for. ]]
function MatchmakingService:_catchUp(member: Player, host: Player)
	local mode = desired[host]
	if roundIsRunning() or not mode or not pickedFresh[host] or not inMatch(host) then
		return
	end
	if not pickedFresh[member] and goesAlong(member, host) then
		self:_bring(member, host, mode)
	end
end

--[[ What the lobby looks like right now. Safe to call from anywhere: it reads
     state and allocates one table, and never touches the network. ]]
--[[ The joinable servers this one can see, for a player who would rather choose
     than be sorted. `browse` is this file's own local and stays that way — the
     sort direction and the joinability rule are matchmaking's to own, and a
     second caller reimplementing either is how the browser and the auto-join
     start disagreeing about which servers exist. See LobbyService. ]]
function MatchmakingService:browseServers(mode: string): { any }
	local wanted = normalizeMode(mode)
	if not wanted then
		return {}
	end
	local found = browse(wanted, true)
	if MM.ListPages > 0 then
		-- In the order QUICK MATCH would try them: one that has not begun, then the one with more people.
		table.sort(found, QuickSearch.sooner)
		for index = #found, MM.ListShown + 1, -1 do
			found[index] = nil
		end
	end
	return found
end

function MatchmakingService:getLobbyState(): { [string]: any }
	return buildPayload()
end

--[[ Whether admit() let this player into the round that is running now, and they
     are waiting to join its team. RoundService's drop-in asks. ]]
function MatchmakingService:isAdmitted(player: Player): boolean
	return admittedMidRound[player] == true
end

--[[ Whether this player has picked a mode since the last round began.
     RoundService asks as a round is lost: somebody who picked and never got
     to play is not sent back to the menu with the team that did. ]]
function MatchmakingService:hasPicked(player: Player): boolean
	return pickedFresh[player] == true
end

-- Whether this player asked to be in EVERY MAN FOR THEMSELVES, by a pick or a search. EveryManService asks.
function MatchmakingService:asksForRivals(player: Player): boolean
	return desired[player] == EVERYMAN or searching[player] ~= nil
end

--[[ The bootstrap's word that this player's client has booted: it invoked
     RequestInitialState, the one such signal there is, and may again, so
     this is idempotent and cheap. An arrival another server's matchmaker sent
     for the round running here (arriving) is let into it now, if that round
     is still running and still takes them; otherwise they keep the vote their
     teleport seeded, and the menu, as one who arrived past the door does.

     So is somebody whose connection dropped out of that round. They were playing
     it a minute ago, and finding their way back through the menu is a breather
     missed. ]]
function MatchmakingService:onClientBooted(player: Player)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return
	end
	booted[player] = true
	local mode = arriving[player]
	if mode ~= nil then
		arriving[player] = nil
		if roundIsRunning() and isJoinableHere(mode) then
			admit(player, mode)
		elseif mode == EVERYMAN and not roundIsRunning() and othersAsking(player) > 0 then
			-- Sent to somebody who waits here: they are in, and their card says so.
			admit(player, mode)
		elseif mode == EVERYMAN and roundIsRunning() and self:_whyNotSearch(player) == nil then
			-- It shut its door while their game loaded. What they asked for was people.
			self:startSearch(player, mode)
		end
		return
	end

	local service = round()
	if desired[player] ~= nil or not service or typeof(service.isComingBack) ~= "function" then
		return
	end
	local ok, back = pcall(service.isComingBack, service, player)
	if ok and back == true then
		pickedFresh[player] = true
		admit(player, roundMode())
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Looking for other players: QUICK MATCH, and EVERY MAN FOR THEMSELVES alone
-- ════════════════════════════════════════════════════════════════════════════

--[[ What the card of somebody who is looking says. Nobody is ever left with nothing: a
     search has a state from the first moment, and every change of it is sent. ]]
local function say(player: Player, search: Search, state: string, text: string, players: number?)
	if not player.Parent or (search.state == state and search.told == text) then
		return
	end
	search.state = state
	search.told = text
	Remotes.Event.QuickMatchState:FireClient(player, {
		state = state,
		since = search.since,
		players = players or 0,
		text = text,
	})
end

-- The browser hears of it on the next tick, and not up to MIN_ADVERTISE_GAP later: somebody is waiting.
local function advertiseSoon()
	lastAdvertiseAt = math.min(lastAdvertiseAt, os.clock() - MIN_ADVERTISE_GAP)
	requestAdvertise()
end

--[[ Why this player cannot look for others, nil if they can. Somebody with friends here is
     never moved away from them, and a private server is not in the browser. ]]
function MatchmakingService:_whyNotSearch(player: Player): string?
	local lobbies = Registry.find("LobbyService")
	if lobbies and lobbies:hasCompany(player) then
		return "You have a party. Pick a mode to play together."
	elseif IS_PRIVATE then
		return "This is a private server. Invite somebody, or pick a mode."
	elseif inRound(player) then
		return "You are in a round already."
	end
	return nil
end

--[[ Whether the round running here would have this player, as far as they are concerned:
     whoever is out of lives, or has left it, is not sent back into it. (Out of the calm at
     the start of EVERY MAN FOR THEMSELVES nobody has lost anything, and may come back.) ]]
function MatchmakingService:_takesBack(player: Player): boolean
	local survivors = Registry.find("SurvivorService")
	local out = survivors ~= nil
		and typeof(survivors.isEliminated) == "function"
		and survivors:isEliminated(player) == true
	local left = leftAt[player]
	return hasWayIn() and not out and (left == nil or (roundMode() == EVERYMAN and left < 1))
end

--[[ Starts looking, or starts over (KEEP LOOKING). `wasLeft` is whether the player stood
     outside the match before; without it, it is read off them. ]]
function MatchmakingService:startSearch(player: Player, only: string?, wasLeft: boolean?)
	local before = searching[player]
	local search: Search = {
		since = serverNow(),
		only = only,
		nextLook = 0,
		state = "",
		told = "",
		wasLeft = if before then before.wasLeft elseif wasLeft ~= nil then wasLeft else not inMatch(player),
		leaveOut = if before then before.leaveOut else {},
		target = nil,
		movedAt = 0,
	}
	searching[player] = search
	player:SetAttribute(Attributes.Player.LeftMatch, false)
	admittedMidRound[player] = nil
	arriving[player] = nil
	-- What they picked before is not what they want now. What a search claims it claims after its first look.
	if desired[player] ~= nil and desired[player] ~= EVERYMAN then
		desired[player] = nil
		refreshClaim()
	end
	say(player, search, "Looking", SEARCH.Words)
end

--[[ Ends it. With `text`, the player called it off or cannot go on, and their card goes
     with those words (none, for ""); what the search had claimed goes with it. Without,
     something else has just answered for them. ]]
function MatchmakingService:stopSearch(player: Player, text: string?)
	local search = searching[player]
	if not search then
		return
	end
	searching[player] = nil
	if search.state == "Moving" then
		-- The move may still take them. If it does not, the menu answers again from now on.
		teleporting[player] = nil
	end
	if text ~= nil then
		if desired[player] == EVERYMAN then
			desired[player] = nil
			pickedFresh[player] = nil
		end
		-- (Not out of a round that began here while a move of theirs came to nothing.)
		if search.wasLeft and not inRound(player) then
			player:SetAttribute(Attributes.Player.LeftMatch, true)
		end
		refreshClaim()
		advertiseSoon()
	end
	say(player, search, "Off", text or "")
end

--[[ QUICK MATCH, pressed. ]]
function MatchmakingService:quickMatch(player: Player, only: string?)
	if teleporting[player] then
		return
	end
	local why = self:_whyNotSearch(player)
	if why then
		Remotes.Event.QuickMatchState:FireClient(player, {
			state = "Off",
			since = 0,
			players = 0,
			text = why,
		})
		return
	end
	local wasLeft = not inMatch(player)
	self:cameBack(player)
	local service = round()
	if service and typeof(service.onModePicked) == "function" then
		pcall(service.onModePicked, service, player)
	end
	self:startSearch(player, only, wasLeft)
end

--[[ The one player who waits alone in a lobby of EVERY MAN FOR THEMSELVES: they arrived as
     the other one left, or everybody else went after a round. The lobby's clock is held for
     them, and this is what tells them why and looks for somebody. Somebody with a party, or
     on a private server, is not taken anywhere: they are told once what is missing. ]]
function MatchmakingService:_searchForLonely()
	for _, player in Players:GetPlayers() do
		if
			inMatch(player)
			and desired[player] == EVERYMAN
			and booted[player]
			and not searching[player]
			and not teleporting[player]
		then
			if self:_whyNotSearch(player) == nil then
				self:startSearch(player, EVERYMAN)
			elseif not along.toldAlone[player] then
				along.toldAlone[player] = true
				tell(player, string.format("%s needs two players. Invite somebody.", named(EVERYMAN)), false)
			end
		end
	end
end

--[[ Company in this server, if there is any: a mode somebody else has asked for, or a round
     that still takes people. nil while there is none. ]]
local function companyHere(self: any, player: Player, only: string?): string?
	if roundIsRunning() then
		local running = roundMode()
		local wanted = only == nil or only == running
		return if wanted and isJoinableHere(running) and self:_takesBack(player) then running else nil
	end
	if othersAsking(player) > 0 and (claimedMode == EVERYMAN or claimedMode == nil) then
		return EVERYMAN
	end
	if only == nil and claimedMode and claimedMode ~= EVERYMAN then
		for _, other in Players:GetPlayers() do
			if other ~= player and inMatch(other) and desired[other] == claimedMode then
				return claimedMode
			end
		end
	end
	return nil
end

-- They have found each other, on this server. The lobby's own clock has the word from here.
local function found(player: Player, search: Search, mode: string)
	searching[player] = nil
	local others = math.max(if mode == EVERYMAN then othersAsking(player) else playerCount() - 1, 1)
	say(
		player,
		search,
		"Found",
		if mode == EVERYMAN then "" else string.format("They are playing %s.", mode),
		others
	)
	admit(player, mode)
end

--[[ A move that came to nothing: Roblox refused it, or took it and nothing happened. No
     message over the menu, the search goes on without that server for a while. ]]
function MatchmakingService:_moveFailed(player: Player)
	local search = searching[player]
	if not search then
		return
	end
	if search.target then
		search.leaveOut[search.target] = serverNow() + SEARCH.LeaveOut
	end
	search.target = nil
	search.nextLook = 0
	say(player, search, "Looking", SEARCH.Words)
end

local function move(self: any, player: Player, search: Search, target: any)
	search.target = target.jobId
	search.movedAt = serverNow()
	say(player, search, "Moving", "", target.players)
	-- Nobody waits here any more, so nobody is to come: two who go to each other miss each other.
	if desired[player] == EVERYMAN then
		desired[player] = nil
		refreshClaim()
		advertiseSoon()
	end
	local function wanted(): boolean
		return searching[player] == search
	end
	if not teleportTo(player, { target }, target.mode, wanted) and wanted() then
		self:_moveFailed(player)
	end
end

--[[ One look at the other servers, for everybody here whose turn it is. In a thread of its
     own, and one at a time: the read yields. ]]
local function look(self: any, due: { Player })
	local map = memoryMap()
	local page: { any } = {}
	if map then
		local ok, items = pcall(map.GetRangeAsync, map, Enum.SortDirection.Descending, BROWSE_COUNT)
		if ok and typeof(items) == "table" then
			for _, item in items do
				local entry = if typeof(item) == "table" then item.value else nil
				if typeof(entry) == "table" and typeof(entry.jobId) == "string" then
					table.insert(page, entry)
				end
			end
		else
			--[[ Not counted as a failure that ends matchmaking for this server
			     (noteRemoteFailure): a search asks again and again, and would use up
			     that count in the first bad half minute. ]]
			warnOnce("look", "a search could not read the server browser: " .. tostring(items))
			for _, player in due do
				local search = searching[player]
				if search then
					search.nextLook = serverNow() + SEARCH.StoreDown
				end
			end
		end
	end

	--[[ This server as the others read it, while somebody waits on it. What the page says of
	     it comes first; not in it yet, it is what is about to be written. ]]
	local own: any = nil
	if not roundIsRunning() and claimedMode == EVERYMAN then
		own = {
			jobId = game.JobId,
			mode = EVERYMAN,
			state = Enums.RoundState.Lobby,
			players = headsFor(EVERYMAN),
		}
		for _, entry in page do
			if entry.jobId == game.JobId and entry.mode == EVERYMAN then
				own = entry
			end
		end
	end

	local now = serverNow()
	for _, player in due do
		local search = searching[player]
		if
			not search
			or not player.Parent
			or teleporting[player]
			or self:_whyNotSearch(player)
			-- Somebody came in while the page was read. Whoever has company stays.
			or companyHere(self, player, search.only)
		then
			continue
		end
		local target = QuickSearch.pick(page, own, search.only, function(entry: any): boolean
			local left = search.leaveOut[entry.jobId]
			if left and now < left then
				return false
			end
			local mode = normalizeMode(entry.mode)
			return mode ~= nil and isEntryJoinable(entry, mode)
		end)
		if target then
			task.spawn(move, self, player, search, target)
		elseif not roundIsRunning() and desired[player] ~= EVERYMAN then
			--[[ Nobody anywhere. So this is the server the next one is sent to: listed as a
			     lobby of the mode that cannot start without them. ]]
			desired[player] = EVERYMAN
			pickedFresh[player] = true
			refreshClaim()
			advertiseSoon()
		end
	end
end

local function stepSearches(self: any, now: number)
	local due: { Player } = {}
	for player, search in table.clone(searching) do
		if not player.Parent then
			searching[player] = nil
			continue
		end
		if search.state == "Moving" then
			-- Roblox took the move and then nothing came of it, not even a refusal.
			if now - search.movedAt > SEARCH.MovePatience then
				teleporting[player] = nil
				self:_moveFailed(player)
			end
			continue
		end
		local why = self:_whyNotSearch(player)
		if why then
			self:stopSearch(player, why)
			continue
		end
		-- A VERSUS that began without them put them out of it (beginRound). It is over.
		if not roundIsRunning() and not inMatch(player) then
			player:SetAttribute(Attributes.Player.LeftMatch, false)
			refreshClaim()
		end
		local company = companyHere(self, player, search.only)
		if company then
			found(player, search, company)
			continue
		end
		if now >= search.nextLook and not lookInFlight then
			search.nextLook = now + MM.SearchBrowseEvery + math.random() * 2
			table.insert(due, player)
		end
		local running = roundIsRunning()
		if not running and claimedMode ~= nil and claimedMode ~= EVERYMAN then
			-- They wait for one mode and somebody here has picked another, which can start.
			local words = if AGAINST[claimedMode]
				then "%s starts here first."
				else "%s starts here first. You are in it."
			say(player, search, "Looking", string.format(words, claimedMode))
		elseif now - search.since >= MM.SearchAloneAfter then
			say(
				player,
				search,
				"Alone",
				if running and roundMode() == EVERYMAN
					then "You are in the next round here."
					elseif running then "Still looking."
					else "You can start another mode."
			)
		elseif search.state ~= "Looking" or search.told ~= SEARCH.Words then
			say(player, search, "Looking", SEARCH.Words)
		end
	end
	if #due == 0 then
		return
	end
	lookInFlight = true
	task.spawn(function()
		local ok, err = pcall(look, self, due)
		if not ok then
			warnOnce("lookthrew", "a search threw: " .. tostring(err))
		end
		lookInFlight = false
	end)
end

-- ════════════════════════════════════════════════════════════════════════════
--  The loop
-- ════════════════════════════════════════════════════════════════════════════

--[[ Until when the round that has just ended has the server: RoundService says it as it ends.
     One that stopped in any other way has said nothing, or something long past. ]]
local function restUntil(): number
	local service = round()
	local said = service and service.restUntil
	local now = serverNow()
	return if typeof(said) == "number" and said > now then said else now + MM.PostRoundDuration
end

--[[ Whether there is nothing left that the countdown gives time for: the map has been voted for, the difficulty
     too, and everybody on this server has picked, those in the menu included.

     Never for people who are still coming or going. A party's own server fills up one loading screen at a time, and
     its first round waits for all of them; a search may bring somebody any moment. And with one map to play there was
     no vote at all, so nothing says that anybody is there.

     isHeld is asked last. It opens the vote on the difficulty if that is due, and would close the one on the map. ]]
local function nothingOpen(mode: string): boolean
	local maps = Registry.find("MapVoteService")
	if not maps or maps:isActive() or not maps:hasDecided() or #maps:getOptions() < 2 then
		return false
	end
	if (IS_PRIVATE and not begunHere) or next(searching) ~= nil then
		return false
	end
	for _, player in Players:GetPlayers() do
		-- A vote for the map or the difficulty says it as well, but puts nobody into a round against other players.
		local picked = desired[player] ~= nil or (along.said[player] and not AGAINST[mode])
		if not picked or not inMatch(player) then
			return false
		end
		if not booted[player] or arriving[player] or teleporting[player] then
			return false
		end
	end
	local parties = Registry.find("LobbyService")
	return not (parties and parties:isSending()) and not isHeld(mode)
end

--[[ The lobby clock. Held rather than ticked whenever starting would be wrong,
     so there is exactly one moment a round can begin: the countdown reaching
     zero with enough people to play it. ]]
local function stepLobby()
	refreshClaim()

	local mode = claimedMode
	if not mode then
		return
	end

	local now = serverNow()

	-- The scoreboard is not a lobby. Nobody is reading a countdown behind their
	-- own end-of-round stats.
	if now < lobbyHoldUntil then
		countingSince = lobbyHoldUntil
		countdownEndsAt = countFrom(lobbyHoldUntil, true)
		return
	end

	local players = headsFor(mode)
	if players < minPlayersFor(mode) then
		-- Somebody is alone with their pick: arrived as the other left, or left behind by a round.
		if mode == EVERYMAN then
			MatchmakingService:_searchForLonely()
		end
		-- Held at full. A countdown that reaches zero with nobody to play is how a
		-- server ends up running fifteen minutes of waves for an empty map.
		countingSince = now
		countdownEndsAt = now + MM.LobbyCountdown
		countsShort = false
		return
	end
	table.clear(along.toldAlone)

	lengthen()

	-- A full server has nothing left to wait for, so it stops waiting.
	if players >= maxPlayersFor(mode) then
		countdownEndsAt = math.min(countdownEndsAt, now + MM.LobbyCountdownWithFullServer)
	end

	-- Nor has one in which everything is settled. Only ever less than there was.
	local rest = if #Players:GetPlayers() == 1 then MM.LobbyCountdownAlone else MM.LobbyCountdownDecided
	if now + rest < countdownEndsAt and nothingOpen(mode) then
		countdownEndsAt = now + rest
		countsShort = false
	end

	if now >= countdownEndsAt and not isHeld(mode) then
		beginRound(mode)
	end
end

-- What each player has asked for, for their own screen (Attributes.Player.Picked).
local function publishPicks()
	for _, player in Players:GetPlayers() do
		local picked = desired[player] or ""
		if picked == "" and claimedMode and AGAINST[claimedMode] and asksFor(player, claimedMode) then
			picked = claimedMode
		end
		if player:GetAttribute(Attributes.Player.Picked) ~= picked then
			player:SetAttribute(Attributes.Player.Picked, picked)
		end
	end
end

--[[ Everything this service does on a clock, in one connection.

     Round state is polled rather than subscribed, and the reason given used to
     be a boot-order race that cannot happen: every module is required, and
     registers, before any init() or start() runs, so nothing can register after
     another module's lifecycle code. The polling is still right for two reasons
     that are real — it survives RoundService failing to load at all, and it
     survives round state changing without anybody firing a signal about it,
     which is the failure a missed subscription cannot recover from. ]]
function MatchmakingService:_step()
	local running = roundIsRunning()
	if running ~= wasRunning then
		wasRunning = running
		requestAdvertise()
		if not running then
			-- The round just ended. Clear the claim so the next one is voted for
			-- from scratch, and hold the clock through the scoreboard.
			claimedMode = nil
			countdownEndsAt = 0
			lobbyHoldUntil = restUntil()
			-- (The picks of a team it sends home are already gone: see start.)

			local survivors = Registry.find("SurvivorService")
			if survivors and typeof(survivors.setReady) == "function" then
				for _, player in Players:GetPlayers() do
					survivors:setReady(player, false)
				end
			end
		end
	end

	-- A wave can be the one that closes the door (acceptsJoinInProgress), and the
	-- browser has to hear about it before it sends anyone else.
	local wave = roundWaveIndex()
	if wave ~= lastWaveIndex then
		lastWaveIndex = wave
		requestAdvertise()
	end
	--[[ Campaign's door to strangers closes when its finale unlocks, which is
	     no wave at all (overtime holds the stage at 14), so the browser hears
	     about each Campaign state change the same way. ]]
	if running and roundMode() == MODES.Campaign then
		local campaignState = Workspace:GetAttribute(Attributes.Game.CampaignState)
		if campaignState ~= lastCampaignState then
			lastCampaignState = campaignState
			requestAdvertise()
		end
	end

	if not running then
		stepLobby()
	end
	stepSearches(self, serverNow())
	publishPicks()
	broadcastLobbyState(false)

	if remoteDisabled or advertiseInFlight then
		return
	end
	local elapsed = os.clock() - lastAdvertiseAt
	if elapsed >= MM.AdvertiseInterval or (advertiseDirty and elapsed >= MIN_ADVERTISE_GAP) then
		advertiseInFlight = true
		-- Spawned, because SetAsync yields and a lobby clock must never wait on a
		-- network round trip to notice that a countdown hit zero.
		task.spawn(function()
			local ok, err = pcall(self.advertise, self)
			if not ok then
				warnOnce("advertise", "advertise() threw: " .. tostring(err))
			end
			advertiseInFlight = false
		end)
	end
end

function MatchmakingService:start()
	--[[ Throttled per player, because a teleport is the one thing on this service
	     that reaches outside the server — and a button somebody is mashing while
	     nothing visibly happens is exactly the shape of press that arrives forty
	     times. ]]
	local teleportedAt: { [Player]: number } = {}
	serviceTrove:connect(Remotes.Event.FindAnotherServer.OnServerEvent, function(player: Player)
		local now = serverNow()
		if now - (teleportedAt[player] or 0) < 5 then
			--[[ Answered while nothing is moving them: the late card put
			     LOOKING up for this press, and a press dropped in silence
			     leaves it there. A move still out answers for itself. ]]
			if movingAdmitted[player] == nil then
				Remotes.Event.TeleportFailed:FireClient(player, {
					reason = "Give it a few seconds, then try again.",
				})
			end
			return
		end
		teleportedAt[player] = now
		findAnotherServer(player)
	end)
	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		teleportedAt[player] = nil
	end)

	serviceTrove:connect(Remotes.Event.RequestMode.OnServerEvent, function(player: Player, mode: any, id: any)
		local now = os.clock()
		local last = lastRequestAt[player]
		-- Dropped silently rather than answered: a client mashing the menu must
		-- not be able to spend this server's MemoryStore quota.
		if last and now - last < REQUEST_COOLDOWN then
			return
		end
		lastRequestAt[player] = now
		-- A row of FIND SERVERS names its server as well; every other pick names a mode alone.
		if id ~= nil then
			self:cameBack(player)
			joinListed(player, id)
			return
		end
		self:pickForParty(player, mode)
	end)

	--[[ QUICK MATCH. Off is always heard: a search that cannot be called off is a
	     trap. On shares RequestMode's cooldown, as it costs the same. ]]
	serviceTrove:connect(Remotes.Event.QuickMatch.OnServerEvent, function(player: Player, on: any, only: any)
		if on == false then
			self:stopSearch(player, "")
			return
		end
		local now = os.clock()
		local last = lastRequestAt[player]
		if on ~= true or (last and now - last < REQUEST_COOLDOWN) then
			return
		end
		lastRequestAt[player] = now
		self:quickMatch(player, if only == EVERYMAN then EVERYMAN else nil)
	end)

	--[[ Who walked out of a round, for pickForParty. `wasRunning` as well, because
	     the last one out can end the round before this hears of it. ]]
	serviceTrove:connect(LeaveMatch.left, function(player: Player)
		self:stopSearch(player, "")
		if roundIsRunning() then
			leftAt[player] = roundWaveIndex()
		end
		if roundIsRunning() or wasRunning then
			along.walkedOut[player] = true
			return
		end
		--[[ RETURN on the poster, after the host has picked for everybody: it takes the
		     poster down, and does not undo a pick they were never shown. Deferred, for
		     RoundService to have heard of it first. ]]
		local host = along.takenBy[player]
		if host then
			task.defer(function()
				local lobbies = Registry.find("LobbyService")
				if player.Parent and not inMatch(player) and lobbies and lobbies:hostOf(player) == host then
					pickedFresh[player] = nil
					self:_catchUp(player, host)
				end
			end)
		end
	end)

	-- Both of these only mark state dirty. PlayerRemoving fires while the player
	-- is still in Players:GetPlayers(), so any count taken here is off by one;
	-- the tick recomputes with the real number a quarter of a second later.
	--[[ A party launched from the lobby carries its chosen mode in the
	     teleport data, and nothing used to read it, so the party arrived to
	     "CHOOSE A MODE" and could vote itself into a different one. It seeds
	     the arrival's vote; it is client-tamperable data, so only a real mode
	     is taken.

	     In a party's own server that is the first round's mode and no more. The
	     code goes on carrying it all evening, so a friend whose game closed in a
	     later round came back with a vote for what START had been pressed for:
	     left in the menu for the rest of a round in another mode, or, with
	     nobody having picked yet, starting the old one by himself. Once a round
	     has begun there an arrival goes along with the others instead: into the
	     round that is running, and between rounds with whatever they pick.
	     Somebody whose connection dropped out of the round running now is left
	     to onClientBooted, which lets them back into it at any stage. ]]
	local function seedFromJoinData(player: Player)
		local ok, joinData = pcall(player.GetJoinData, player)
		local data = if ok and typeof(joinData) == "table" then joinData.TeleportData else nil
		local mode = if typeof(data) == "table" then normalizeMode(data.lobbyMode) else nil
		if mode == MODES.Campaign and not campaignHasMap() then
			mode = nil
		end
		local late = IS_PRIVATE and begunHere
		if mode and late then
			local service = round()
			mode = if service and service:isComingBack(player) then nil else roundMode()
		end
		if mode and desired[player] == nil then
			if not late then
				desired[player] = mode
				pickedFresh[player] = true
				refreshClaim()
			end
			--[[ Sent here by another server's matchmaker, or by a party's code, for
			     the round this one is running: let them in, as picking it here
			     would (admit; never a teleport onward from here), once their
			     client has booted (arriving, onClientBooted), which is now only
			     if it already has. A round past its door, or of another mode,
			     leaves them the menu, and the seeded vote if there is one. ]]
			if mode == EVERYMAN or (roundIsRunning() and isJoinableHere(mode)) then
				arriving[player] = mode
				if booted[player] then
					self:onClientBooted(player)
				end
			end
		end
	end
	for _, player in Players:GetPlayers() do
		seedFromJoinData(player)
	end

	serviceTrove:connect(Players.PlayerAdded, function(player: Player)
		seedFromJoinData(player)
		requestAdvertise()
		-- At once and to everybody, as the vote for the map tells its new end: every screen has both in one frame.
		if isCounting() and lengthen() then
			broadcastLobbyState(true)
		else
			push(player)
		end
	end)

	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		desired[player] = nil
		pickedFresh[player] = nil
		lastRequestAt[player] = nil
		teleporting[player] = nil
		admittedMidRound[player] = nil
		movingAdmitted[player] = nil
		arriving[player] = nil
		booted[player] = nil
		requestAdvertise()
		searching[player] = nil
		--[[ Somebody can be here again before Roblox has taken out the Player their
		     lost connection left behind, and the round keeps their place only as
		     that one goes (RoundService's `dropped`). Where their game has loaded
		     already nothing would ask again, so it is asked now. Deferred, for
		     RoundService to have heard of it too. ]]
		for _, other in Players:GetPlayers() do
			if other ~= player and other.UserId == player.UserId and booted[other] then
				task.defer(self.onClientBooted, self, other)
			end
		end
	end)

	--[[
		When a round sends its team home (every Campaign round, and a wipe in
		the other modes), the picks that started it go too, and only a pick it
		did not answer counts until its post-round window is over
		(picksOnlyUntil).

		Kept, they are what re-claims the mode the moment the round stops,
		which is right after a Classic win (the team that held plays the next
		map) and is how a Campaign round used to run straight into another.
		RoundService sends the team to the main menu once the poster has had
		its seconds; this keeps the lobby from claiming anything before that,
		so somebody who leaves the poster early (RETURN) does not find a
		countdown that vanishes a moment later. RoundService also says who is
		going (isGoingHome): somebody who asked for a round while this one ran,
		and never got to play, keeps their pick, and it is what starts the next.

		Heard on roundEnded, which fires inside endRound, not noticed on the
		next tick as the rest of a round's end is (_step). That tick can come
		a quarter of a second later, and a pick made in between (somebody
		already in the menu picking a mode the moment the round ended) used to
		be wiped with the old ones after its player had been told their round
		was starting. With no RoundService there is no round to end.
	]]
	local roundService = round()
	if roundService and roundService.roundEnded then
		serviceTrove:add(roundService.roundEnded:connect(function()
			for _, player in Players:GetPlayers() do
				if roundService:isGoingHome(player) then
					desired[player] = nil
					pickedFresh[player] = nil
					picksOnlyUntil = restUntil()
				end
			end
		end))
	end

	--[[ A pick for the mode that has just been played has been answered, a late
	     one's and that of somebody back from a drop with it (admit). In a tie the
	     next mode is up to whoever picks from here on. ]]
	if roundService and roundService.roundEnded then
		serviceTrove:add(roundService.roundEnded:connect(function()
			for player in pickedFresh do
				if desired[player] == roundMode() then
					pickedFresh[player] = nil
				end
			end
		end))
	end

	serviceTrove:connect(
		TeleportService.TeleportInitFailed,
		function(player: Player, result: any, message: any)
			--[[ FIND ANOTHER SERVER's move, failed after TeleportAsync took it:
			     the admission back, and the late card told, so its button is
			     not left saying LOOKING and its promise is true again. Not
			     returned from: the event does not say WHICH move failed, and
			     with requestMode's teleport out as well, stopping here would
			     leave `teleporting` set and refuse every later mode pick
			     without a word. ]]
			if movingAdmitted[player] ~= nil then
				restoreAdmission(player)
				Remotes.Event.TeleportFailed:FireClient(player, {
					reason = "Could not find another server. Staying here.",
				})
			end
			if not teleporting[player] then
				return
			end
			teleporting[player] = nil
			warnOnce("movefailed", "a move failed after Roblox had taken it: " .. tostring(message))
			-- (A row of FIND SERVERS pressed during a search is answered like any other.)
			local search = searching[player]
			if search and search.state == "Moving" then
				self:_moveFailed(player)
				return
			end
			tell(
				player,
				if result == Enum.TeleportResult.GameFull
					then "That server is full. Pick a mode to play here."
					else "Could not reach that server. Pick a mode to play here.",
				false
			)
		end
	)

	--[[ A stale entry outlives the server unless something removes it, and every
	     stale jobId in the browser is a real player's failed teleport. ]]
	game:BindToClose(function()
		withdrawAdvertisement()
	end)

	serviceTrove:connect(RunService.Heartbeat, function(delta: number)
		accumulator += delta
		if accumulator < TICK_INTERVAL then
			return
		end
		accumulator = 0
		self:_step()
	end)

	if remoteDisabled then
		print(
			"[MatchmakingService] no cross-server browser here (Studio or no JobId) — "
				.. "every mode request runs on this server."
		)
	end

	self:_step()

	--[[
		Last statement on purpose. The bootstrap pcalls start(), so anything that
		throws above leaves this false, and RoundService reads it to decide
		whether matchmaking is actually driving the lifecycle or whether it has
		to start rounds itself. Being *registered* is not the same as working:
		a service that died halfway through start() has a RequestMode listener
		that never attached, and gating on Registry.find alone meant the one
		degraded path the bootstrap exists to rescue would stall forever.
	]]
	self.started = true
end

function MatchmakingService:destroy()
	withdrawAdvertisement()
	serviceTrove:destroy()
end

Registry.register("MatchmakingService", MatchmakingService)

return MatchmakingService
