--!nonstrict
--[[
	SettingsStore — what a player chose on the settings screen, kept for their
	next visit.

	The choices are the client's: it draws them, applies them, and carries them
	from one server to the next by itself (SettingsController). What it cannot do
	is remember them once the game is closed. So this keeps one small table for
	each player, hands it over when their client asks, and writes down what the
	client says has changed. Nothing on the server reads what is in it, except the
	one question GoreService has: whether everybody here has GORE at OFF (choiceOf).

	── NOT IN THE PROFILE ──────────────────────────────────────────────────────
	ProfileService gives the reason in its own header: that key is read and
	written on every join and leave, under a lock the player waits for, and every
	field in it is weight on the one thing that must not go wrong. A lost volume
	is a nuisance. So this has a store of its own, takes no lock, and nobody ever
	waits for it.

	── WHEN THE STORE DOES NOT ANSWER ──────────────────────────────────────────
	The player has the defaults, or what their last server sent along with them,
	and the game is what it was before this file existed. The read is tried again
	for as long as they stay, and until one has worked nothing is written. That is
	ProfileService's one rule, for its reason: a table that could not be read is a
	table that would be written over with less than was in it.

	── WHAT IS WRITTEN, AND WHEN ───────────────────────────────────────────────
	Only what SettingsConfig.clean leaves of what the client sent, which is known
	keys with values they can have. At most once in SAVE_EVERY while they play,
	and once as they leave.

	Every table carries the time of its last change. A player on their way to
	another server is leaving this one while they arrive there, and a slow goodbye
	from here must not land on top of something they have already changed there.

	Marks are the exception, being no choice of anybody's: what a player has been
	taught (SettingsConfig.readMarks). They are written down in the middle of a
	fight, by a server that may have read an old table, on whichever device the
	player has picked up. So a write that brings nothing else puts them into the
	table that is there and leaves the rest of it, and its time, as they were; and
	no write takes one out.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local SettingsConfig = require(Shared.Config.SettingsConfig)
local Trove = require(Shared.Util.Trove)

--[[ The version is in the name, as ProfileService's is. A row that comes, goes or
     is renamed does not need a new one: clean drops what it does not know, and
     what is missing is a default. ]]
local STORE_NAME = "FL_Settings_v1"
local KEY_PREFIX = "player_"

-- Between two writes for one player, in seconds.
local SAVE_EVERY = 30
--[[ Between two messages from one client. The client leaves longer (KEEP_GAP in
     SettingsController), so what arrives inside it was held up on the way, or is the
     last word of somebody closing the screen on their way out: see onSave. And
     between two questions; a client asks once. ]]
local MESSAGE_GAP = 2

--[[ Failures here are nearly always a throttle or a short outage. The wait doubles
     up to a minute for a read, which goes on trying; a write gives up after a
     few and is tried again when its next turn comes, or not at all if the player
     has gone. ]]
local RETRY_BASE = 1.5
local RETRY_MAX = 60
local WRITE_TRIES = 5

--[[ How far ahead of this server's clock a saved time can be and still be
     believed. Without a limit, one table saved with a time in the year 5000 could
     never be written over again. ]]
local CLOCK_TRUST = 3600

-- How long a closing server waits for its last writes.
local CLOSE_WAIT = 15

local SettingsStore = {}

type Record = {
	--[[ The store has answered, so `values` is what it had and whatever has changed
	     since. Nothing is written before that. ]]
	loaded: boolean,
	values: { [string]: any },
	-- The last choice made here: os.time(), which two servers can compare. 0 while there is none.
	changedAt: number,
	dirty: boolean, -- changed since it was last written
	dueAt: number, -- os.clock() before which it is not written again
	writing: boolean,
	gone: boolean, -- the player has left; what is unwritten is written now or never
	asked: boolean, -- the client is waiting for the answer
	askedAt: number, -- os.clock() of the last time it asked
	heardAt: number, -- os.clock() of the last message taken
	held: any, -- one that came too soon after it, for when its time comes
}

local serviceTrove = Trove.new()
local records: { [Player]: Record } = {}
local store: DataStore? = nil
local writers = 0

local warned: { [string]: boolean } = {}
local function warnOnce(tag: string, message: string)
	if warned[tag] then
		return
	end
	warned[tag] = true
	warn("[SettingsStore] " .. message)
end

local function answer(player: Player, record: Record)
	record.asked = false
	Remotes.Event.SettingsLoaded:FireClient(player, record.values)
end

-- ── reading ─────────────────────────────────────────────────────────────────

local function read(player: Player, record: Record)
	local wait = RETRY_BASE
	while store and records[player] == record do
		local ok, saved = pcall(store.GetAsync, store, KEY_PREFIX .. player.UserId)
		if ok then
			--[[ Whatever is there: nothing, this file's own table, or one from a
			     version of the game that had other rows. What can be used is. ]]
			record.values = SettingsConfig.clean(if typeof(saved) == "table" then saved.values else nil)
			record.loaded = true
			if record.asked and records[player] == record then
				answer(player, record)
			end
			return
		end
		warnOnce(
			"read",
			"could not read a player's settings. Until a later try works, theirs last until they leave: "
				.. tostring(saved)
		)
		task.wait(wait)
		wait = math.min(wait * 2, RETRY_MAX)
	end
end

-- ── writing ─────────────────────────────────────────────────────────────────

--[[ One write of what the record holds now. What the store has stands if it is
     newer, or if nothing was chosen here: then only the marks it is missing go into
     it, and with none missing the write is stopped by returning nothing. ]]
local function put(key: string, record: Record): boolean
	record.dirty = false
	local at, values = record.changedAt, record.values
	local ok, err = pcall((store :: DataStore).UpdateAsync, store, key, function(old: any)
		local theirs = if typeof(old) == "table" then tonumber(old.at) else nil
		local kept = if typeof(old) == "table" and typeof(old.values) == "table" then old.values else nil
		if kept and (at == 0 or (theirs and theirs > at and theirs < at + CLOCK_TRUST)) then
			local joined = SettingsConfig.withMarks(kept, values)
			return if joined == kept then nil else { at = theirs or 0, values = joined }
		end
		return { at = at, values = SettingsConfig.withMarks(values, kept) }
	end)
	if not ok then
		record.dirty = true
		warnOnce("write", "could not save a player's settings: " .. tostring(err))
	end
	return ok
end

--[[ Writes the record, and what has changed meanwhile as well if the player has
     left. One at a time for each player, so an older table cannot arrive last. ]]
local function write(player: Player, record: Record)
	if record.writing or not record.dirty then
		return
	end
	record.writing = true
	writers += 1
	local key = KEY_PREFIX .. player.UserId
	for try = 1, WRITE_TRIES do
		if not put(key, record) then
			task.wait(RETRY_BASE * try)
		elseif not (record.gone and record.dirty) then
			break
		end
	end
	record.dueAt = os.clock() + SAVE_EVERY
	record.writing = false
	writers -= 1
end

-- ── what the client says ────────────────────────────────────────────────────

local function same(a: { [string]: any }, b: { [string]: any }): boolean
	for key, value in a do
		if b[key] ~= value then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local function take(record: Record, payload: any)
	record.heardAt = os.clock()
	record.held = nil
	local before = record.values
	local values = SettingsConfig.withMarks(SettingsConfig.clean(payload), before)
	if same(values, before) then
		return
	end
	-- Something other than a mark: a choice, and as of now.
	if not same(values, SettingsConfig.withMarks(before, values)) then
		record.changedAt = os.time()
	end
	record.values = values
	record.dirty = true
end

--[[ The whole of what the player has chosen, not one change of it, so the last
     message is the one that counts. That is why one that comes too soon is held
     and not dropped: a tablet on a bad connection can have two arrive together,
     and the second of them is the player's answer. ]]
local function onSave(player: Player, payload: any)
	local record = records[player]
	if not record or not record.loaded or typeof(payload) ~= "table" then
		return
	end
	local early = record.heardAt + MESSAGE_GAP - os.clock()
	if early <= 0 then
		take(record, payload)
		return
	end
	local holding = record.held ~= nil
	record.held = payload
	if not holding then
		task.delay(early, function()
			if record.held ~= nil then
				take(record, record.held)
			end
		end)
	end
end

--[[ What this player has chosen for one row. Nil for a row they never touched, which is
     at its default, and for as long as the store has not answered. ]]
function SettingsStore:choiceOf(player: Player, key: string): any
	local record = records[player]
	return if record then record.values[key] else nil
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

local function hello(player: Player)
	if records[player] then
		return
	end
	local record: Record = {
		loaded = false,
		values = {},
		changedAt = 0,
		dirty = false,
		dueAt = 0,
		writing = false,
		gone = false,
		asked = false,
		askedAt = -math.huge,
		heardAt = -math.huge,
		held = nil,
	}
	records[player] = record
	task.spawn(read, player, record)
end

local function goodbye(player: Player)
	local record = records[player]
	if not record then
		return
	end
	records[player] = nil
	record.gone = true
	if record.held ~= nil then
		take(record, record.held)
	end
	task.spawn(write, player, record)
end

function SettingsStore:init()
	--[[ Throws where the service is unavailable, which is Studio in a place that
	     was never published. Everything past here works without it: nobody is
	     answered, so everybody has the defaults. ]]
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if not ok then
		warnOnce("nostore", "there is no data store here, so settings last until the player leaves.")
		return
	end
	store = result

	for _, player in Players:GetPlayers() do
		hello(player)
	end
	serviceTrove:connect(Players.PlayerAdded, hello)
	serviceTrove:connect(Players.PlayerRemoving, goodbye)

	--[[ Asked for rather than sent on its own, as the profile is: a table that was
	     ready before its client was listening would have nobody to hear it. ]]
	serviceTrove:connect(Remotes.Event.RequestSettings.OnServerEvent, function(player: Player)
		local record = records[player]
		if not record or os.clock() - record.askedAt < MESSAGE_GAP then
			return
		end
		record.askedAt = os.clock()
		record.asked = true
		if record.loaded then
			answer(player, record)
		end
	end)
	serviceTrove:connect(Remotes.Event.SaveSettings.OnServerEvent, onSave)
end

function SettingsStore:start()
	if not store then
		return
	end
	--[[ One slow loop for everybody. A write yields, so each has a thread of its
	     own and the list is never walked across one. ]]
	serviceTrove:add(task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for player, record in records do
				if record.dirty and not record.writing and now >= record.dueAt then
					task.spawn(write, player, record)
				end
			end
		end
	end))

	--[[ The players of a closing server leave it first, so most of this is waiting
	     for the goodbyes already on their way. ]]
	game:BindToClose(function()
		for player in records do
			goodbye(player)
		end
		local deadline = os.clock() + CLOSE_WAIT
		while writers > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

function SettingsStore:destroy()
	for player in records do
		goodbye(player)
	end
	serviceTrove:destroy()
end

Registry.register("SettingsStore", SettingsStore)

return SettingsStore
