--!nonstrict
--[[
	LeaderboardService — the global boards, published and served.

	Three OrderedDataStores, one per board, holding every player who has ever
	finished a round in this game. This file writes to them at the end of a round
	and reads pages out of them when somebody opens the panel, and does nothing
	else at all.

	── WHY AN OrderedDataStore AND NOT A DataStore ─────────────────────────────
	Because "the top hundred" is a question a plain DataStore cannot answer. It
	stores values by key and can hand back the one you name; it cannot hand back
	the largest hundred. GetSortedAsync exists for exactly this and costs one
	request for a page, which is the difference between a leaderboard and a
	fantasy about iterating every player who has ever joined.

	The cost is that an OrderedDataStore holds ONE signed integer per key. So
	there is one store per board rather than one store with a row in it, and
	nothing but a number can live in them — the name and the tag on a row are
	resolved separately, below.

	── WHAT IS WRITTEN, AND WHEN ──────────────────────────────────────────────
	At the end of a round, for every player who was actually in it: fold the round
	into their lifetime totals, and publish the fields that MOVED. Not all of
	them — ProfileService.recordLifetime returns which changed, and a Best that
	was not beaten did not change. Three boards, four players, one round every
	seventeen minutes; publishing only what moved keeps that comfortably inside a
	budget that is measured per minute.

	The same fold keeps two things no board shows: the campaigns a player has got
	out of, and their kills by weapon, which the service record's badges and
	masteries are read from. The Roblox badges that go with an earned title are
	awarded straight after it, for the ones that have one. See awardBadges.

	Nothing is published mid-round. A board that updated live would be a board
	that has a player on it for a wave they died on.

	── WHAT IS READ, AND HOW OFTEN ────────────────────────────────────────────
	Once per board per CacheSeconds, at most, and only when somebody asks. There
	is no timer in this file: an empty lobby fetches nothing, and ten players
	opening the panel at once share one fetch rather than spending ten of the
	server's read budget on a list that has not moved.

	── NAMES ARE RESOLVED AT SERVE TIME, NOT STORED ───────────────────────────
	The store holds UserIds. Turning one into a name costs a web call
	(GetNameFromUserIdAsync), which is cached here for the lifetime of the server
	because a UserId's name changes rarely and a stale one for an hour is a much
	smaller problem than a hundred web calls per panel open.

	Tags are the other half and they are NOT resolved here: a callsign lives on
	the player's own attributes, which every client already has for everybody in
	the server — and for the ninety-odd rows belonging to players who are not
	here, there is nothing to look up. So a row carries the tag when the player is
	present and nothing when they are not, which is the honest answer and costs
	no requests at all. See LeaderboardConfig's note on the tag.

	── IT IS ALLOWED TO NOT WORK ──────────────────────────────────────────────
	Studio has no DataStore access unless it is switched on, and a live server can
	be told no. Every call is pcalled and every failure ends in an empty board
	with a reason on it rather than an error: a leaderboard is the least important
	screen in the game and must never be the thing that stops a round starting.
]]

