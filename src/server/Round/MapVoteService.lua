--!nonstrict
--[[
	MapVoteService — the end-of-round map vote.

	Runs while the scoreboard is already on screen, so it costs no extra dead
	time. Twenty seconds, one vote each, changeable until the clock runs out.
	(Ten for somebody in their very first round who is alone: GameModeConfig.FirstRound.)

	Two rules that matter more than they look:

	  A TIE BREAKS AWAY FROM THE CURRENT MAP. With two maps and an even split,
	  picking the one you just played would mean a coin-flip decides whether the
	  team plays the same map twice — and playing the same map twice because
	  nobody could agree feels like the game ignored the vote. Breaking away from
	  the current map means an even split always produces a change, which is what
	  people voting evenly actually want.

	  NOBODY VOTING IS NOT AN ERROR. An empty tally picks the map that is not
	  current, so a team that walks away between rounds still gets variety.

	The winner is prewarmed the moment it is known — cloned into ServerStorage
	while the scoreboard is still up — so the actual swap is a reparent and the
	loading screen is nearly instant.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local VOTE = MapConfig.Vote
local CAMPAIGN = GameModeConfig.Modes.Campaign

local MapVoteService = {}

local serviceTrove = Trove.new()

local active = false
local endsAt = 0
-- Since when it is open, and whether it is the short one of somebody new who is alone (GameModeConfig.FirstRound.Vote).
local openedAt = 0
local short = false
local tieRandom = Random.new()
--[[ The cards of the vote that is open, kept so a player who joins during it
     is shown the same vote everybody else is looking at. ]]
local currentCards: { any } = {}
--[[ Cleared when a round starts, set when a vote resolves. It is what stops the
     idle check below from reopening a vote every tick once one has been held. ]]
local decided = false
local lastWinner = ""
--[[ The mode the open vote's options were filtered for (see upcomingMode). ]]
local voteMode = ""
local options: { string } = {}
local votes: { [Player]: string } = {}
local accumulator = 0

local TICK_INTERVAL = 0.25

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

-- RoundService's state, or "" when there is no RoundService to ask.
local function roundState(): string
	local round = Registry.find("RoundService")
	if round and typeof(round.getState) == "function" then
		local ok, state = pcall(round.getState, round)
		if ok and typeof(state) == "string" then
			return state
		end
	end
	return ""
end

--[[ The mode of the round this vote picks a map for. While a round runs or its
     results are up, that is the round's own: the vote after a Classic or Versus
     win is held before anybody has claimed the next round, and the mode it was
     played in is the best guess there is. (No vote follows a Campaign round: its
     team goes back to the main menu, and the next map is voted on with the
     lobby countdown, from the mode the lobby has claimed.) In the lobby it is
     the mode the lobby has claimed (the default while nobody has chosen, which
     is what getLobbyState reports then), and with no matchmaking at all, the
     default.

     The second value says whether that is settled: false for the stand-in
     default of a lobby where nobody has chosen, or whose state cannot be read.
     Nobody choosing is not a change of mind, so it never reopens a vote. ]]
local function upcomingMode(): (string, boolean)
	local state = roundState()
	if state ~= "Lobby" and state ~= "" then
		local round = Registry.find("RoundService")
		if round and typeof(round.getMode) == "function" then
			local ok, mode = pcall(round.getMode, round)
			if ok and typeof(mode) == "string" then
				return mode, true
			end
		end
	end
	local matchmaking = Registry.find("MatchmakingService")
	if matchmaking and matchmaking.started and typeof(matchmaking.getLobbyState) == "function" then
		local ok, lobby = pcall(matchmaking.getLobbyState, matchmaking)
		if ok and typeof(lobby) == "table" and typeof(lobby.mode) == "string" then
			return lobby.mode, lobby.awaitingChoice ~= true
		end
		return GameModeConfig.DefaultMode, false
	end
	return GameModeConfig.DefaultMode, true
end

local function tally(): { [string]: number }
	local counts = {}
	for _, id in options do
		counts[id] = 0
	end
	for player, id in votes do
		if player.Parent and counts[id] ~= nil then
			counts[id] += 1
		end
	end
	return counts
end

local function countVoters(): number
	local n = 0
	for player in votes do
		if player.Parent then
			n += 1
		end
	end
	return n
end

local function broadcastTally()
	Remotes.Event.MapVoteUpdated:FireAllClients({
		tally = tally(),
		voters = countVoters(),
		--[[ Carried on every update because shortening the vote moves it, and
		     the client's countdown is drawn from its own copy: without this the
		     clock would read fourteen while the vote closed. ]]
		endsAt = endsAt,
	})
end

--[[
	Collapses the clock once the result is locked in.

	Not "a majority has voted" — that is the right instinct and the wrong test.
	Three players split 2-1 is a majority AND settled; three split 1-1 with one
	still deciding is a majority of voters and not settled at all. What matters
	is whether anybody left could still change the answer.

	So: the leader has to be ahead of the runner-up by more than every remaining
	vote could hand the runner-up. A tie is never settled, because the tiebreak
	moves away from the map just played and one more vote would decide it.
]]
local function shortenIfSettled()
	if not active then
		return
	end
	local counts = tally()
	local first, second = 0, 0
	for _, id in options do
		local count = counts[id] or 0
		if count > first then
			first, second = count, first
		elseif count > second then
			second = count
		end
	end

	local present = 0
	for _, player in Players:GetPlayers() do
		if player.Parent then
			present += 1
		end
	end
	local undecided = math.max(present - countVoters(), 0)
	if first <= second + undecided then
		return
	end

	local soon = serverNow() + VOTE.SettledSeconds
	if soon >= endsAt then
		return
	end
	endsAt = soon
	short = false -- it ends because it is decided now, whoever comes
end

-- Whether the lobby's own countdown is the short one. Only in the lobby: the vote after a round is everybody's.
local function isLobbyShort(): boolean
	local state = roundState()
	local matchmaking = Registry.find("MatchmakingService")
	return (state == "Lobby" or state == "")
		and matchmaking ~= nil
		and matchmaking.started == true
		and matchmaking:isShort()
end

--[[ Somebody has come while one who was new and alone was being asked: it is a team's vote from here on, as long as one
     would be that was opened then. True when that has moved its end. ]]
local function lengthen(): boolean
	if not active or not short or isLobbyShort() then
		return false
	end
	short = false
	endsAt = math.max(endsAt, openedAt + VOTE.DurationSeconds)
	return true
end

--[[ Resolves the vote. See the header for why a tie deliberately moves away from
     whatever was just played. ]]
local function resolve(): string
	local counts = tally()
	local mapService = Registry.find("MapService")
	local current = mapService and mapService:getCurrentId() or ""

	local best, bestCount = "", -1
	local tied: { string } = {}

	for _, id in options do
		local count = counts[id] or 0
		if count > bestCount then
			best, bestCount = id, count
			tied = { id }
		elseif count == bestCount then
			table.insert(tied, id)
		end
	end

	--[[ The first tied map that is not the current one, in THIS vote's order,
	     which beginVote shuffles. In roster order, a server nobody voted on only
	     ever alternated between the first two maps and the others never came
	     up. Deterministic within a vote, because resolve() is asked more than
	     once and its first answer is the map that gets prewarmed. ]]
	if #tied > 1 and VOTE.BreakTiesAwayFromCurrent then
		local away: { string } = {}
		for _, id in tied do
			if id ~= current then
				table.insert(away, id)
			end
		end
		if #away > 0 then
			return away[1]
		end
	end

	return if best ~= "" then best else (options[1] or MapConfig.DefaultMap)
end

function MapVoteService:isActive(): boolean
	return active
end

function MapVoteService:getOptions(): { string }
	return table.clone(options)
end

--[[ Opens a vote. Returns the id it will land on if nobody votes, so a caller
     that cannot run a vote (one map, no players) still knows what comes next. ]]
--[[ NOT called `start`: the bootstrap calls :start() on every registered
     service, and a vote that opened itself at boot would be running before there
     was ever a round to vote after. ]]
--[[ Called by RoundService as a round begins. The decision has been spent, so
     the next lull is allowed to open a fresh vote. ]]
function MapVoteService:consumeDecision(): string
	local winner = lastWinner
	decided = false
	lastWinner = ""
	return winner
end

function MapVoteService:hasDecided(): boolean
	return decided
end

-- When the open vote closes, as things stand.
function MapVoteService:getEndsAt(): number
	return endsAt
end

-- Whether one is open that has a team's time and has not been settled: the lobby counts no less than that then.
function MapVoteService:isWhole(): boolean
	return active and endsAt - openedAt > VOTE.DurationSeconds - 0.1
end

-- The mode of the round that comes next, and whether that is settled (upcomingMode). DifficultyVoteService asks as well.
function MapVoteService:getUpcomingMode(): (string, boolean)
	return upcomingMode()
end

--[[ `mode` is the mode of the round being voted for; nil works it out (see
     upcomingMode), which is what RoundService and the idle vote both pass. The
     options are only the maps that mode may use (MapConfig.allowsMode), which
     today is every map in every mode. ]]
function MapVoteService:beginVote(mode: string?): string
	voteMode = mode or upcomingMode()
	local mapService = Registry.find("MapService")
	local available = if mapService then mapService:getAvailableIds() else MapConfig.ids()
	-- A fresh list in the order given, which the shuffle below may reorder.
	options = MapConfig.idsForMode(voteMode, available)
	for index = #options, 2, -1 do
		local swap = tieRandom:NextInteger(1, index)
		options[index], options[swap] = options[swap], options[index]
	end

	table.clear(votes)
	accumulator = 0

	-- Nothing to decide. Skip the ceremony rather than showing a vote with one
	-- button on it.
	if #options <= 1 then
		active = false
		local only = options[1] or MapConfig.DefaultMap
		self:_finish(only)
		return only
	end

	active = true
	openedAt = serverNow()
	short = isLobbyShort()
	endsAt = openedAt + (if short then GameModeConfig.FirstRound.Vote else VOTE.DurationSeconds)

	local cards = {}
	for _, id in options do
		local definition = MapConfig.get(id)
		table.insert(cards, {
			id = id,
			displayName = if definition then definition.displayName else string.upper(id),
			blurb = if definition then definition.blurb else "",
			--[[ nil for a map with no picture, which the card handles by drawing
			     the plain panel it always did. Sent rather than looked up on the
			     client so a map the client has never heard of still shows one. ]]
			image = if definition then definition.image else nil,
		})
	end

	currentCards = cards
	Remotes.Event.MapVoteStarted:FireAllClients({ options = cards, endsAt = endsAt })
	broadcastTally()

	return resolve()
end

--[[
	A vote is an answer to "are you playing?" as much as to "where?".

	The card goes to every screen on the server, the main menu's included, and a
	vote from there was counted and shown to everybody while its voter was left
	out of the round it was for: a player who has gone back to the menu
	(LeftMatch) is skipped when it starts, and only picking a mode took that
	back. After a lost round, when the whole team is in the menu, that is how
	one of two friends ended up watching the other play.

	So it counts as picking the mode the lobby is counting down to. Only while
	there is a countdown to join: after a win that everybody walks away from
	while the vote is up there is a vote and no round claimed, and nobody is put
	in one by it. On its own thread, because requestMode may yield.

	And never into a round against other players. The vote is up while the winners of a Classic
	round read their poster, and two people in the menu could turn the countdown behind it into
	EVERY MAN FOR THEMSELVES: a vote for a map then put its voter into that. Who is in a VERSUS or
	an EVERY MAN has picked it. The card itself says so (MapVoteController), and so does the
	menu's clock after it.
]]
local function joinCountdown(player: Player)
	local matchmaking = Registry.find("MatchmakingService")
	if not matchmaking or not matchmaking.started then
		return
	end
	local lobby = matchmaking:getLobbyState()
	if lobby.awaitingChoice or lobby.inProgress then
		return
	end
	-- Everybody here is in the next round but whoever has left.
	if
		GameModeConfig.AgainstPlayers[lobby.mode]
		or player:GetAttribute(Attributes.Player.LeftMatch) ~= true
	then
		return
	end
	task.spawn(matchmaking.requestMode, matchmaking, player, lobby.mode)
end

-- Somebody has voted, for a map or for how hard it is to be, and with that has said that they are playing.
function MapVoteService:countIn(player: Player)
	local matchmaking = Registry.find("MatchmakingService")
	if matchmaking then
		matchmaking:cameBack(player)
	end
	joinCountdown(player)
end

function MapVoteService:cast(player: Player, mapId: string)
	if not active then
		return
	end
	if typeof(mapId) ~= "string" or table.find(options, mapId) == nil then
		return
	end
	if votes[player] and not VOTE.AllowChangingVote then
		return
	end
	if votes[player] == mapId then
		return
	end
	votes[player] = mapId
	self:countIn(player)
	--[[ Before the broadcast, so the shortened deadline rides out with the tally
	     that caused it rather than one update behind. ]]
	shortenIfSettled()
	broadcastTally()
end

function MapVoteService:_finish(winner: string)
	active = false
	decided = true
	lastWinner = winner
	local counts = tally()

	Remotes.Event.MapVoteResult:FireAllClients({ winner = winner, tally = counts })

	--[[ Cloned NOW, while the scoreboard is still up and nobody is looking at the
	     world. By the time the round actually starts the clone already exists and
	     the swap is a reparent. ]]
	local mapService = Registry.find("MapService")
	if mapService then
		mapService:prewarm(winner)
	end

	-- And now that it is known where, how hard (nothing at all in the modes that have no difficulty).
	local hardness = Registry.find("DifficultyVoteService")
	if hardness then
		hardness:begin()
	end
end

--[[ Ends the vote early — used when a round is forced to start before the clock
     runs out, so the winner is still honoured rather than discarded. ]]
function MapVoteService:finishNow(): string
	if not active then
		return resolve()
	end
	local winner = resolve()
	self:_finish(winner)
	return winner
end

--[[
	Opens a vote on a fresh server, or after a round has been decided and the
	next one has not started.

	A server that boots straight into a default map never asks anybody what they
	wanted to play, which is the one moment a vote is most useful — the map is
	about to be loaded and nobody has any investment in it yet. So the same vote
	that runs between rounds also runs before the first one.

	Gated on there being somebody to ask: a vote held in an empty server would
	resolve to nothing and then block the first real player from getting one.
]]
function MapVoteService:_maybeOpenIdleVote()
	--[[ Off by default. See MapConfig.Vote.OnFreshServer: the lobby countdown
	     starts on its own, so every second of it is a second the player is on the
	     main menu, and a vote during it is a vote over the menu. ]]
	if not MapConfig.Vote.OnFreshServer then
		return
	end
	if active or decided then
		return
	end
	if #Players:GetPlayers() == 0 then
		return
	end

	local round = Registry.find("RoundService")
	if round and typeof(round.getState) == "function" then
		local roundState = round:getState()
		-- Only while nothing is being played. A vote over a live round would be
		-- deciding a map for a round that is already using one.
		if roundState ~= "Lobby" and roundState ~= "" then
			return
		end
	end

	--[[
		And only once somebody has actually committed to going in.

		"The round state is Lobby" is true from the moment the server boots, so
		this used to fire at a player who had joined and not yet decided
		anything — a map vote thrown over the main menu while they were still
		reading the mode list. A vote is a question about the round you are
		entering, and until a mode is claimed there is no round being entered.

		A live countdown is exactly that commitment: MatchmakingService starts it
		when a mode is claimed and reports zero otherwise, so this opens as the
		lobby begins counting down and resolves as it reaches zero. The vote and
		the countdown are both twenty seconds, which is not a coincidence — and
		if the lobby shortens itself for a full server, RoundService's finishNow
		honours the vote as it stands rather than discarding it.

		With no matchmaking at all — a developer pressing Play — there is no
		countdown to wait for and the old behaviour is right: open immediately,
		because the round is about to start on player count alone.
	]]
	local matchmaking = Registry.find("MatchmakingService")
	if matchmaking and matchmaking.started and typeof(matchmaking.getLobbyState) == "function" then
		local ok, lobby = pcall(matchmaking.getLobbyState, matchmaking)
		if not ok or typeof(lobby) ~= "table" then
			return
		end
		if lobby.inProgress or (tonumber(lobby.countdown) or 0) <= 0 then
			return
		end
	end

	self:beginVote()
end

function MapVoteService:_step()
	if not active then
		self:_maybeOpenIdleVote()
		return
	end
	--[[ The lobby's claim flipped under an open vote, onto Campaign or off it:
	     the two pools may differ (MapConfig.allowsMode), so the vote opens again
	     on the new mode's maps. Only the idle vote can meet this (the one after a round
	     closes before the lobby returns), and a flip between Classic and Versus
	     changes no option, so it never throws away a vote. ]]
	local state = roundState()
	if state == "Lobby" or state == "" then
		local upcoming, settled = upcomingMode()
		if settled and upcoming ~= voteMode and (upcoming == CAMPAIGN or voteMode == CAMPAIGN) then
			self:beginVote()
			return
		end
	end
	if lengthen() then
		broadcastTally()
	end
	if serverNow() >= endsAt then
		self:_finish(resolve())
	end
end

--[[ Changing your vote is allowed and a vote is a button somebody presses, so
     the only thing this rules out is a client sending at packet rate. Each
     accepted change broadcasts a full tally to every player in the server, and
     the one guard on the path — refusing a vote for the map you already picked
     — is defeated by alternating between two of them. Every other client-facing
     handler in the game has one of these. ]]
local CAST_COOLDOWN = 0.35

function MapVoteService:init()
	local lastCastAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	serviceTrove:connect(Remotes.Event.CastMapVote.OnServerEvent, function(player, mapId)
		local now = os.clock()
		if lastCastAt[player] and now - lastCastAt[player] < CAST_COOLDOWN then
			return
		end
		lastCastAt[player] = now
		self:cast(player, mapId)
	end)
	--[[ The vote was announced once, to whoever was here. A friend joining during
	     the fresh-server vote, which opens exactly when friends are still
	     arriving, got no vote screen, and still counted as undecided, so the
	     vote could never close early. A remote to a client is queued until its
	     listener connects, so this reaches a client that is still booting. ]]
	serviceTrove:connect(Players.PlayerAdded, function(player)
		if not active then
			return
		end
		local longer = lengthen()
		Remotes.Event.MapVoteStarted:FireClient(player, { options = currentCards, endsAt = endsAt })
		if longer then
			broadcastTally()
			return
		end
		Remotes.Event.MapVoteUpdated:FireClient(
			player,
			{ tally = tally(), voters = countVoters(), endsAt = endsAt }
		)
	end)
	serviceTrove:connect(Players.PlayerRemoving, function(player)
		if votes[player] then
			votes[player] = nil
			if active then
				broadcastTally()
			end
		end
	end)
	serviceTrove:connect(RunService.Heartbeat, function(dt)
		accumulator += dt
		if accumulator < TICK_INTERVAL then
			return
		end
		accumulator = 0
		self:_step()
	end)
end

function MapVoteService:destroy()
	serviceTrove:destroy()
end

Registry.register("MapVoteService", MapVoteService)

return MapVoteService
