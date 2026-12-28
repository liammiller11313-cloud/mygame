--!nonstrict
--[[
	DifficultyVoteService — the vote on how hard the round is to be: EASY, MEDIUM, HARD or DEVIL.

	Held once the map is known and before the round starts, in Classic and Campaign (HardnessConfig.Modes).
	MapVoteService calls `begin` with its result, whichever way it came to one: the vote under the lobby's
	countdown, the one after a won round, or a server with a single map, where nobody was asked anything.
	What comes of it is spent by RoundService as the round starts (`consume`), which writes it where
	everything reads it, and it holds until that round is over.

	── WHO IS ASKED ────────────────────────────────────────────────────────────
	Whoever is in the match (LeftMatch is not set). The card goes to every screen, as the map's does, and a
	vote from the menu is an answer to "are you playing?" as well: it counts its voter in where there is a
	countdown to join (MapVoteService:countIn), and is counted from the moment they are in. Somebody who only
	reads the menu is not waited for.

	── WHAT COMES OF IT ────────────────────────────────────────────────────────
	  most votes     and a TIE GOES TO THE EASIER ONE: nobody is put into DEVIL by half a team.
	  nobody voted   MEDIUM; or EASY where nobody has got past HardnessConfig.Newcomers.
	  alone          the first press settles it. There is nobody to wait for.
	  a first round  nobody is asked: it is EASY for whoever is alone and has never finished one
	                 (TourConfig.PlayNow). With somebody joining before it starts, both are asked after all.
	  settled        no vote that is still out could change it: what is left is HardnessConfig.Vote.Settled
	                 seconds, and somebody joining, who might change it, gets the rest of the time back.

	── THE LOBBY'S COUNTDOWN ───────────────────────────────────────────────────
	Twenty seconds, eight with a full server, and the map vote may use up all of them. So the lobby does not
	start a round while this is open, nor before its winner has been read (MatchmakingService asks `holds`),
	and the time it tells the screens is the time it will really start (`heldUntil`). It is the same clock
	otherwise: a vote that is over before the countdown is costs nobody a second, and in VERSUS and EVERY MAN
	FOR THEMSELVES, which have none, nothing waits for anything.

	A lobby whose mode is flipped to one of those closes the vote, and one that is flipped back opens it
	again with what had been said, for what is left of LONGEST. Without that, two people changing their minds
	could hold a third one in the menu for as long as they liked.

	After a won round it is held behind the map vote, over the results and into the countdown that follows
	them. That countdown has the time for it (scripts/audit.py adds it up), so nobody waits longer for the
	next round than before.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local HardnessConfig = require(Shared.Config.HardnessConfig)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local TourConfig = require(Shared.Config.TourConfig)
local Trove = require(Shared.Util.Trove)

local VOTE = HardnessConfig.Vote
local STATE = Enums.RoundState

local TICK_INTERVAL = 0.25

-- The most this can be open for one round, however often it is closed and opened again, and the least it opens for.
local LONGEST = 30
local SHORTEST = 3
-- How long nobody has to want a round before that count begins again: picking and unpicking is not a new lobby.
local NEW_LOBBY = 10

--[[ How often one player may vote. Each accepted vote goes out to everybody, and alternating between two of them is
     never the same vote twice (MapVoteService has the same). ]]
local CAST_COOLDOWN = 0.35

local DifficultyVoteService = {}

local serviceTrove = Trove.new()

local votes: { [Player]: string } = {}
local active = false
local endsAt = 0 -- when it closes, as things stand
local fullEndsAt = 0 -- and when it closes at the latest
local openedAt = 0
local spent = 0 -- seconds it has been open for this round, before this time
local decided: string? = nil
local decidedByVote = false -- somebody voted for it
local spared: Player? = nil -- whose first round it is, who was not asked
local shownUntil = 0
local quietSince: number? = nil -- since when nobody has picked a mode
local sent = "" -- what the screens were last told, so that they are told when it changes
local accumulator = 0

-- What Studio's Hard switch asked for, until a round has had it (TestSwitches).
local wanted: string? = nil

local RANK: { [string]: number } = {}
for index, id in HardnessConfig.Order do
	RANK[id] = index
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function roundState(): string
	local round = Registry.find("RoundService")
	return if round then round:getState() else STATE.Lobby
end

--[[ Whether the round that comes next has a difficulty to vote on. The second value is whether that is known: not
     while nobody has picked a mode. ]]
local function asks(): (boolean, boolean)
	if not HardnessConfig.Enabled then
		return false, true
	end
	local maps = Registry.find("MapVoteService")
	if not maps then
		return false, false
	end
	local mode, settled = maps:getUpcomingMode()
	return HardnessConfig.Modes[mode] == true, settled
end

local function voters(): { Player }
	local out = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(Attributes.Player.LeftMatch) ~= true then
			table.insert(out, player)
		end
	end
	return out
end

--[[ Whether this is one player's first round and nobody else's business: they are not asked. By the finished
     rounds in their profile, and only where that is known: a profile that is late, or that could not be
     read, is asked like everybody. ]]
local function isFirstRound(asked: { Player }): boolean
	if not TourConfig.PlayNow or #asked ~= 1 then
		return false
	end
	local profiles = Registry.find("ProfileService")
	return profiles ~= nil
		and not profiles:isDegraded(asked[1])
		and profiles:getLifetime(asked[1]).rounds == 0
end

local function tally(asked: { Player }): ({ [string]: number }, number)
	local counts, cast = {}, 0
	for _, id in HardnessConfig.Order do
		counts[id] = 0
	end
	for _, player in asked do
		local id = votes[player]
		if id then
			counts[id] += 1
			cast += 1
		end
	end
	return counts, cast
end

-- The easier one of those with the most votes, from the easiest up, so that only MORE votes move it.
local function leading(counts: { [string]: number }): string
	local best = HardnessConfig.Order[1]
	for _, id in HardnessConfig.Order do
		if counts[id] > counts[best] then
			best = id
		end
	end
	return best
end

--[[ What a round is that nobody voted on. A level that has not arrived yet is not taken for a beginner's: whoever has
     played for weeks and whose profile is late should not end up on EASY. ]]
local function unsaid(asked: { Player }): string
	local beginners = 0
	for _, player in asked do
		local level = player:GetAttribute(Attributes.Player.Level)
		if typeof(level) == "number" and level <= HardnessConfig.Newcomers then
			beginners += 1
		end
	end
	return if #asked > 0 and beginners == #asked then "Easy" else HardnessConfig.Default
end

local function resolve(): (string, boolean)
	local asked = voters()
	local counts, cast = tally(asked)
	if cast == 0 then
		return unsaid(asked), false
	end
	return leading(counts), true
end

--[[ Whether no vote that is still out could change it: not even if every one of them went to the same other one, or
     only as many as make a tie with an easier one. ]]
local function isSettled(asked: { Player }): boolean
	local counts, cast = tally(asked)
	if cast == 0 then
		return false
	end
	local out = #asked - cast
	local best = leading(counts)
	for _, id in HardnessConfig.Order do
		if id ~= best then
			local most = counts[id] + out
			if most > counts[best] or (most == counts[best] and RANK[id] < RANK[best]) then
				return false
			end
		end
	end
	return true
end

-- ── telling the screens ─────────────────────────────────────────────────────

local function payload(winner: string?): any
	local asked = voters()
	local list = {}
	for _, player in asked do
		if votes[player] then
			table.insert(list, { userId = player.UserId, id = votes[player] })
		end
	end
	return {
		open = active,
		endsAt = if active then endsAt else 0,
		votes = list,
		voters = #asked,
		alone = #asked == 1,
		winner = winner,
	}
end

-- What the screens show, as one string, so that a tick can tell whether it is still what they were told.
local function signature(state: any): string
	local out = { tostring(state.open), string.format("%.2f", state.endsAt), tostring(state.voters) }
	for _, vote in state.votes do
		table.insert(out, vote.userId .. ":" .. vote.id)
	end
	return table.concat(out, " ")
end

local function broadcast(winner: string?)
	local state = payload(winner)
	sent = signature(state)
	Remotes.Event.DifficultyVoteState:FireAllClients(state)
end

-- ── opening and closing ─────────────────────────────────────────────────────

-- Closed with nothing decided: the round that comes has none of this.
local function close()
	if active then
		spent += serverNow() - openedAt
		active = false
		broadcast(nil)
	end
end

-- Nothing of what was said counts for the round that comes.
local function forget()
	close()
	table.clear(votes)
	decided, decidedByVote, spared = nil, false, nil
	shownUntil, spent = 0, 0
end

local function finish()
	if active then
		spent += serverNow() - openedAt
	end
	decided, decidedByVote = resolve()
	active = false
	shownUntil = serverNow() + VOTE.Show
	broadcast(decided)
end

--[[ Looks at who is here and what they have said, moves the end to where it belongs, and tells the screens if anything
     of it is new. Whoever is alone has settled it with the first press. ]]
local function look(moved: boolean?)
	local asked = voters()
	if #asked == 1 and votes[asked[1]] then
		finish()
		return
	end
	if isSettled(asked) then
		-- A change of mind among those who have all voted gets its two seconds as well.
		if moved or endsAt == fullEndsAt then
			endsAt = math.min(serverNow() + VOTE.Settled, fullEndsAt)
		end
	else
		endsAt = fullEndsAt
	end
	if signature(payload(nil)) ~= sent then
		broadcast(nil)
	end
end

function DifficultyVoteService:isActive(): boolean
	return active
end

--[[ Opens the vote, if the round that comes next has one and it has not been held. MapVoteService calls this the moment
     the map is known, and it is safe to call at any time. ]]
function DifficultyVoteService:begin()
	if active or decided then
		return
	end
	local state = roundState()
	if state == STATE.Starting or state == STATE.InProgress then
		return
	end
	local wants, settled = asks()
	if not wants or not settled or #voters() == 0 then
		return
	end
	-- Whoever has gone since the last time it was open has nothing to say any more.
	for player in votes do
		if not player.Parent then
			votes[player] = nil
		end
	end
	local asked = voters()
	if next(votes) == nil and isFirstRound(asked) then
		-- And nothing is shown: there is no card to be read, so nothing to wait for either.
		decided, decidedByVote, spared = "Easy", false, asked[1]
		return
	end
	local seconds = math.min(VOTE.Seconds, LONGEST - spent)
	if seconds < SHORTEST then
		finish()
		return
	end
	active = true
	openedAt = serverNow()
	endsAt = openedAt + seconds
	fullEndsAt = endsAt
	sent = ""
	look()
end

function DifficultyVoteService:cast(player: Player, id: any)
	if not active or typeof(id) ~= "string" or not HardnessConfig.get(id) or votes[player] == id then
		return
	end
	votes[player] = id
	local maps = Registry.find("MapVoteService")
	if maps then
		maps:countIn(player)
	end
	-- It may have been closed by that: the mode this player is counted in for can be the one that tips the lobby.
	if active then
		look(true)
	end
end

--[[ What the round that starts now is to be, and the end of all that was said for it. Asked by RoundService once it
     knows the mode. A vote that is still open is taken as it stands: somebody forced the round to start. ]]
function DifficultyVoteService:consume(): string
	if not (asks()) then
		forget()
		return HardnessConfig.Default
	end
	local id = decided
	if active or not id then
		id = resolve()
	end
	if wanted then
		id, wanted = wanted, nil
	end
	if active then
		active = false
		broadcast(id)
	end
	forget()
	return id :: string
end

-- ── the lobby's clock ───────────────────────────────────────────────────────

--[[ Whether the round has to wait, asked by MatchmakingService when its countdown is over. A map vote that is still
     open then ends as the round's start would have ended it, and this one follows it. ]]
function DifficultyVoteService:holds(mode: string): boolean
	if not HardnessConfig.Modes[mode] or not (asks()) then
		return false
	end
	if not active and not decided then
		local maps = Registry.find("MapVoteService")
		if maps and maps:isActive() then
			maps:finishNow()
		end
		self:begin()
	end
	return active or serverNow() < shownUntil
end

--[[ When a round of `mode` can start at the earliest, as far as this is concerned, for a countdown that ends at `at`:
     what the clock on the screens has to say. 0 when nothing is waited for. While the map is still being voted on, it is
     what this will take after it. ]]
function DifficultyVoteService:heldUntil(mode: string, at: number): number
	-- (Not `asks`: that wants to know the lobby's state, and this is a part of it.)
	if not HardnessConfig.Enabled or not HardnessConfig.Modes[mode] then
		return 0
	end
	if active then
		return endsAt + VOTE.Show
	elseif decided then
		return shownUntil
	end
	local maps = Registry.find("MapVoteService")
	if maps and maps:isActive() then
		if isFirstRound(voters()) then
			return 0
		end
		return math.min(maps:getEndsAt(), at)
			+ math.min(VOTE.Seconds, math.max(LONGEST - spent, 0))
			+ VOTE.Show
	end
	return 0
end

-- ── Studio ──────────────────────────────────────────────────────────────────

--[[ The next round that has a difficulty has this one, whatever is voted (TestSwitches, Hard), or is asked again with
     nil. Studio only. ]]
function DifficultyVoteService:want(id: string?): boolean
	if not RunService:IsStudio() or (id ~= nil and not HardnessConfig.get(id)) then
		return false
	end
	wanted = id
	return true
end

-- ── the clock ───────────────────────────────────────────────────────────────

-- Whether the map of the next round is known, or will not be asked about.
local function mapIsKnown(): boolean
	local maps = Registry.find("MapVoteService")
	if not maps then
		return true
	end
	return not maps:isActive() and (maps:hasDecided() or not MapConfig.Vote.OnFreshServer)
end

function DifficultyVoteService:_step()
	local state = roundState()
	if state == STATE.Starting or state == STATE.InProgress then
		return
	end
	local wants, settled = asks()
	local lobby = state == STATE.Lobby

	if lobby and not settled then
		-- Nobody is going into a round any more, and the next ones who are have not been asked.
		quietSince = quietSince or serverNow()
		if active or decided or next(votes) then
			local before = spent + (if active then serverNow() - openedAt else 0)
			forget()
			spent = before
		end
		if serverNow() - (quietSince :: number) >= NEW_LOBBY then
			spent = 0
		end
		return
	end
	quietSince = nil
	if active then
		if not wants or #voters() == 0 then
			close()
		elseif serverNow() >= endsAt then
			finish()
		else
			look()
		end
		return
	end
	if not lobby or not wants then
		return
	end
	if decided then
		--[[ Everybody who voted for it has gone, and somebody who did not is still here. They are asked, or a stranger
		     would meet the DEVIL of a team that has left. ]]
		local asked = voters()
		local _, cast = tally(asked)
		if spared then
			-- Not alone at it any more, or it is somebody else's by now.
			if #asked == 0 or (#asked == 1 and asked[1] == spared) then
				return
			end
			decided, spared = nil, nil
		elseif decidedByVote and cast == 0 and #asked > 0 then
			decided, decidedByVote = nil, false
		else
			return
		end
	end
	--[[ The lobby was flipped to a mode that has this after the map had been chosen, or no map is voted on here. With the
	     countdown that is running, as the map's own vote: before there is one nobody is going anywhere. ]]
	if mapIsKnown() then
		self:begin()
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function DifficultyVoteService:init()
	if not HardnessConfig.Enabled then
		return
	end
	local lastCastAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	serviceTrove:connect(Remotes.Event.CastDifficultyVote.OnServerEvent, function(player: Player, id: any)
		local now = os.clock()
		if lastCastAt[player] and now - lastCastAt[player] < CAST_COOLDOWN then
			return
		end
		lastCastAt[player] = now
		self:cast(player, id)
	end)
	-- Whoever joins while it is open sees the same card as everybody else.
	serviceTrove:connect(Players.PlayerAdded, function(player: Player)
		if active then
			Remotes.Event.DifficultyVoteState:FireClient(player, payload(nil))
		end
	end)
	-- (The step sees that they are gone, and tells the others.)
	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		votes[player] = nil
	end)
	serviceTrove:connect(RunService.Heartbeat, function(delta: number)
		accumulator += delta
		if accumulator < TICK_INTERVAL then
			return
		end
		accumulator = 0
		self:_step()
	end)
end

function DifficultyVoteService:destroy()
	serviceTrove:destroy()
end

Registry.register("DifficultyVoteService", DifficultyVoteService)

return DifficultyVoteService