local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserService = game:GetService("UserService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local EngineCompat = require(Shared.Util.EngineCompat)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local LeaderboardConfig = require(Shared.Config.LeaderboardConfig)
local MapConfig = require(Shared.Config.MapConfig)
local RecordConfig = require(Shared.Config.RecordConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local Trove = require(Shared.Util.Trove)

local GA = Attributes.Game

local LeaderboardService = {}

local serviceTrove = Trove.new()

--[[ Seconds between one player's requests. A panel with three tabs is three
     legitimate requests in quick succession, so this is short — it exists to
     stop a crafted client asking a thousand times, not to slow down tabbing. ]]
local REQUEST_THROTTLE = 0.4

--[[ One cached page per board: the rows, when they were fetched, and whether the
     fetch worked. `at = 0` means never fetched, which is not the same as fetched
     and empty — a brand new board legitimately has no rows in it. ]]
type Page = {
	rows: { any },
	at: number,
	ok: boolean,
	reason: string,
}

local pages: { [string]: Page } = {}
--[[ Boards currently being fetched. Two players asking at once must produce one
     request; the second waits for the first rather than starting a second. ]]
local fetching: { [string]: boolean } = {}

local stores: { [string]: OrderedDataStore } = {}
local names: { [number]: string } = {}
local lastRequestAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

--[[ Who was actually in the round. Same rule and the same reason as
     ProgressionService's own roster: somebody who joined during the results
     screen did not survive to wave nine and must not be published as having. ]]
local present: { [Player]: boolean } = {}

--[[ The Roblox badges already asked about for each player this session, so a
     badge costs its two web calls once and not after every round. ]]
local badgesAsked: { [Player]: { [number]: boolean } } = {}

local warned: { [string]: boolean } = {}
local function warnOnce(tag: string, message: string)
	if warned[tag] then
		return
	end
	warned[tag] = true
	warn("[LeaderboardService] " .. message)
end

--[[ The store for a board, opened once. A failure here is not fatal and not
     retried per call: DataStoreService:GetOrderedDataStore throws only on a bad
     name or an API that is switched off, and neither gets better by asking
     again. ]]
local function storeFor(board: any): OrderedDataStore?
	local existing = stores[board.id]
	if existing then
		return existing
	end
	local ok, store = pcall(function()
		return DataStoreService:GetOrderedDataStore(LeaderboardConfig.storeName(board))
	end)
	if not ok or not store then
		warnOnce("store", "cannot open the boards; global ranks are off this session")
		return nil
	end
	stores[board.id] = store
	return store
end

--[[ How many ids GetUserInfosByUserIdsAsync accepts in one request. ]]
local USER_INFO_BATCH = 200

--[[
	Display names for every id on a page, in one request rather than one each.

	This used to call GetNameFromUserIdAsync per row: up to a hundred yielding
	web requests in a row before the first page of a board could be sent, so
	everybody waiting on it read LOADING for many seconds. It also cached a
	failed lookup's fallback forever, so a row that missed during a rate-limit
	burst said "USER 123" for the rest of the server's life, and it returned
	the username where this promised the display name. Names that resolve are
	cached; ones that do not are asked for again on the next fetch.
]]
local function resolveNames(userIds: { number })
	local missing: { number } = {}
	for _, userId in userIds do
		if names[userId] == nil then
			table.insert(missing, userId)
		end
	end
	for first = 1, #missing, USER_INFO_BATCH do
		local batch = table.move(missing, first, math.min(first + USER_INFO_BATCH - 1, #missing), 1, {})
		local ok, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, batch)
		if ok and typeof(infos) == "table" then
			for _, info in infos do
				local userId = tonumber(info.Id)
				local display = if typeof(info.DisplayName) == "string" and info.DisplayName ~= ""
					then info.DisplayName
					else info.Username
				if userId and typeof(display) == "string" and display ~= "" then
					names[userId] = display
				end
			end
		else
			warnOnce("names", "could not look up leaderboard names: " .. tostring(infos))
		end
	end
end

--[[ A UserId's display name, from the cache resolveNames fills. Falls back to
     the id itself, which is ugly and true — a row with no name at all reads as a
     bug, and the player it belongs to would rather be a number than absent. ]]
local function nameFor(userId: number): string
	return names[userId] or ("USER " .. userId)
end

-- ── publishing ──────────────────────────────────────────────────────────────

--[[ Whether an id is an account's. The players of a Studio test have -1, -2 and so on,
     and there are rows like that on the boards from before this was asked. ]]
local function isAccount(userId: number?): boolean
	return userId ~= nil and userId > 0
end

--[[
	Writes one player's value to one board.

	SetAsync rather than UpdateAsync, and that is a real decision. UpdateAsync
	would let the store itself arbitrate a Best — "keep the larger of these two" —
	which sounds safer and is not: the profile is already the authority on this
	number, two servers cannot hold the same profile at once (see ProfileService's
	lock), and an UpdateAsync costs the same budget while adding a read. The store
	is a published copy of a number the profile owns, so it is written, not
	negotiated.

	Never from Studio, which has the same store as the published game: a test would put
	its scores in front of everybody who plays.
]]
local function publish(board: any, userId: number, value: number)
	if RunService:IsStudio() or not isAccount(userId) then
		return
	end
	local store = storeFor(board)
	if not store then
		return
	end
	local clean = math.clamp(math.floor(value), 0, LeaderboardConfig.MaxValue)
	if clean <= 0 then
		--[[ Zero is not a rank. A player who has won nothing does not belong on
		     the victories board, and writing them there fills a hundred-row page
		     with people tied at nothing. ]]
		return
	end
	local ok, err = pcall(function()
		store:SetAsync(tostring(userId), clean)
	end)
	if not ok then
		warnOnce("publish", "could not publish " .. board.id .. ": " .. tostring(err))
	end
end

-- ── Roblox badges ───────────────────────────────────────────────────────────

--[[
	Awards the Roblox badge of every title this player has earned that has one
	(RecordConfig.Titles, badgeId; 0 is none, and none is all there is until
	somebody makes one on the Creator Dashboard).

	Asked after every round and once as a profile loads, so a badge made months
	after its title was earned still reaches everybody who earned it. Read off the
	counters alone: the owner's account wears every title without earning them,
	and a badge is public and for ever.

	Never from Studio, where a test would hand out the real thing, and never for a
	profile that could not be read. Every call can fail and none of them matters
	to a round, so each badge is asked about on a thread of its own.
]]
local function awardBadges(player: Player)
	local profiles = Registry.find("ProfileService")
	if
		RunService:IsStudio()
		or not profiles
		or not profiles:isReady(player)
		or profiles:isDegraded(player)
		or player.UserId <= 0
	then
		return
	end
	local asked = badgesAsked[player]
	if not asked then
		asked = {}
		badgesAsked[player] = asked
	end
	for _, title in RecordConfig.titlesOf(profiles:getRecord(player)) do
		local badgeId = title.badgeId
		if badgeId <= 0 or asked[badgeId] then
			continue
		end
		asked[badgeId] = true
		task.spawn(function()
			local known, has = pcall(function()
				return BadgeService:UserHasBadgeAsync(player.UserId, badgeId)
			end)
			if known and has == true then
				return
			end
			local awarded, answer = pcall(function()
				return EngineCompat.method(BadgeService, "AwardBadgeAsync", "AwardBadge")(
					BadgeService,
					player.UserId,
					badgeId
				)
			end)
			-- (Whoever has left meanwhile has nothing to be asked for, or warned about.)
			if player.Parent and (not awarded or answer ~= true) then
				--[[ Asked again after their next round: most failures are a busy minute.
				     A plain "no" is usually an id from another experience, or a badge
				     that is switched off, which is worth saying where the id was
				     pasted: nothing else would show that no badge ever came. ]]
				asked[badgeId] = nil
				warnOnce(
					"badge" .. badgeId,
					string.format(
						"could not award badge %d for the title %s: %s",
						badgeId,
						title.id,
						if awarded
							then "Roblox said no. Is it a badge of this experience, and is it enabled?"
							else tostring(answer)
					)
				)
			end
		end)
	end
end

-- ── a round's end ───────────────────────────────────────────────────────────

--[[
	Whether THIS player won, which in Versus is not what the outcome says.

	`outcome` describes the survivor half. Half the players in a Versus round are
	the zombies, so taking it at face value credits them with the survivors'
	victory and denies the survivors their own. ProgressionService already solved
	this for XP and this asks it the same way — a board is public and permanent,
	so being wrong here is worse than being wrong about a level.
]]
local function wonFor(player: Player, victory: boolean): boolean
	local versus: any = Registry.find("VersusService")
	if not versus or typeof(versus.wonLastRound) ~= "function" then
		return victory
	end
	local ok, won = pcall(versus.wonLastRound, versus, player)
	if ok and typeof(won) == "boolean" then
		return won
	end
	return victory
end

--[[
	What a won Campaign round adds for somebody who was on the helicopter: one to
	the campaigns they have won, and one to this map's own count. Dying on the way
	is still a win on the victories board, and not an escape.

	Asked in a pcall by its caller. These two are read by a badge and a number on
	a card; the eight totals beside them are read by the boards, and must not be
	lost to a fault in here.
]]
local function addEscape(player: Player, contribution: { [string]: number })
	if Attributes.get(Workspace, GA.Mode, GameModeConfig.DefaultMode) ~= GameModeConfig.Modes.Campaign then
		return
	end
	local campaign = Registry.find("CampaignService")
	if not campaign or typeof(campaign.hasEscaped) ~= "function" or not campaign:hasEscaped(player) then
		return
	end
	contribution.campaignWins = 1
	local maps = Registry.find("MapService")
	local map = if maps and typeof(maps.getCurrentId) == "function" then maps:getCurrentId() else ""
	local counter = RecordConfig.Campaigns[map]
	if counter then
		contribution[counter] = 1
	end
end

--[[ The round, folded into every present player's lifetime totals and published.
     Publishing runs in its own task per player: a SetAsync yields, and three of
     them for four players inside the round-ended handler would hold up
     everything else listening to that signal. ]]
local function onRoundEnded(outcome: string)
	-- The boards are about surviving together; EVERY MAN FOR THEMSELVES leaves no mark on them.
	if Rivals.isOn() then
		table.clear(present)
		return
	end
	local victory = outcome == Enums.RoundState.Victory
	local waveReached = math.max(math.floor(tonumber(Attributes.get(Workspace, GA.WaveIndex, 0)) or 0), 0)

	--[[
		FURTHEST IS A CLASSIC-MODE STATISTIC AND VERSUS MUST NOT TOUCH IT.

		The board asks how far a team got before it died. In Versus the teams SWAP
		at half time, so everybody is a survivor for half a round and a zombie for
		the other half, and "the wave this round reached" is not an answer to that
		question for anyone in it. Publishing it would let the mode with the
		easiest waves set the record on the board about the hardest ones.

		Kills keep counting in both, because killing an infected is the same act
		whichever mode you did it in, and victories go through wonFor above.
	]]
	local classic = Attributes.get(Workspace, GA.Mode, GameModeConfig.DefaultMode)
		== GameModeConfig.Modes.Classic

	local profiles = Registry.find("ProfileService")
	local stats = Registry.find("StatsService")
	if not profiles then
		table.clear(present)
		return
	end

	local rows = {}
	if stats then
		local ok, snapshot = pcall(function()
			return stats:snapshot()
		end)
		if ok and typeof(snapshot) == "table" then
			rows = snapshot
		end
	end

	for _, player in Players:GetPlayers() do
		--[[ Walked out (LEAVE MATCH), or was never in it at all: no share of a
		     round they did not play, as EconomyService. ]]
		if
			not present[player]
			or not profiles:isReady(player)
			or player:GetAttribute(Attributes.Player.LeftMatch) == true
			or (stats and typeof(stats.tookPart) == "function" and not stats:tookPart(player))
		then
			continue
		end
		--[[ A profile that could not be read must not be published FROM. Its
		     lifetime row is whatever a blank profile starts at, and publishing
		     that would overwrite a real player's real rank with a zero. ]]
		if profiles:isDegraded(player) then
			continue
		end

		local row = rows[player.Name]
		local contribution: { [string]: number } = {
			rounds = 1,
			victories = if wonFor(player, victory) then 1 else 0,
			bestWave = if classic then waveReached else 0,
			kills = if typeof(row) == "table" then row.kills else 0,
			specialKills = if typeof(row) == "table" then row.specialKills else 0,
			bossKills = if typeof(row) == "table" then row.bossKills else 0,
			headshots = if typeof(row) == "table" then row.headshots else 0,
			revives = if typeof(row) == "table" then row.revives else 0,
		}

		if victory then
			pcall(addEscape, player, contribution)
		end

		--[[ Both folds before anything yields. ProgressionService flushed this
		     player's profile a moment ago and is waiting on the store; the sync
		     it sends when that answers is the one that carries these. ]]
		local moved = profiles:recordLifetime(player, contribution)
		if stats and typeof(stats.weaponKills) == "function" then
			profiles:recordWeapons(player, stats:weaponKills(player))
		end
		awardBadges(player)
		if not next(moved) then
			continue
		end

		local userId = player.UserId
		task.spawn(function()
			for _, board in LeaderboardConfig.Boards do
				local value = moved[board.stat]
				if value then
					publish(board, userId, value)
				end
			end
		end)
	end

	table.clear(present)
end

local function markPresent()
	for _, player in Players:GetPlayers() do
		present[player] = true
	end
end

-- ── serving ─────────────────────────────────────────────────────────────────

--[[ Fetches one board's top page. Called only from behind the cache check and
     the `fetching` guard, so it is never running twice for one board. ]]
local function fetch(board: any)
	local store = storeFor(board)
	if not store then
		pages[board.id] = { rows = {}, at = os.clock(), ok = false, reason = "OFFLINE" }
		return
	end

	local ok, result = pcall(function(): any
		--[[ false = descending, which is the whole point: the top of a board is
		     the largest values. Same number for the page size and the row count
		     because a page is exactly what gets drawn. ]]
		local listing = store:GetSortedAsync(false, LeaderboardConfig.Rows)
		local first = listing:GetCurrentPage()
		local kept = {}
		for _, entry in first do
			if isAccount(tonumber(entry.key)) then
				table.insert(kept, entry)
			end
		end
		-- Nobody loses a place to a row that is left out: the next page fills them up.
		if #kept < #first and not listing.IsFinished then
			local more = pcall(function()
				listing:AdvanceToNextPageAsync()
			end)
			for _, entry in if more then listing:GetCurrentPage() else {} do
				if #kept < LeaderboardConfig.Rows and isAccount(tonumber(entry.key)) then
					table.insert(kept, entry)
				end
			end
		end
		return kept
	end)

	if not ok or typeof(result) ~= "table" then
		warnOnce("fetch", "could not read " .. board.id .. ": " .. tostring(result))
		pages[board.id] = { rows = {}, at = os.clock(), ok = false, reason = "UNAVAILABLE" }
		return
	end

	local userIds: { number } = {}
	for _, entry in result do
		local userId = tonumber(entry.key)
		if userId then
			table.insert(userIds, userId)
		end
	end
	resolveNames(userIds)

	local rows = {}
	for index, entry in result do
		local userId = tonumber(entry.key)
		if not userId then
			continue
		end
		table.insert(rows, {
			rank = index,
			userId = userId,
			name = nameFor(userId),
			value = math.max(math.floor(tonumber(entry.value) or 0), 0),
		})
	end

	pages[board.id] = { rows = rows, at = os.clock(), ok = true, reason = "" }
end

--[[ This player's own standing, which is NOT on the page for most people.

     Read straight off their profile rather than searched for in the store: the
     value is the same number the store holds, the profile is already in memory,
     and there is no request in the world that answers "what rank is this one
     player" on an OrderedDataStore without walking it. So the panel shows YOUR
     NUMBER always and your RANK only when you are on the page — which is the
     honest version, and the one every game this is imitating actually does. ]]
local function selfRowFor(player: Player, board: any): any?
	local profiles = Registry.find("ProfileService")
	if not profiles or not profiles:isReady(player) then
		return nil
	end
	local lifetime = profiles:getLifetime(player)
	local value = math.max(math.floor(tonumber(lifetime[board.stat]) or 0), 0)
	return { userId = player.UserId, name = player.Name, value = value }
end

local function onRequest(player: Player, boardId: any)
	local now = os.clock()
	if lastRequestAt[player] and now - lastRequestAt[player] < REQUEST_THROTTLE then
		return
	end
	lastRequestAt[player] = now

	local board = LeaderboardConfig.get(if typeof(boardId) == "string" then boardId else nil)
	if not board then
		return
	end

	local cached = pages[board.id]
	local stale = not cached or (os.clock() - cached.at) >= LeaderboardConfig.CacheSeconds
	if stale and not fetching[board.id] then
		fetching[board.id] = true
		--[[ Spawned, so the remote handler returns immediately. The client is
		     already drawing "LOADING"; a handler that yielded on a web call
		     would hold the remote's thread for the duration. ]]
		task.spawn(function()
			fetch(board)
			fetching[board.id] = nil

			--[[ Answered to EVERYBODY waiting rather than to the one who asked.
			     Ten players in a lobby opening the panel together produce one
			     fetch, and all ten want the answer to it. ]]
			local page = pages[board.id]
			for _, other in Players:GetPlayers() do
				if other.Parent then
					Remotes.Event.LeaderboardPage:FireClient(other, {
						board = board.id,
						rows = page.rows,
						ok = page.ok,
						reason = page.reason,
						me = selfRowFor(other, board),
					})
				end
			end
		end)
		return
	end

	if cached then
		Remotes.Event.LeaderboardPage:FireClient(player, {
			board = board.id,
			rows = cached.rows,
			ok = cached.ok,
			reason = cached.reason,
			me = selfRowFor(player, board),
		})
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function LeaderboardService:init()
	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		present[player] = nil
		lastRequestAt[player] = nil
		badgesAsked[player] = nil
	end)

	for _, map in MapConfig.idsForMode(GameModeConfig.Modes.Campaign) do
		if not RecordConfig.Campaigns[map] then
			warnOnce(
				"campaign" .. map,
				map
					.. " is a Campaign map with no row in RecordConfig.Campaigns: escapes from it will not count"
			)
		end
	end
end

function LeaderboardService:start()
	serviceTrove:connect(Remotes.Event.RequestLeaderboard.OnServerEvent, onRequest)

	local round = Registry.find("RoundService")
	if round then
		if round.roundEnded then
			serviceTrove:add(round.roundEnded:connect(onRoundEnded))
		end
		--[[ Every wave edge, so a mid-round joiner is on the roster from the
		     next wave. Mirrors ProgressionService exactly, and has to: a player
		     paid for a round they were in should be ranked for it too. ]]
		if round.waveChanged then
			serviceTrove:add(round.waveChanged:connect(markPresent))
		end
	else
		warn("[LeaderboardService] no RoundService; nothing will ever be published")
	end
	--[[ And on arrival, as EconomyService and ProgressionService do: somebody who
	     comes, or comes back, in the last wave of a round has no wave edge left.
	     Without this they were paid for the win and it was on no record of theirs. ]]
	serviceTrove:connect(Players.PlayerAdded, function(player: Player)
		local active = Registry.find("RoundService")
		if active and typeof(active.isRunning) == "function" then
			local ok, running = pcall(active.isRunning, active)
			if ok and running then
				present[player] = true
			end
		end
	end)

	local profiles = Registry.find("ProfileService")
	if profiles and profiles.loaded then
		serviceTrove:add(profiles.loaded:connect(awardBadges))
	end
end

function LeaderboardService:destroy()
	serviceTrove:destroy()
	table.clear(pages)
	table.clear(fetching)
	table.clear(stores)
	table.clear(present)
	table.clear(badgesAsked)
end

Registry.register("LeaderboardService", LeaderboardService)

return LeaderboardService
