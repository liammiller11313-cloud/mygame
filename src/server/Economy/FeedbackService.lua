--!nonstrict
--[[
	FeedbackService — HOW WAS THAT ROUND? and TELL SPACECASE201: takes the faces and the lines, keeps them, and
	shows them to the owners of the game.

	── WHAT IS KEPT ────────────────────────────────────────────────────────────
	A face, a line, and where that was: the mode, the map, how hard, the wave, won or not, whether it was their first
	round, whether they play on a phone, and which published version of the game. No name, no UserId, and no time
	finer than the day. So there is nothing of anybody's in it, and nothing that would have to be found and deleted
	for somebody. Where it was comes from their own history (ProfileService), never from what the client says.

	── A LINE ──────────────────────────────────────────────────────────────────
	Is cleaned, goes through Roblox's filter, and what is kept is what the filter gave back, never what was typed.
	With most of it filtered away nothing is kept, and they are asked for other words. One a minute, which is
	Roblox's rule and shared with a gun's name (Economy/PlayerText), and three a day, counted in their profile. When
	the filter does not answer the face is kept and the line is not. Nobody but an owner reads any of it, and nobody
	is answered: it is no chat.

	── WHERE ───────────────────────────────────────────────────────────────────
	In a store of its own, a page for each day and each of eight shards, so that many servers can write at once
	without waiting for one another. What came in is collected here and written together, at most once a minute, and
	when the server closes. A write that fails is tried again with the next one; a server that dies loses a minute of
	opinions and nothing else. In Studio nothing is written: the page shows what came in on this server.

	── THE OWNER'S PAGE ────────────────────────────────────────────────────────
	Answered to GameConfig.isOwner and to nobody else, who get no answer at all. The row that opens it is only drawn
	on an owner's screen, and that protects nothing: this does.

	The faces also go to Roblox's own analytics, where the Creator Dashboard draws them over the weeks.

	── AND HOW MANY MOVED LIKE CHEATS ──────────────────────────────────────────
	On the same page of the day: how many people the server noticed for what (Security/Watchbook), and how many played.
	Two rows of numbers and nothing else, no name, no UserId, and not even which of them it was. As long as nobody is
	put back for anything (Security/WatchRules) this is where one sees whether the watch is right: on a day of honest
	people it says nobody.
]]

