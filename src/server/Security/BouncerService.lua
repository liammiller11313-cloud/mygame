--!nonstrict
--[[
	BouncerService — REMOVE and BAN, for the owners of the game and for nobody else (Config/BouncerConfig).

	── WHO MAY ─────────────────────────────────────────────────────────────────
	GameConfig.isOwner, asked here, of the Player that Roblox says sent it. Everybody else is met with silence, on this
	remote and in every attribute: nobody can find out that there is something to find out. The buttons are only drawn
	on an owner's screen, and that protects nothing. No owner can be removed or banned, whoever asks, themselves
	included.

	── REMOVE ──────────────────────────────────────────────────────────────────
	Player:Kick, and for the game that is the same as somebody who closes it: PlayerRemoving runs, and every service
	does what it always does. Their UserId is kept in memory, and who comes back to this server is sent away at the
	door. Not longer than the server runs, and in no store: another server is open to them.

	── BAN ─────────────────────────────────────────────────────────────────────
	Players:BanAsync, which is Roblox's own and holds in every server of the game. It throws when it cannot: while
	Players.BanningEnabled is off, in Studio, when Roblox is busy. Then the person is removed from this server all the
	same, and the owner reads why. A script can neither read nor switch on BanningEnabled, so nothing here asks for it.
	Roblox puts whoever is banned out by itself, with its own window; it gets a few seconds for that before we do.

	── WHO IS SHOWN CAN BE ACTED ON ────────────────────────────────────────────
	An act names a UserId, never a place in a list, and only one that this server has: somebody who is here, who has
	left in the last half hour, who is on the list of bans, or whose name was typed. So a press can come late, or for
	somebody who has just gone, and still means the person it was meant for.

	── THE LIST OF BANS ────────────────────────────────────────────────────────
	Roblox keeps the bans, and Creator Hub shows them. No script can read all of them, so each is written down here too:
	UserId, when, until when, and nothing else, in one key of a store of its own. A write that fails is tried again; if
	it is lost for good the ban still stands, and LET BACK IN works for a name that is typed. Bans that are over are
	thrown out whenever it is written. The names are asked of Roblox when the page opens.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserService = game:GetService("UserService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BouncerConfig = require(Shared.Config.BouncerConfig)
local GameConfig = require(Shared.Config.GameConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local Watchbook = require(script.Parent.Watchbook)

-- What an owner is told. The client shows it as it is.
local SAYS = table.freeze({
	Removed = "%s IS OUT OF THIS SERVER.",
	RemovedGone = "%s CANNOT COME BACK TO THIS SERVER.",
	Banned = "%s IS BANNED %s.",
	Back = "%s MAY COME BACK.",
	Studio = "NOBODY CAN BE BANNED FROM STUDIO, ONLY IN THE PUBLISHED GAME. THEY ARE OUT OF THIS SERVER.",
	StudioBack = "THEY MAY COME BACK TO THIS SERVER. BANS CAN ONLY BE LIFTED IN THE PUBLISHED GAME.",
	Off = "ROBLOX TOOK NO BAN. IN STUDIO, CLICK PLAYERS, TICK BANNINGENABLED, AND PUBLISH. THEY ARE OUT OF THIS SERVER.",
	Busy = "ROBLOX IS BUSY AND TOOK NO BAN. TRY AGAIN IN A MINUTE. THEY ARE OUT OF THIS SERVER.",
	Refused = "ROBLOX TOOK NO BAN. TRY AGAIN, AND LOOK WHETHER PLAYERS > BANNINGENABLED IS ON IN STUDIO. "
		.. "THEY ARE OUT OF THIS SERVER.",
	BackRefused = "ROBLOX DID NOT LIFT THE BAN. TRY AGAIN IN A MINUTE.",
	BackOff = "ROBLOX DID NOT LIFT THE BAN. PLAYERS > BANNINGENABLED HAS TO BE ON IN STUDIO.",
	NoName = "A ROBLOX NAME HAS 3 TO 20 LETTERS, NUMBERS OR _.",
	Nobody = "NOBODY ON ROBLOX HAS THAT NAME. IT IS THE ONE WITH THE @.",
	NoAnswer = "ROBLOX DID NOT ANSWER. TRY AGAIN IN A MOMENT.",
	You = "THAT IS YOU.",
	Owner = "THAT IS AN OWNER OF THIS GAME.",
	Gone = "THIS SERVER DOES NOT KNOW THEM ANY MORE. TYPE THEIR NAME ON THE PAGE.",
})

-- Messages of one owner that are looked at in ACTS_IN seconds. A person sends two or three.
local ACTS = 15
local ACTS_IN = 10
-- Roblox puts a banned player out by itself. After this long, in seconds, we do.
local ROBLOX_KICKS = 4
-- After this long, in seconds, Roblox lets nobody in any more whose ban still stands.
local ROBLOX_KNOWS = 60
-- The notes about those who are here go to an owner who looks at them at most this often.
local NOTES_EVERY = 1.5
-- What was read of the bans is good for this long. Other servers write into it as well.
local LIST_LASTS = 20
local KEY = "bans"
local WRITE_AGAIN = 30
local CLOSE_WAIT = 12
-- How many ids Roblox names in one request.
local NAMES_AT_ONCE = 200

local BouncerService = {}

local serviceTrove = Trove.new()
local inStudio = RunService:IsStudio()
local store: DataStore? = nil

-- By UserId: until when this server is shut to them, in seconds of universal time.
local out: { [number]: number } = {}
--[[ And since when Roblox itself keeps them out, because their ban went through. Whoever of them comes in all the same,
     later than a ban takes to be known everywhere, has been let back in from another server. ]]
local byRoblox: { [number]: number } = {}

type Note = BouncerConfig.Note
type Gone = { id: number, name: string, display: string, at: number, notes: { Note } }
-- Who has left, the last one first.
local left: { Gone } = {}
-- The last that was noticed about somebody who is here. See onLeave.
local copies: { [Player]: { Note } } = setmetatable({}, { __mode = "k" }) :: any
-- And what stood against them when they left, for whoever is back: going out and in again wipes nothing away.
local earlier: { [Player]: { Note } } = setmetatable({}, { __mode = "k" }) :: any

type Named = { name: string, display: string }
local names: { [number]: Named } = {}
-- Whose name was typed: an act on them is allowed.
local typed: { [number]: boolean } = {}

type Ban = { at: number, ends: number }
-- As it was read last.
local list: { [number]: Ban }? = nil
local listAt = -math.huge
-- What is not written yet: a ban, or false for one that is lifted.
local pending: { [number]: Ban | false } = {}
local writing = false

-- An act on somebody waits for the one before it, but not for ever: Roblox may never answer. Since when, by UserId.
local busy: { [number]: number } = {}
local BUSY_FOR = 20
-- The last thing done with somebody, and when. Roblox can answer one after the next was done: what was done last stands.
local latest: { [number]: { what: string, at: number } } = {}
-- Who was sent away at the door. The round never had them (turnedAway).
local turned: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
-- Owners who have the names in front of them.
local lookers: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local desks: { [Player]: { count: number, since: number } } = setmetatable({}, { __mode = "k" }) :: any

-- ── small helpers ───────────────────────────────────────────────────────────

local function isOwnerId(id: number): boolean
	return table.find(GameConfig.Owners, id) ~= nil
end

local function notesOf(player: Player): { Note }
	local by: { [string]: Note } = {}
	for _, note in earlier[player] or {} do
		by[note.kind] = table.clone(note)
	end
	for kind, entry in Watchbook.of(player) or {} do
		local was = by[kind]
		by[kind] = {
			kind = kind,
			count = entry.count + (if was then was.count else 0),
			worst = math.max(entry.worst, if was then was.worst else 1),
		}
	end
	local notes: { Note } = {}
	for _, note in by do
		table.insert(notes, note)
	end
	return notes
end

local function goneOf(id: number): Gone?
	for _, one in left do
		if one.id == id then
			return one
		end
	end
	return nil
end

-- Whoever left too long ago is forgotten, unless they were removed: that can be taken back while the server runs.
local function sweepLeft()
	local now = os.clock()
	for index = #left, 1, -1 do
		local one = left[index]
		if not BouncerService:isOut(one.id) and now - one.at > BouncerConfig.LeftFor then
			table.remove(left, index)
		end
	end
	while #left > BouncerConfig.LeftKept do
		table.remove(left)
	end
end

local function calledOf(id: number): string
	local here = Players:GetPlayerByUserId(id)
	local gone = goneOf(id)
	local named = names[id]
	local display = if here then here.DisplayName elseif gone then gone.display else named and named.display
	return string.upper(display or "THIS PLAYER")
end

local function warnOnce(what: string, err: any)
	-- For the owner's console. No name and no id in it.
	warn(string.format("[BouncerService] %s: %s", what, tostring(err)))
end

local function tell(player: Player, news: any)
	if player.Parent then
		Remotes.Event.BouncerNews:FireClient(player, news)
	end
end

--[[ Why Roblox would not, as one of three things an owner can do something about. Its words are its own and may change,
     so what is not understood is answered with both. ]]
local function reasonOf(err: any): "Off" | "Busy" | "Refused"
	local text = string.lower(tostring(err))
	if string.find(text, "enabled") or string.find(text, "disabled") then
		return "Off"
	elseif
		string.find(text, "429")
		or string.find(text, "too many")
		or string.find(text, "throttl")
		or string.find(text, "limit")
	then
		return "Busy"
	end
	return "Refused"
end

-- ── the list of bans ────────────────────────────────────────────────────────

local function readBan(raw: any): (number?, Ban?)
	if typeof(raw) ~= "table" then
		return nil, nil
	end
	local id, at, ends = tonumber(raw.i), tonumber(raw.a), tonumber(raw.e)
	if not id or id ~= id or id <= 0 or id % 1 ~= 0 or not at or not ends then
		return nil, nil
	end
	return id, { at = at, ends = ends }
end

local function isOver(ban: Ban): boolean
	return ban.ends >= 0 and ban.ends <= os.time()
end

local function readList(raw: any): { [number]: Ban }
	local bans = {}
	for _, one in if typeof(raw) == "table" and typeof(raw.list) == "table" then raw.list else {} do
		local id, ban = readBan(one)
		if id and ban and not isOver(ban) then
			bans[id] = ban
		end
	end
	return bans
end

-- `changes` on top of `bans`, the newest first, no more than are kept: as it goes into the store.
local function written(bans: { [number]: Ban }, changes: { [number]: Ban | false }): any
	local all = table.clone(bans)
	for id, change in changes do
		all[id] = change or nil
	end
	local rows = {}
	for id, ban in all do
		if not isOver(ban) then
			table.insert(rows, { i = id, a = ban.at, e = ban.ends })
		end
	end
	table.sort(rows, function(a, b)
		return if a.a ~= b.a then a.a > b.a else a.i > b.i
	end)
	for index = #rows, BouncerConfig.BansKept + 1, -1 do
		rows[index] = nil
	end
	return { v = 1, list = rows }
end

-- What is known now, with what is not written yet. Does not yield.
local function bansNow(): { [number]: Ban }
	local bans = {}
	for id, ban in list or {} do
		if not isOver(ban) then
			bans[id] = ban
		end
	end
	for id, change in pending do
		bans[id] = change or nil
	end
	return bans
end

-- Yields. False when the store did not answer; what was read before is still there then.
local function learnList(): boolean
	if inStudio then
		return true
	elseif not store then
		return false
	elseif list and os.clock() - listAt < LIST_LASTS then
		return true
	end
	local ok, raw = pcall(store.GetAsync, store, KEY)
	if not ok then
		warnOnce("the list of bans could not be read", raw)
		return false
	end
	list, listAt = readList(raw), os.clock()
	return true
end

-- Yields. True when nothing is left to write.
local function writeList(): boolean
	if inStudio or not store or next(pending) == nil then
		return true
	elseif writing then
		return false
	end
	writing = true
	local batch = table.clone(pending)
	local ok, value = pcall(store.UpdateAsync, store, KEY, function(raw: any)
		return written(readList(raw), batch)
	end)
	writing = false
	if not ok then
		warnOnce("the list of bans could not be written, it is tried again", value)
		return false
	end
	-- Only what has not changed once more meanwhile.
	for id, change in batch do
		if pending[id] == change then
			pending[id] = nil
		end
	end
	list, listAt = readList(value), os.clock()
	return next(pending) == nil
end

local keeping = false
local function keepList()
	if keeping or inStudio then
		return
	end
	keeping = true
	serviceTrove:add(task.spawn(function()
		while not writeList() do
			task.wait(if writing then 1 else WRITE_AGAIN)
		end
		keeping = false
	end))
end

-- ── names ───────────────────────────────────────────────────────────────────

-- Yields while Roblox is asked for those that are not known.
local function learnNames(ids: { number })
	local missing: { number } = {}
	for _, id in ids do
		if not names[id] and id > 0 then
			table.insert(missing, id)
		end
	end
	for first = 1, #missing, NAMES_AT_ONCE do
		local batch = table.move(missing, first, math.min(first + NAMES_AT_ONCE - 1, #missing), 1, {})
		local ok, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, batch)
		for _, info in if ok and typeof(infos) == "table" then infos else {} do
			local id, name = tonumber(info.Id), info.Username
			if id and typeof(name) == "string" and name ~= "" then
				local display = info.DisplayName
				names[id] = {
					name = name,
					display = if typeof(display) == "string" and display ~= "" then display else name,
				}
			end
		end
	end
end

-- ── what an owner is shown ──────────────────────────────────────────────────

local function tellHere(owner: Player)
	local here = {}
	for _, other in Players:GetPlayers() do
		local notes = notesOf(other)
		if #notes > 0 and not GameConfig.isOwner(other) then
			table.insert(here, { id = other.UserId, notes = notes })
		end
	end
	tell(owner, { kind = "Here", list = here })
end

local telling = false
local function tellSoon()
	if telling or next(lookers) == nil then
		return
	end
	telling = true
	task.delay(NOTES_EVERY, function()
		telling = false
		for owner in lookers do
			if owner.Parent then
				tellHere(owner)
			end
		end
	end)
end

local function tellPage(owner: Player, failed: boolean, read: boolean)
	sweepLeft()
	local bans = bansNow()
	local gone, banned = {}, {}
	for _, one in left do
		-- Whoever is banned stands once on the page, where they can be let back in.
		if not bans[one.id] and not Players:GetPlayerByUserId(one.id) then
			table.insert(gone, {
				id = one.id,
				name = one.name,
				display = one.display,
				ago = math.floor(os.clock() - one.at),
				out = BouncerService:isOut(one.id),
				notes = one.notes,
			})
		end
	end
	for id, ban in bans do
		local named = names[id]
		table.insert(banned, {
			id = id,
			name = named and named.name,
			display = named and named.display,
			at = ban.at,
			ends = ban.ends,
		})
	end
	table.sort(banned, function(a, b)
		return if a.at ~= b.at then a.at > b.at else a.id > b.id
	end)
	tell(owner, {
		kind = "Page",
		left = gone,
		-- Absent while it is still being read.
		bans = if read or failed or next(bans) ~= nil then banned else nil,
		failed = failed,
		studio = inStudio,
	})
end

--[[ Yields. What is known goes out at once, and again when the list and the names have come: a page that waits for
     Roblox before it shows who has just left is no use against somebody who has just left. ]]
local function servePage(owner: Player)
	local fresh = inStudio or (list ~= nil and os.clock() - listAt < LIST_LASTS)
	tellPage(owner, false, fresh)
	local ok = learnList()
	local ids, unknown = {}, false
	for id in bansNow() do
		table.insert(ids, id)
		unknown = unknown or names[id] == nil
	end
	if not fresh or not ok then
		tellPage(owner, not ok, true)
	end
	if unknown then
		learnNames(ids)
		tellPage(owner, not ok, true)
	end
end

-- ── the acts ────────────────────────────────────────────────────────────────

-- What was done with them after `since`, if anything was.
local function overtakenBy(id: number, since: number): string?
	local last = latest[id]
	return if last and last.at ~= since then last.what else nil
end

-- All of them: after a dropped line somebody can be back before Roblox has taken out the Player they had.
local function kickAll(id: number, told: string): boolean
	local was = false
	for _, player in Players:GetPlayers() do
		if player.UserId == id then
			player:Kick(told)
			was = true
		end
	end
	return was
end

local function putOut(id: number, ends: number, told: string): boolean
	out[id], byRoblox[id] = ends, nil
	return kickAll(id, told)
end

--[[ What Roblox keeps beside the ban, for the owners' eyes: what was noticed and which version it was. Nothing about
     the person. ]]
local function privately(notes: { Note }): string
	local words = BouncerConfig.words(notes)
	return string.sub(
		string.format(
			"%s, place version %d. Noticed by the server: %s",
			GameConfig.Version,
			game.PlaceVersion,
			if words ~= "" then words else "nothing"
		),
		1,
		1000
	)
end

-- Yields while Roblox is asked.
local function banNow(id: number, span: BouncerConfig.Span, since: number): (boolean, string)
	local called = calledOf(id)
	local here = Players:GetPlayerByUserId(id)
	local gone = goneOf(id)
	if inStudio then
		putOut(id, math.huge, BouncerConfig.Told)
		return false, SAYS.Studio
	end
	local reason = privately(if here then notesOf(here) elseif gone then gone.notes else {})
	-- However long Roblox takes, they are not here for it.
	local answered = false
	task.delay(ROBLOX_KICKS, function()
		if not answered then
			putOut(id, math.huge, span.told)
		end
	end)
	local ok, err = pcall(Players.BanAsync, Players, {
		UserIds = { id },
		ApplyToUniverse = true,
		Duration = span.seconds,
		DisplayReason = span.told,
		PrivateReason = reason,
		ExcludeAltAccounts = span.sparesOthers,
	})
	answered = true
	local after = overtakenBy(id, since)
	if not ok then
		warnOnce("Roblox took no ban", err)
		if after then
			return false, SAYS[reasonOf(err)] -- it has been tried again, or they were let back in: nothing of that is touched
		end
		putOut(id, math.huge, BouncerConfig.Told)
		return false, SAYS[reasonOf(err)]
	end
	if
		after == "Back" and pcall(Players.UnbanAsync, Players, { UserIds = { id }, ApplyToUniverse = true })
	then
		return false, SAYS.NoAnswer -- they were let back in meanwhile, and that was the last word
	end
	local now = os.time()
	local ends = if span.seconds < 0 then -1 else now + span.seconds
	pending[id] = { at = now, ends = ends }
	keepList()
	out[id], byRoblox[id] = if ends < 0 then math.huge else ends, os.clock()
	task.delay(ROBLOX_KICKS, function()
		-- (Not putOut: that Roblox has taken this ban stays known.)
		if out[id] then
			kickAll(id, span.told)
		end
	end)
	return true, string.format(SAYS.Banned, called, span.long)
end

-- Yields while Roblox is asked.
local function letBack(id: number, since: number): (boolean, string)
	local called = calledOf(id)
	if inStudio then
		out[id] = nil
		return true, SAYS.StudioBack
	end
	learnList()
	if overtakenBy(id, since) then
		return false, SAYS.NoAnswer
	end
	--[[ Somebody who was only removed has no ban to lift. Whose name was typed may have one that never got onto the
	     list, so Roblox is asked for them in any case. ]]
	if out[id] and not bansNow()[id] and not typed[id] and list then
		out[id] = nil
		return true, string.format(SAYS.Back, called)
	end
	local ok, err = pcall(Players.UnbanAsync, Players, { UserIds = { id }, ApplyToUniverse = true })
	if overtakenBy(id, since) then
		return false, SAYS.NoAnswer
	elseif not ok then
		warnOnce("Roblox did not lift the ban", err)
		if out[id] and not bansNow()[id] then
			-- As far as anybody here knows there was none, and this server is ours to open.
			out[id] = nil
			return true, string.format(SAYS.Back, called)
		end
		return false, if reasonOf(err) == "Off" then SAYS.BackOff else SAYS.BackRefused
	end
	out[id] = nil
	pending[id] = false
	keepList()
	return true, string.format(SAYS.Back, called)
end

-- Yields. Answers what the page is told.
local function find(owner: Player, raw: string): any
	local name = string.gsub(string.gsub(string.gsub(raw, "^%s+", ""), "%s+$", ""), "^@", "")
	if #name < 3 or #name > 20 or string.find(name, "[^%w_]") then
		return { kind = "Found", line = SAYS.NoName }
	end
	local ok, id = pcall(Players.GetUserIdFromNameAsync, Players, name)
	if not ok or typeof(id) ~= "number" then
		local nobody = string.find(string.lower(tostring(id)), "unknown user") ~= nil
		return { kind = "Found", line = if nobody then SAYS.Nobody else SAYS.NoAnswer }
	elseif id == owner.UserId then
		return { kind = "Found", line = SAYS.You }
	elseif isOwnerId(id) then
		return { kind = "Found", line = SAYS.Owner }
	end
	learnNames({ id })
	learnList()
	typed[id] = true
	names[id] = names[id] or { name = name, display = name }
	local known = bansNow()[id]
	return {
		kind = "Found",
		id = id,
		name = names[id].name,
		display = names[id].display,
		here = Players:GetPlayerByUserId(id) ~= nil,
		out = BouncerService:isOut(id),
		ends = known and known.ends,
	}
end

local function mayActOn(id: any): boolean
	return typeof(id) == "number"
		and id == id
		and id % 1 == 0
		and id ~= 0
		and math.abs(id) < 2 ^ 53
		and not isOwnerId(id)
end

local function onAct(owner: Player, payload: any)
	if not GameConfig.isOwner(owner) or typeof(payload) ~= "table" then
		return
	end
	local desk = desks[owner]
	local now = os.clock()
	if not desk or now - desk.since > ACTS_IN then
		desk = { count = 0, since = now }
		desks[owner] = desk
	end
	desk.count += 1
	if desk.count > ACTS then
		return
	end

	local what, id = payload.what, payload.id
	if what == "Look" then
		lookers[owner] = true
		tellHere(owner)
		return
	elseif what == "Away" then
		lookers[owner] = nil
		return
	elseif what == "Page" then
		servePage(owner)
		return
	elseif what == "Find" then
		if typeof(payload.name) == "string" and #payload.name <= 64 then
			tell(owner, find(owner, payload.name))
		end
		return
	end

	local span = if what == "Ban" then BouncerConfig.span(payload.span) else nil
	if not mayActOn(id) or (what ~= "Remove" and what ~= "Back" and not span) then
		return
	elseif busy[id] and now - busy[id] < BUSY_FOR then
		return
	end
	-- Only somebody this server has, whichever way: the header says why.
	local here = Players:GetPlayerByUserId(id) ~= nil
	if not (here or goneOf(id) or out[id] or typed[id] or bansNow()[id]) then
		tell(owner, { kind = "Done", what = what, id = id, ok = false, line = SAYS.Gone })
		return
	end
	busy[id], latest[id] = now, { what = what, at = now }
	local ran, ok, line = pcall(function(): (boolean, string)
		if what == "Remove" then
			local called = calledOf(id)
			local was = putOut(id, math.huge, BouncerConfig.Told)
			return true, string.format(if was then SAYS.Removed else SAYS.RemovedGone, called)
		elseif what == "Back" then
			return letBack(id, now)
		end
		return banNow(id, span :: any, now)
	end)
	if busy[id] == now then
		busy[id] = nil
	end
	if not ran then
		warnOnce("an act threw", ok)
		ok, line = false, SAYS.NoAnswer
	end
	-- (Of one that was overtaken nothing is said: the owner waits for the answer to the last.)
	if not overtakenBy(id, now) then
		tell(owner, { kind = "Done", what = what, id = id, ok = ok, line = line })
	end
end

-- ── coming and going ────────────────────────────────────────────────────────

local function onJoin(player: Player)
	if GameConfig.isOwner(player) then
		return
	end
	local since = byRoblox[player.UserId]
	if since and os.clock() - since > ROBLOX_KNOWS then
		out[player.UserId], byRoblox[player.UserId] = nil, nil
		listAt = -math.huge
	end
	if BouncerService:isOut(player.UserId) then
		turned[player] = true
		player:Kick(BouncerConfig.ToldAgain)
		return
	end
	names[player.UserId] = { name = player.Name, display = player.DisplayName }
	local gone = goneOf(player.UserId)
	if gone then
		earlier[player] = gone.notes
		table.remove(left, table.find(left, gone))
	end
end

local function onLeave(player: Player)
	lookers[player], desks[player] = nil, nil
	if GameConfig.isOwner(player) then
		return
	end
	--[[ The page about them is torn out as they go, and which of the two services hears of it first is nobody's
	     business: so what stood in it at the last note is kept until now. ]]
	local notes = if Watchbook.of(player) then notesOf(player) else copies[player] or notesOf(player)
	copies[player], earlier[player] = nil, nil
	-- Only the old one of two: they are back already, and it goes on standing against them.
	for _, other in Players:GetPlayers() do
		if other ~= player and other.UserId == player.UserId then
			earlier[other] = notes
			if copies[other] then
				copies[other] = notesOf(other)
			end
			return
		end
	end
	local before = goneOf(player.UserId)
	if before then
		if BouncerService:isOut(player.UserId) then
			-- Sent away at the door: they left when they were removed, not now.
			return
		end
		table.remove(left, table.find(left, before))
	end
	table.insert(left, 1, {
		id = player.UserId,
		name = player.Name,
		display = player.DisplayName,
		at = os.clock(),
		notes = notes,
	})
	sweepLeft()
end

-- ── the service ─────────────────────────────────────────────────────────────

-- Whether this server is shut to somebody: removed from it, or banned while it ran.
function BouncerService:isOut(userId: number): boolean
	local ends = out[userId]
	if ends and ends <= os.time() then
		out[userId] = nil
		return false
	end
	return ends ~= nil
end

--[[ Whether this one was sent away as they came in. Their going is no news to anybody then: whoever is removed and
     knocks again and again would have their name in everybody's captions each time (RoundService). ]]
function BouncerService:turnedAway(player: Player): boolean
	return turned[player] == true
end

--[[ FL_DebugTest "Bouncer" (Round/TestSwitches), in Studio only: three people who never were, on the page REMOVED AND
     BANNED, one of them with all there is against them. Everything can be pressed. ]]
function BouncerService:debug(): (boolean, string)
	if not inStudio then
		return false, "only in Studio"
	elseif not BouncerConfig.Enabled then
		return false, "BouncerConfig.Enabled is false"
	end
	for index, one in
		{
			{ "Marcus", "marcus_1", {} },
			{ "NightOwl", "NightOwl_77", { { kind = "Fast", count = 3, worst = 3.1 } } },
			{
				"JumpingJack",
				"xX_JumpingJack_Xx",
				{
					{ kind = "Air", count = 2, worst = 1 },
					{ kind = "Far", count = 1, worst = 1 },
					{ kind = "Fast", count = 12, worst = 2.4 },
					{ kind = "Wall", count = 4, worst = 1 },
				},
			},
		} :: { any }
	do
		local id = -100 - index
		out[id] = nil
		local before = goneOf(id)
		if before then
			table.remove(left, table.find(left, before))
		end
		table.insert(left, 1, {
			id = id,
			name = one[2],
			display = one[1],
			at = os.clock() - (4 - index) * 150,
			notes = one[3],
		})
	end
	return true, "three made-up people have left; WHO IS HERE (TAB), then REMOVED AND BANNED"
end

function BouncerService:init() end

function BouncerService:start()
	if not BouncerConfig.Enabled then
		return
	end
	if not inStudio then
		local ok, found = pcall(DataStoreService.GetDataStore, DataStoreService, BouncerConfig.Store)
		if ok then
			store = found
		else
			warnOnce("there is no store for the list of bans", found)
		end
	end

	serviceTrove:connect(Remotes.Event.BouncerAct.OnServerEvent, onAct)
	serviceTrove:connect(Players.PlayerAdded, onJoin)
	serviceTrove:connect(Players.PlayerRemoving, onLeave)
	serviceTrove:add(Watchbook.noted:connect(function(player: Player)
		if not GameConfig.isOwner(player) then
			copies[player] = notesOf(player)
			tellSoon()
		end
	end))
	for _, player in Players:GetPlayers() do
		onJoin(player)
	end

	if not inStudio then
		game:BindToClose(function()
			local deadline = os.clock() + CLOSE_WAIT
			while not writeList() and os.clock() < deadline do
				task.wait(1)
			end
		end)
	end
end

function BouncerService:destroy()
	serviceTrove:destroy()
end

Registry.register("BouncerService", BouncerService)

return BouncerService
