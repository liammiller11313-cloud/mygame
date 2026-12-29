--[[
	saves_pages — two keys that many servers write at once: the page of a day of what players say (Economy/FeedbackService)
	and the list of bans (Security/BouncerService).

	The page has two fields more since alpha 80d (`played`, `odd`), and a server of 80c that still runs writes the same page
	without them. Three servers on one shard, of both builds, people who press faces and write lines, and people who are
	noticed; a store that is down, slow, or asks the transform twice; nonsense that lay there before. In the end the sums
	have to be what was pressed: faces, lines and their words exactly, and the two new numbers exactly where no server of
	80c wrote, and never more than there were where one did.

	The bans: two servers, two owners, bans and LET BACK IN in any order, the same trouble. In the end the list says what was
	said last about each, once each, without those that are over, and no more than are kept.
]]

local OWNER = 1729528634
S.epoch = 1798416000 + 3 * 86400

local function dice(low: number, high: number): number
	return math.random(low, high)
end
local function chance(of: number): boolean
	return math.random() < of
end

local bad = { downUntil = -1, twice = 0 }
local older: { [string]: string } = {}
A.define("DataStore", {
	GetAsync = function(self, key)
		S.sleep(store.delay)
		if S.now < bad.downUntil then
			error("502: API Services rejected request with error", 0)
		end
		local at = self._b.store .. "/" .. key
		return if data[at] then decode(data[at]) else nil
	end,
	UpdateAsync = function(self, key, transform)
		store.asked += 1
		S.sleep(store.delay)
		if S.now < bad.downUntil then
			error("502: API Services rejected request with error", 0)
		end
		local at = self._b.store .. "/" .. key
		if chance(bad.twice) then
			transform(if older[at] then decode(older[at]) else nil)
		end
		local value = transform(if data[at] then decode(data[at]) else nil)
		if value == nil then
			return nil
		end
		storable(value, key, {})
		assert(#jsonencode(value) < 4194304, "too long")
		older[at] = data[at]
		data[at] = jsonencode(value)
		return decode(data[at])
	end,
})
A.define("TextService", {
	FilterStringAsync = function(_self, text)
		S.sleep(0.1)
		return {
			GetNonChatStringForBroadcastAsync = function()
				return text
			end,
		}
	end,
})
A.define("Players", {
	GetPlayerByUserId = function(self, id)
		for _, player in self:GetPlayers() do
			if player.UserId == id then
				return player
			end
		end
		return nil
	end,
	BanAsync = function() end,
	UnbanAsync = function() end,
	GetUserIdFromNameAsync = function(_self, name)
		return tonumber(string.match(name, "%d+"))
	end,
})
A.define("UserService", {
	GetUserInfosByUserIdsAsync = function(_self, ids)
		assert(#ids <= 200, "too many ids")
		return {}
	end,
})
A.define("Player", {
	Kick = function(self)
		I.rare(self).kicked = true
	end,
})
local closers: { () -> () } = {}
A.define("DataModel", {
	BindToClose = function(_self, f)
		table.insert(closers, f)
	end,
})

-- All of them on the first shard of the page.
local made = 0
local function server(build: string, modules: { string }): any
	made += 1
	return world(build, modules, function(w)
		I.put(w.game, "JobId", string.format("%s-%d-0", build, made))
	end)
end
local FEEDBACK = { "Economy/ProfileService", "Economy/FeedbackService" }

local seed = 0
local function law(what: string, ok: any, said: any?)
	check(string.format("seed %d: %s", seed, what), ok, said)
end

local NONSENSE = {
	'"words"',
	"[1,2,3]",
	'{"by":7,"first":"x","notes":{"a":1},"told":-4,"played":"many","odd":[1,2]}',
	'{"by":{"Classic|Clinton":[1,"two"]},"first":[1],"notes":[4,{"t":5},{"t":"old","f":9}],"played":-3,"odd":{"Fast":"x","Rude":7,"Air":2.5}}',
	'{"played":1e300,"odd":{"Fast":1e300}}',
}

local function pageDay()
	data, older = {}, {}
	closers = {}
	local mixed = seed % 3 ~= 0
	local servers = {}
	for index = 1, 3 do
		local build = if mixed and (index == 1 or chance(0.4)) then "c80" else "new"
		local w = server(build, FEEDBACK)
		if build == "new" then
			-- (The one made last is still the one whose modules are asked for.)
			w.watch, w.counted = E.require(w.find("ServerScriptService/Server/Security/Watchbook")), {}
		end
		w.people = {}
		for one = 1, 4 do
			local player = w.join(10000 * seed + index * 100 + one)
			ready(w, player, 60)
			table.insert(w.people, player)
		end
		table.insert(servers, w)
	end
	local day = math.floor((S.epoch + S.now) / 86400)
	local key = string.format("FL_Feedback_v1/day_%d_0", day)
	local strange = chance(0.3)
	if strange then
		data[key] = NONSENSE[dice(1, #NONSENSE)]
	end
	local start = if data[key] then servers[1] and decode(data[key]) else nil
	local faces, told, played, odd, words = { 0, 0, 0 }, 0, 0, 0, {}
	local when = 0
	for _ = 1, 60 do
		bad.twice = if chance(0.4) then 0.6 else 0
		store.delay = if chance(0.2) then dice(1, 9) else 0.2
		if chance(0.05) then
			bad.downUntil = S.now + dice(5, 150)
		end
		local w = servers[dice(1, 3)]
		local player = w.people[dice(1, 4)]
		local p = w.profiles
		if p:get(player) then
			when += 1
			p:addHistory(player, {
				mode = "Classic",
				map = "Clinton",
				wave = 3,
				won = false,
				kills = 1,
				revives = 0,
				when = math.floor(S.epoch + S.now) - 2000 + when,
			})
			local face = dice(1, 3)
			local payload: any = { face = face }
			if chance(0.3) then
				payload.text = string.format("line %d of %d", when, seed)
			end
			local before = #got(player, "FeedbackAnswer")
			w.ask(player, "SendFeedback", payload)
			faces[face] += 1
			run(1)
			for index, answer in got(player, "FeedbackAnswer") do
				if index > before and answer.what == "Text" and answer.ok then
					told += 1
					words[payload.text] = true
				end
			end
		end
		if w.build == "new" and w.watch then
			local kinds = { "Fast", "Far", "Air" }
			local book = w.watch
			if chance(0.5) and not w.counted[player] then
				w.counted[player] = true
				book.played(player)
				played += 1
			end
			local kind = kinds[dice(1, 3)]
			local noted = player.UserId .. kind
			if chance(0.3) and not w.counted[noted] then
				if book.note(player, kind, 2) then
					w.counted[noted] = true
					odd += 1
				end
			end
		end
		run(dice(5, 40))
	end
	bad.downUntil, bad.twice, store.delay = -1, 0, 0.2
	for _, f in closers do
		S.task.spawn(f)
	end
	run(200)
	local page = decode(data[key])
	-- What lay there and could be read counts too, and that is asked of the page itself: only what came on top is looked at.
	local base = { by = 0, told = 0 }
	if start and type(start) == "table" and type(start.by) == "table" then
		for _, counts in start.by do
			for _, count in counts do
				base.by += if type(count) == "number" then count else 0
			end
		end
	end
	local sum = 0
	for _, counts in page.by do
		for _, count in counts do
			sum += count
		end
	end
	law(
		"every face once",
		sum - base.by == faces[1] + faces[2] + faces[3],
		sum .. " of " .. (faces[1] + faces[2] + faces[3])
	)
	local there = {}
	for _, note in page.notes do
		law("a line once", not there[note.t], note.t)
		there[note.t] = true
	end
	for text in words do
		law("every line", there[text], text)
	end
	local both = 0
	for _, people in page.odd or {} do
		both += people
	end
	if not strange then
		law("told", page.told == told, page.told .. " of " .. told)
		if mixed then
			law("not more played than did", (page.played or 0) <= played, page.played)
			law("not more noticed than were", both <= odd, both)
		else
			law("everybody who played", page.played == played, tostring(page.played) .. " of " .. played)
			law("everybody who was noticed", both == odd, both .. " of " .. odd)
		end
	end
	-- And an owner reads it, on whichever server.
	for _, w in servers do
		local owner = w.join(OWNER)
		ready(w, owner, 60)
		w.ask(owner, "AskFeedback", 0)
		run(6)
		local shown = last(owner, "FeedbackPage")
		law(
			"the owner reads it on " .. w.build,
			shown and not shown.failed and #shown.notes >= told,
			shown and shown.failed
		)
		if shown and w.build == "new" then
			law("with both numbers", type(shown.played) == "number" and type(shown.odd) == "table")
		end
	end
end

local BANS = "FL_Bans_v1/bans"
local function banDay()
	data, older = {}, {}
	closers = {}
	if chance(0.4) then
		data[BANS] = ({
			'"x"',
			"[]",
			'{"list":5}',
			'{"v":2,"list":[1,"a",{"i":"55","a":3,"e":-1},{"i":-4,"a":1,"e":1},{"i":1.5,"a":1,"e":-1},{"a":3},{"i":77,"a":5,"e":6}]}',
		})[dice(1, 4)]
	end
	local servers = {}
	for index = 1, 2 do
		local w = server("new", { "Economy/ProfileService", "Security/BouncerService" })
		w.owner = w.join(OWNER)
		run(1)
		table.insert(servers, w)
	end
	local said: { [number]: { at: number, ends: number } | false } = {}
	local spans = { Day = 86400, Week = 7 * 86400, Good = -1 }
	local many = chance(0.15)
	for step = 1, if many then 260 else 40 do
		bad.twice = if chance(0.4) then 0.6 else 0
		store.delay = if chance(0.2) then dice(1, 5) else 0.2
		if chance(0.05) then
			bad.downUntil = S.now + dice(5, 100)
		end
		local w = servers[dice(1, 2)]
		local id = if many then 200000 + step else 200000 + dice(1, 12)
		w.ask(w.owner, "BouncerAct", { what = "Find", name = "name_" .. id })
		run(12)
		if chance(0.65) or many then
			local span = ({ "Day", "Week", "Good" })[dice(1, 3)]
			w.ask(w.owner, "BouncerAct", { what = "Ban", id = id, span = span })
			run(1)
			local done = last(w.owner, "BouncerNews")
			if done.kind == "Done" and done.ok then
				said[id] = { at = S.now, ends = spans[span] }
			else
				law("a ban is taken", false, done.line)
			end
		else
			w.ask(w.owner, "BouncerAct", { what = "Back", id = id })
			run(11)
			local done = last(w.owner, "BouncerNews")
			if done.kind == "Done" and done.ok then
				said[id] = false
			end
		end
		-- What was said last wins only if it got there: the next word about them comes after the write.
		run(if S.now < bad.downUntil then bad.downUntil - S.now + 45 else 14)
	end
	bad.downUntil, bad.twice, store.delay = -1, 0, 0.2
	for _, f in closers do
		S.task.spawn(f)
	end
	run(60)
	local list, there, count = decode(data[BANS]).list, {}, 0
	for _, row in list do
		law("nobody twice", not there[row.i], row.i)
		there[row.i] = row
	end
	local expected = {}
	for id, ban in said do
		if ban and (ban.ends < 0 or ban.at + ban.ends > S.now) then
			table.insert(expected, { id = id, at = ban.at, ends = ban.ends })
		elseif not ban then
			law("let back in", there[id] == nil, id)
		end
	end
	table.sort(expected, function(a, b)
		return a.at > b.at
	end)
	for index, ban in expected do
		if index <= 195 then
			local row = there[ban.id]
			law("a ban is on the list", row ~= nil, ban.id)
			if row then
				law("for as long as was said", (row.e < 0) == (ban.ends < 0))
			end
		end
	end
	law("no more than are kept", #list <= 200, #list)
	count += 1
end

local low, high = string.match(SEEDS, "^(%d+)%-(%d+)$")
for one = tonumber(low) :: number, tonumber(high) :: number do
	seed = one
	math.randomseed(one * 104729)
	pageDay()
	banDay()
end
print(string.format("%d right, %d wrong, %d errors", passed, failed, #S.errors))
exit(if failed == 0 and #S.errors == 0 then 0 else 1)