local AnalyticsService = game:GetService("AnalyticsService")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FeedbackConfig = require(Shared.Config.FeedbackConfig)
local GameConfig = require(Shared.Config.GameConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local PlayerText = require(script.Parent.PlayerText)
local Watchbook = require(script.Parent.Parent.Security.Watchbook)

local FACES = #FeedbackConfig.Faces
local DAY = 86400

--[[ A round is what a face is about for this long after it, in seconds. Somebody who only comes to say something is
     not talking about last night's. ]]
local ROUND_LASTS = 2 * 3600
-- Messages of one player that are looked at in MESSAGES_IN seconds. A person sends two.
local MESSAGES = 8
local MESSAGES_IN = 10
-- Between two days an owner asks for that have to be read from the store, and how long what was read is good for.
local PAGE_EVERY = 3
local PAGE_LASTS = 60
-- The most lines one page carries. What is older is in the store, and is counted.
local PAGE_NOTES = 200
-- How long a closing server waits for its last write.
local CLOSE_WAIT = 15

-- What a player is told. The client shows it as it is.
local SAYS = table.freeze({
	Wait = "ONE MESSAGE A MINUTE. TRY AGAIN IN %d SECONDS.",
	Day = "THAT WAS THE LAST ONE FOR TODAY. COME BACK TOMORROW.",
	Friendly = "LET'S KEEP IT FRIENDLY. TRY OTHER WORDS.",
	Later = "THAT DID NOT GO THROUGH. TRY AGAIN IN A MOMENT.",
	Long = "THAT IS TOO LONG. MAKE IT SHORTER.",
	Letters = "WRITE A FEW WORDS FIRST.",
})

type Where = {
	mode: string,
	map: string,
	difficulty: string?,
	wave: number,
	won: boolean,
	first: boolean,
	phone: boolean,
}
-- As it stands in the store: short names, because there are a hundred of them in one page.
type Note = {
	t: string,
	f: number?,
	m: string,
	p: string,
	d: string?,
	w: number,
	y: boolean?,
	n: boolean?,
	h: boolean?,
	v: number?,
}
--[[ One day of one shard: the faces by "mode|map", those after a first round and those from a phone, how many lines
     there were in all, and the newest of them, newest first. ]]
type Page = {
	by: { [string]: { number } },
	first: { number },
	phone: { number },
	told: number,
	notes: { Note },
	-- How many people were in a round, and how many of them were noticed, by what it was (Watchbook.Kinds).
	played: number,
	odd: { [string]: number },
}

local FeedbackService = {}

local serviceTrove = Trove.new()
local store: DataStore? = nil

-- What has come in and is not written yet, by day.
local waiting: { [number]: Page } = {}
--[[ In Studio nothing is written, so there it is kept to be looked at: the owner tries this out before it is
     published. ]]
local inStudio = RunService:IsStudio()
local writing = false

type Desk = {
	-- Of the last few seconds: how many messages, and since when.
	count: number,
	since: number,
	-- A line of theirs is with the filter.
	busy: boolean,
	-- The face they gave last, and about which round (its `when`), to go with a line that comes after it.
	face: number?,
	about: number?,
}
local desks: { [Player]: Desk } = setmetatable({}, { __mode = "k" }) :: any

--[[ By account, because leaving and coming back is no way round either: the round a face was given for already, and
     how many lines there were today, which counts beside the profile's own number for somebody whose profile could
     not be read. ]]
local faced: { [number]: number } = {}
local toldHere: { [number]: { day: number, count: number } } = {}

local function deskOf(player: Player): Desk
	local desk = desks[player]
	if not desk then
		desk = { count = 0, since = 0, busy = false, face = nil, about = nil }
		desks[player] = desk
	end
	return desk
end

local function today(): number
	return os.time() // DAY
end

-- ── pages ───────────────────────────────────────────────────────────────────

local function threes(): { number }
	return table.create(FACES, 0)
end

local function newPage(): Page
	return { by = {}, first = threes(), phone = threes(), told = 0, notes = {}, played = 0, odd = {} }
end

local function whole(value: any): number
	return if typeof(value) == "number" and value > 0 and value < 1e9 then math.floor(value) else 0
end

-- Three counts out of the store, whatever is really there.
local function readThrees(raw: any): { number }
	local counts = threes()
	for index = 1, FACES do
		counts[index] = whole(if typeof(raw) == "table" then raw[index] else nil)
	end
	return counts
end

local function readPage(raw: any): Page
	local page = newPage()
	if typeof(raw) ~= "table" then
		return page
	end
	for key, counts in if typeof(raw.by) == "table" then raw.by else {} do
		if typeof(key) == "string" then
			page.by[key] = readThrees(counts)
		end
	end
	page.first = readThrees(raw.first)
	page.phone = readThrees(raw.phone)
	for _, note in if typeof(raw.notes) == "table" then raw.notes else {} do
		if
			typeof(note) == "table"
			and typeof(note.t) == "string"
			and #page.notes < FeedbackConfig.NotesKept
		then
			table.insert(page.notes, note)
		end
	end
	page.told = math.max(whole(raw.told), #page.notes)
	page.played = whole(raw.played)
	for kind, people in if typeof(raw.odd) == "table" then raw.odd else {} do
		if Watchbook.Kinds[kind] and whole(people) > 0 then
			page.odd[kind] = whole(people)
		end
	end
	return page
end

local function addThrees(into: { number }, more: { number })
	for index = 1, FACES do
		into[index] += more[index]
	end
end

--[[ `newer` on top of `older`, as a table of its own: UpdateAsync may ask for this more than once, and what is
     waiting must still be what it was if the write fails. ]]
local function join(older: Page, newer: Page): Page
	local page = newPage()
	for _, from in { older, newer } do
		for key, counts in from.by do
			page.by[key] = page.by[key] or threes()
			addThrees(page.by[key], counts)
		end
		addThrees(page.first, from.first)
		addThrees(page.phone, from.phone)
		page.told += from.told
		page.played += from.played
		for kind, people in from.odd do
			page.odd[kind] = (page.odd[kind] or 0) + people
		end
	end
	for _, from in { newer, older } do
		for _, note in from.notes do
			if #page.notes < FeedbackConfig.NotesKept then
				table.insert(page.notes, note)
			end
		end
	end
	return page
end

local function pageOfToday(): Page
	local day = today()
	local page = waiting[day]
	if not page then
		page = newPage()
		waiting[day] = page
	end
	return page
end

--[[ What the Watchbook has counted since the last time, onto today's page. ]]
local function gather()
	local played, odd = Watchbook.takePlayed(), Watchbook.takeDay()
	if played == 0 and next(odd) == nil then
		return
	end
	local page = pageOfToday()
	page.played += played
	for kind, people in odd do
		page.odd[kind] = (page.odd[kind] or 0) + people
	end
end

-- ── the store ───────────────────────────────────────────────────────────────

local function keyOf(day: number, shard: number): string
	return string.format("day_%d_%d", day, shard)
end

--[[ What was read from the store, by day, and how many of its shards could not be. A day that is over is good for as
     long as the server runs. ]]
type Read = { page: Page, at: number, missing: number }
local readings: { [number]: Read } = {}

local function readingOf(day: number): Read?
	local kept = readings[day]
	local good = kept and kept.missing == 0 and (day < today() - 1 or os.clock() - kept.at < PAGE_LASTS)
	return if good then kept else nil
end

-- This server's own shard: the last figure of its id, which is as good as rolled.
local function myShard(): number
	return (tonumber(string.sub(game.JobId, -1), 16) or 0) % FeedbackConfig.Shards
end

local lastWarned = -math.huge
local function warnNow(message: string)
	-- A store that is down is down for a while, and once in ten minutes says so.
	if os.clock() - lastWarned > 600 then
		lastWarned = os.clock()
		warn("[FeedbackService] " .. message)
	end
end

--[[ Writes the oldest day that waits, and only that one: a minute later comes the next. What comes in meanwhile goes
     onto a page of its own. Yields. ]]
local function write(): boolean
	if inStudio or not store or writing then
		return true
	end
	gather()
	local day: number? = nil
	for one in waiting do
		day = if day then math.min(day, one) else one
	end
	if not day then
		return true
	end
	writing = true
	local batch = waiting[day]
	waiting[day] = nil
	local ok, err = pcall(store.UpdateAsync, store, keyOf(day, myShard()), function(old: any)
		return join(readPage(old), batch)
	end)
	readings[day] = nil
	if not ok then
		-- Under what has come in since, for the next time.
		waiting[day] = join(batch, waiting[day] or newPage())
		warnNow("what players say could not be written, it is tried again: " .. tostring(err))
	end
	writing = false
	return ok
end

-- ── what a player sends ─────────────────────────────────────────────────────

local function ask(name: string, method: string, ...: any): any
	local service = Registry.find(name)
	if not service or typeof(service[method]) ~= "function" then
		return nil
	end
	local ok, answer = pcall(service[method], service, ...)
	return if ok then answer else nil
end

--[[ Where they were, by their own history, and the round it was: its `when`, or 0 for somebody who has not played
     one lately. ]]
local function whereOf(player: Player, phone: boolean): (Where, number)
	local history = ask("ProfileService", "getHistory", player)
	local row = if typeof(history) == "table" then history[1] else nil
	if typeof(row) ~= "table" or os.time() - (tonumber(row.when) or 0) > ROUND_LASTS then
		return { mode = "", map = "", wave = 0, won = false, first = false, phone = phone }, 0
	end
	local lifetime = ask("ProfileService", "getLifetime", player)
	local rounds = if typeof(lifetime) == "table" then tonumber(lifetime.rounds) else nil
	return {
		mode = tostring(row.mode or ""),
		map = tostring(row.map or ""),
		difficulty = if typeof(row.difficulty) == "string" then row.difficulty else nil,
		wave = whole(row.wave),
		won = row.won == true,
		first = rounds == 1,
		phone = phone,
	},
		tonumber(row.when) or 0
end

--[[ What was typed, as one line of plain text: no line breaks, no signs that cannot be seen or that turn the writing
     round, no two spaces together. Nil when it is no text at all, or is longer than anybody can type into the box. ]]
local function clean(raw: string): string?
	if #raw > FeedbackConfig.Bytes or not utf8.len(raw) then
		return nil
	end
	local letters = {}
	for _, code in utf8.codes(raw) do
		if code < 32 or (code >= 127 and code < 160) or code == 0x2028 or code == 0x2029 then
			table.insert(letters, " ")
		elseif
			not (code >= 0x200B and code <= 0x200F)
			and not (code >= 0x202A and code <= 0x202E)
			and not (code >= 0x2060 and code <= 0x206F)
			and code ~= 0xFEFF
		then
			table.insert(letters, utf8.char(code))
		end
	end
	if #letters > FeedbackConfig.Letters then
		return nil
	end
	local text = string.gsub(table.concat(letters), " +", " ")
	return (string.gsub(string.gsub(text, "^ ", ""), " $", ""))
end

-- How many of the letters of `shown` are the filter's own, of 1.
local function filteredShare(typed: string, shown: string): number
	local _, before = string.gsub(typed, "#", "")
	local _, now = string.gsub(shown, "#", "")
	local letters = utf8.len((string.gsub(shown, " ", ""))) or 1
	return math.max(now - before, 0) / math.max(letters, 1)
end

--[[ In the store by the end of the day either way. Written by the profile too, which may not be there, not know how, or
     not be one that is saved. ]]
local function toldToday(player: Player): number
	local here = toldHere[player.UserId]
	local mine = if here and here.day == today() then here.count else 0
	return math.max(mine, whole(ask("ProfileService", "toldToday", player)))
end

local function addTold(player: Player)
	toldHere[player.UserId] = { day = today(), count = toldToday(player) + 1 }
	ask("ProfileService", "addTold", player)
end

local function sayTo(player: Player, what: string, ok: boolean, reason: string?)
	Remotes.Event.FeedbackAnswer:FireClient(player, { ok = ok, reason = reason, what = what })
end

--[[ To Roblox's own graphs: happiness as a share of a hundred, so that the average there means something, and the
     face and the mode to split it by. ]]
local function chart(player: Player, face: number, where: Where)
	pcall(function()
		AnalyticsService:LogCustomEvent(player, "RoundFace", math.floor((FACES - face) * 100 / (FACES - 1)), {
			[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = FeedbackConfig.Faces[face],
			[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = if where.mode ~= ""
				then where.mode
				else "Menu",
		})
	end)
end

--[[ The first time somebody is noticed for something on this visit: how bad it was, and what. ]]
local charted: { [Player]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
local function chartNoticed(player: Player, kind: string, how: number)
	local mine = charted[player] or {}
	charted[player] = mine
	if mine[kind] then
		return
	end
	mine[kind] = true
	pcall(function()
		AnalyticsService:LogCustomEvent(player, "Noticed", math.floor(how * 10) / 10, {
			[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = kind,
		})
	end)
end

-- One face for one round. False when this one has had its face.
local function takeFace(player: Player, desk: Desk, face: number, where: Where, about: number): boolean
	if faced[player.UserId] == about then
		return false
	end
	faced[player.UserId] = about
	desk.face, desk.about = face, about
	local page = pageOfToday()
	local key = where.mode .. "|" .. where.map
	page.by[key] = page.by[key] or threes()
	page.by[key][face] += 1
	if where.first then
		page.first[face] += 1
	end
	if where.phone then
		page.phone[face] += 1
	end
	chart(player, face, where)
	return true
end

-- Yields while Roblox reads it.
local function takeText(player: Player, desk: Desk, raw: string, face: number?, where: Where, about: number)
	local text = clean(raw)
	if not text then
		return sayTo(player, "Text", false, SAYS.Long)
	elseif text == "" then
		return sayTo(player, "Text", false, SAYS.Letters)
	elseif toldToday(player) >= FeedbackConfig.TextsADay then
		return sayTo(player, "Text", false, SAYS.Day)
	end
	local left = PlayerText.wait(player)
	if left > 0 then
		return sayTo(player, "Text", false, string.format(SAYS.Wait, math.ceil(left)))
	end
	local giveBack = PlayerText.take(player)
	local shown = PlayerText.filtered(player, text)
	if not shown then
		-- Nobody has read it, and it was not their fault: that was no message.
		giveBack()
		return sayTo(player, "Text", false, SAYS.Later)
	elseif filteredShare(text, shown) > FeedbackConfig.MostFiltered then
		return sayTo(player, "Text", false, SAYS.Friendly)
	end
	addTold(player)
	local page = pageOfToday()
	page.told += 1
	table.insert(page.notes, 1, {
		t = string.sub(shown, 1, FeedbackConfig.Bytes * 2),
		-- The face it was sent with, or the one they gave for this round before they wrote.
		f = face or (if desk.about == about then desk.face else nil),
		m = where.mode,
		p = where.map,
		d = where.difficulty,
		w = where.wave,
		y = where.won or nil,
		n = where.first or nil,
		h = where.phone or nil,
		v = game.PlaceVersion,
	})
	page.notes[FeedbackConfig.NotesKept + 1] = nil
	sayTo(player, "Text", true)
end

local function onSend(player: Player, payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local desk = deskOf(player)
	local now = os.clock()
	if now - desk.since > MESSAGES_IN then
		desk.count, desk.since = 0, now
	end
	desk.count += 1
	if desk.count > MESSAGES then
		return
	end

	-- NaN and every number between are none of these three.
	local face = if typeof(payload.face) == "number"
			and payload.face >= 1
			and payload.face <= FACES
			and payload.face % 1 == 0
		then payload.face
		else nil
	local text = if typeof(payload.text) == "string" then payload.text else nil
	local where, about = whereOf(player, payload.phone == true)
	-- The question is about a round, so there has to be one. TELL SPACECASE201 is for everybody at any time.
	if face and (payload.from == "Menu" or about > 0) then
		local new = takeFace(player, desk, face, where, about)
		if not text then
			sayTo(player, "Face", new)
		end
	end
	if not text or desk.busy then
		return
	end
	desk.busy = true
	task.spawn(function()
		local ok, err = pcall(takeText, player, desk, text, face, where, about)
		desk.busy = false
		if not ok then
			warn("[FeedbackService] a line was not taken: " .. tostring(err))
			sayTo(player, "Text", false, SAYS.Later)
		end
	end)
end

-- ── the owner's page ────────────────────────────────────────────────────────

-- When the store was last asked for a day.
local readAt = -math.huge

--[[ One day out of the store, all its shards put together, and how many of them could not be read. The lines of the
     shards in turn: none of them says when it was written, only which came before which on its own shard. ]]
local function readDay(day: number): Read
	local kept = readingOf(day)
	if kept then
		return kept
	end
	local shards, left, missing = {}, FeedbackConfig.Shards, 0
	for shard = 1, FeedbackConfig.Shards do
		task.spawn(function()
			local ok, raw = false, nil
			if store then
				ok, raw = pcall(store.GetAsync, store, keyOf(day, shard - 1))
			end
			if ok then
				shards[shard] = readPage(raw)
			elseif not inStudio then
				missing += 1
			end
			left -= 1
		end)
	end
	while left > 0 do
		task.wait(0.1)
	end
	local page = newPage()
	local notes: { Note } = {}
	for depth = 1, FeedbackConfig.NotesKept do
		for shard = 1, FeedbackConfig.Shards do
			local note = shards[shard] and shards[shard].notes[depth]
			if note then
				table.insert(notes, note)
			end
		end
	end
	for _, one in shards do
		one.notes = {}
		page = join(page, one)
	end
	page.notes = notes
	local reading = { page = page, at = os.clock(), missing = missing }
	readings[day] = reading
	return reading
end

local function pageFor(back: number): any
	gather()
	local day = today() - back
	local reading = readDay(day)
	local page = reading.page
	local fresh = waiting[day]
	local faces, by = threes(), {}
	local joined = if fresh then join(page, fresh) else page
	for key, counts in joined.by do
		addThrees(faces, counts)
		local mode, map = string.match(key, "^(.-)|(.*)$")
		table.insert(by, { mode = mode or "", map = map or "", faces = counts })
	end
	table.sort(by, function(a, b)
		local many, few = a.faces[1] + a.faces[2] + a.faces[3], b.faces[1] + b.faces[2] + b.faces[3]
		return if many ~= few then many > few else a.mode .. a.map < b.mode .. b.map
	end)
	local notes = {}
	for _, list in { if fresh then fresh.notes else {}, page.notes } do
		for _, note in list do
			if #notes < PAGE_NOTES then
				table.insert(notes, {
					text = note.t,
					face = if whole(note.f) >= 1 and whole(note.f) <= FACES then note.f else nil,
					mode = tostring(note.m or ""),
					map = tostring(note.p or ""),
					difficulty = if typeof(note.d) == "string" then note.d else nil,
					wave = whole(note.w),
					won = note.y == true,
					first = note.n == true,
					phone = note.h == true,
					version = whole(note.v),
				})
			end
		end
	end
	return {
		back = back,
		day = os.date("!%A, %B %d", day * DAY),
		faces = faces,
		first = joined.first,
		phone = joined.phone,
		by = by,
		notes = notes,
		told = joined.told,
		played = joined.played,
		odd = joined.odd,
		missing = reading.missing,
		studio = inStudio,
	}
end

-- The day an owner wants to see next, while one is being read for them.
local wanted: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local serving: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function onAsk(player: Player, back: any)
	if not GameConfig.isOwner(player) then
		return
	end
	if typeof(back) ~= "number" or back ~= back or back < 0 or back > FeedbackConfig.DaysBack then
		return
	end
	wanted[player] = math.floor(back)
	if serving[player] then
		return
	end
	serving[player] = true
	task.spawn(function()
		while wanted[player] and player.Parent do
			-- Of several that were asked for meanwhile only the last: somebody who leafs back wants to get somewhere.
			if not readingOf(today() - wanted[player]) then
				local rest = readAt + PAGE_EVERY - os.clock()
				if rest > 0 then
					task.wait(rest)
				end
				readAt = os.clock()
			end
			local now = wanted[player]
			wanted[player] = nil
			local ok, page = pcall(pageFor, now)
			if not ok then
				warn("[FeedbackService] the page could not be put together: " .. tostring(page))
				page = { back = now, failed = true }
			end
			if player.Parent then
				Remotes.Event.FeedbackPage:FireClient(player, page)
			end
		end
		serving[player] = nil
	end)
end

-- ── the service ─────────────────────────────────────────────────────────────

function FeedbackService:init() end

function FeedbackService:start()
	if not FeedbackConfig.Enabled then
		return
	end
	local ok, found = pcall(DataStoreService.GetDataStore, DataStoreService, FeedbackConfig.Store)
	if ok then
		store = found
	elseif not inStudio then
		warn("[FeedbackService] there is no store for what players say: " .. tostring(found))
	end

	serviceTrove:connect(Remotes.Event.SendFeedback.OnServerEvent, onSend)
	serviceTrove:connect(Remotes.Event.AskFeedback.OnServerEvent, onAsk)
	serviceTrove:add(Watchbook.noted:connect(chartNoticed))

	if inStudio then
		return
	end
	serviceTrove:add(task.spawn(function()
		-- Not every server in the same second of the minute.
		task.wait(FeedbackConfig.WriteEvery * (0.5 + myShard() / FeedbackConfig.Shards / 2))
		while true do
			write()
			task.wait(FeedbackConfig.WriteEvery)
		end
	end))
	game:BindToClose(function()
		local deadline = os.clock() + CLOSE_WAIT
		gather()
		while next(waiting) ~= nil or writing do
			if os.clock() > deadline then
				break
			elseif writing or not write() then
				task.wait(1)
			end
		end
	end)
end

function FeedbackService:destroy()
	serviceTrove:destroy()
end

Registry.register("FeedbackService", FeedbackService)

return FeedbackService
