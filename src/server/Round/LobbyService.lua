--!nonstrict
--[[
	LobbyService — playing with people you already know.

	MatchmakingService answers "put me in a round" and answers it well: it fills
	servers rather than spreading them, it prefers the one you are already in, and
	it never leaves a developer in Studio without a round. What it cannot answer is
	"put me in a round with THESE four people", because every route it has is a
	sort over strangers.

	That is this file. Three verbs, and they are genuinely different questions:

	  CREATE   open a PARTY here, on the server you are already standing in.
	           Nobody is moved. See THE PARTY below.
	  JOIN     look a code up and go to the server behind it.
	  FIND     the public browser MatchmakingService already keeps, handed to the
	           player as a LIST instead of being sorted and auto-picked.

	── THE PARTY, AND WHY CREATE STOPPED TELEPORTING ───────────────────────────
	CREATE used to reserve a server and send the host to it alone, immediately.
	Everything after that was the host reading a code out and hoping. The person
	they wanted to play with was usually standing next to them in the lobby they
	had just left, and the game's answer to "play with him" was "leave, then tell
	him a password".

	So the reserved server is made LAST. A party is assembled here — invite the
	people in this lobby, watch them accept, pick the mode — and pressing start is
	the single moment anything is reserved, minted or teleported, and it moves
	everybody at once. The code still exists and is still handed to the host on
	launch, because somebody in ANOTHER server has no other way in; it is just no
	longer the only way to play with a friend.

	One party per host, one party per player. Invites are offered to a UserId
	rather than a code because there is nothing to look up — the invitee is in
	this server, which is the entire premise. An invite from somebody with no
	party opens one, so nobody has to learn that there is such a thing first.

	START is not the only way in together: a mode the host picks on this server
	is the whole party's pick (MatchmakingService.pickForParty asks hostPicked).

	── WHY RESERVED SERVERS AND NOT "THIS SERVER, PRIVATELY" ────────────────────
	A private lobby that is the server you are standing in is not private: whoever
	else is already here is in it, and Roblox will keep sending it strangers. The
	only thing on the platform that means "a server nobody arrives at by accident"
	is a reserved one, so that is what a lobby is.

	It also makes the code meaningful. `TeleportService:ReserveServer` returns an
	access code, the code the player reads out is a short handle for it, and the
	map from one to the other is the entire mechanism.

	── A MOVE CAN FAIL AFTER ROBLOX HAS TAKEN IT ───────────────────────────────
	TeleportAsync saying yes is not an arrival. Everybody this file sends is
	written down until they have left (`moving`). A move that fails is made once
	more, and a second failure is told to whoever can act on it: the host, who
	gets START back, or, with the host already gone, the one left behind, who is
	handed the code that leads after them. If nobody got away at all, the code
	leads back here (codeHome).

	── IT MUST STILL DEGRADE INTO A PLAYABLE ROUND ─────────────────────────────
	MatchmakingService's rule, inherited wholesale: MemoryStoreService and
	TeleportService are both unavailable in Studio and both throw. Every call into
	either is wrapped, and every failure answers the player in words rather than
	silently doing nothing. In Studio, creating a lobby tells you it cannot and
	leaves you where you are — which is a server you can already press Play on.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local GateRules = require(script.Parent.Parent.Security.GateRules)
local Teleport = require(script.Parent.Teleport)

local MM = GameModeConfig.Matchmaking
local MODES = GameModeConfig.Modes

--[[ Same guarded lookup MatchmakingService does, and for the same reason: asking
     for a service that is not on this platform throws, so even the lookup is a
     pcall and everything downstream treats a missing map as "no lobbies". ]]
local memoryStoreService: any = nil
do
	local ok, service = pcall(game.GetService, game, "MemoryStoreService")
	if ok then
		memoryStoreService = service
	end
end

--[[ The three things a cross-server anything needs. Decided once at boot so that
     nothing below ever calls out in Studio — see the header. ]]
local IS_LIVE = not RunService:IsStudio() and game.JobId ~= "" and game.PlaceId ~= 0

--[[ A party's own server, launched from a lobby, or one somebody rents. Roblox
     lets nobody join a private server by its JobId, so a code made here the way
     a lobby makes one would lead nowhere. ]]
local IS_PRIVATE = game.PrivateServerId ~= ""

--[[ Seconds before a move that failed is made again. Roblox's own numbers, the
     long one for when it says it is being asked too often. ]]
local RETRY_WAIT = 1
local FLOODED_WAIT = 15

--[[ Seconds a START counts as still under way. Every failure Roblox reports
     gives START back long before this; it is for one nobody reports, which
     would leave the host a button that only ever answers that the party is on
     its way. ]]
local LAUNCH_PATIENCE = 45

-- Seconds between two answers to invitations, or two LEAVEs, from one player.
local WORD_COOLDOWN = 0.2

--[[ Seconds a second NOT NOW holds for whoever asked. One can be a slip of the
     thumb, and they may be asked again at once. But the invitation comes up over
     everything the menu has open, so it must not be a way to pester somebody. ]]
local ASK_AGAIN = 20

local LobbyService = {}

local serviceTrove = Trove.new()
local random = Random.new()

--[[ Last request per player, for the cooldown. Weak-keyed so a player who leaves
     does not pin their Player instance for the life of the server. ]]
local lastRequestAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

--[[ The code that leads to this private server: the one its party came here
     with, read off the first of them to arrive (learnCode). Empty in every
     other server, and in this one again once a party has left with it. ]]
local serverCode = ""

--[[ The rows FIND SERVERS last showed each player, by JobId. A pressed row is
     looked up here, so a client can only ever ask for a server this one has
     offered it. ]]
local listed: { [Player]: { [string]: any } } = setmetatable({}, { __mode = "k" }) :: any

-- ── helpers ─────────────────────────────────────────────────────────────────

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[LobbyService] " .. message)
end

--[[ The answer, always. Every path through this file ends here — including the
     ones that fail — because a button that was pressed and produced nothing is
     indistinguishable from a button that is broken. `host` is whose party it was,
     for somebody it went without: two people can have asked them to one. ]]
local function answer(
	player: Player,
	action: string,
	ok: boolean,
	reason: string,
	code: string?,
	host: string?
)
	if not player.Parent then
		return
	end
	Remotes.Event.LobbyResult:FireClient(player, {
		action = action,
		ok = ok,
		reason = reason,
		code = code,
		host = host,
	})
end

local function lobbyMap(): any?
	if not memoryStoreService or not IS_LIVE then
		return nil
	end
	local ok, map = pcall(memoryStoreService.GetHashMap, memoryStoreService, MM.LobbyMapName)
	if not ok then
		warnOnce("hashmap", "MemoryStoreService:GetHashMap failed; private lobbies are unavailable")
		return nil
	end
	return map
end

local function normalizeMode(value: any): string
	if typeof(value) ~= "string" then
		return MODES.Classic
	end
	for _, mode in MODES do
		if mode == value then
			return mode
		end
	end
	return MODES.Classic
end

--[[ A code the player will have to read out loud. See GameModeConfig for why the
     alphabet is missing six letters. ]]
local function mintCode(): string
	local alphabet = MM.LobbyCodeAlphabet
	local out = table.create(MM.LobbyCodeLength)
	for _ = 1, MM.LobbyCodeLength do
		local at = random:NextInteger(1, #alphabet)
		table.insert(out, string.sub(alphabet, at, at))
	end
	return table.concat(out)
end

--[[
	What a player typed, made comparable.

	Upper-cased and stripped of everything that is not in the alphabet, so
	"abc-123" and "ABC123" are the same code and a pasted string with a space on
	the end still works. Bounded first: a code is six characters and anything
	longer is not a near miss, it is somebody seeing what the server will hold.
]]
local function cleanCode(value: any): string?
	if typeof(value) ~= "string" or #value > 64 then
		return nil
	end
	local upper = string.upper(value)
	local kept = {}
	for index = 1, #upper do
		local char = string.sub(upper, index, index)
		if string.find(MM.LobbyCodeAlphabet, char, 1, true) then
			table.insert(kept, char)
		end
	end
	local code = table.concat(kept)
	if #code ~= MM.LobbyCodeLength then
		return nil
	end
	return code
end

--[[ One request per player per cooldown, across all three verbs together. They
     are all network calls to a rate-limited backend and all three are one button
     press; sharing the budget stops a client cycling between them. ]]
local function admit(player: Player): boolean
	local now = os.clock()
	if lastRequestAt[player] and now - lastRequestAt[player] < MM.LobbyRequestCooldown then
		return false
	end
	lastRequestAt[player] = now
	return true
end

--[[ Yes, no and leave ask nothing of that backend, so they stay out of its
     budget: a yes must not be lost because an INVITE was pressed a second ago.
     They keep to a pace no finger beats. Without one, every yes to nothing was
     answered, as fast as a client cared to say it. ]]
local lastWordAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local function paced(player: Player): boolean
	local now = os.clock()
	if lastWordAt[player] and now - lastWordAt[player] < WORD_COOLDOWN then
		return false
	end
	lastWordAt[player] = now
	return true
end

-- ── create ──────────────────────────────────────────────────────────────────

--[[
	Writes a code, but only if nobody else has it.

	UpdateAsync rather than SetAsync: two servers minting the same six characters
	in the same second is unlikely and not impossible, and the loser of that race
	would silently take over the winner's lobby — everybody typing the code would
	land in the wrong server. Returning nil from the transform aborts the write,
	which is how "taken" is expressed without a separate read.
]]
--[[
	Points an EXISTING code somewhere else, and re-arms its clock.

	Written rather than claimed, because the whole value of this is that the code
	does not change: a host reads six characters out while the party is being
	assembled, and pressing START must not turn what they said into a lie. The
	code follows the party — first to this server, then to the reserved one.

	SetAsync rather than UpdateAsync, and the difference is the point: there is no
	condition to test. The code already belongs to this party and the only thing
	being decided is where it now leads.
]]
local function repointCode(map: any, code: string, entry: any): boolean
	local ok, err = pcall(map.SetAsync, map, code, entry, MM.LobbyTtl)
	if not ok then
		warnOnce("repoint", "MemoryStoreHashMap:SetAsync failed: " .. tostring(err))
		return false
	end
	return true
end

local function claimCode(map: any, code: string, entry: any): boolean
	local taken = false
	local ok, err = pcall(map.UpdateAsync, map, code, function(existing)
		if existing ~= nil then
			taken = true
			return nil
		end
		taken = false
		return entry
	end, MM.LobbyTtl)

	if not ok then
		warnOnce("claim", "MemoryStoreHashMap:UpdateAsync failed: " .. tostring(err))
		return false
	end
	return not taken
end

--[[ Starts a code's time over, with whatever is written under it left as it
     is, and says whether it still exists. A store that cannot be asked is no
     reason to call a code dead. ]]
local function renewCode(code: string): boolean
	local map = lobbyMap()
	if not map then
		return true
	end
	local ok, entry = pcall(map.UpdateAsync, map, code, function(existing)
		return existing
	end, MM.LobbyTtl)
	return not ok or entry ~= nil
end

-- ── the party ───────────────────────────────────────────────────────────────

--[[
	Every party open on this server, keyed by its HOST.

	Keyed by the host rather than by an id because a host is what a party is: it
	ends when they leave, there is exactly one per host, and every question worth
	asking ("is this mine", "may I start it") is a comparison against that one
	field. An id would be a second thing to keep in step for no gain.

	Weak keys on both tables, so a party whose host disconnects and a membership
	whose player disconnects both fall out without anything having to notice.
]]
type Party = {
	host: Player,
	mode: string,
	members: { Player },
	--[[ The six characters somebody reads out, minted the moment the party opens
	     and pointing at THIS server until the host presses start. Empty in Studio
	     and on any server where MemoryStore refused — a party without a code is a
	     party you can still invite people into, so it is a missing convenience
	     rather than a broken feature. Empty in a private server too, whose own
	     code it hands out instead (codeFor). ]]
	code: string,
	--[[ Offered but not answered. A set rather than a list: the only questions
	     are "is this player invited" and "stop being invited", and both are one
	     lookup. ]]
	pending: { [Player]: boolean },
	--[[ Who has said READY. A word between friends and nothing more: the host may
	     start without it. Forgotten when the mode changes, somebody leaves or a
	     round begins. ]]
	ready: { [Player]: boolean },
	--[[ When START was last pressed, on os.clock, while it is still under way:
	     the party stays in the table while the reserved server boots, and a
	     second press in that window would send everybody again. Nil once a move
	     has failed for good, which is what gives the host START back. ]]
	launchedAt: number?,
	--[[ The server START reserved, kept for every press after the first. Some of
	     the party can be there already when one of them could not be moved, and
	     a second server would split them up. ]]
	accessCode: string?,
	-- Somebody has gone ahead to it, so the rest may follow however few they are.
	goneAhead: boolean?,
	-- What the code led to before START moved it: where the party stands (codeHome).
	home: any?,
}

local parties = (setmetatable({}, { __mode = "k" }) :: any) :: { [Player]: Party }
--[[ The party a player is IN, host included, so membership is one lookup rather
     than a walk over every party's roster. Every write to a party's `members`
     writes here too; nothing else may. ]]
local partyOf = (setmetatable({}, { __mode = "k" }) :: any) :: { [Player]: Party }
--[[ Who has offered this player a place, so a response knows whose party it is
     answering without the client naming one. Cleared on accept, decline, and on
     the inviter's party ending. ]]
local invitedBy = (setmetatable({}, { __mode = "k" }) :: any) :: { [Player]: Player }

-- When somebody last said NOT NOW to which host (by UserId), and how often in a row.
type Refusal = { at: number, times: number }
local refused = (setmetatable({}, { __mode = "k" }) :: any) :: { [Player]: { [number]: Refusal } }

--[[ Everybody this file has sent somewhere and who has not left yet. The failure
     event says who and where to, not who asked, and the matchmaker moves people
     too; this is how a failure is known to be ours, and who has to hear of it.
     Written afresh for every attempt, so a retry still waiting for an older one
     can see that it has been overtaken. ]]
type Move = {
	to: string, -- a reserved server's access code, or a server's JobId
	code: string, -- the code that leads there
	party: Party?, -- nil for somebody who typed a code
	retried: boolean?,
}
local moving = (setmetatable({}, { __mode = "k" }) :: any) :: { [Player]: Move }

--[[ The code a player may hand out: their party's, or in a private server the
     one that leads there. ]]
local function codeFor(party: Party?): string
	return if party and party.code ~= "" then party.code else serverCode
end

local function partyNames(party: Party): { string }
	local names = {}
	for _, member in party.members do
		if member.Parent then
			table.insert(names, member.Name)
		end
	end
	return names
end

local function namesIn(set: { [Player]: boolean }): { string }
	local names = {}
	for who in set do
		if who.Parent then
			table.insert(names, who.Name)
		end
	end
	return names
end

--[[ Pushes the party's state to one player. Sent to people with no party too —
     an empty state is what closes the panel on somebody who just left, and a
     client that had to infer that from silence would keep a stale roster. ]]
local function pushParty(player: Player)
	if not player.Parent then
		return
	end
	local party = partyOf[player]
	local offer = invitedBy[player]
	Remotes.Event.PartyState:FireClient(player, {
		inParty = party ~= nil,
		host = if party then party.host.Name else "",
		members = if party then partyNames(party) else {},
		ready = if party then namesIn(party.ready) else {},
		invited = if party then namesIn(party.pending) else {},
		mode = if party then party.mode else "",
		--[[ Sent to members, and to nobody else. A party code is a password: the
		     people in the party may hand it out, and somebody who has merely been
		     invited has not accepted yet. In a private server it goes to everybody:
		     that code is how they came in. ]]
		code = codeFor(party),
		--[[ Nil unless there is an offer waiting AND the party behind it still
		     exists. A host who left between the invite and this redraw would
		     otherwise leave a prompt on screen for a party nobody can join. ]]
		invitedBy = if offer and offer.Parent and parties[offer] then offer.Name else nil,
	})
end

local function pushToParty(party: Party)
	for _, member in party.members do
		pushParty(member)
	end
	for invitee in party.pending do
		pushParty(invitee)
	end
end

local function pushToServer()
	for _, player in Players:GetPlayers() do
		pushParty(player)
	end
end

--[[
	This private server's code, from an arrival who brought it.

	A party's launch and a code typed into JOIN both send the code along with the
	player, and the first good one is kept: it is the only thing that lets
	somebody back in whose game closed, or a friend in who is late, and nobody in
	here could read it. It is the client's to forge, so it is held to the shape of
	a code; the worst a made-up one can do is not work.

	Renewed for as long as the server lives, because an evening in here can be
	longer than LobbyTtl, and no longer shown once it turns out to be gone.
]]
local function learnCode(player: Player)
	local ok, joinData = pcall(player.GetJoinData, player)
	local data = if ok and typeof(joinData) == "table" then joinData.TeleportData else nil
	local code = if typeof(data) == "table" then cleanCode(data.lobbyCode) else nil
	if not code then
		return
	end
	serverCode = code
	pushToServer()
	serviceTrove:add(task.spawn(function()
		while serverCode == code do
			if not renewCode(code) and serverCode == code then
				serverCode = ""
				pushToServer()
				return
			end
			task.wait(MM.LobbyTtl / 2)
		end
	end))
end

--[[ Takes a player out of whatever party they are in, and closes the party
     entirely if they were hosting it.

     A host leaving DISBANDS rather than promoting somebody. Promotion sounds
     kinder and is not: the party exists because one person is assembling it, and
     handing it to whoever happens to be next in a table gives a stranger the
     button that spends everybody's next twenty minutes. Everyone is told, and
     anybody can open a new one. ]]
local function removeFromParty(player: Player)
	local party = partyOf[player]
	if not party then
		return
	end

	if party.host == player then
		parties[player] = nil
		for _, member in party.members do
			partyOf[member] = nil
		end
		for invitee in party.pending do
			invitedBy[invitee] = nil
		end
		--[[ After the state is torn down, not before: pushParty reads these
		     tables, and telling somebody about a party mid-disband would send
		     them a roster that is half gone. ]]
		for _, member in party.members do
			pushParty(member)
		end
		for invitee in party.pending do
			pushParty(invitee)
		end
		return
	end

	local index = table.find(party.members, player)
	if index then
		table.remove(party.members, index)
	end
	partyOf[player] = nil
	table.clear(party.ready)
	pushParty(player)
	pushToParty(party)
end

--[[ An offer this player was sitting on, dropped: joining or opening a party is
     an answer to it. ]]
local function dropOffer(player: Player)
	local offer = invitedBy[player]
	invitedBy[player] = nil
	local theirs = if offer then parties[offer] else nil
	if theirs then
		theirs.pending[player] = nil
		pushToParty(theirs)
	end
end

--[[ One more in a party there is known to be room in, for somebody who is in
     none. The lobby may be counting down to the host's pick already; that is
     theirs too then (onPartyJoined). ]]
local function seat(party: Party, player: Player)
	table.insert(party.members, player)
	partyOf[player] = party
	pushToParty(party)
	local matchmaking = Registry.find("MatchmakingService")
	if matchmaking and typeof(matchmaking.onPartyJoined) == "function" then
		pcall(matchmaking.onPartyJoined, matchmaking, player, party.host)
	end
end

-- A new party with nobody but its host in it, for somebody who is in none. Does not yield.
local function openParty(player: Player, mode: string): Party
	local party: Party = {
		host = player,
		mode = mode,
		members = { player },
		pending = {},
		ready = {},
		code = "",
	}
	parties[player] = party
	partyOf[player] = party
	return party
end

-- A host's choice of mode. Whoever said READY said it to the old one.
local function setPartyMode(party: Party, mode: string)
	if party.mode ~= mode then
		party.mode = mode
		table.clear(party.ready)
	end
	pushToParty(party)
end

--[[ The last code each player's own party had here, for their next party to have as well.
     A code is written down for two hours and nothing took one back, so somebody who opened and
     left a party every two seconds, by a script, could fill the memory all servers of the game
     share. A code that START has moved to a reserved server is no longer theirs to give out
     again (launchParty). Weak-keyed: gone with the player. ]]
local lastCode: { [Player]: string } = setmetatable({}, { __mode = "k" }) :: any

--[[
		The code, minted now and pointing HERE.

		This is the half the first version was missing: a party you can only be
		invited into is a party your friend in another server cannot reach at all.
		The entry carries this server's JobId rather than a reserved server's
		access code, so joining it brings somebody to where the party is standing
		— and the host can then invite them like anybody else in the room.

		When START is pressed the SAME code is repointed at the reserved server,
		so six characters read out during the gathering keep working after it. See
		repointCode.

		Best effort by design. No MemoryStore, no code, and the party carries on
		without one — everything that matters about it is same-server.

		None is made in a private server. Nobody can be brought here by a JobId,
		and the code that does lead here is already known: codeFor hands that
		one out.

		Yields. A START in the meantime makes a code of its own (launchParty), and
		that is the one that counts.
]]
local function mintFor(party: Party)
	local map = if IS_LIVE and not IS_PRIVATE then lobbyMap() else nil
	if not map then
		return
	end
	local entry = {
		jobId = game.JobId,
		placeId = game.PlaceId,
		mode = party.mode,
		host = party.host.UserId,
		createdAt = os.time(),
	}
	local mine = lastCode[party.host]
	if mine and repointCode(map, mine, entry) then
		if party.code == "" then
			party.code = mine
		end
		return
	end
	for _ = 1, MM.LobbyCodeAttempts do
		local candidate = mintCode()
		if claimCode(map, candidate, entry) then
			lastCode[party.host] = candidate
			if party.code == "" then
				party.code = candidate
			end
			return
		end
	end
end

--[[
	Opens a party on THIS server, with the caller hosting it.

	Nothing is reserved, nothing is minted and nobody moves — see THE PARTY in
	the header. All of that happens in launchParty, once the host has the people
	they wanted.

	Works in Studio, and that is a real gain rather than an accident: the old
	CREATE could not do anything at all without TeleportService, so the whole
	feature was untestable without publishing. A party is in-memory state on one
	server, so it can be built and torn down anywhere; only pressing start needs
	the platform.
]]
function LobbyService:createLobby(player: Player, mode: string): boolean
	local wanted = normalizeMode(mode)

	--[[ Already in one. Re-pressed rather than a second party: a host who presses
	     CREATE twice means "show me my party", and silently making a new one
	     would strand everybody who had already accepted into the first. ]]
	local existing = partyOf[player]
	if existing then
		if existing.host == player then
			setPartyMode(existing, wanted)
			answer(player, "Create", true, "ok")
			return true
		end
		answer(player, "Create", false, "inparty")
		return false
	end

	local party = openParty(player, wanted)
	--[[ They can be asked again while nobody has come to this party, and saying
	     yes then closes it (respondToParty). ]]
	dropOffer(player)
	mintFor(party)

	answer(player, "Create", true, "ok")
	pushToParty(party)
	return true
end

--[[ When this player has invited that one lately, by UserId, however each of those ended. Whoever says yes is in
     the party and cannot be asked, so this only ever fills up for somebody who does not come. ]]
local asks: { [Player]: { [number]: { number } } } = setmetatable({}, { __mode = "k" }) :: any
local function mayInvite(player: Player, target: Player): boolean
	local rule = GateRules.Invites
	if rule.Times <= 0 then
		return true
	end
	local now = os.clock()
	local mine = asks[player] or {}
	asks[player] = mine
	local times = mine[target.UserId] or {}
	mine[target.UserId] = times
	while times[1] and now - times[1] > rule.Within do
		table.remove(times, 1)
	end
	if #times >= rule.Times then
		return false
	end
	table.insert(times, now)
	return true
end

--[[
	Offers somebody in this server a place.

	The invitee is named by UserId and found in this server's player list, which
	is the premise of the whole feature: they are standing in the same lobby. A
	UserId that is not here is not an error worth a message — it is a stale click
	on a list that has since changed.

	Somebody with no party gets one with the invitation, in `mode`. And two
	friends who each press INVITE on the other have both said yes: the second
	press is the answer to the first.
]]
function LobbyService:inviteToParty(player: Player, userId: any, mode: any): boolean
	local party = partyOf[player]
	if party and party.host ~= player then
		answer(player, "Invite", false, "nothost")
		return false
	end
	if party and #party.members >= GameConfig.MaxSurvivors then
		answer(player, "Invite", false, "full")
		return false
	end

	-- A number and nothing else: a client can put a table here, and NaN.
	local id = if typeof(userId) == "number" then userId else nil
	if not id then
		return false
	end
	local target: Player? = nil
	for _, other in Players:GetPlayers() do
		if other.UserId == id then
			target = other
			break
		end
	end
	if not target or target == player then
		return false
	end
	if invitedBy[player] == target and (not party or #party.members == 1) then
		return self:respondToParty(player, true)
	end
	--[[ Somebody already in a party — including this one — is not invitable. The
	     alternative is an invite that would have to steal them out of a roster
	     somebody else is counting on. A party with only its host in it is
	     nobody's roster: two friends who had each opened one could not get
	     together at all, because neither could be invited or close their own. ]]
	local theirs = partyOf[target]
	if theirs and (theirs == party or #theirs.members > 1) then
		answer(player, "Invite", false, "busy")
		return false
	end
	if invitedBy[target] then
		answer(player, "Invite", false, "pending")
		return false
	end
	local said = refused[target] and refused[target][player.UserId]
	if said and said.times > 1 and os.clock() - said.at < ASK_AGAIN then
		answer(player, "Invite", false, "notnow")
		return false
	end

	--[[ And one that is taken back before they could say no was no no: a party opened, closed and opened again
	     put the same card in front of the same person every two seconds. ]]
	if not mayInvite(player, target) then
		answer(player, "Invite", false, "often")
		return false
	end

	local opened = party == nil
	local into = party or openParty(player, normalizeMode(mode))
	if opened then
		dropOffer(player)
	end
	into.pending[target] = true
	invitedBy[target] = player
	answer(player, "Invite", true, "ok")
	-- The one invited is among them, being pending now.
	pushToParty(into)
	if opened then
		-- After the invitation, which must not wait for a store to answer.
		mintFor(into)
		if parties[player] == into and into.code ~= "" then
			pushToParty(into)
		end
	end
	return true
end

--[[ Yes or no to whatever offer is outstanding. The party is looked up from
     `invitedBy` rather than named by the client, so a response can only ever
     answer the invitation this server actually sent. ]]
function LobbyService:respondToParty(player: Player, accept: boolean): boolean
	local host = invitedBy[player]
	invitedBy[player] = nil
	if not host then
		pushParty(player)
		return false
	end

	local party = parties[host]
	if not party then
		--[[ The host left, or launched without them. Nothing to join and nothing
		     to apologise for; the prompt just goes. ]]
		pushParty(player)
		return false
	end
	party.pending[player] = nil
	if not accept then
		local said = refused[player] or {}
		refused[player] = said
		local last = said[host.UserId]
		local again = last ~= nil and os.clock() - last.at < ASK_AGAIN
		said[host.UserId] = { at = os.clock(), times = if again then last.times + 1 else 1 }
	end

	-- Saying yes closes a party of their own that nobody has come to yet.
	local own = parties[player]
	if accept and own and #own.members == 1 and #party.members < GameConfig.MaxSurvivors then
		removeFromParty(player)
	end

	if not accept or partyOf[player] or #party.members >= GameConfig.MaxSurvivors then
		if accept and #party.members >= GameConfig.MaxSurvivors then
			-- The place went to somebody quicker.
			answer(player, "Respond", false, "full")
		end
		pushParty(player)
		pushToParty(party)
		return false
	end

	seat(party, player)
	return true
end

--[[ In by the party's own code, for somebody standing in the same server: typed,
     or brought along by the invitation Roblox carried (onArrival). The code is
     what lets anybody in, so there is nobody left to ask. ]]
local function joinHere(player: Player, party: Party): boolean
	local own = partyOf[player]
	if own == party then
		answer(player, "Join", false, "alreadyhere")
		return false
	end
	if own and #own.members > 1 then
		answer(player, "Join", false, "inparty")
		return false
	end
	if #party.members >= GameConfig.MaxSurvivors then
		answer(player, "Join", false, "full")
		return false
	end
	if own then
		removeFromParty(player)
	end
	-- This party's own offer among them.
	dropOffer(player)
	seat(party, player)
	answer(player, "JoinHere", true, "ok")
	return true
end

--[[ The party a code belongs to, while it is standing in this server. Not once
     START is under way: the code leads after them then. ]]
local function partyHere(code: string): Party?
	for _, party in parties do
		if party.code == code and not party.launchedAt and party.host.Parent then
			return party
		end
	end
	return nil
end

--[[ One member out, by the host's word. Their own place is not one: a host who
     wants out leaves, and the party closes with them. ]]
function LobbyService:removeMember(player: Player, userId: any): boolean
	local party = parties[player]
	if not party or typeof(userId) ~= "number" then
		return false
	end
	for _, member in party.members do
		if member ~= player and member.UserId == userId then
			removeFromParty(member)
			answer(member, "Removed", false, "removed", nil, player.DisplayName)
			return true
		end
	end
	return false
end

function LobbyService:setReady(player: Player, ready: boolean): boolean
	local party = partyOf[player]
	if not party or (party.ready[player] == true) == ready then
		return false
	end
	party.ready[player] = if ready then true else nil
	pushToParty(party)
	-- READY from somebody who had left a match: they are back, and in on a pick that stands.
	local matchmaking = Registry.find("MatchmakingService")
	if ready and player ~= party.host and matchmaking then
		matchmaking:onPartyJoined(player, party.host)
	end
	return true
end

--[[ MatchmakingService's word that this player has picked a mode here. A host's
     pick is the party's: what START would launch, and what everybody in it goes
     along to. Hands back the others, for it to decide who can. ]]
function LobbyService:hostPicked(player: Player, mode: string): { Player }
	local party = parties[player]
	if not party then
		return {}
	end
	if party.mode ~= mode then
		setPartyMode(party, mode)
	end
	local others = {}
	for _, member in party.members do
		if member ~= player and member.Parent then
			table.insert(others, member)
		end
	end
	return others
end

function LobbyService:hostOf(player: Player): Player?
	local party = partyOf[player]
	return if party then party.host else nil
end

-- A round has begun: what READY was said for is here.
function LobbyService:onRoundBegan()
	for _, party in parties do
		if next(party.ready) ~= nil then
			table.clear(party.ready)
			pushToParty(party)
		end
	end
end

function LobbyService:leaveParty(player: Player): boolean
	--[[ Declining a pending offer is leaving, from the player's side: one button
	     that means "I am not part of this", whichever half of it they are in. ]]
	if invitedBy[player] and not partyOf[player] then
		return self:respondToParty(player, false)
	end
	removeFromParty(player)
	return true
end

--[[ Whether somebody else is in a party with this player. MatchmakingService asks
     before it sends one player to another server for a mode. ]]
function LobbyService:hasCompany(player: Player): boolean
	local party = partyOf[player]
	return party ~= nil and #party.members > 1
end

--[[ Whether START has been pressed for a party here and it has not left yet. MatchmakingService does not hurry a round
     along under people who are on their way out of this server. ]]
function LobbyService:isSending(): boolean
	for _, party in parties do
		if party.launchedAt and os.clock() - party.launchedAt < LAUNCH_PATIENCE then
			return true
		end
	end
	return next(moving) ~= nil
end

-- ── moving people ───────────────────────────────────────────────────────────

--[[
	Sends players to one server together, and once more after a moment if Roblox
	refuses the request outright. Says whether it was taken in the end.

	Everybody still here, gathered before each call rather than during it: a
	player who left in the meantime must not be handed to TeleportAsync, which
	throws on a Player that has gone.

	They are written down before the call rather than after it, because a move
	can fail while the call is still out. What was written for a refused call is
	taken back, so nobody hears about that failure twice.
]]
local function sendGroup(players: { Player }, move: Move, send: ({ Player }) -> (boolean, any)): boolean
	for attempt = 1, 2 do
		local going: { Player } = {}
		for _, player in players do
			if player.Parent then
				table.insert(going, player)
				moving[player] = table.clone(move)
			end
		end
		if #going == 0 then
			return false
		end

		local sent, err = send(going)
		if sent then
			return true
		end
		for _, player in going do
			moving[player] = nil
		end
		warnOnce("teleport", "TeleportAsync refused a move: " .. tostring(err))
		if attempt == 1 then
			task.wait(RETRY_WAIT)
		end
	end
	return false
end

--[[
	Nobody got away, so the party's code leads here again.

	START points it at the new server before anybody moves. With the move given
	up it went on leading there, and the next friend to type it sat in an empty
	server while the party was still standing in this one. Not while any of them
	is still on the way, and never once somebody has got there.
]]
local function codeHome(party: Party)
	local home = party.home
	if home == nil or party.goneAhead then
		return
	end
	for _, member in party.members do
		if moving[member] then
			return
		end
	end
	local map = lobbyMap()
	if not map or not repointCode(map, party.code, home) then
		return
	end
	party.home = nil
	if IS_PRIVATE then
		serverCode = party.code
		pushToServer()
	end
end

--[[
	A move Roblox had taken has failed (TeleportService.TeleportInitFailed).

	Once more first, for the one player it failed for and to the same server:
	most of these are a moment's trouble. After that somebody has to be told.
	With the host still here that is the host, who gets START back and can take
	the ones left with them. With the host gone the party has gone too, and the
	one left behind gets the code that leads after them.
]]
local function onMoveFailed(player: Player, result: any, message: any, placeId: number, options: any)
	local move = moving[player]
	if not move or typeof(options) ~= "Instance" then
		return
	end
	-- One of the matchmaker's, which answers for its own.
	if options.ReservedServerAccessCode ~= move.to and options.ServerInstanceId ~= move.to then
		return
	end

	if not move.retried then
		move.retried = true
		task.wait(if result == Enum.TeleportResult.Flooded then FLOODED_WAIT else RETRY_WAIT)
		-- Gone after all, or sent again by another START in the meantime.
		if moving[player] ~= move then
			return
		end
		local sent = Teleport.again(placeId, player, options)
		if sent or moving[player] ~= move then
			return
		end
	end

	moving[player] = nil
	warnOnce("movefailed", "a move failed after Roblox had taken it: " .. tostring(message))
	local party = move.party
	if not party then
		answer(player, "Join", false, "teleport")
		return
	end
	party.launchedAt = nil
	if parties[party.host] == party then
		answer(party.host, "Launch", false, "notmoved")
	else
		answer(player, "Launch", false, "leftbehind", move.code, party.host.DisplayName)
	end
	codeHome(party)
end

--[[
	The one moment anything leaves this server.

	Reserves a server, mints a code for it and teleports the WHOLE ROSTER in one
	call. One call matters: TeleportAsync takes a list, and Roblox
	keeps a group sent together together — teleporting four people one at a time
	is four chances to land in a different place than the person beside you.

	The code is still minted and still handed to the host, because somebody in
	another server has no other way to reach this one. It is no longer the
	mechanism, it is the fallback.

	Pressed again after a move failed, it sends whoever is still here to the
	same server as before.
]]
function LobbyService:launchParty(player: Player): boolean
	local party = parties[player]
	if not party or party.host ~= player then
		answer(player, "Launch", false, "nothost")
		return false
	end

	--[[ Too few for the mode they have picked; only Versus asks for more than one.
	     Let go, they would land in a server of their own that starts them on
	     Classic instead, with nobody else in it to make up the number. ]]
	local needs = (GameModeConfig :: any)[party.mode].MinPlayersToStart
	if not party.goneAhead and #party.members < needs then
		answer(player, "Launch", false, "toofew")
		return false
	end

	if not IS_LIVE then
		--[[ Studio. The party itself worked and can be inspected; only the
		     platform half is missing, and saying which is the difference between
		     a developer debugging their code and debugging their environment. ]]
		answer(player, "Launch", false, "studio")
		return false
	end

	if party.launchedAt and os.clock() - party.launchedAt < LAUNCH_PATIENCE then
		answer(player, "Launch", false, "launching")
		return false
	end

	local map = lobbyMap()
	if not map then
		answer(player, "Launch", false, "unavailable")
		return false
	end

	party.launchedAt = os.clock()
	-- From here on the code leads to where the party goes, and the next one opened here needs its own.
	lastCode[player] = nil
	local accessCode = party.accessCode
	if not accessCode then
		local ok, reserved = pcall(TeleportService.ReserveServer, TeleportService, game.PlaceId)
		if not ok or typeof(reserved) ~= "string" then
			warnOnce("reserve", "TeleportService:ReserveServer failed: " .. tostring(reserved))
			party.launchedAt = nil
			answer(player, "Launch", false, "unavailable")
			return false
		end
		accessCode = reserved
		party.accessCode = reserved
	end

	local entry = {
		accessCode = accessCode,
		placeId = game.PlaceId,
		mode = party.mode,
		host = player.UserId,
		createdAt = os.time(),
	}

	--[[
		THE PARTY'S OWN CODE, MOVED — not a new one.

		The host has had six characters on screen since they opened the party and
		may well have read them out. Minting a second code here would leave the
		first one pointing at a server the party is about to leave, so anybody who
		wrote it down would arrive in an empty lobby and be told nothing is wrong.

		A party with no code — Studio, or a MemoryStore that refused when it
		opened — mints one now instead, because this is the moment it stops being
		a convenience: the reserved server has no other way in.
	]]
	local code = codeFor(party)
	if code ~= "" then
		-- Where it leads now, to put it back there if nobody gets away (codeHome).
		if party.home == nil then
			local known, home = pcall(map.GetAsync, map, code)
			party.home = if known then home else nil
		end
		if not repointCode(map, code, entry) then
			party.launchedAt = nil
			answer(player, "Launch", false, "unavailable")
			return false
		end
		--[[ Out of a private server the code goes with the party, and whoever
		     stays must not go on reading it out as the way in here. ]]
		party.code = code
		if code == serverCode then
			serverCode = ""
			pushToServer()
		end
	else
		for _ = 1, MM.LobbyCodeAttempts do
			local candidate = mintCode()
			if claimCode(map, candidate, entry) then
				code = candidate
				-- Kept, so a retried launch repoints this code instead of
				-- minting another and stranding this one on a dead server.
				party.code = candidate
				break
			end
		end
		if code == "" then
			party.launchedAt = nil
			answer(player, "Launch", false, "unavailable")
			return false
		end
	end

	--[[ Told BEFORE the teleport, for the reason it always was: the call does
	     not return on success, so anything said afterwards is said to nobody. ]]
	answer(player, "Launch", true, "ok", code)

	local data = { lobbyCode = code, lobbyMode = party.mode }
	local move: Move = { to = accessCode, code = code, party = party }
	local sent = sendGroup(party.members, move, function(going)
		return Teleport.toReserved(game.PlaceId, accessCode, going, data)
	end)
	if not sent then
		party.launchedAt = nil
		answer(player, "Launch", false, "notmoved")
		codeHome(party)
		return false
	end
	return true
end

-- ── join ────────────────────────────────────────────────────────────────────

function LobbyService:joinLobby(player: Player, rawCode: string): boolean
	local code = cleanCode(rawCode)
	if not code then
		--[[ Refused before any network call. A malformed code cannot match
		     anything, and spending a MemoryStore read to find that out is a read
		     an exploiter can spend for us. ]]
		answer(player, "Join", false, "badcode")
		return false
	end

	--[[ This private server's own code, which its PARTY page shows. Followed, it
	     would take the player out of the round to bring them back here. ]]
	if code == serverCode then
		answer(player, "Join", false, "inside")
		return false
	end

	local here = partyHere(code)
	if here then
		return joinHere(player, here)
	end

	if not IS_LIVE then
		answer(player, "Join", false, "studio")
		return false
	end

	local map = lobbyMap()
	if not map then
		answer(player, "Join", false, "unavailable")
		return false
	end

	local ok, entry = pcall(map.GetAsync, map, code)
	if not ok then
		warnOnce("getlobby", "MemoryStoreHashMap:GetAsync failed: " .. tostring(entry))
		answer(player, "Join", false, "unavailable")
		return false
	end
	--[[
		TWO SHAPES BEHIND ONE CODE, and which one it is says where the party is.

		  accessCode   a reserved server. The party has launched, or the code was
		               minted by the old create-and-leave flow.
		  jobId        this-place, that-instance. The party is still being
		               assembled in an ordinary server and the code brings you to
		               where they are standing, so the host can invite you.

		A code moves from the second to the first when the host presses START —
		see repointCode. The same six characters keep working across that, which
		is the entire reason they are handed out before the party goes anywhere.
	]]
	local hasAccess = typeof(entry) == "table" and typeof(entry.accessCode) == "string"
	local hasJob = typeof(entry) == "table" and typeof(entry.jobId) == "string" and entry.jobId ~= ""
	if not hasAccess and not hasJob then
		--[[ Expired or never existed, and the player cannot tell the difference —
		     which is correct. Saying "that lobby has expired" for a code nobody
		     ever minted would confirm the format to somebody guessing. ]]
		answer(player, "Join", false, "notfound")
		return false
	end

	--[[ Already here. A code for the server you are standing in is not an error
	     and teleporting to your own instance is a loading screen for nothing —
	     it is somebody who was invited, joined, and pressed it again. ]]
	if hasJob and not hasAccess and entry.jobId == game.JobId then
		answer(player, "Join", false, "alreadyhere")
		return false
	end

	answer(player, "Join", true, "ok")

	local placeId = entry.placeId or game.PlaceId
	local move: Move = { to = if hasAccess then entry.accessCode else entry.jobId, code = code }
	local sent = sendGroup({ player }, move, function(going)
		if hasAccess then
			return Teleport.toReserved(
				placeId,
				entry.accessCode,
				going,
				{ lobbyCode = code, lobbyMode = entry.mode }
			)
		end
		--[[ A specific running instance of this place. The party is in it and has
		     not gone anywhere yet, so this is a join rather than a reservation. ]]
		return Teleport.toInstance(placeId, entry.jobId, going, { lobbyCode = code })
	end)
	if not sent then
		answer(player, "Join", false, "teleport")
		return false
	end
	return true
end

--[[
	Somebody who came by Roblox's own invitation, with a party's code in it
	(UI/PartyPage puts it there). Into that party if it is standing here, else
	wherever the code leads, as if they had typed it.

	Or somebody who typed it on another server and was brought here by it
	(joinLobby sends it along), who has no need to be invited as well.

	It is the client's to forge, like anything it brings, and is cleaned like a
	typed code. With none of it, or in Studio, nothing is said. And only on the
	way in from outside: somebody a teleport has already moved is where the code
	sent them, and following it again would move them for ever.
]]
local function onArrival(player: Player)
	local ok, joinData = pcall(player.GetJoinData, player)
	if not ok or typeof(joinData) ~= "table" then
		return
	end
	local sent = joinData.TeleportData
	local code = cleanCode(joinData.LaunchData)
		or (if typeof(sent) == "table" then cleanCode(sent.lobbyCode) else nil)
	if not code then
		return
	end
	local here = partyHere(code)
	if here then
		joinHere(player, here)
	elseif IS_LIVE and joinData.SourcePlaceId == nil and sent == nil then
		LobbyService:joinLobby(player, code)
	end
end

-- ── find ────────────────────────────────────────────────────────────────────

--[[
	The public browser, as a list.

	MatchmakingService already keeps this — it advertises every joinable server
	into a MemoryStore sorted map and reads it back to decide where to send
	somebody. The only thing this adds is showing the player the same rows and
	letting them pick, which is a different promise: the sort answers "where is
	the best round", and a list answers "where are my friends".

	Nothing is filtered out that MatchmakingService would have taken. A row the
	player can see is a row they can join.
]]
function LobbyService:listServers(player: Player, mode: string)
	local wanted = normalizeMode(mode)
	local rows = {}

	local matchmaking = Registry.find("MatchmakingService")
	if matchmaking and typeof(matchmaking.browseServers) == "function" then
		local ok, found = pcall(matchmaking.browseServers, matchmaking, wanted)
		if ok and typeof(found) == "table" then
			rows = found
		end
	end

	if not player.Parent then
		return
	end
	local shown = {}
	for _, row in rows do
		shown[row.jobId] = row
	end
	listed[player] = shown
	Remotes.Event.ServerListUpdated:FireClient(player, { mode = wanted, servers = rows })
end

--[[ The row this player was last shown for a server, nil if they were not shown
     one. MatchmakingService asks as a row is pressed: it owns the move, this
     file owns what was on the player's screen. ]]
function LobbyService:listedServer(player: Player, jobId: any): any?
	local rows = listed[player]
	return if rows and typeof(jobId) == "string" then rows[jobId] else nil
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function LobbyService:init() end

function LobbyService:start()
	--[[ A party is same-server state, so it dies with the server and with the
	     player. The weak tables would drop these on their own eventually; doing
	     it on the signal means the ROSTER everyone else is looking at updates the
	     moment somebody leaves rather than whenever Luau next collects. ]]
	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		local offer = invitedBy[player]
		invitedBy[player] = nil
		if offer then
			local theirs = parties[offer]
			if theirs then
				theirs.pending[player] = nil
				pushToParty(theirs)
			end
		end
		removeFromParty(player)

		--[[ A host who has gone on START takes the party with them. Whoever of
		     it is still here and not on the way has nobody left to press START
		     for them: their move had failed already, or they accepted a moment
		     too late to be sent. They are handed the way after the others. ]]
		local move = moving[player]
		moving[player] = nil
		local party = move and move.party
		if not party then
			return
		end
		party.goneAhead = true
		if party.host == player then
			for _, member in party.members do
				if member ~= player and not moving[member] then
					answer(member, "Launch", false, "leftbehind", move.code, player.DisplayName)
				end
			end
			--[[ And whoever had not answered the invitation yet. It used to go with
			     the host, without a word, and they had been asked to come. ]]
			for invitee in party.pending do
				answer(invitee, "Launch", false, "leftbehind", move.code, player.DisplayName)
			end
		end
	end)

	serviceTrove:connect(TeleportService.TeleportInitFailed, onMoveFailed)

	if IS_PRIVATE then
		--[[ A client that is still loading is handed this when its PLAY panel
		     starts listening. ]]
		serviceTrove:connect(Players.PlayerAdded, function(player: Player)
			if serverCode == "" then
				learnCode(player)
			else
				pushParty(player)
			end
		end)
		for _, player in Players:GetPlayers() do
			if serverCode == "" then
				learnCode(player)
			end
		end
	end

	serviceTrove:connect(Players.PlayerAdded, onArrival)
	for _, player in Players:GetPlayers() do
		task.spawn(onArrival, player)
	end

	serviceTrove:connect(
		Remotes.Event.PartyInvite.OnServerEvent,
		function(player: Player, userId: any, mode: any)
			if admit(player) then
				LobbyService:inviteToParty(player, userId, mode)
			end
		end
	)

	serviceTrove:connect(Remotes.Event.PartyRemove.OnServerEvent, function(player: Player, userId: any)
		if paced(player) then
			LobbyService:removeMember(player, userId)
		end
	end)

	serviceTrove:connect(Remotes.Event.PartyReady.OnServerEvent, function(player: Player, ready: any)
		if paced(player) then
			LobbyService:setReady(player, ready == true)
		end
	end)

	serviceTrove:connect(Remotes.Event.PartyRespond.OnServerEvent, function(player: Player, accept: any)
		if paced(player) then
			LobbyService:respondToParty(player, accept == true)
		end
	end)

	serviceTrove:connect(Remotes.Event.PartyLeave.OnServerEvent, function(player: Player)
		if paced(player) then
			LobbyService:leaveParty(player)
		end
	end)

	serviceTrove:connect(Remotes.Event.PartyLaunch.OnServerEvent, function(player: Player)
		if admit(player) then
			LobbyService:launchParty(player)
		end
	end)

	serviceTrove:connect(Remotes.Event.CreateLobby.OnServerEvent, function(player: Player, mode: any)
		if not admit(player) then
			return
		end
		LobbyService:createLobby(player, mode)
	end)

	serviceTrove:connect(Remotes.Event.JoinLobby.OnServerEvent, function(player: Player, code: any)
		if not admit(player) then
			return
		end
		LobbyService:joinLobby(player, code)
	end)

	serviceTrove:connect(Remotes.Event.RequestServerList.OnServerEvent, function(player: Player, mode: any)
		if not admit(player) then
			return
		end
		LobbyService:listServers(player, mode)
	end)

	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		lastRequestAt[player] = nil
	end)
end

function LobbyService:destroy()
	serviceTrove:destroy()
end

Registry.register("LobbyService", LobbyService)

return LobbyService
